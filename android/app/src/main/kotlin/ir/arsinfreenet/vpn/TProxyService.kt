package ir.arsinfreenet.vpn

import android.util.Log

/**
 * JNI bridge for hev-socks5-tunnel (compiled with -DPKGNAME=ir/arsinfreenet/vpn -DCLSNAME=TProxyService).
 * Routes Android VpnService TUN packets cleanly into local sing-box SOCKS5 inbound.
 */
object TProxyService {
    private const val TAG = "ArsinTProxy"
    private var libraryLoaded = false

    init {
        try {
            System.loadLibrary("hev-socks5-tunnel")
            libraryLoaded = true
        } catch (e: UnsatisfiedLinkError) {
            Log.w(TAG, "libhev-socks5-tunnel.so not bundled: ${e.message}")
            libraryLoaded = false
        }
    }

    @JvmStatic
    @Suppress("FunctionName")
    private external fun TProxyStartService(configPath: String, fd: Int): Boolean

    @JvmStatic
    @Suppress("FunctionName")
    private external fun TProxyStopService(): Boolean

    @JvmStatic
    @Suppress("FunctionName")
    private external fun TProxyIsRunning(): Boolean

    @JvmStatic
    @Suppress("FunctionName")
    private external fun TProxyGetStats(): LongArray?

    fun isAvailable(): Boolean = libraryLoaded

    fun start(configPath: String, tunFd: Int): Boolean {
        if (!libraryLoaded) return false
        return try {
            TProxyStartService(configPath, tunFd)
        } catch (e: Throwable) {
            Log.e(TAG, "TProxyStartService failed", e)
            false
        }
    }

    fun stop(): Boolean {
        if (!libraryLoaded) return false
        return try {
            TProxyStopService()
        } catch (e: Throwable) {
            Log.e(TAG, "TProxyStopService failed", e)
            false
        }
    }

    fun isRunning(): Boolean {
        if (!libraryLoaded) return false
        return try {
            TProxyIsRunning()
        } catch (_: Throwable) {
            false
        }
    }

    fun getStats(): LongArray {
        if (!libraryLoaded) return longArrayOf(0, 0, 0, 0)
        return try {
            TProxyGetStats() ?: longArrayOf(0, 0, 0, 0)
        } catch (_: Throwable) {
            longArrayOf(0, 0, 0, 0)
        }
    }
}
