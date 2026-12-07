package com.andre.flipclock

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * Foreground Service keeping FlipClock's timer & ambient audio alive while
 * backgrounded or with the screen locked, exposing live chronometer progress
 * and quick media/timer controls (Pausar/Retomar, Pular, Parar).
 */
class FlipClockForegroundService : Service() {

    companion object {
        const val CHANNEL_ID = "flipclock-ongoing"
        const val CHANNEL_NAME = "Timer e Som Ambiente"
        const val NOTIFICATION_ID = 2001

        const val ACTION_START_OR_UPDATE = "com.andre.flipclock.action.START_OR_UPDATE"
        const val ACTION_STOP_SERVICE = "com.andre.flipclock.action.STOP_SERVICE"
        const val ACTION_TOGGLE_RUN = "com.andre.flipclock.action.TOGGLE_RUN"
        const val ACTION_SKIP = "com.andre.flipclock.action.SKIP"
        const val ACTION_STOP_ALL = "com.andre.flipclock.action.STOP_ALL"

        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_IS_RUNNING = "isRunning"
        const val EXTRA_IS_COUNTDOWN = "isCountdown"
        const val EXTRA_SHOW_SKIP = "showSkip"
        const val EXTRA_TARGET_END_MS = "targetEndMs"
        const val EXTRA_STOPWATCH_ORIGIN_MS = "stopwatchOriginMs"

        @Volatile
        var onNotificationAction: ((String) -> Unit)? = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        ensureChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP_SERVICE -> {
                stopForegroundCompat()
                stopSelf()
                return START_NOT_STICKY
            }
            ACTION_TOGGLE_RUN -> {
                onNotificationAction?.invoke("toggleRun")
                return START_STICKY
            }
            ACTION_SKIP -> {
                onNotificationAction?.invoke("skip")
                return START_STICKY
            }
            ACTION_STOP_ALL -> {
                onNotificationAction?.invoke("stop")
                stopForegroundCompat()
                stopSelf()
                return START_NOT_STICKY
            }
            else -> {
                val title = intent?.getStringExtra(EXTRA_TITLE) ?: "FlipClock"
                val body = intent?.getStringExtra(EXTRA_BODY) ?: "Sessão ativa"
                val isRunning = intent?.getBooleanExtra(EXTRA_IS_RUNNING, false) ?: false
                val isCountdown = intent?.getBooleanExtra(EXTRA_IS_COUNTDOWN, true) ?: true
                val showSkip = intent?.getBooleanExtra(EXTRA_SHOW_SKIP, false) ?: false
                val targetEndMs = intent?.getLongExtra(EXTRA_TARGET_END_MS, -1L) ?: -1L
                val stopwatchOriginMs = intent?.getLongExtra(EXTRA_STOPWATCH_ORIGIN_MS, -1L) ?: -1L

                val notification = buildNotification(
                    title = title,
                    body = body,
                    isRunning = isRunning,
                    isCountdown = isCountdown,
                    showSkip = showSkip,
                    targetEndMs = targetEndMs,
                    stopwatchOriginMs = stopwatchOriginMs,
                )

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                    val types = ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK or
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
                    startForeground(NOTIFICATION_ID, notification, types)
                } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                return START_STICKY
            }
        }
    }

    override fun onDestroy() {
        stopForegroundCompat()
        super.onDestroy()
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val channel = NotificationChannel(
                CHANNEL_ID,
                CHANNEL_NAME,
                NotificationManager.IMPORTANCE_LOW,
            ).apply {
                description = "Mantém o cronômetro e o som ambiente ativos em segundo plano."
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun serviceActionPendingIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, FlipClockForegroundService::class.java).apply {
            this.action = action
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            PendingIntent.getForegroundService(this, requestCode, intent, flags)
        } else {
            PendingIntent.getService(this, requestCode, intent, flags)
        }
    }

    private fun buildNotification(
        title: String,
        body: String,
        isRunning: Boolean,
        isCountdown: Boolean,
        showSkip: Boolean,
        targetEndMs: Long,
        stopwatchOriginMs: Long,
    ): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPendingIntent = PendingIntent.getActivity(
            this,
            100,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setContentIntent(contentPendingIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setColor(0xFF84C6FF.toInt())

        if (isRunning) {
            if (isCountdown && targetEndMs > System.currentTimeMillis()) {
                builder
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setChronometerCountDown(true)
                    .setWhen(targetEndMs)
            } else if (!isCountdown && stopwatchOriginMs > 0L) {
                builder
                    .setShowWhen(true)
                    .setUsesChronometer(true)
                    .setChronometerCountDown(false)
                    .setWhen(stopwatchOriginMs)
            }
        } else {
            builder.setShowWhen(false).setUsesChronometer(false)
        }

        // Action 1: Pausar / Retomar
        val toggleLabel = if (isRunning) "Pausar" else "Retomar"
        val toggleIcon = if (isRunning) {
            android.R.drawable.ic_media_pause
        } else {
            android.R.drawable.ic_media_play
        }
        builder.addAction(
            toggleIcon,
            toggleLabel,
            serviceActionPendingIntent(ACTION_TOGGLE_RUN, 201),
        )

        // Action 2: Pular (Pomodoro only)
        if (showSkip) {
            builder.addAction(
                android.R.drawable.ic_media_next,
                "Pular",
                serviceActionPendingIntent(ACTION_SKIP, 202),
            )
        }

        // Action 3: Parar
        builder.addAction(
            android.R.drawable.ic_menu_close_clear_cancel,
            "Parar",
            serviceActionPendingIntent(ACTION_STOP_ALL, 203),
        )

        return builder.build()
    }
}
