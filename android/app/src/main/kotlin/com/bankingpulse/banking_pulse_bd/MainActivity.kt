package com.bankingpulse.banking_pulse_bd

import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val ioExecutor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.bankingpulse.banking_pulse_bd/mailto",
        ).setMethodCallHandler { call, result ->
            if (call.method == "openMailto") {
                val url = call.argument<String>("url")
                if (url == null || !url.startsWith("mailto:", ignoreCase = true)) {
                    result.success(false)
                    return@setMethodCallHandler
                }
                try {
                    val intent = Intent(Intent.ACTION_SENDTO, Uri.parse(url))
                    startActivity(intent)
                    result.success(true)
                } catch (_: Exception) {
                    result.success(false)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.bankingpulse.banking_pulse_bd/apk_share",
        ).setMethodCallHandler { call, result ->
            if (call.method != "prepareApkForShare") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            ioExecutor.execute {
                try {
                    val sourcePath = applicationContext.applicationInfo.sourceDir
                    val sourceFile = File(sourcePath)
                    if (!sourceFile.exists() || !sourceFile.canRead()) {
                        mainHandler.post { result.success(null) }
                        return@execute
                    }

                    val pkgInfo = applicationContext.packageManager
                        .getPackageInfo(applicationContext.packageName, 0)
                    val safeVersion = (pkgInfo.versionName ?: "2.0.0")
                        .replace(Regex("[^A-Za-z0-9._-]"), "_")
                    val targetName = "BB_Pulse_v$safeVersion.apk"
                    val cachedApk = File(cacheDir, targetName)

                    // Reuse already copied APK when size & mtime match to share instantaneously.
                    if (!cachedApk.exists() ||
                        cachedApk.length() != sourceFile.length() ||
                        cachedApk.lastModified() < sourceFile.lastModified()
                    ) {
                        sourceFile.copyTo(cachedApk, overwrite = true)
                    }

                    mainHandler.post { result.success(cachedApk.absolutePath) }
                } catch (_: Exception) {
                    mainHandler.post { result.success(null) }
                }
            }
        }
    }
}
