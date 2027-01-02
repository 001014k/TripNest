package com.kimmyungjong.fluttertrip

import android.content.Context

/** 공유 창이 서버에 링크를 등록할 때만 쓰는 열쇠입니다. 로그인 정보가 아닙니다. */
object ShareKeyStore {
    data class ShareKey(val key: String, val owner: String, val url: String)

    private fun prefs(context: Context) =
        context.getSharedPreferences("link_share_key", Context.MODE_PRIVATE)

    fun read(context: Context): ShareKey? {
        val prefs = prefs(context)
        return ShareKey(
            prefs.getString("key", null) ?: return null,
            prefs.getString("owner", null) ?: return null,
            prefs.getString("url", null) ?: return null,
        )
    }

    fun save(context: Context, value: ShareKey) {
        prefs(context).edit().putString("key", value.key)
            .putString("owner", value.owner).putString("url", value.url).commit()
    }

    fun clear(context: Context): String? {
        val key = read(context)?.key
        prefs(context).edit().clear().commit()
        return key
    }
}
