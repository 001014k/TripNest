package com.kimmyungjong.fluttertrip

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity: FlutterActivity() {
    private val channelId = "tripnest_updates"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannel()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.fluttertrip.appgroup")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getSharedAddress" ->
                            result.success(SharedAddressStore.read(applicationContext))
                        "clearSharedAddress" -> {
                            SharedAddressStore.clear(applicationContext)
                            result.success(true)
                        }
                        "getShareKeyOwner" ->
                            result.success(ShareKeyStore.read(applicationContext)?.owner)
                        "saveShareKey" -> {
                            ShareKeyStore.save(applicationContext, ShareKeyStore.ShareKey(
                                call.argument<String>("key")!!,
                                call.argument<String>("owner")!!,
                                call.argument<String>("url")!!))
                            result.success(null)
                        }
                        "clearShareKey" ->
                            result.success(ShareKeyStore.clear(applicationContext))
                        else -> result.notImplemented()
                    }
                } catch (_: java.io.IOException) {
                    result.error("shared_address", "공유한 링크를 읽지 못했습니다.", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fluttertrip/notifications")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "initialize" -> { createNotificationChannel(); result.success(null) }
                    "show" -> {
                        val manager = NotificationManagerCompat.from(this)
                        if (manager.areNotificationsEnabled()) {
                            val intent = Intent(this, MainActivity::class.java).apply {
                                flags = Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                            }
                            val pending = PendingIntent.getActivity(this, 0, intent,
                                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                            val notification = NotificationCompat.Builder(this, channelId)
                                .setSmallIcon(R.drawable.ic_notification)
                                .setContentTitle(call.argument<String>("title"))
                                .setContentText(call.argument<String>("body"))
                                .setStyle(NotificationCompat.BigTextStyle().bigText(call.argument<String>("body")))
                                .setPriority(NotificationCompat.PRIORITY_HIGH)
                                .setAutoCancel(true)
                                .setContentIntent(pending)
                                .build()
                            try {
                                manager.notify(call.argument<String>("id").hashCode(), notification)
                            } catch (_: SecurityException) {
                                // Permission may be revoked between the check and notify.
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(channelId, "여행 소식", NotificationManager.IMPORTANCE_HIGH)
            channel.description = "마커 공유, 리스트 업데이트와 친구 요청 알림"
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }
}
