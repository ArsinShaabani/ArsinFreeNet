package ir.arsinfreenet.vpn

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.ConnectivityManager
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.net.Inet4Address
import java.net.InetSocketAddress
import java.net.Socket

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "ir.arsinfreenet.vpn/core"
        private const val VPN_PERMISSION_REQUEST_CODE = 7742
        private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 7743
    }

    private var pendingStartArgs: Map<String, Any?>? = null
    private var pendingStartResult: MethodChannel.Result? = null
    private var pingTestProcess: Process? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        requestNotificationPermissionIfNeeded()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAndroidTv" -> {
                        result.success(detectAndroidTv())
                    }
                    "getDeviceAbi" -> {
                        val primaryAbi = Build.SUPPORTED_ABIS.firstOrNull() ?: "universal"
                        result.success(primaryAbi)
                    }
                    "isIgnoringBatteryOptimizations" -> {
                        result.success(isIgnoringBatteryOptimizations())
                    }
                    "requestIgnoreBatteryOptimizations" -> {
                        result.success(openBatteryOptimizationExemption())
                    }
                    "moveToBackground" -> {
                        moveTaskToBack(true)
                        result.success(true)
                    }
                    "exitApp" -> {
                        stopPingTestCore()
                        try {
                            val stopIntent = Intent(this, ArsinVpnService::class.java)
                                .setAction(ArsinVpnService.ACTION_STOP)
                            startService(stopIntent)
                        } catch (_: Throwable) {}
                        result.success(true)
                        window.decorView.postDelayed({
                            finishAffinity()
                        }, 200)
                    }
                    "updateNotificationSpeed" -> {
                        val text = call.argument<String>("text") ?: ""
                        if (ArsinVpnService.isServiceRunning.get() && text.isNotEmpty()) {
                            try {
                                val intent = Intent(this, ArsinVpnService::class.java).apply {
                                    action = ArsinVpnService.ACTION_UPDATE_SPEED
                                    putExtra(ArsinVpnService.EXTRA_SPEED_TEXT, text)
                                }
                                startService(intent)
                            } catch (_: Throwable) {}
                        }
                        result.success(true)
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.success("failed")
                            return@setMethodCallHandler
                        }
                        result.success(launchApkInstaller(path))
                    }
                    "startTestCore" -> {
                        val configJson = call.argument<String>("configJson") ?: ""
                        val apiPort = call.argument<Int>("apiPort") ?: 19199
                        Thread {
                            val ok = startPingTestCore(configJson, apiPort)
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                    "stopTestCore" -> {
                        stopPingTestCore()
                        result.success(true)
                    }
                    "getNativeLogs" -> {
                        result.success(ArsinVpnService.drainLogs())
                    }
                    "getServiceStatus" -> {
                        result.success(
                            mapOf(
                                "running" to ArsinVpnService.isServiceRunning.get(),
                                "lastError" to ArsinVpnService.lastError
                            )
                        )
                    }
                    "startVpn" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = call.arguments as? Map<String, Any?> ?: emptyMap()
                        val proxyOnly = args["proxyOnly"] as? Boolean ?: false
                        if (proxyOnly) {
                            launchVpnService(args)
                            result.success(true)
                        } else {
                            val prepareIntent = VpnService.prepare(this)
                            if (prepareIntent != null) {
                                pendingStartArgs = args
                                pendingStartResult = result
                                startActivityForResult(prepareIntent, VPN_PERMISSION_REQUEST_CODE)
                            } else {
                                launchVpnService(args)
                                result.success(true)
                            }
                        }
                    }
                    "stopVpn" -> {
                        val intent = Intent(this, ArsinVpnService::class.java)
                            .setAction(ArsinVpnService.ACTION_STOP)
                        startService(intent)
                        result.success(true)
                    }
                    "getStats" -> {
                        val stats = TProxyService.getStats()
                        result.success(
                            mapOf(
                                "txPackets" to (stats.getOrNull(0) ?: 0L),
                                "txBytes" to (stats.getOrNull(1) ?: 0L),
                                "rxPackets" to (stats.getOrNull(2) ?: 0L),
                                "rxBytes" to (stats.getOrNull(3) ?: 0L),
                                "running" to ArsinVpnService.isServiceRunning.get(),
                                "lastError" to ArsinVpnService.lastError
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestNotificationPermissionIfNeeded() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && !detectAndroidTv()) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) {
                try {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                        NOTIFICATION_PERMISSION_REQUEST_CODE
                    )
                } catch (_: Throwable) {}
            }
        }
    }

    private fun isIgnoringBatteryOptimizations(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            pm?.isIgnoringBatteryOptimizations(packageName) == true
        } catch (_: Throwable) {
            false
        }
    }

    @SuppressLint("BatteryLife")
    private fun openBatteryOptimizationExemption(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun detectActiveIpv4Dns(): String {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                ?: return "8.8.8.8"
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val net = cm.activeNetwork ?: return "8.8.8.8"
                val lp = cm.getLinkProperties(net) ?: return "8.8.8.8"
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
            "8.8.8.8"
        } catch (_: Throwable) {
            "8.8.8.8"
        }
    }

    private fun startPingTestCore(configJson: String, apiPort: Int): Boolean {
        stopPingTestCore()
        return try {
            val singBoxBin = File(applicationInfo.nativeLibraryDir, "libsingbox.so")
            if (!singBoxBin.exists()) return false
            val testDir = File(cacheDir, "singbox_ping").apply { mkdirs() }
            val activeDns = detectActiveIpv4Dns()
            val patched = configJson
                .replace("\"type\": \"local\"", "\"type\": \"udp\", \"server\": \"$activeDns\"")
                .replace("\"type\":\"local\"", "\"type\":\"udp\",\"server\":\"$activeDns\"")
                .replace("\"auto_detect_interface\": true", "\"auto_detect_interface\": false")
                .replace("\"auto_detect_interface\":true", "\"auto_detect_interface\":false")
            val cfgFile = File(testDir, "ping_config.json").apply { writeText(patched) }

            val pb = ProcessBuilder(singBoxBin.absolutePath, "run", "-c", cfgFile.absolutePath)
                .directory(testDir)
                .redirectErrorStream(true)
            pb.environment()["GOMEMLIMIT"] = "64MiB"
            val proc = pb.start()
            pingTestProcess = proc

            // Drain test core output so it never blocks
            Thread {
                try {
                    BufferedReader(InputStreamReader(proc.inputStream)).use { reader ->
                        while (reader.readLine() != null) {}
                    }
                } catch (_: Throwable) {}
            }.apply {
                isDaemon = true
                start()
            }

            // Wait up to 3.5s for Clash API port to listen
            val deadline = System.currentTimeMillis() + 3500
            while (System.currentTimeMillis() < deadline) {
                try {
                    Socket().use { s ->
                        s.connect(InetSocketAddress("127.0.0.1", apiPort), 200)
                    }
                    return true
                } catch (_: Throwable) {
                    Thread.sleep(100)
                }
            }
            stopPingTestCore()
            false
        } catch (_: Throwable) {
            stopPingTestCore()
            false
        }
    }

    private fun stopPingTestCore() {
        try {
            pingTestProcess?.destroy()
        } catch (_: Throwable) {}
        pingTestProcess = null
    }

    private fun launchApkInstaller(apkPath: String): String {
        return try {
            val file = File(apkPath)
            if (!file.exists()) return "failed"

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                !packageManager.canRequestPackageInstalls()
            ) {
                val settingsIntent = Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName")
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(settingsIntent)
                return "permission_required"
            }

            // Ensure VPN & ping test cores are stopped before launching PackageInstaller
            stopPingTestCore()
            if (ArsinVpnService.isServiceRunning.get()) {
                try {
                    val stopIntent = Intent(this, ArsinVpnService::class.java)
                        .setAction(ArsinVpnService.ACTION_STOP)
                    startService(stopIntent)
                } catch (_: Throwable) {}
            }

            val apkUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
            } else {
                Uri.fromFile(file)
            }

            val installIntent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(apkUri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(installIntent)
            "launched"
        } catch (_: Throwable) {
            "failed"
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == VPN_PERMISSION_REQUEST_CODE) {
            val res = pendingStartResult
            val args = pendingStartArgs
            pendingStartResult = null
            pendingStartArgs = null
            if (resultCode == Activity.RESULT_OK && args != null) {
                launchVpnService(args)
                res?.success(true)
            } else {
                res?.success(false)
            }
        }
    }

    private fun launchVpnService(args: Map<String, Any?>) {
        val intent = Intent(this, ArsinVpnService::class.java).apply {
            action = ArsinVpnService.ACTION_START
            putExtra(ArsinVpnService.EXTRA_CONFIG_JSON, args["configJson"] as? String ?: "")
            putExtra(ArsinVpnService.EXTRA_MIXED_PORT, (args["mixedPort"] as? Number)?.toInt() ?: 12334)
            putExtra(ArsinVpnService.EXTRA_TUN_MTU, (args["tunMtu"] as? Number)?.toInt() ?: 8500)
            putExtra(ArsinVpnService.EXTRA_IPV6, args["ipv6"] as? Boolean ?: false)
            putExtra(ArsinVpnService.EXTRA_SERVER_NAME, args["serverName"] as? String ?: "ArsinFreeNet")
            putExtra(ArsinVpnService.EXTRA_PROXY_ONLY, args["proxyOnly"] as? Boolean ?: false)
            putExtra(ArsinVpnService.EXTRA_PROXY_USER, args["proxyUser"] as? String ?: "")
            putExtra(ArsinVpnService.EXTRA_PROXY_PASS, args["proxyPass"] as? String ?: "")
            putExtra(ArsinVpnService.EXTRA_MEMORY_LIMIT, args["memoryLimit"] as? Boolean ?: false)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun detectAndroidTv(): Boolean {
        val uiModeManager = getSystemService(Context.UI_MODE_SERVICE) as? UiModeManager
        val isTvMode = uiModeManager?.currentModeType == Configuration.UI_MODE_TYPE_TELEVISION
        val hasLeanback = packageManager.hasSystemFeature(PackageManager.FEATURE_LEANBACK)
        return isTvMode || hasLeanback
    }

    override fun onDestroy() {
        stopPingTestCore()
        super.onDestroy()
    }
}
