package com.izadimbi.pinterest_downloader

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.izadimbi.pinterest_downloader/share"
    private val eventChannelName = "com.izadimbi.pinterest_downloader/share_events"
    private var shareEventSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, methodChannelName)
            .setMethodCallHandler { call, result ->
                if (call.method == "getInitialSharedText") {
                    result.success(sharedTextFromIntent(intent))
                } else {
                    result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, eventChannelName)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    shareEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    shareEventSink = null
                }
            })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        sharedTextFromIntent(intent)?.let { shareEventSink?.success(it) }
    }

    private fun sharedTextFromIntent(source: Intent?): String? {
        if (source?.action != Intent.ACTION_SEND) return null
        if (source.type != "text/plain") return null
        return source.getStringExtra(Intent.EXTRA_TEXT)
            ?: source.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString()
    }
}