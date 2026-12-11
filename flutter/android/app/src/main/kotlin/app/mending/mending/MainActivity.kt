package app.mending.mending

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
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
