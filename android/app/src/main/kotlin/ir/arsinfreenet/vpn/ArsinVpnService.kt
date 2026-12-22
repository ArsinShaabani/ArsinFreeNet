package ir.arsinfreenet.vpn

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.File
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

        private const val TAG = "ArsinVpnService"
        private const val CHANNEL_ID = "arsin_freenet_vpn_channel"
        private const val NOTIFICATION_ID = 1001

        val isServiceRunning = AtomicBoolean(false)
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var singBoxProcess: Process? = null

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
                val tunMtu = intent.getIntExtra(EXTRA_TUN_MTU, 8500)
                val ipv6 = intent.getBooleanExtra(EXTRA_IPV6, false)
                val serverName = intent.getStringExtra(EXTRA_SERVER_NAME) ?: "ArsinFreeNet"
                val proxyOnly = intent.getBooleanExtra(EXTRA_PROXY_ONLY, false)

                startForegroundWithNotification(serverName)
                startVpnInternal(configJson, mixedPort, tunMtu, ipv6, proxyOnly)
            }
        }
        return START_STICKY
    }

    private fun startVpnInternal(
        configJson: String,
        mixedPort: Int,
        tunMtu: Int,
        ipv6: Boolean,
        proxyOnly: Boolean
    ) {
        stopVpnInternal()

        try {
            val workDir = File(filesDir, "singbox").apply { mkdirs() }
            val configFile = File(workDir, "config.json").apply { writeText(configJson) }

            val singBoxBin = File(applicationInfo.nativeLibraryDir, "libsingbox.so")
            if (!singBoxBin.exists()) {
                Log.e(TAG, "libsingbox.so not found in ${applicationInfo.nativeLibraryDir}")
                stopSelf()
                return
            }

            val pb = ProcessBuilder(singBoxBin.absolutePath, "run", "-c", configFile.absolutePath)
                .directory(workDir)
                .redirectErrorStream(true)
            singBoxProcess = pb.start()
            Log.i(TAG, "Started sing-box core process")

            if (!proxyOnly) {
                val builder = Builder()
                    .setSession("ArsinFreeNet")
                    .setMtu(tunMtu)
                    .addAddress("172.19.0.1", 30)
                    .addRoute("0.0.0.0", 0)
                    .addDnsServer("1.1.1.1")
                    .addDnsServer("8.8.8.8")

                if (ipv6) {
                    builder.addAddress("fdfe:dcba:9876::1", 126)
                    builder.addRoute("::", 0)
                }

                // Prevent routing loop so libsingbox.so traffic bypasses TUN directly
                try {
                    builder.addDisallowedApplication(packageName)
                } catch (e: Exception) {
                    Log.w(TAG, "addDisallowedApplication failed: ${e.message}")
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    builder.setMetered(false)
                }

                vpnInterface = builder.establish()
                val fd = vpnInterface?.fd ?: -1
                if (fd < 0) {
                    Log.e(TAG, "Failed to establish VPN TUN interface")
                    stopVpnInternal()
                    stopSelf()
                    return
                }

                val hevYaml = buildString {
                    appendLine("tunnel:")
                    appendLine("  mtu: $tunMtu")
                    appendLine("  ipv4: 172.19.0.1")
                    if (ipv6) {
                        appendLine("  ipv6: 'fdfe:dcba:9876::1'")
                    }
                    appendLine("socks5:")
                    appendLine("  port: $mixedPort")
                    appendLine("  address: 127.0.0.1")
                    appendLine("  udp: 'udp'")
                    appendLine("misc:")
                    appendLine("  task-stack-size: 81920")
                    appendLine("  log-level: warn")
                }
                val hevConfigFile = File(workDir, "hev-socks5-tunnel.yaml").apply {
                    writeText(hevYaml)
                }

                if (TProxyService.isAvailable()) {
                    val ok = TProxyService.start(hevConfigFile.absolutePath, fd)
                    Log.i(TAG, "HevSocks5Tunnel started: $ok (fd=$fd)")
                } else {
                    Log.w(TAG, "HevSocks5Tunnel JNI library not present; proxy mode active on 127.0.0.1:$mixedPort")
                }
            }

            isServiceRunning.set(true)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start VPN service", e)
            stopVpnInternal()
            stopSelf()
        }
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
