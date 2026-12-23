package ir.arsinfreenet.vpn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.io.RandomAccessFile
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.ConcurrentLinkedDeque
import java.util.concurrent.atomic.AtomicBoolean

class ArsinVpnService : VpnService() {

    companion object {
        const val ACTION_START = "ir.arsinfreenet.vpn.START"
        const val ACTION_STOP = "ir.arsinfreenet.vpn.STOP"
        const val ACTION_UPDATE_SPEED = "ir.arsinfreenet.vpn.UPDATE_SPEED"
        const val EXTRA_CONFIG_JSON = "config_json"
        const val EXTRA_MIXED_PORT = "mixed_port"
        const val EXTRA_TUN_MTU = "tun_mtu"
        const val EXTRA_IPV6 = "ipv6"
        const val EXTRA_SERVER_NAME = "server_name"
        const val EXTRA_PROXY_ONLY = "proxy_only"
        const val EXTRA_PROXY_USER = "proxy_user"
        const val EXTRA_PROXY_PASS = "proxy_pass"
        const val EXTRA_MEMORY_LIMIT = "memory_limit"
        const val EXTRA_SPEED_TEXT = "speed_text"

        private const val TAG = "ArsinVpnService"
        private const val CHANNEL_ID = "arsin_freenet_vpn_channel"
        private const val NOTIFICATION_ID = 1001

        val isServiceRunning = AtomicBoolean(false)
        @Volatile
        var lastError: String? = null
        @Volatile
        var activeServerName: String = "ArsinFreeNet"

        private val logBuffer = ConcurrentLinkedDeque<String>()

        fun pushLog(line: String) {
            logBuffer.addLast(line)
            while (logBuffer.size > 300) {
                logBuffer.pollFirst()
            }
        }

        fun drainLogs(): List<String> {
            val out = ArrayList<String>()
            while (true) {
                val item = logBuffer.pollFirst() ?: break
                out.add(item)
            }
            return out
        }
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var singBoxProcess: Process? = null
    private var logReaderThread: Thread? = null
    private var hevLogTailThread: Thread? = null
    private val shouldTailHevLog = AtomicBoolean(false)

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopVpnInternal()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_REMOVE)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(true)
                }
                ArsinTileService.requestTileUpdate(this)
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_UPDATE_SPEED -> {
                if (isServiceRunning.get()) {
                    val speedText = intent.getStringExtra(EXTRA_SPEED_TEXT) ?: ""
                    if (speedText.isNotEmpty()) {
                        updateNotification(activeServerName, speedText)
                    }
                }
                return START_STICKY
            }
            ACTION_START -> {
                val configJson = intent.getStringExtra(EXTRA_CONFIG_JSON) ?: return START_NOT_STICKY
                val mixedPort = intent.getIntExtra(EXTRA_MIXED_PORT, 12334)
                val tunMtu = intent.getIntExtra(EXTRA_TUN_MTU, 8500).coerceIn(1280, 8500)
                val ipv6 = intent.getBooleanExtra(EXTRA_IPV6, false)
                val serverName = intent.getStringExtra(EXTRA_SERVER_NAME) ?: "ArsinFreeNet"
                val proxyOnly = intent.getBooleanExtra(EXTRA_PROXY_ONLY, false)
                val proxyUser = intent.getStringExtra(EXTRA_PROXY_USER) ?: ""
                val proxyPass = intent.getStringExtra(EXTRA_PROXY_PASS) ?: ""
                val memoryLimit = intent.getBooleanExtra(EXTRA_MEMORY_LIMIT, false)

                activeServerName = serverName
                startForegroundWithNotification(serverName, "Connecting...")
                Thread {
                    startVpnInternal(
                        configJson = configJson,
                        mixedPort = mixedPort,
                        tunMtu = tunMtu,
                        ipv6 = ipv6,
                        serverName = serverName,
                        proxyOnly = proxyOnly,
                        proxyUser = proxyUser,
                        proxyPass = proxyPass,
                        memoryLimit = memoryLimit
                    )
                }.apply {
                    isDaemon = true
                    name = "ArsinVpnStarter"
                    start()
                }
            }
        }
        return START_STICKY
    }

    private fun startVpnInternal(
        configJson: String,
        mixedPort: Int,
        tunMtu: Int,
        ipv6: Boolean,
        serverName: String,
        proxyOnly: Boolean,
        proxyUser: String,
        proxyPass: String,
        memoryLimit: Boolean
    ) {
        stopVpnInternal()
        lastError = null

        try {
            val workDir = File(filesDir, "singbox").apply { mkdirs() }
            // Resolve real physical Wi-Fi/Cellular IPv4 DNS before establishing TUN
            val activeIspDns = detectActiveIpv4Dns() ?: "8.8.8.8"
            var patchedJson = configJson
                .replace("\"type\": \"local\"", "\"type\": \"udp\", \"server\": \"$activeIspDns\"")
                .replace("\"type\":\"local\"", "\"type\":\"udp\",\"server\":\"$activeIspDns\"")
            // Safety guard: never allow auto_detect_interface:true on non-root Android
            patchedJson = patchedJson
                .replace("\"auto_detect_interface\": true", "\"auto_detect_interface\": false")
                .replace("\"auto_detect_interface\":true", "\"auto_detect_interface\":false")

            val configFile = File(workDir, "config.json").apply { writeText(patchedJson) }
            pushLog("Android direct DNS: $activeIspDns")

            val singBoxBin = File(applicationInfo.nativeLibraryDir, "libsingbox.so")
            if (!singBoxBin.exists()) {
                val msg = "libsingbox.so not found in ${applicationInfo.nativeLibraryDir}"
                lastError = msg
                pushLog("ERROR: $msg")
                stopSelf()
                return
            }

            val pb = ProcessBuilder(singBoxBin.absolutePath, "run", "-c", configFile.absolutePath)
                .directory(workDir)
                .redirectErrorStream(true)
            pb.environment()["GOMEMLIMIT"] = if (memoryLimit) "64MiB" else "128MiB"
            pb.environment()["GOGC"] = "50"

            val proc = pb.start()
            singBoxProcess = proc

            // Always drain stdout/stderr so sing-box never blocks on Android's 64KB pipe buffer
            logReaderThread = Thread {
                try {
                    BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                        var line = reader.readLine()
                        while (line != null) {
                            pushLog("CORE: $line")
                            Log.d(TAG, line)
                            if (line.contains("FATAL", ignoreCase = true)) {
                                lastError = line
                            }
                            line = reader.readLine()
                        }
                    }
                } catch (_: Throwable) {}
            }.apply {
                isDaemon = true
                name = "SingBoxLogDrain"
                start()
            }

            // Wait up to 4.5s for sing-box to bind 127.0.0.1:<mixedPort> before establishing TUN
            val ready = waitForPortReady(mixedPort, proc, timeoutMs = 4500)
            if (!ready) {
                val msg = lastError ?: "sing-box core failed to bind port $mixedPort"
                lastError = msg
                pushLog("ERROR: $msg")
                stopVpnInternal()
                stopSelf()
                return
            }
            pushLog("CORE ready on 127.0.0.1:$mixedPort")

            if (!proxyOnly) {
                // Follow official heiher/sockstun VpnService configuration:
                // - setBlocking(false) is REQUIRED for hev-socks5-tunnel's epoll event loop!
                // - mapdns (198.18.0.2:53 -> 100.64.0.0/10) converts all DNS queries into
                //   instant SOCKS5 DOMAIN requests to sing-box (zero DNS leak, works even when
                //   UDP 53 is blocked or proxy doesn't relay UDP!).
                val builder = Builder()
                    .setSession("ArsinFreeNet")
                    .setBlocking(false)
                    .setMtu(tunMtu)
                    .addAddress("198.18.0.1", 30)
                    .addRoute("0.0.0.0", 0)
                    .addDnsServer("198.18.0.2")

                if (ipv6) {
                    builder.addAddress("fc00::1", 126)
                    builder.addRoute("::", 0)
                }

                // Bypass our own package so libsingbox.so traffic goes straight to physical network
                try {
                    builder.addDisallowedApplication(packageName)
                } catch (e: Exception) {
                    pushLog("WARN: addDisallowedApplication failed: ${e.message}")
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    builder.setMetered(false)
                }

                val pfd = builder.establish()
                if (pfd == null || pfd.fd < 0) {
                    lastError = "Failed to establish Android VpnService TUN interface"
                    pushLog("ERROR: $lastError")
                    stopVpnInternal()
                    stopSelf()
                    return
                }
                vpnInterface = pfd

                // Follow dynamic Wi-Fi <-> Cellular network handoffs seamlessly
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                    try {
                        setUnderlyingNetworks(null)
                    } catch (_: Throwable) {}
                }

                val hevLogFile = File(workDir, "hev.log").apply {
                    if (exists()) delete()
                }
                val escapedUser = proxyUser.replace("'", "''")
                val escapedPass = proxyPass.replace("'", "''")
                val hevYaml = buildString {
                    appendLine("misc:")
                    appendLine("  task-stack-size: 86016")
                    appendLine("  connect-timeout: 10000")
                    appendLine("  tcp-read-write-timeout: 300000")
                    appendLine("  udp-read-write-timeout: 60000")
                    appendLine("  log-file: '${hevLogFile.absolutePath}'")
                    appendLine("  log-level: warn")
                    appendLine("tunnel:")
                    appendLine("  mtu: $tunMtu")
                    appendLine("  icmp: 'reply'")
                    appendLine("socks5:")
                    appendLine("  port: $mixedPort")
                    appendLine("  address: '127.0.0.1'")
                    appendLine("  domain-address-type: 'unspec'")
                    appendLine("  udp: 'udp'")
                    if (escapedUser.isNotEmpty() && escapedPass.isNotEmpty()) {
                        appendLine("  username: '$escapedUser'")
                        appendLine("  password: '$escapedPass'")
                    }
                    appendLine("mapdns:")
                    appendLine("  address: 198.18.0.2")
                    appendLine("  port: 53")
                    appendLine("  network: 100.64.0.0")
                    appendLine("  netmask: 255.192.0.0")
                    appendLine("  cache-size: 10000")
                }
                val hevConfigFile = File(workDir, "hev-socks5-tunnel.yaml").apply {
                    writeText(hevYaml)
                }

                if (TProxyService.isAvailable()) {
                    val ok = TProxyService.start(hevConfigFile.absolutePath, pfd.fd)
                    pushLog("HevSocks5Tunnel started=$ok (fd=${pfd.fd}, mtu=$tunMtu, mapdns=198.18.0.2)")
                    if (!ok) {
                        lastError = "HevSocks5Tunnel failed to attach to TUN fd"
                        stopVpnInternal()
                        stopSelf()
                        return
                    }
                    startHevLogTail(hevLogFile)
                } else {
                    lastError = "libhev-socks5-tunnel.so missing from APK"
                    pushLog("ERROR: $lastError")
                    stopVpnInternal()
                    stopSelf()
                    return
                }
            }

            isServiceRunning.set(true)
            updateNotification(serverName, "Connected • Tunnel active")
            ArsinTileService.requestTileUpdate(this)
            pushLog("Android VPN tunnel ACTIVE (non-blocking TUN + mapdns)")
        } catch (e: Exception) {
            lastError = e.message ?: e.toString()
            pushLog("ERROR: Failed to start VPN service: $lastError")
            Log.e(TAG, "Failed to start VPN service", e)
            stopVpnInternal()
            stopSelf()
        }
    }

    private fun startHevLogTail(logFile: File) {
        shouldTailHevLog.set(true)
        hevLogTailThread = Thread {
            var pos = 0L
            while (shouldTailHevLog.get()) {
                try {
                    if (logFile.exists() && logFile.length() > pos) {
                        RandomAccessFile(logFile, "r").use { raf ->
                            raf.seek(pos)
                            var line = raf.readLine()
                            while (line != null) {
                                val trimmed = line.trim()
                                if (trimmed.isNotEmpty()) {
                                    pushLog("TUN: $trimmed")
                                }
                                line = raf.readLine()
                            }
                            pos = raf.filePointer
                        }
                    }
                    Thread.sleep(1500)
                } catch (_: Throwable) {
                    break
                }
            }
        }.apply {
            isDaemon = true
            name = "HevLogTail"
            start()
        }
    }

    private fun detectActiveIpv4Dns(): String? {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return null
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val net = cm.activeNetwork ?: return null
                val lp = cm.getLinkProperties(net) ?: return null
                for (dns in lp.dnsServers) {
                    if (dns is Inet4Address && !dns.isLoopbackAddress) {
                        val ip = dns.hostAddress
                        if (!ip.isNullOrEmpty() &&
                            !ip.startsWith("10.10.14.") &&
                            !ip.startsWith("198.18.")
                        ) {
                            return ip
                        }
                    }
                }
            }
            null
        } catch (_: Throwable) {
            null
        }
    }

    private fun waitForPortReady(port: Int, proc: Process, timeoutMs: Long): Boolean {
        val deadline = System.currentTimeMillis() + timeoutMs
        while (System.currentTimeMillis() < deadline) {
            val alive = try {
                proc.exitValue()
                false
            } catch (_: IllegalThreadStateException) {
                true
            }
            if (!alive) return false

            try {
                Socket().use { s ->
                    s.connect(InetSocketAddress("127.0.0.1", port), 200)
                }
                return true
            } catch (_: Throwable) {
                try {
                    Thread.sleep(120)
                } catch (_: InterruptedException) {
                    return false
                }
            }
        }
        return false
    }

    private fun stopVpnInternal() {
        isServiceRunning.set(false)
        shouldTailHevLog.set(false)
        hevLogTailThread = null

        try {
            if (TProxyService.isRunning()) {
                TProxyService.stop()
            }
        } catch (_: Throwable) {}

        try {
            vpnInterface?.close()
        } catch (_: Throwable) {}
        vpnInterface = null

        try {
            singBoxProcess?.destroy()
        } catch (_: Throwable) {}
        singBoxProcess = null
        logReaderThread = null
    }

    private fun buildNotification(title: String, subtitle: String): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "ArsinFreeNet VPN",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Active VPN tunnel status & live speed"
                setShowBadge(false)
            }
            nm.createNotificationChannel(channel)
        }

        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
            },
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val stopIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, ArsinVpnService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        return builder
            .setContentTitle("ArsinFreeNet • $title")
            .setContentText(subtitle)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setContentIntent(openIntent)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Disconnect",
                    stopIntent
                ).build()
            )
            .build()
    }

    private fun startForegroundWithNotification(serverName: String, subtitle: String) {
        val notification = buildNotification(serverName, subtitle)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification(serverName: String, subtitle: String) {
        try {
            val nm = getSystemService(NotificationManager::class.java)
            nm?.notify(NOTIFICATION_ID, buildNotification(serverName, subtitle))
        } catch (_: Throwable) {}
    }

    override fun onRevoke() {
        stopVpnInternal()
        ArsinTileService.requestTileUpdate(this)
        stopSelf()
        super.onRevoke()
    }

    override fun onDestroy() {
        stopVpnInternal()
        ArsinTileService.requestTileUpdate(this)
        super.onDestroy()
    }
}
