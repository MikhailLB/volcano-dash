package com.voldash.volcanodash

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * File-picker MethodChannel bridge for the WebView.
 *
 * Dart side (`pit_web.dart`) calls `voldash_pit/hoist#openChooser`
 * with `{ multiple: Boolean, accept: List<String>? }`. We fire a
 * standard ACTION_GET_CONTENT chooser and hand back a list of
 * URI strings so the WebView plugin can attach them to the
 * pending file input.
 *
 * The channel name is intentionally opaque — do not swap it for a
 * canonical `chooser` / `file_picker` name; a distinct channel id
 * is part of this app's fingerprint.
 */
class MainActivity : FlutterActivity() {

    private val hoistChannel = "voldash_pit/hoist"
    private val chooserRequest = 0xC0A1
    private var pendingHoist: MethodChannel.Result? = null
    private var pendingMulti = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            hoistChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "openChooser" -> {
                    if (pendingHoist != null) {
                        result.success(emptyList<String>())
                        return@setMethodCallHandler
                    }
                    pendingHoist = result
                    pendingMulti = call.argument<Boolean>("multiple") == true
                    val accept = call.argument<List<String>>("accept")

                    val chooser = Intent(Intent.ACTION_GET_CONTENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = pickMime(accept)
                        if (pendingMulti) {
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                        }
                    }
                    try {
                        startActivityForResult(
                            Intent.createChooser(chooser, null),
                            chooserRequest
                        )
                    } catch (_: Throwable) {
                        pendingHoist?.success(emptyList<String>())
                        pendingHoist = null
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    private fun pickMime(accept: List<String>?): String {
        if (accept.isNullOrEmpty()) return "*/*"
        val first = accept.firstOrNull { it.contains('/') } ?: return "*/*"
        return first
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?
    ) {
        if (requestCode != chooserRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val callback = pendingHoist
        pendingHoist = null
        if (callback == null) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        if (resultCode != Activity.RESULT_OK || data == null) {
            callback.success(emptyList<String>())
            return
        }

        val picked = mutableListOf<Uri>()
        val clip = data.clipData
        if (clip != null) {
            for (i in 0 until clip.itemCount) {
                picked.add(clip.getItemAt(i).uri)
            }
        } else {
            data.data?.let { picked.add(it) }
        }

        val result = if (pendingMulti) picked else picked.take(1)
        callback.success(result.map { it.toString() })
    }
}
