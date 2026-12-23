package com.cuan.app

import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

// Must extend FlutterFragmentActivity (not FlutterActivity):
// local_auth's Android BiometricPrompt requires a FragmentActivity,
// otherwise every authenticate() call fails with NOT_FRAGMENT_ACTIVITY
// and no biometric prompt ever appears.
class MainActivity : FlutterFragmentActivity() {
    private val securityPreferences by lazy {
        getSharedPreferences("cuan_device_security", MODE_PRIVATE)
    }

    private fun captureProtectionEnabled() =
        securityPreferences.getBoolean("capture_protected", true)

    private fun applyCaptureProtection(enabled: Boolean) {
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!enabled)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        applyCaptureProtection(captureProtectionEnabled())
        super.onCreate(savedInstanceState)
    }

    private val printer = ThermalPrinter(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.cuan.app/thermal")
            .setMethodCallHandler(printer)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.cuan.app/device_security",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCaptureProtection" -> result.success(captureProtectionEnabled())
                "setCaptureProtection" -> {
                    val enabled = call.arguments as? Boolean
                    if (enabled == null) {
                        result.error("INVALID_ARGS", "Expected a boolean", null)
                    } else if (!securityPreferences.edit().putBoolean("capture_protected", enabled).commit()) {
                        result.error("SAVE_FAILED", "Could not save capture protection", null)
                    } else {
                        applyCaptureProtection(enabled)
                        result.success(null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.cuan.app/share",
        ).setMethodCallHandler { call, result ->
            if (call.method == "shareFile") {
                val path = call.argument<String>("path")
                if (path.isNullOrEmpty()) {
                    result.error("INVALID_ARGS", "Missing file path", null)
                    return@setMethodCallHandler
                }
                try {
                    val uri = FileProvider.getUriForFile(
                        this,
                        "$packageName.fileprovider",
                        File(path),
                    )
                    val intent = Intent(Intent.ACTION_SEND).apply {
                        type = "application/json"
                        putExtra(Intent.EXTRA_STREAM, uri)
                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    }
                    startActivity(Intent.createChooser(intent, "Share backup"))
                    result.success(null)
                } catch (e: Exception) {
                    result.error("SHARE_FAILED", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}
