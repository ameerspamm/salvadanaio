package com.khalifa.compleanni

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private lateinit var calendarBridge: CalendarBridge
    private lateinit var notificationBridge: NotificationBridge

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        calendarBridge = CalendarBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        notificationBridge = NotificationBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (::calendarBridge.isInitialized &&
            calendarBridge.onRequestPermissionsResult(requestCode, grantResults)
        ) {
            return
        }
        if (::notificationBridge.isInitialized &&
            notificationBridge.onRequestPermissionsResult(requestCode, grantResults)
        ) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }
}
