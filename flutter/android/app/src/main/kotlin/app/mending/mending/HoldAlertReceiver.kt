package app.mending.mending

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

internal const val extraHoldDone = "holdDone"
internal const val doneNotification = 7103
private const val doneChannel = "exercise-complete-lock"

/// Set when the open app already handled the hold, so a late alarm stays quiet.
internal object HoldAlert {
    @Volatile
    var handledInApp: Boolean = false
}

/// Alerts when a hold ends and Mending is not fully open.
class HoldAlertReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (AppOpen.resumed || HoldAlert.handledInApp) return
        wakeScreen(context)
        if (intent.getBooleanExtra("holdVibrate", true)) vibrateDone(context)
        if (intent.getBooleanExtra("holdSound", false)) {
            playAlertSound(context, intent.getStringExtra("holdSoundUri"))
        }
        replaceTimerWithComplete(context, intent.getStringExtra("holdName") ?: "Exercise")
    }
}

internal fun clearDoneNotification(context: Context) {
    context.getSystemService(NotificationManager::class.java).cancel(doneNotification)
}

private fun wakeScreen(context: Context) {
    val power = context.getSystemService(PowerManager::class.java)
    @Suppress("DEPRECATION")
    val lock = power.newWakeLock(
        PowerManager.SCREEN_BRIGHT_WAKE_LOCK or
            PowerManager.ACQUIRE_CAUSES_WAKEUP or
            PowerManager.ON_AFTER_RELEASE,
        "mending:exercise-complete",
    )
    lock.acquire(8_000L)
}

private fun vibrateDone(context: Context) {
    val pattern = longArrayOf(0, 160, 80, 160)
    val vibrator = if (Build.VERSION.SDK_INT >= 31) {
        context.getSystemService(VibratorManager::class.java).defaultVibrator
    } else {
        @Suppress("DEPRECATION")
        context.getSystemService(Vibrator::class.java)
    }
    if (Build.VERSION.SDK_INT >= 26) {
        vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
    } else {
        @Suppress("DEPRECATION")
        vibrator.vibrate(pattern, -1)
    }
}

private fun replaceTimerWithComplete(context: Context, name: String) {
    context.stopService(Intent(context, ExerciseTimerService::class.java))
    if (notificationsAllowed(context)) postDone(context, name)
}

private fun postDone(context: Context, name: String) {
    val manager = context.getSystemService(NotificationManager::class.java)
    if (Build.VERSION.SDK_INT >= 26) {
        val channel = NotificationChannel(
            doneChannel,
            "Exercise complete",
            NotificationManager.IMPORTANCE_DEFAULT,
        )
        channel.enableVibration(false)
        channel.setSound(null, null)
        channel.enableLights(true)
        channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        manager.createNotificationChannel(channel)
    }
    val launch = Intent(context, MainActivity::class.java).apply {
        addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_SINGLE_TOP or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT,
        )
        putExtra(extraHoldDone, true)
    }
    val pending = PendingIntent.getActivity(
        context,
        1,
        launch,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    val builder = if (Build.VERSION.SDK_INT >= 26) {
        Notification.Builder(context, doneChannel)
    } else {
        @Suppress("DEPRECATION")
        Notification.Builder(context)
    }
    builder
        .setSmallIcon(R.drawable.ic_stat_timer)
        .setContentTitle("Exercise complete")
        .setContentText(name)
        .setAutoCancel(true)
        .setCategory(Notification.CATEGORY_ALARM)
        .setVisibility(Notification.VISIBILITY_PUBLIC)
        .setContentIntent(pending)
    if (Build.VERSION.SDK_INT < 26) {
        @Suppress("DEPRECATION")
        builder.setPriority(Notification.PRIORITY_DEFAULT)
        @Suppress("DEPRECATION")
        builder.setDefaults(Notification.DEFAULT_LIGHTS)
    }
    manager.notify(doneNotification, builder.build())
}
