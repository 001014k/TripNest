package com.kimmyungjong.fluttertrip

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import kotlin.concurrent.thread
import org.json.JSONObject

/**
 * 다른 앱에서 공유한 링크를 저장하고 서버에 등록한 뒤 바로 닫힙니다.
 * 보던 앱을 떠나지 않고 여러 링크를 이어서 공유할 수 있습니다.
 */
class ShareActivity : Activity() {
    private val pattern = Regex("https?://\\S+")

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState != null) return finish()
        val texts = sharedTexts()
        if (texts.isEmpty()) return close("공유한 내용에서 링크를 찾지 못했어요.")
        // 서버에 닿지 않아도 잃지 않도록 먼저 기기에 적어 둡니다.
        val lines = try {
            texts.map { SharedAddressStore.add(applicationContext, it) }
        } catch (_: IOException) {
            return close("링크를 저장하지 못했어요. 다시 공유해 주세요.")
        }
        val later = "링크를 저장했어요. TripNest를 열면 장소를 찾아 드려요."
        val key = ShareKeyStore.read(applicationContext) ?: return close(later)
        thread {
            val accepted = lines.map { line -> register(line, key) }
            runOnUiThread {
                close(if (accepted.all { it }) "링크를 저장했어요. 앱을 열지 않아도 장소를 찾아 둘게요." else later)
            }
        }
    }

    private fun sharedTexts(): List<String> = when (intent?.action) {
        Intent.ACTION_SEND ->
            listOfNotNull(intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString())
        Intent.ACTION_SEND_MULTIPLE ->
            intent.getCharSequenceArrayListExtra(Intent.EXTRA_TEXT)?.map { it.toString() }.orEmpty()
        else -> emptyList()
    }.filter { pattern.containsMatchIn(it) }

    /** 글에 든 링크를 서버가 모두 받았을 때만 적어 둔 줄을 지웁니다. 나머지는 앱이 처리합니다. */
    private fun register(line: String, key: ShareKeyStore.ShareKey): Boolean {
        val urls = pattern.findAll(line).map { it.value.trimEnd(')', ']', ',', '.', '!') }.toSet()
        return try {
            val accepted = urls.all { send(it, key) }
            if (accepted) SharedAddressStore.remove(applicationContext, line)
            accepted
        } catch (_: Exception) {
            false
        }
    }

    private fun send(url: String, key: ShareKeyStore.ShareKey): Boolean {
        val connection = URL(key.url).openConnection() as HttpURLConnection
        try {
            connection.requestMethod = "POST"
            connection.connectTimeout = 3000
            connection.readTimeout = 6000
            connection.instanceFollowRedirects = false
            connection.doOutput = true
            connection.setRequestProperty("Authorization", "Bearer ${key.key}")
            connection.setRequestProperty("Content-Type", "application/json")
            val body = JSONObject().put("action", "share").put("url", url)
                .put("id", UUID.randomUUID().toString())
            connection.outputStream.use { it.write(body.toString().toByteArray()) }
            val status = connection.responseCode
            // 더는 쓸 수 없는 열쇠입니다. 앱을 열면 새로 받습니다.
            if (status == 401) ShareKeyStore.clear(applicationContext)
            return status == 202
        } finally {
            connection.disconnect()
        }
    }

    private fun close(message: String) {
        Toast.makeText(applicationContext, message, Toast.LENGTH_SHORT).show()
        finish()
    }
}
