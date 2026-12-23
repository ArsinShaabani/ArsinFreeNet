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
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.ConcurrentLinkedDeque
import java.util.concurrent.atomic.AtomicBoolean

class ArsinVpnService : VpnService() {

    companion object {
        const val ACTION_START = "ir.arsinfreenet.vpn.START"
        const val ACTION_STOP = "ir.arsinfreenet.vpn.STOP"
        const val EXTRA_CONFIG_JSON = "config_json"
        const val EXTRA_MIXED_PORT = "mixed_port"
        const val EXTRA_TUN_MTU = "tun_mtu"
        const val EXTRA_IPV6 = "ipv6"
        const val EXTRA_SERVER_NAME = "server_name"
        const val EXTRA_PROXY_ONLY = "proxy_only"
        const val EXTRA_PROXY_USER = "proxy_user"
        const val EXTRA_PROXY_PASS = "proxy_pass"
        const val EXTRA_MEMORY_LIMIT = "memory_limit"

        private const val TAG = "ArsinVpnService"
        private const val CHANNEL_ID = "arsin_freenet_vpn_channel"
        private const val NOTIFICATION_ID = 1001

        val isServiceRunning = AtomicBoolean(false)
        @Volatile
        var lastError: String? = null

        private val logBuffer = ConcurrentLinkedDeque<String>()

        fun pushLog(line: String) {
            logBuffer.addLast(line)
            while (logBuffer.size > 250) {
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

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> {
                stopVpnInternal()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_START -> {
                val configJson = intent.getStringExtra(EXTRA_CONFIG_JSON) ?: return START_NOT_STICKY
                val mixedPort = intent.getIntExtra(EXTRA_MIXED_PORT, 12334)
                val tunMtu = intent.getIntExtra(EXTRA_TUN_MTU, 8500).coerceIn(1280, 9000)
                val ipv6 = intent.getBooleanExtra(EXTRA_IPV6, false)
                val serverName = intent.getStringExtra(EXTRA_SERVER_NAME) ?: "ArsinFreeNet"
                val proxyOnly = intent.getBooleanExtra(EXTRA_PROXY_ONLY, false)
                val proxyUser = intent.getStringExtra(EXTRA_PROXY_USER) ?: ""
                val proxyPass = intent.getStringExtra(EXTRA_PROXY_PASS) ?: ""
                val memoryLimit = intent.getBooleanExtra(EXTRA_MEMORY_LIMIT, false)

                startForegroundWithNotification(serverName)
                Thread {
                    startVpnInternal(
                        configJson = configJson,
                        mixedPort = mixedPort,
                        tunMtu = tunMtu,
                        ipv6 = ipv6,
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
        proxyOnly: Boolean,
        proxyUser: String,
        proxyPass: String,
        memoryLimit: Boolean
    ) {
        stopVpnInternal()
        lastError = null

        try {
            val workDir = File(filesDir, "singbox").apply { mkdirs() }
            // Resolve active ISP/Wi-Fi IPv4 DNS so standalone libsingbox.so never needs /etc/resolv.conf
            val activeIspDns = detectActiveIpv4Dns() ?: "8.8.8.8"
            val patchedJson = configJson
                .replace("\"type\": \"local\"", "\"type\": \"udp\", \"server\": \"$activeIspDns\"")
                .replace("\"type\":\"local\"", "\"type\":\"udp\",\"server\":\"$activeIspDns\"")
            val configFile = File(workDir, "config.json").apply { writeText(patchedJson) }
            pushLog("Using direct DNS: $activeIspDns")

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

            // CRITICAL: Always drain stdout/stderr so sing-box NEVER deadlocks on 64KB Android pipe buffer!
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

            // Wait up to 4.5s for sing-box to actually bind 127.0.0.1:<mixedPort> before establishing TUN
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
                val builder = Builder()
                    .setSession("ArsinFreeNet")
                    .setMtu(tunMtu)
                    .addAddress("10.10.14.1", 30)
                    .addRoute("0.0.0.0", 0)
                    .addDnsServer("1.1.1.1")
                    .addDnsServer("8.8.8.8")

                if (ipv6) {
                    builder.addAddress("fc00::1", 126)
                    builder.addRoute("::", 0)
                    builder.addDnsServer("2606:4700:4700::1111")
                }

                // Bypass our own package so libsingbox.so traffic goes straight to physical network (prevents loop!)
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

                // Allow Android to dynamically follow Wi-Fi <-> Cellular handoffs
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP_MR1) {
                    try {
                        setUnderlyingNetworks(null)
                    } catch (_: Throwable) {}
                }

                val escapedUser = proxyUser.replace("'", "''")
                val escapedPass = proxyPass.replace("'", "''")
                val hevYaml = buildString {
                    appendLine("tunnel:")
                    appendLine("  mtu: $tunMtu")
                    appendLine("  ipv4: 10.10.14.1")
                    if (ipv6) {
                        appendLine("  ipv6: 'fc00::1'")
                    }
                    appendLine("socks5:")
                    appendLine("  port: $mixedPort")
                    appendLine("  address: 127.0.0.1")
                    appendLine("  udp: 'udp'")
                    if (escapedUser.isNotEmpty() && escapedPass.isNotEmpty()) {
                        appendLine("  username: '$escapedUser'")
                        appendLine("  password: '$escapedPass'")
                    }
                    appendLine("misc:")
                    appendLine("  tcp-read-write-timeout: 300000")
                    appendLine("  udp-read-write-timeout: 60000")
                    appendLine("  task-stack-size: 81920")
                    appendLine("  log-level: warn")
                }
                val hevConfigFile = File(workDir, "hev-socks5-tunnel.yaml").apply {
                    writeText(hevYaml)
                }

                if (TProxyService.isAvailable()) {
                    val ok = TProxyService.start(hevConfigFile.absolutePath, pfd.fd)
                    pushLog("HevSocks5Tunnel started=$ok (fd=${pfd.fd}, mtu=$tunMtu)")
                    if (!ok) {
                        lastError = "HevSocks5Tunnel failed to attach to TUN fd"
                        stopVpnInternal()
                        stopSelf()
                        return
                    }
                } else {
                    lastError = "libhev-socks5-tunnel.so missing from APK"
                    pushLog("ERROR: $lastError")
                    stopVpnInternal()
                    stopSelf()
                    return
                }
            }

            isServiceRunning.set(true)
            pushLog("Android VPN tunnel ACTIVE")
        } catch (e: Exception) {
            lastError = e.message ?: e.toString()
            pushLog("ERROR: Failed to start VPN service: $lastError")
            Log.e(TAG, "Failed to start VPN service", e)
            stopVpnInternal()
            stopSelf()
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
                        if (!ip.isNullOrEmpty() && !ip.startsWith("10.10.14.")) {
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

    private fun startForegroundWithNotification(serverName: String) {
        val nm = getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "ArsinFreeNet VPN",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Active VPN tunnel notification"
            }
            nm.createNotificationChannel(channel)
        }

        val openIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java),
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

        val notification = builder
            .setContentTitle("ArsinFreeNet")
            .setContentText(serverName)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setOngoing(true)
            .setContentIntent(openIntent)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Disconnect",
                    stopIntent
                ).build()
            )
            .build()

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

    override fun onRevoke() {
        stopVpnInternal()
        stopSelf()
        super.onRevoke()
    }

    override fun onDestroy() {
        stopVpnInternal()
        super.onDestroy()
    }
}
