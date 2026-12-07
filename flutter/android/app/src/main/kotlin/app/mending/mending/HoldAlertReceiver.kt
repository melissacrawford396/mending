package app.mending.mending

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

private const val doneChannel = "exercise-done"
private const val doneNotification = 7103

/// Chimes and vibrates when a hold ends while Mending is in the background.
class HoldAlertReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("holdName") ?: "Exercise"
        if (intent.getBooleanExtra("holdVibrate", true)) vibrateDone(context)
        if (notificationsAllowed(context)) postDone(context, name)
    }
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

private fun postDone(context: Context, name: String) {
    val manager = context.getSystemService(NotificationManager::class.java)
    if (Build.VERSION.SDK_INT >= 26) {
        val channel = NotificationChannel(
            doneChannel,
            "Exercise finished",
            NotificationManager.IMPORTANCE_HIGH,
        )
        channel.enableVibration(false)
        channel.setSound(
            RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION),
            Notification.AUDIO_ATTRIBUTES_DEFAULT,
        )
        manager.createNotificationChannel(channel)
    }
    val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
    val pending = launch?.let {
        PendingIntent.getActivity(
            context,
            1,
            it,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }
    val builder = if (Build.VERSION.SDK_INT >= 26) {
        Notification.Builder(context, doneChannel)
    } else {
        @Suppress("DEPRECATION")
        Notification.Builder(context)
    }
    builder
        .setSmallIcon(R.drawable.ic_stat_timer)
        .setContentTitle(name)
        .setContentText("Done")
        .setAutoCancel(true)
        .setCategory(Notification.CATEGORY_ALARM)
    if (pending != null) builder.setContentIntent(pending)
    if (Build.VERSION.SDK_INT < 26) {
        @Suppress("DEPRECATION")
        builder.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))
    }
    manager.notify(doneNotification, builder.build())
}
