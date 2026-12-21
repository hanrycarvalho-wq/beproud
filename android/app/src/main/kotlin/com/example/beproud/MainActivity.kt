package com.example.beproud

import android.media.MediaPlayer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.example.beproud/som"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "tocarPomodoro") {
                    try {
                        val mp = MediaPlayer.create(this, R.raw.pomodoro_fim)
                        mp?.setOnCompletionListener { it.release() }
                        mp?.start()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SOM_ERRO", e.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }
    }
}
