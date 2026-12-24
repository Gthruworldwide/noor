package com.noorapp.noor

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// audio_service needs the shared FlutterEngine supplied by this base class;
// plain FlutterActivity makes AudioService.init fail during release startup.
class MainActivity : AudioServiceActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "com.noorapp.noor/updater"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UPDATER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "canInstallPackages" -> result.success(canInstallPackages())
                    "openInstallPermissionSettings" ->
                        result.success(openInstallPermissionSettings())
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGUMENT", "Missing APK path", null)
                        } else {
                            result.success(installApk(path))
                        }
                    }
                    else -> result.notImplemented()
                }
            } catch (error: IllegalArgumentException) {
                result.error("INVALID_APK", error.message, null)
            } catch (error: SecurityException) {
                result.error("INSTALL_SECURITY", error.message, null)
            } catch (error: ActivityNotFoundException) {
                result.error("NO_INSTALLER", error.message, null)
            } catch (error: Exception) {
                result.error("INSTALL_FAILED", error.message, null)
            }
        }
    }

    private fun canInstallPackages(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            packageManager.canRequestPackageInstalls()

    private fun openInstallPermissionSettings(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val intent = Intent(
            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
            Uri.parse("package:$packageName"),
        ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
        return try {
            startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun installApk(path: String): String {
        // نسمح فقط بملف APK داخل cache/updates الخاص بالتطبيق.
        val updatesRoot = File(cacheDir, "updates").canonicalFile
        val apkFile = File(path).canonicalFile
        val rootPrefix = updatesRoot.path + File.separator
        if (!apkFile.path.startsWith(rootPrefix) ||
            !apkFile.isFile ||
            !apkFile.name.lowercase().endsWith(".apk")
        ) {
            throw IllegalArgumentException("APK must be inside cache/updates")
        }

        if (!canInstallPackages()) {
            openInstallPermissionSettings()
            return "permission_required"
        }

        val uri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            apkFile,
        )
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            clipData = ClipData.newRawUri("apk", uri)
        }
        startActivity(intent)
        return "started"
    }
}
