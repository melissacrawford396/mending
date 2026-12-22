package app.mending.mending

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

private const val reminderChannelName = "app.mending/reminders"
private const val reminderChannelId = "mending-reminders"
private const val reminderPrefs = "mending.reminders"
private const val reminderTimes = "times"
private const val reminderCount = "count"
private const val reminderMessageKey = "message"
private const val defaultReminderMessage = "Train your MiMi?"
private const val reminderRequestBase = 8200
private const val reminderPermissionRequest = 4818
internal const val extraReminderAction = "reminderAction"
internal const val reminderActionSnooze = "snooze"
internal const val reminderActionOpen = "open"
private const val reminderSnoozeRequest = 8197
private const val reminderOpenRequest = 8198
private const val reminderContentRequest = 8199

/// Schedules "Train your MiMi?" and puts it back after a reboot.
object ReminderBridge {
    private var activity: Activity? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var pendingAction: String? = null

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        this.activity = activity
        rememberAction(activity.intent)
        MethodChannel(messenger, reminderChannelName).setMethodCallHandler { call, result ->
            handle(call, result)
        }
    }

    fun rememberAction(intent: Intent?) {
        val action = intent?.getStringExtra(extraReminderAction) ?: return
        if (action == reminderActionSnooze || action == reminderActionOpen) {
            pendingAction = action
        }
    }

    fun detach() {
        activity = null
        pendingPermission?.success(false)
        pendingPermission = null
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != reminderPermissionRequest) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingPermission?.success(granted)
        pendingPermission = null
    }

    fun restore(context: Context) {
        val saved = context.getSharedPreferences(reminderPrefs, Context.MODE_PRIVATE)
            .getString(reminderMessageKey, null)
        schedule(context.applicationContext, load(context), saved.messageOrDefault())
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        val host = activity
        if (host == null) {
            result.success(if (call.method == "allowed") false else null)
            return
        }
        try {
            when (call.method) {
                "allowed" -> result.success(notificationsAllowed(host))
                "requestPermission" -> requestPermission(host, result)
                "openSettings" -> {
                    openSettings(host)
                    result.success(null)
                }
                "schedule" -> {
                    schedule(
                        host.applicationContext,
                        timesOf(call),
                        call.argument<String>("message").messageOrDefault(),
                    )
                    result.success(null)
                }
                "takeAction" -> {
                    val action = pendingAction
                    pendingAction = null
                    result.success(action)
                }
                else -> result.notImplemented()
            }
        } catch (_: Exception) {
            result.success(if (call.method == "allowed") false else null)
        }
    }

    private fun requestPermission(activity: Activity, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || notificationsAllowed(activity)) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        activity.requestPermissions(
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            reminderPermissionRequest,
        )
    }

    private fun openSettings(context: Context) {
        val intent = Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
            .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(intent)
    }
}

private fun timesOf(call: MethodCall): List<Pair<String, Long>> {
    val raw = call.argument<List<*>>("times") ?: return emptyList()
    val times = mutableListOf<Pair<String, Long>>()
    for (item in raw) {
        val map = item as? Map<*, *> ?: continue
        val id = map["id"] as? String ?: continue
        val at = (map["at"] as? Number)?.toLong() ?: continue
        times.add(id to at)
    }
    return times
}

private fun String?.messageOrDefault(): String {
    val trimmed = this?.trim().orEmpty()
    return trimmed.ifEmpty { defaultReminderMessage }
}

private fun schedule(context: Context, times: List<Pair<String, Long>>, message: String) {
    cancel(context)
    val alarm = context.getSystemService(AlarmManager::class.java)
    val exact = Build.VERSION.SDK_INT < 31 || alarm.canScheduleExactAlarms()
    val now = System.currentTimeMillis()
    times.forEachIndexed { index, (id, at) ->
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra("reminderId", id)
            putExtra("message", message)
        }
        val pending = pending(context, index, intent)
        val trigger = at.coerceAtLeast(now + 200L)
        if (exact) {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
        } else {
            alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, trigger, pending)
        }
    }
    save(context, times, message)
}

private fun cancel(context: Context) {
    val prefs = context.getSharedPreferences(reminderPrefs, Context.MODE_PRIVATE)
    val count = prefs.getInt(reminderCount, 0)
    val alarm = context.getSystemService(AlarmManager::class.java)
    for (index in 0 until count) {
        val pending = pending(context, index, Intent(context, ReminderReceiver::class.java))
        alarm.cancel(pending)
        pending.cancel()
    }
}

private fun pending(context: Context, index: Int, intent: Intent): PendingIntent {
    return PendingIntent.getBroadcast(
        context,
        reminderRequestBase + index,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}

private fun save(context: Context, times: List<Pair<String, Long>>, message: String) {
    val array = JSONArray()
    for ((id, at) in times) {
        array.put(JSONObject().put("id", id).put("at", at))
    }
    context.getSharedPreferences(reminderPrefs, Context.MODE_PRIVATE)
        .edit()
        .putString(reminderTimes, array.toString())
        .putInt(reminderCount, times.size)
        .putString(reminderMessageKey, message)
        .apply()
}

private fun load(context: Context): List<Pair<String, Long>> {
    val raw = context.getSharedPreferences(reminderPrefs, Context.MODE_PRIVATE)
        .getString(reminderTimes, null) ?: return emptyList()
    val array = JSONArray(raw)
    val now = System.currentTimeMillis()
    val times = mutableListOf<Pair<String, Long>>()
    for (index in 0 until array.length()) {
        val item = array.optJSONObject(index) ?: continue
        val id = item.optString("id")
        val at = item.optLong("at")
        if (id.isEmpty() || at <= now) continue
        times.add(id to at)
    }
    return times
}

/// Posts the reminder when its alarm fires, including after Mending has closed.
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (!notificationsAllowed(context)) return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    reminderChannelId,
                    "Reminders",
                    NotificationManager.IMPORTANCE_HIGH,
                ),
            )
        }
        val message = intent.getStringExtra("message").messageOrDefault()
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val content = launch?.let {
            PendingIntent.getActivity(
                context,
                reminderContentRequest,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, reminderChannelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder
            .setSmallIcon(R.drawable.ic_stat_timer)
            .setContentTitle(message)
            .setStyle(Notification.BigTextStyle().bigText(message))
            .setAutoCancel(true)
            .setCategory(Notification.CATEGORY_REMINDER)
        if (content != null) builder.setContentIntent(content)
        builder.addAction(reminderAction(context, reminderActionSnooze, "Snooze", reminderSnoozeRequest))
        builder.addAction(reminderAction(context, reminderActionOpen, "Open", reminderOpenRequest))
        val id = intent.getStringExtra("reminderId")?.hashCode() ?: (reminderRequestBase + 1)
        manager.notify(if (id == 0) reminderRequestBase + 1 else id, builder.build())
    }
}

private fun reminderAction(
    context: Context,
    action: String,
    title: String,
    request: Int,
): Notification.Action {
    val launch = Intent(context, MainActivity::class.java).apply {
        this.action = "app.mending.reminder.$action"
        putExtra(extraReminderAction, action)
        addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
    }
    val pending = PendingIntent.getActivity(
        context,
        request,
        launch,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
    return if (Build.VERSION.SDK_INT >= 23) {
        Notification.Action.Builder(null as android.graphics.drawable.Icon?, title, pending).build()
    } else {
        @Suppress("DEPRECATION")
        Notification.Action.Builder(R.drawable.ic_stat_timer, title, pending).build()
    }
}

/// AlarmManager drops alarms on reboot. This puts the saved ones back.
class ReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != Intent.ACTION_BOOT_COMPLETED) return
        ReminderBridge.restore(context)
    }
}
