package com.titanaprilian.auto_attendance

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
  private val channelName = "com.titanaprilian.auto_attendance/platform"
  private val pickJsonRequestCode = 4107
  private var pendingPickResult: MethodChannel.Result? = null

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
      .setMethodCallHandler { call, result ->
        when (call.method) {
          "pickJsonFile" -> startJsonFilePicker(result)
          "openBatteryOptimizationSettings" -> {
            result.success(openBatterySettings())
          }
          else -> result.notImplemented()
        }
      }
  }

  private fun startJsonFilePicker(result: MethodChannel.Result) {
    if (pendingPickResult != null) {
      result.error("picker_busy", "A file picker request is already active.", null)
      return
    }
    pendingPickResult = result
    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
      addCategory(Intent.CATEGORY_OPENABLE)
      type = "application/json"
      putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain"))
    }
    startActivityForResult(intent, pickJsonRequestCode)
  }

  private fun openBatterySettings(): Boolean {
    val ignoreIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
    if (ignoreIntent.resolveActivity(packageManager) != null) {
      startActivity(ignoreIntent)
      return true
    }
    val detailsIntent = Intent(
      Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
      Uri.fromParts("package", packageName, null),
    )
    if (detailsIntent.resolveActivity(packageManager) != null) {
      startActivity(detailsIntent)
      return true
    }
    return false
  }

  @Deprecated("Deprecated in Java")
  override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
    if (requestCode == pickJsonRequestCode) {
      val result = pendingPickResult
      pendingPickResult = null
      if (result == null) return
      val uri = data?.data
      if (resultCode != Activity.RESULT_OK || uri == null) {
        result.success(null)
        return
      }
      try {
        val text = contentResolver.openInputStream(uri)?.bufferedReader()?.use { it.readText() }
        result.success(text)
      } catch (error: Exception) {
        result.error("read_failed", error.message, null)
      }
      return
    }
    super.onActivityResult(requestCode, resultCode, data)
  }
}
