package com.night5449791.betterinfomation

import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.io.File
import java.io.InputStream
import java.util.concurrent.TimeUnit

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "BetterInfo"
        private const val CHANNEL = "com.night5449791.betterinfomation/priv"
        private const val SHIZUKU_REQUEST_CODE = 1001
    }

    private var channel: MethodChannel? = null
    private var rootOk = false
    private var rootChecked = false

    private data class ExecResult(val code: Int, val out: String, val err: String)

    private val permissionListener =
        Shizuku.OnRequestPermissionResultListener { _, _ ->
            runOnUiThread { channel?.invokeMethod("privilegeChanged", statusMap(false)) }
        }

    private val binderListener =
        Shizuku.OnBinderReceivedListener {
            runOnUiThread { channel?.invokeMethod("privilegeChanged", statusMap(false)) }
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
                    result.success(statusMap(refresh))
                }
                "requestShizuku" -> result.success(requestShizuku())
                "openShizuku" -> result.success(openShizuku())
                "read" -> handleExec(emptyArray(), result)
                "debug" -> {
                    Thread {
                        val msg = try {
                            val cmd = call.argument<String>("cmd") ?: "id"
                            val r = execShizuku(arrayOf(cmd))
                            "code=${r.code} out=${r.out.take(200)} err=${r.err.take(200)}"
                        } catch (t: Throwable) {
                            "throw=${t.javaClass.name}: ${t.message}"
                        }
                        runOnUiThread { result.success(msg) }
                    }.start()
                }
                "setLabel" -> {
                    val hex = call.argument<String>("hex") ?: ""
                    handleExec(arrayOf("--set-label-hex", hex), result)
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
            alive -> "Shizuku is running, permission not granted"
            else -> "No root shell and no Shizuku service"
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
        return try {
            val intent: Intent = packageManager.getLaunchIntentForPackage("moe.shizuku.manager")
                ?: return false
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            true
        } catch (_: Throwable) {
            false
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
        val finished = try {
            process.waitFor(timeoutMs, TimeUnit.MILLISECONDS)
        } catch (_: Throwable) {
            false
        }
        if (!finished) {
            runCatching { process.destroyForcibly() }
            runCatching { t1.join(500) }
            runCatching { t2.join(500) }
            return ExecResult(-1, out.toString(), "timeout")
        }
        runCatching { t1.join(1000) }
        runCatching { t2.join(1000) }
        return ExecResult(runCatching { process.exitValue() }.getOrDefault(-1), out.toString(), err.toString())
    }

    private fun execRoot(args: Array<String>, timeoutMs: Long = 15000): ExecResult {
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
        return method.invoke(null, args, null, null) as Process
    }

    private fun binaryPath(): String = File(applicationInfo.nativeLibraryDir, "libbetterinfo.so").absolutePath

    private fun diag(endpoint: String, text: String) {
        try {
            val url = java.net.URL("http://127.0.0.1:7887/" + endpoint)
            val conn = url.openConnection() as java.net.HttpURLConnection
            conn.requestMethod = "POST"
            conn.doOutput = true
            conn.connectTimeout = 1500
            conn.readTimeout = 1500
            conn.outputStream.use { it.write(text.take(8000).toByteArray()) }
            conn.responseCode
            conn.disconnect()
        } catch (_: Throwable) {
        }
    }

    private fun execShizuku(args: Array<String>): ExecResult {
        val bin = binaryPath()
        val tmp = "/data/local/tmp/betterinfo_bin"
        // 1. dd the binary from our private native lib dir into /data/local/tmp
        val staged = try {
            val copyCmd = "dd if=" + shellQuote(bin) + " of=" + tmp + " bs=65536 2>/dev/null && chmod 755 " + tmp
            val cp = collect(newShizukuProcess(arrayOf("sh", "-c", copyCmd)), 20000)
            Log.i(TAG, "stage code=${cp.code} out=${cp.out} err=${cp.err}")
            diag("stage", "code=${cp.code} out=${cp.out.take(500)} err=${cp.err.take(1000)}")
            cp.code == 0
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku stage failed", t)
            diag("stageThrow", "${t.javaClass.name}: ${t.message} ${t.stackTraceToString().take(800)}")
            false
        }
        val target = if (staged) tmp else bin
        val cmd = buildString {
            append(shellQuote(target))
            for (a in args) {
                append(' ')
                append(shellQuote(a))
            }
        }
        return try {
            val r = collect(newShizukuProcess(arrayOf("sh", "-c", cmd)), 20000)
            Log.i(TAG, "exec code=${r.code} out=${r.out.take(120)} err=${r.err.take(200)}")
            diag("exec", "code=${r.code} out=${r.out.take(500)} err=${r.err.take(1000)}")
            r
        } catch (t: Throwable) {
            Log.w(TAG, "Shizuku exec failed", t)
            diag("execThrow", "${t.javaClass.name}: ${t.message} ${t.stackTraceToString().take(800)}")
            ExecResult(-1, "", t.message ?: "exec failed")
        }
    }

    private fun runPrivileged(args: Array<String>): ExecResult {
        if (checkRoot()) {
            val r = execRoot(args)
            if (r.code == 0 || r.out.trimStart().startsWith("{")) return r
        }
        if (shizukuGranted()) {
            return execShizuku(args)
        }
        return ExecResult(2, "", "NO_PRIVILEGE")
    }

    private fun handleExec(args: Array<String>, result: MethodChannel.Result) {
        Thread {
            val r = try {
                runPrivileged(args)
            } catch (t: Throwable) {
                ExecResult(-1, "", t.message ?: "failed")
            }
            runOnUiThread {
                if (r.code == 0 || r.out.trimStart().startsWith("{")) {
                    result.success(r.out)
                } else {
                    val msg = if (r.err.isNotBlank()) r.err else "privileged execution failed (${r.code})"
                    result.error("EXEC_FAILED", msg, null)
                }
            }
        }.start()
    }
}
