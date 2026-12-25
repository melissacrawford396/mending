package app.mending.mending

import android.Manifest
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.app.AlarmManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.PowerManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.provider.Settings
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val channelName = "app.mending/exercise_timer"
private const val notificationId = 7101
private const val notificationChannel = "exercise-timer"
private const val permissionRequest = 4817
private const val extraName = "name"
private const val extraLabel = "label"
private const val extraStartedAt = "startedAt"
private const val extraEndsAt = "endsAt"
private const val extraLockScreen = "lockScreen"
private const val extraStatusBar = "statusBar"
private const val actionStart = "start"
private const val actionSurfaces = "surfaces"
private const val holdAlertRequest = 7102
private const val extraHoldName = "holdName"
private const val extraHoldVibrate = "holdVibrate"
private const val extraHoldSound = "holdSound"
private const val extraHoldSoundUri = "holdSoundUri"
private var alertPlayer: MediaPlayer? = null

/// Talks to Flutter. Phones that cannot post a notification report themselves
/// as unavailable, and every call stays quiet instead of throwing.
object ExerciseTimerBridge {
    private var activity: Activity? = null
    private var pendingPermission: MethodChannel.Result? = null

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        this.activity = activity
        MethodChannel(messenger, channelName).setMethodCallHandler { call, result ->
            handle(call, result)
        }
    }

    fun detach() {
        activity = null
        pendingPermission?.success(false)
        pendingPermission = null
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != permissionRequest) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermission?.success(granted)
        pendingPermission = null
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val host = activity
        if (host == null) {
            result.success(if (call.method == "capabilities") unavailable() else false)
            return
        }
        try {
            when (call.method) {
                "capabilities" -> result.success(capabilities(host))
                "requestPermission" -> requestPermission(host, result)
                "openSettings" -> {
                    openSettings(host)
                    result.success(null)
                }
                "start" -> {
                    start(host, call)
                    result.success(true)
                }
                "stop" -> {
                    host.stopService(Intent(host, ExerciseTimerService::class.java))
                    result.success(null)
                }
                "surfaces" -> {
                    if (ExerciseTimerService.isRunning) {
                        host.startService(surfacesIntent(host, call))
                    }
                    result.success(null)
                }
                "scheduleHoldAlert" -> {
                    scheduleHoldAlert(host, call)
                    result.success(true)
                }
                "cancelHoldAlert" -> {
                    cancelHoldAlert(host)
                    result.success(null)
                }
                "listAlertSounds" -> result.success(listAlertSounds(host))
                "playAlertSound" -> {
                    playAlertSound(host, call.argument<String>("uri"))
                    result.success(null)
                }
                "stopAlertSound" -> {
                    stopAlertSound()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.success(if (call.method == "capabilities") unavailable() else false)
        }
    }

    private fun capabilities(context: Context): Map<String, Boolean> {
        return mapOf(
            "available" to true,
            "notificationsAllowed" to notificationsAllowed(context),
            "canPromote" to canPromote(context),
        )
    }

    private fun unavailable(): Map<String, Boolean> {
        return mapOf(
            "available" to false,
            "notificationsAllowed" to false,
            "canPromote" to false,
        )
    }

    private fun requestPermission(activity: Activity, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || notificationsAllowed(activity)) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), permissionRequest)
    }

    private fun openSettings(context: Context) {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }

    private fun start(context: Context, call: MethodCall) {
        if (!notificationsAllowed(context)) return
        val intent = Intent(context, ExerciseTimerService::class.java).apply {
            action = actionStart
            putExtra(extraName, call.argument<String>(extraName) ?: "Exercise")
            putExtra(extraLabel, call.argument<String>(extraLabel) ?: "")
            putExtra(extraStartedAt, call.argument<Number>(extraStartedAt)?.toLong() ?: System.currentTimeMillis())
            val endsAt = call.argument<Number>(extraEndsAt)?.toLong()
            if (endsAt != null) putExtra(extraEndsAt, endsAt)
            putExtra(extraLockScreen, call.argument<Boolean>(extraLockScreen) ?: true)
            putExtra(extraStatusBar, call.argument<Boolean>(extraStatusBar) ?: true)
        }
        ContextCompat.startForegroundService(context, intent)
    }

    private fun scheduleHoldAlert(context: Context, call: MethodCall) {
        val endsAt = call.argument<Number>("endsAt")?.toLong() ?: return
        val name = call.argument<String>("name") ?: "Exercise"
        val vibrate = call.argument<Boolean>("vibrate") ?: true
        val sound = call.argument<Boolean>("sound") ?: false
        val soundUri = call.argument<String>("soundUri") ?: ""
        val intent = Intent(context, HoldAlertReceiver::class.java).apply {
            putExtra(extraHoldName, name)
            putExtra(extraHoldVibrate, vibrate)
            putExtra(extraHoldSound, sound)
            putExtra(extraHoldSoundUri, soundUri)
        }
        HoldAlert.handledInApp = false
        val pending = holdAlertPending(context, intent)
        val alarm = context.getSystemService(AlarmManager::class.java)
        val trigger = endsAt.coerceAtLeast(System.currentTimeMillis() + 200L)
        val exact = Build.VERSION.SDK_INT < 31 || alarm.canScheduleExactAlarms()
        if (exact) {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
        } else {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
        }
    }

    private fun cancelHoldAlert(context: Context) {
        HoldAlert.handledInApp = true
        val pending = holdAlertPending(context, Intent(context, HoldAlertReceiver::class.java))
        context.getSystemService(AlarmManager::class.java).cancel(pending)
        pending.cancel()
        clearDoneNotification(context)
    }

    private fun holdAlertPending(context: Context, intent: Intent): PendingIntent {
        return PendingIntent.getBroadcast(
            context,
            holdAlertRequest,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun surfacesIntent(context: Context, call: MethodCall): Intent {
        return Intent(context, ExerciseTimerService::class.java).apply {
            action = actionSurfaces
            putExtra(extraLockScreen, call.argument<Boolean>(extraLockScreen) ?: true)
            putExtra(extraStatusBar, call.argument<Boolean>(extraStatusBar) ?: true)
        }
    }
}

fun listAlertSounds(context: Context): List<Map<String, String>> {
    val sounds = mutableListOf(mapOf("uri" to "", "title" to "Default"))
    val manager = RingtoneManager(context)
    manager.setType(RingtoneManager.TYPE_NOTIFICATION)
    val cursor = manager.cursor
    if (cursor.moveToFirst()) {
        do {
            val title = cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX) ?: continue
            val uri = manager.getRingtoneUri(cursor.position)?.toString() ?: continue
            sounds.add(mapOf("uri" to uri, "title" to title))
        } while (cursor.moveToNext())
    }
    return sounds
}

fun playAlertSound(context: Context, uriString: String?) {
    stopAlertSound()
    val uri = if (uriString.isNullOrEmpty()) {
        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
    } else {
        Uri.parse(uriString)
    } ?: return
    val appContext = context.applicationContext
    val player = MediaPlayer()
    try {
        player.setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ALARM)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        player.setDataSource(appContext, uri)
        player.setWakeMode(appContext, PowerManager.PARTIAL_WAKE_LOCK)
        player.setOnCompletionListener {
            if (alertPlayer === it) alertPlayer = null
            it.release()
        }
        player.setOnErrorListener { failed, _, _ ->
            if (alertPlayer === failed) {
                alertPlayer = null
                failed.release()
            }
            true
        }
        player.prepare()
        player.start()
        alertPlayer = player
    } catch (_: Exception) {
        player.setOnCompletionListener(null)
        player.setOnErrorListener(null)
        player.release()
    }
}

fun stopAlertSound() {
    val player = alertPlayer
    alertPlayer = null
    if (player == null) return
    player.setOnCompletionListener(null)
    player.setOnErrorListener(null)
    try {
        player.stop()
    } catch (_: Exception) {
    }
    player.release()
}

fun notificationsAllowed(context: Context): Boolean {
    if (Build.VERSION.SDK_INT < 33) return true
    return ContextCompat.checkSelfPermission(
        context,
        Manifest.permission.POST_NOTIFICATIONS,
    ) == PackageManager.PERMISSION_GRANTED
}

fun canPromote(context: Context): Boolean {
    if (Build.VERSION.SDK_INT < 36 || !notificationsAllowed(context)) return false
    return try {
        context.getSystemService(NotificationManager::class.java).canPostPromotedNotifications()
    } catch (_: Throwable) {
        false
    }
}

/// Counts in a notification while Mending stays in the recent-apps list.
/// Swiping the app away stops the service and removes the notification.
class ExerciseTimerService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private val tick = Runnable { onTick() }
    private var state: TimerState? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            when (intent?.action) {
                actionStart -> begin(intent)
                actionSurfaces -> applySurfaces(intent)
                else -> stopTimer()
            }
        } catch (_: Exception) {
            if (!isRunning) {
                try {
                    ensureChannel()
                    startForeground(notificationId, notification())
                } catch (_: Exception) {
                }
            }
            stopTimer()
        }
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        stopTimer()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        state = null
        isRunning = false
        try {
            if (Build.VERSION.SDK_INT >= 24) {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(true)
            }
        } catch (_: Exception) {
        }
        super.onDestroy()
    }

    private fun begin(intent: Intent?) {
        val startedAt = intent?.getLongExtra(extraStartedAt, System.currentTimeMillis())
            ?: System.currentTimeMillis()
        state = TimerState(
            name = intent?.getStringExtra(extraName) ?: "Exercise",
            label = intent?.getStringExtra(extraLabel) ?: "",
            startedAt = startedAt,
            endsAt = if (intent?.hasExtra(extraEndsAt) == true) {
                intent.getLongExtra(extraEndsAt, startedAt)
            } else {
                null
            },
            lockScreen = intent?.getBooleanExtra(extraLockScreen, true) ?: true,
            statusBar = intent?.getBooleanExtra(extraStatusBar, true) ?: true,
        )
        clearDoneNotification(this)
        ensureChannel()
        publish(asForeground = true)
        scheduleTick()
    }

    private fun applySurfaces(intent: Intent) {
        val current = state ?: run {
            stopTimer()
            return
        }
        current.lockScreen = intent.getBooleanExtra(extraLockScreen, current.lockScreen)
        current.statusBar = intent.getBooleanExtra(extraStatusBar, current.statusBar)
        publish(asForeground = true)
    }

    private fun onTick() {
        if (state == null) return
        publish(asForeground = false)
        scheduleTick()
    }

    // Refreshes the large time at each new second, including after a hold or rest ends.
    private fun scheduleTick() {
        handler.removeCallbacks(tick)
        val current = state ?: return
        val now = System.currentTimeMillis()
        val endsAt = current.endsAt
        val remainder = Math.floorMod(now - current.startedAt, 1000L)
        var delay = if (remainder == 0L) 1000L else 1000L - remainder
        if (endsAt != null && now < endsAt) {
            val untilEnd = endsAt - now
            if (untilEnd in 1 until delay) delay = untilEnd
        }
        handler.postDelayed(tick, delay)
    }

    private fun publish(asForeground: Boolean) {
        val notification = notification()
        if (asForeground) {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(
                    notificationId,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
                )
            } else {
                startForeground(notificationId, notification)
            }
            isRunning = true
            return
        }
        getSystemService(NotificationManager::class.java).notify(notificationId, notification)
    }

    private fun notification(): Notification {
        val current = state ?: TimerState("Exercise", "", System.currentTimeMillis(), null, true, true)
        val done = current.endsAt != null && System.currentTimeMillis() >= current.endsAt
        val launch = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT)
        }
        val pending = launch?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(this, notificationChannel)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        // The app name and a chronometer share a small header. The title is the
        // large line, so the running time stays there after the interval ends.
        val title = formatElapsed(current.startedAt)
        val text = if (done) "Done" else detailLine(current.name, current.label)
        builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(title)
            .setContentText(text)
            .setShowWhen(false)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setVisibility(
                if (current.lockScreen) {
                    Notification.VISIBILITY_PUBLIC
                } else {
                    Notification.VISIBILITY_SECRET
                },
            )
        if (pending != null) builder.setContentIntent(pending)
        if (Build.VERSION.SDK_INT >= 36 && current.statusBar && canPromote(this)) {
            builder.setShortCriticalText(if (done) "\u2713" else title)
        }
        val notification = builder.build()
        if (current.statusBar && canPromote(this)) {
            notification.extras.putBoolean("android.requestPromotedOngoing", true)
        }
        return notification
    }

    private fun ensureChannel() {
        if (Build.VERSION.SDK_INT < 26) return
        val manager = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(
            notificationChannel,
            "Exercise timer",
            NotificationManager.IMPORTANCE_DEFAULT,
        )
        channel.setSound(null, null)
        channel.enableVibration(false)
        channel.setShowBadge(false)
        channel.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        manager.createNotificationChannel(channel)
    }

    private fun detailLine(name: String, label: String): String {
        if (label.isEmpty()) return name
        return "$name · $label"
    }

    private fun stopTimer() {
        handler.removeCallbacksAndMessages(null)
        state = null
        stopSelf()
    }

    private class TimerState(
        val name: String,
        val label: String,
        val startedAt: Long,
        val endsAt: Long?,
        var lockScreen: Boolean,
        var statusBar: Boolean,
    )

    companion object {
        @Volatile
        var isRunning: Boolean = false
    }
}

/** Elapsed time as a chronometer: 00:07, or 1:02:03 past an hour. */
internal fun formatElapsed(startedAt: Long, now: Long = System.currentTimeMillis()): String {
    val seconds = (now - startedAt).coerceAtLeast(0L) / 1000L
    val hours = seconds / 3600
    val minutes = (seconds % 3600) / 60
    val secs = seconds % 60
    return if (hours > 0) {
        "%d:%02d:%02d".format(hours, minutes, secs)
    } else {
        "%02d:%02d".format(minutes, secs)
    }
}
