package com.night5449791.betterinfomation

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "BetterInfo"
        private const val CHANNEL = "com.night5449791.betterinfomation/priv"
        private const val SHIZUKU_REQUEST_CODE = 1001
        private const val SHIZUKU_PACKAGE = "moe.shizuku.privileged.api"
        private const val SHIZUKU_PACKAGE_LEGACY = "moe.shizuku.manager"
        private const val COLLECT_TIMEOUT_MS = 30000L
        private const val STAGE_TIMEOUT_MS = 15000L
        private const val LABEL_TIMEOUT_MS = 15000L
        private const val STAGED_BIN = "/data/local/tmp/betterinfo_bin"
    }

    private var channel: MethodChannel? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile private var rootOk = false
    @Volatile private var rootChecked = false

    private data class ExecResult(val code: Int, val out: String, val err: String)

    private val permissionListener =
        Shizuku.OnRequestPermissionResultListener { _, _ ->
            mainHandler.post { channel?.invokeMethod("privilegeChanged", statusMap(false)) }
        }

    private val binderListener =
        Shizuku.OnBinderReceivedListener {
            mainHandler.post { channel?.invokeMethod("privilegeChanged", statusMap(false)) }
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            Shizuku.addRequestPermissionResultListener(permissionListener)
            Shizuku.addBinderReceivedListenerSticky(binderListener)
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku listener setup failed", t)
        }
    }

    override fun onDestroy() {
        try {
            Shizuku.removeRequestPermissionResultListener(permissionListener)
            Shizuku.removeBinderReceivedListener(binderListener)
        } catch (_: Throwable) {
        }
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> {
                    val refresh = call.argument<Boolean>("refresh") ?: false
                    // checkRoot() can block on the `su` call, keep it off the main thread.
                    Thread {
                        val map = try {
                            statusMap(refresh)
                        } catch (t: Throwable) {
                            Log.w(TAG, "status failed", t)
                            null
                        }
                        mainHandler.post {
                            if (map != null) {
                                result.success(map)
                            } else {
                                result.error("STATUS_FAILED", "权限状态检测失败", null)
                            }
                        }
                    }.start()
                }
                "requestShizuku" -> result.success(requestShizuku())
                "openShizuku" -> result.success(openShizuku())
                "read" -> handleExec(emptyArray(), result, COLLECT_TIMEOUT_MS)
                "setLabel" -> {
                    val hex = call.argument<String>("hex") ?: ""
                    handleExec(arrayOf("--set-label-hex", hex), result, LABEL_TIMEOUT_MS)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun statusMap(refresh: Boolean): Map<String, Any?> {
        if (refresh) {
            rootOk = false
            rootChecked = false
        }
        val root = checkRoot()
        val alive = shizukuAlive()
        val granted = alive && shizukuGranted()
        val mode = when {
            root -> "root"
            granted -> "shizuku"
            else -> "none"
        }
        val detail = when {
            root -> "KernelSU / root shell (uid 0)"
            granted -> "Shizuku (uid 2000)"
            alive -> "Shizuku 服务运行中，尚未授权"
            else -> "未检测到 Root 或 Shizuku 服务"
        }
        val version = if (alive) runCatching { Shizuku.getVersion() }.getOrDefault(0) else 0
        return mapOf(
            "mode" to mode,
            "root" to root,
            "shizukuAvailable" to alive,
            "shizukuGranted" to granted,
            "shizukuVersion" to version,
            "detail" to detail,
            "uid" to android.os.Process.myUid()
        )
    }

    @Synchronized
    private fun checkRoot(): Boolean {
        if (rootOk) return true
        if (rootChecked) return false
        rootChecked = true
        rootOk = try {
            val r = execRoot(arrayOf("id", "-u"), 3000)
            r.code == 0 && r.out.trim() == "0"
        } catch (_: Throwable) {
            false
        }
        return rootOk
    }

    private fun shizukuAlive(): Boolean = try {
        Shizuku.pingBinder()
    } catch (_: Throwable) {
        false
    }

    private fun shizukuGranted(): Boolean = try {
        shizukuAlive() && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
    } catch (_: Throwable) {
        false
    }

    private fun requestShizuku(): Boolean {
        return try {
            if (!shizukuAlive()) return false
            if (shizukuGranted()) return true
            Shizuku.requestPermission(SHIZUKU_REQUEST_CODE)
            true
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku request failed", t)
            false
        }
    }

    private fun openShizuku(): Boolean {
        try {
            val intent: Intent = (packageManager.getLaunchIntentForPackage(SHIZUKU_PACKAGE)
                ?: packageManager.getLaunchIntentForPackage(SHIZUKU_PACKAGE_LEGACY)) ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            return true
        } catch (_: Throwable) {
            return false
        }
    }

    private fun shellQuote(s: String): String = "'" + s.replace("'", "'\\''") + "'"

    private fun collect(process: Process, timeoutMs: Long): ExecResult {
        val out = StringBuilder()
        val err = StringBuilder()
        val t1 = Thread {
            runCatching {
                process.inputStream.bufferedReader().use { out.append(it.readText()) }
            }
        }
        val t2 = Thread {
            runCatching {
                process.errorStream.bufferedReader().use { err.append(it.readText()) }
            }
        }
        t1.start()
        t2.start()
        // Android's Process.waitFor(timeout, unit) is not implemented and throws,
        // so wait on a helper thread instead.
        var exitCode = -1
        val waiter = Thread {
            try {
                exitCode = process.waitFor()
            } catch (_: Throwable) {
            }
        }
        waiter.start()
        val finished = try {
            waiter.join(timeoutMs)
            !waiter.isAlive
        } catch (_: Throwable) {
            false
        }
        if (!finished) {
            runCatching { process.destroyForcibly() }
            runCatching { waiter.join(500) }
            runCatching { t1.join(500) }
            runCatching { t2.join(500) }
            return ExecResult(-1, out.toString(), "执行超时")
        }
        runCatching { t1.join(2000) }
        runCatching { t2.join(2000) }
        return ExecResult(exitCode, out.toString(), err.toString())
    }

    private fun execRoot(args: Array<String>, timeoutMs: Long): ExecResult {
        val cmd = args.joinToString(" ") { shellQuote(it) }
        val p = ProcessBuilder("su", "-c", cmd).start()
        return collect(p, timeoutMs)
    }

    private fun newShizukuProcess(args: Array<String>): Process {
        val stringArray = Class.forName("[Ljava.lang.String;")
        val method = Shizuku::class.java.getDeclaredMethod(
            "newProcess",
            stringArray,
            stringArray,
            String::class.java
        )
        method.isAccessible = true
        val p = method.invoke(null, args, null, null)
        return p as? Process ?: throw IllegalStateException("Shizuku.newProcess 无返回")
    }

    private fun binaryPath(): String = File(applicationInfo.nativeLibraryDir, "libbetterinfo.so").absolutePath

    private fun execShizuku(args: Array<String>, timeoutMs: Long): ExecResult {
        val bin = binaryPath()
        // The app uid cannot execute files from its own data dir under SELinux,
        // so stage the binary into /data/local/tmp as the shell user first.
        val staged = try {
            val copyCmd = "dd if=" + shellQuote(bin) + " of=" + STAGED_BIN + " bs=65536 2>/dev/null && chmod 755 " + STAGED_BIN
            val cp = collect(newShizukuProcess(arrayOf("/system/bin/sh", "-c", copyCmd)), STAGE_TIMEOUT_MS)
            if (cp.code != 0) Log.w(TAG, "stage failed code=${cp.code} err=${cp.err.take(200)}")
            cp.code == 0
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku stage failed", t)
            false
        }
        val target = if (staged) STAGED_BIN else bin
        val cmd = buildString {
            append(shellQuote(target))
            for (a in args) {
                append(' ')
                append(shellQuote(a))
            }
        }
        return try {
            collect(newShizukuProcess(arrayOf("/system/bin/sh", "-c", cmd)), timeoutMs)
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku exec failed", t)
            ExecResult(-1, "", t.message ?: "Shizuku 执行失败")
        }
    }

    private fun runPrivileged(args: Array<String>, timeoutMs: Long): ExecResult {
        if (checkRoot()) {
            val r = execRoot(arrayOf(binaryPath()) + args, timeoutMs)
            if (r.code == 0 || r.out.trimStart().startsWith("{")) return r
            Log.w(TAG, "root exec failed code=${r.code} err=${r.err.take(200)}")
        }
        if (shizukuGranted()) {
            return execShizuku(args, timeoutMs)
        }
        return ExecResult(2, "", "NO_PRIVILEGE")
    }

    private fun handleExec(args: Array<String>, result: MethodChannel.Result, timeoutMs: Long) {
        Thread {
            val started = System.currentTimeMillis()
            val r = try {
                runPrivileged(args, timeoutMs)
            } catch (t: Throwable) {
                Log.w(TAG, "exec failed", t)
                ExecResult(-1, "", t.message ?: t.javaClass.simpleName)
            }
            Log.i(TAG, "exec(${args.size}) code=${r.code} ${System.currentTimeMillis() - started}ms out=${r.out.length}B err=${r.err.take(300)}")
            mainHandler.post {
                if (r.code == 0 || r.out.trimStart().startsWith("{")) {
                    result.success(r.out)
                } else {
                    val msg = when {
                        r.code == 2 -> "未获得 Root 或 Shizuku 权限"
                        r.err.isNotBlank() -> r.err.trim().take(400)
                        else -> "执行失败（code ${r.code}）"
                    }
                    result.error("EXEC_FAILED", msg, null)
                }
            }
        }.start()
    }
}
