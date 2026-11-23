package com.example.quick_med

import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Lets Dart check whether a real Google Maps key was built in, so the
        // app can show a clear fallback instead of a blank grey map.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MAPS_CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "isMapsApiKeyConfigured") {
                    val key = readMapsApiKey()
                    result.success(!key.isNullOrBlank() && key != PLACEHOLDER_KEY)
                } else {
                    result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun readMapsApiKey(): String? = try {
        packageManager
            .getApplicationInfo(packageName, PackageManager.GET_META_DATA)
            .metaData
            ?.getString("com.google.android.geo.API_KEY")
    } catch (e: Exception) {
        null
    }

    companion object {
        private const val MAPS_CHANNEL = "quick_med/maps_config"

        /** Must match the fallback in android/app/build.gradle. */
        private const val PLACEHOLDER_KEY = "AIzaSyDummyKeyForDevelopment123"
    }
}
