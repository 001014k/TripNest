package com.kimmyungjong.fluttertrip

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import java.io.IOException

/**
 * 다른 앱에서 공유한 링크를 저장만 하고 바로 닫힙니다.
 * 보던 앱을 떠나지 않고 여러 링크를 이어서 공유할 수 있습니다.
 */
class ShareActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            Toast.makeText(applicationContext, save(), Toast.LENGTH_SHORT).show()
        }
        finish()
    }

    private fun save(): String {
        val texts = when (intent?.action) {
            Intent.ACTION_SEND ->
                listOfNotNull(intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString())
            Intent.ACTION_SEND_MULTIPLE ->
                intent.getCharSequenceArrayListExtra(Intent.EXTRA_TEXT)?.map { it.toString() }.orEmpty()
            else -> emptyList()
        }.filter { Regex("https?://\\S+").containsMatchIn(it) }
        if (texts.isEmpty()) return "공유한 내용에서 링크를 찾지 못했어요."
        return try {
            texts.forEach { SharedAddressStore.add(applicationContext, it) }
            "링크를 저장했어요. TripNest를 열면 장소를 찾아 드려요."
        } catch (_: IOException) {
            "링크를 저장하지 못했어요. 다시 공유해 주세요."
        }
    }
}
