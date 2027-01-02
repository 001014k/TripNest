package com.kimmyungjong.fluttertrip

import android.content.Context
import java.io.File

/**
 * 공유받은 글을 앱이 꺼내 갈 때까지 한 줄에 하나씩 보관합니다.
 * iOS의 shared_address.txt와 같은 형식입니다.
 */
object SharedAddressStore {
    private var lastRead = emptyList<String>()

    private fun file(context: Context) = File(context.filesDir, "shared_address.txt")

    private fun lines(context: Context): List<String> {
        val file = file(context)
        return if (file.exists()) file.readLines().filter { it.isNotBlank() } else emptyList()
    }

    private fun write(context: Context, lines: List<String>) {
        if (lines.isEmpty()) file(context).delete()
        else file(context).writeText(lines.joinToString("\n"))
    }

    @Synchronized
    fun add(context: Context, text: String): String {
        val line = text.replace(Regex("\\s+"), " ").trim()
        val lines = lines(context)
        if (line !in lines) write(context, lines + line)
        return line
    }

    @Synchronized
    fun remove(context: Context, line: String) = write(context, lines(context) - line)

    @Synchronized
    fun read(context: Context): String? {
        lastRead = lines(context)
        return if (lastRead.isEmpty()) null else lastRead.joinToString("\n")
    }

    /** 읽은 줄만 지워, 그사이에 새로 공유한 링크를 잃지 않습니다. */
    @Synchronized
    fun clear(context: Context) {
        write(context, lines(context) - lastRead.toSet())
        lastRead = emptyList()
    }
}
