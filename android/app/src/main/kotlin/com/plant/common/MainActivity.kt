package com.plant.common

import android.Manifest
import android.app.NotificationManager
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Build
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pushChannel: MethodChannel? = null
    private var listensForNotificationTaps = false
    private var permissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createWateringNotificationChannel(this)
        pushChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.plant.common/android_push",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeInitialNotification" -> {
                        listensForNotificationTaps = true
                        result.success(takeNotificationData(intent))
                    }
                    "registerTestDevice" -> registerTestDevice(result)
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        pushChannel?.setMethodCallHandler(null)
        pushChannel = null
        listensForNotificationTaps = false
        permissionResult = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (listensForNotificationTaps) {
            takeNotificationData(intent)?.let { pushChannel?.invokeMethod("notificationOpened", it) }
        }
    }

    private fun takeNotificationData(intent: Intent?): Map<String, String?>? {
        if (intent == null || intent.getStringExtra("type") != "watering_reminder") return null
        val data = mapOf(
            "type" to "watering_reminder",
            "plantId" to intent.getStringExtra("plantId"),
            "placeCode" to intent.getStringExtra("placeCode"),
        )
        data.keys.forEach { intent.removeExtra(it) }
        return data
    }

    private fun registerTestDevice(result: MethodChannel.Result) {
        if ((applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) == 0 ||
            FirebaseApp.getApps(this).isEmpty()
        ) {
            result.success("unavailable")
            return
        }
        if (getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
            registerWithFirebase(result)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED &&
            permissionResult == null
        ) {
            permissionResult = result
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST_NOTIFICATIONS)
        } else {
            result.success("disabled")
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != REQUEST_NOTIFICATIONS) return
        val result = permissionResult ?: return
        permissionResult = null
        if (getSystemService(NotificationManager::class.java).areNotificationsEnabled()) {
            registerWithFirebase(result)
        } else {
            result.success("disabled")
        }
    }

    private fun registerWithFirebase(result: MethodChannel.Result) {
        FirebaseMessaging.getInstance().register()
            .addOnSuccessListener { result.success("registered") }
            .addOnFailureListener { result.error("fcm_registration_failed", it.message, null) }
    }

    private companion object {
        const val REQUEST_NOTIFICATIONS = 101
    }
}
