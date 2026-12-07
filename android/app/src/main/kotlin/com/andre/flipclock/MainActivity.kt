package com.andre.flipclock

import android.content.Intent
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var foregroundChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.andre.flipclock/foreground",
        )
        foregroundChannel = channel

        FlipClockForegroundService.onNotificationAction = { action ->
            runOnUiThread {
                foregroundChannel?.invokeMethod("onAction", action)
            }
        }

        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "startOrUpdate" -> {
                    val title = call.argument<String>("title") ?: "FlipClock"
                    val body = call.argument<String>("body") ?: ""
                    val isRunning = call.argument<Boolean>("isRunning") ?: false
                    val isCountdown = call.argument<Boolean>("isCountdown") ?: true
                    val showSkip = call.argument<Boolean>("showSkip") ?: false
                    val targetEndMs = call.argument<Number>("targetEndMs")?.toLong() ?: -1L
                    val stopwatchOriginMs =
                        call.argument<Number>("stopwatchOriginMs")?.toLong() ?: -1L

                    val intent = Intent(this, FlipClockForegroundService::class.java).apply {
                        action = FlipClockForegroundService.ACTION_START_OR_UPDATE
                        putExtra(FlipClockForegroundService.EXTRA_TITLE, title)
                        putExtra(FlipClockForegroundService.EXTRA_BODY, body)
                        putExtra(FlipClockForegroundService.EXTRA_IS_RUNNING, isRunning)
                        putExtra(FlipClockForegroundService.EXTRA_IS_COUNTDOWN, isCountdown)
                        putExtra(FlipClockForegroundService.EXTRA_SHOW_SKIP, showSkip)
                        putExtra(FlipClockForegroundService.EXTRA_TARGET_END_MS, targetEndMs)
                        putExtra(
                            FlipClockForegroundService.EXTRA_STOPWATCH_ORIGIN_MS,
                            stopwatchOriginMs,
                        )
                    }
                    ContextCompat.startForegroundService(this, intent)
                    result.success(true)
                }
                "stop" -> {
                    val intent = Intent(this, FlipClockForegroundService::class.java).apply {
                        action = FlipClockForegroundService.ACTION_STOP_SERVICE
                    }
                    stopService(intent)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        FlipClockForegroundService.onNotificationAction = null
        foregroundChannel?.setMethodCallHandler(null)
        foregroundChannel = null
        super.onDestroy()
    }
}
