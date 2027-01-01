package com.plant.common

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Build
import android.os.SystemClock
import android.util.Log
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage

fun createWateringNotificationChannel(context: Context) {
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
    val channel = NotificationChannel(
        context.getString(R.string.watering_notification_channel_id),
        context.getString(R.string.watering_notification_channel_name),
        NotificationManager.IMPORTANCE_HIGH,
    )
    context.getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
}

internal fun wateringNotificationIntent(context: Context, data: Map<String, String>): Intent =
    // 알림으로 처음 열어도 홈에서 뒤로갈 때 런처와 같은 작업을 유지한다.
    Intent.makeMainActivity(ComponentName(context, MainActivity::class.java)).apply {
        addFlags(
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP,
        )
        putExtra("type", data["type"])
        putExtra("plantId", data["plantId"])
        putExtra("placeCode", data["placeCode"])
    }

class CommonPlantMessagingService : FirebaseMessagingService() {
    override fun onRegistered(installationId: String) {
        if ((applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0) {
            Log.d("CommonPlantPush", "Firebase Installation ID: $installationId")
        }
    }

    override fun onMessageReceived(message: RemoteMessage) {
        val content = message.notification ?: return
        val manager = getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return

        createWateringNotificationChannel(this)
        val notificationId = message.messageId?.hashCode() ?: SystemClock.elapsedRealtime().hashCode()
        val openNotification = PendingIntent.getActivity(
            this,
            notificationId,
            wateringNotificationIntent(this, message.data),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, getString(R.string.watering_notification_channel_id))
        } else {
            Notification.Builder(this).setPriority(Notification.PRIORITY_HIGH)
        }
        manager.notify(
            notificationId,
            builder
                .setSmallIcon(R.drawable.ic_watering_notification)
                .setContentTitle(content.title ?: getString(R.string.app_name))
                .setContentText(content.body)
                .setContentIntent(openNotification)
                .setAutoCancel(true)
                .build(),
        )
    }
}
