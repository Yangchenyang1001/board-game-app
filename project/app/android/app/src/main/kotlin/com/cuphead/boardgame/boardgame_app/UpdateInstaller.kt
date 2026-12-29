package com.cuphead.boardgame.boardgame_app

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest
import kotlin.concurrent.thread

/** Only expose a verified APK from our private cache to the system installer. */
@Suppress("DEPRECATION")
class UpdateInstaller(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val pm = activity.packageManager
    private val id = activity.packageName
    private val directory = File(activity.cacheDir, "updates")
    private val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES
                        else PackageManager.GET_SIGNATURES
    private val current = pm.getPackageInfo(id, flags)
    private var pending: Pair<File, MethodChannel.Result>? = null
    private var busy = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "info" -> result.success(mapOf("version" to current.versionName, "cache" to directory.path))
            "install" -> {
                val digest = call.argument<String>("digest").orEmpty()
                val version = call.argument<String>("version").orEmpty()
                if (busy || !digest.matches(Regex("[0-9a-f]{64}"))) {
                    return result.error("invalid", null, null)
                }
                busy = true
                val file = File(directory, "$digest.apk")
                thread(name = "verify-update") {
                    val valid = runCatching { verify(file, version, digest) }.getOrDefault(false)
                    if (!valid) file.delete()
                    activity.runOnUiThread {
                        if (!activity.isDestroyed) {
                            if (valid) launch(file, result, true)
                            else {
                                busy = false
                                result.error("invalid", null, null)
                            }
                        }
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun PackageInfo.code() = if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()

    private fun PackageInfo.signers() = if (Build.VERSION.SDK_INT >= 28)
        signingInfo?.apkContentsSigners?.toSet() else signatures?.toSet()

    private fun verify(file: File, version: String, digest: String): Boolean {
        val sha = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { stream ->
            val buf = ByteArray(64 * 1024)
            while (true) {
                val n = stream.read(buf)
                if (n < 0) break
                sha.update(buf, 0, n)
            }
        }
        if (sha.digest().joinToString("") { "%02x".format(it) } != digest) return false
        val apk = pm.getPackageArchiveInfo(file.path, flags) ?: return false
        val installed = current.signers()
        return apk.packageName == id && apk.versionName == version && apk.code() > current.code() &&
            !installed.isNullOrEmpty() && apk.signers() == installed
    }

    fun resume() {
        val (file, result) = pending ?: return
        pending = null
        launch(file, result, false)
    }

    private fun launch(file: File, result: MethodChannel.Result, ask: Boolean) {
        try {
            if (Build.VERSION.SDK_INT >= 26 && !pm.canRequestPackageInstalls()) {
                if (ask) {
                    pending = file to result
                    activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$id")))
                    return
                }
                result.error("permission", null, null)
            } else {
                val uri = FileProvider.getUriForFile(activity, "$id.updates", file)
                activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    clipData = ClipData.newRawUri("TableUp", uri)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                })
                result.success(null)
            }
        } catch (_: Exception) {
            pending = null
            result.error("installer", null, null)
        }
        busy = false
    }
}
