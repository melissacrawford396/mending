package app.mending.mending

import android.content.Intent
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

/// True while Mending is the open app.
object AppOpen {
    @Volatile
    var resumed: Boolean = false
}

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        showOverLockScreenIfNeeded(intent)
        ReminderBridge.rememberAction(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        showOverLockScreenIfNeeded(intent)
        ReminderBridge.rememberAction(intent)
    }

    override fun onResume() {
        super.onResume()
        AppOpen.resumed = true
        clearDoneNotification(this)
    }

    override fun onPause() {
        AppOpen.resumed = false
        super.onPause()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        ExerciseTimerBridge.attach(this, messenger)
        ReminderBridge.attach(this, messenger)
    }

    override fun onDestroy() {
        ExerciseTimerBridge.detach()
        ReminderBridge.detach()
        super.onDestroy()
    }

    private fun showOverLockScreenIfNeeded(intent: Intent?) {
        if (intent?.getBooleanExtra(extraHoldDone, false) != true) return
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        ExerciseTimerBridge.onRequestPermissionsResult(requestCode, grantResults)
        ReminderBridge.onRequestPermissionsResult(requestCode, grantResults)
    }
}
