package ir.arsinfreenet.vpn

import android.app.Activity
import android.app.UiModeManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.net.Uri
import android.net.VpnService
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "ir.arsinfreenet.vpn/core"
        private const val VPN_PERMISSION_REQUEST_CODE = 7742
    }

    private var pendingStartArgs: Map<String, Any?>? = null
    private var pendingStartResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrEmpty()) {
                            result.success("failed")
                            return@setMethodCallHandler
                        }
                        result.success(launchApkInstaller(path))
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
                                "running" to ArsinVpnService.isServiceRunning.get()
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }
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
}
