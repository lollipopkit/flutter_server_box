package tech.lolli.toolbox

import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.nio.charset.StandardCharsets

internal object ExitTraceReader {
    /**
     * Reads all bytes up to [limit], or returns null when empty or overflowing.
     *
     * Truncated protobuf tombstones cannot be parsed, so overflow drops the
     * payload rather than returning a partial buffer.
     */
    fun readBoundedBytes(
        stream: InputStream,
        limit: Int,
        onOverflow: (() -> Unit)? = null,
    ): ByteArray? {
        val (out, overflowed) = readUpTo(stream, limit) ?: return null
        if (overflowed) {
            onOverflow?.invoke()
            return null
        }
        return if (out.size() == 0) null else out.toByteArray()
    }

    /**
     * Reads UTF-8 text up to [limit] bytes, trimming incomplete trailing
     * multi-byte sequences and appending a marker when truncated.
     */
    fun readBoundedText(
        stream: InputStream,
        limit: Int,
        onTruncated: (() -> Unit)? = null,
    ): String? {
        val (out, truncated) = readUpTo(stream, limit) ?: return null
        if (out.size() == 0) return null
        if (!truncated) {
            return out.toString(StandardCharsets.UTF_8.name())
        }
        onTruncated?.invoke()
        val bytes = out.toByteArray()
        val end = utf8Boundary(bytes, limit)
        val prefix = String(bytes, 0, end, StandardCharsets.UTF_8)
        return "$prefix\n... [truncated after $limit bytes]"
    }

    internal fun readUpTo(
        stream: InputStream,
        limit: Int,
        shouldStop: (() -> Throwable?)? = null,
    ): Pair<ByteArrayOutputStream, Boolean>? {
        if (limit <= 0) return null
        val cap = limit.toLong() + 1L
        val out = ByteArrayOutputStream()
        val buf = ByteArray(minOf(16 * 1024L, cap).toInt())
        var overflowed = false
        while (true) {
            shouldStop?.invoke()?.let { throw it }
            val remaining = cap - out.size().toLong()
            if (remaining <= 0L) {
                overflowed = true
                break
            }
            val n = stream.read(buf, 0, minOf(buf.size.toLong(), remaining).toInt())
            if (n < 0) break
            if (n == 0) continue
            out.write(buf, 0, n)
            if (out.size().toLong() > limit.toLong()) {
                overflowed = true
                break
            }
        }
        return out to overflowed
    }

    private fun utf8Boundary(bytes: ByteArray, limit: Int): Int {
        var end = minOf(bytes.size, limit)
        if (end <= 0) return 0
        var continuationCount = 0
        var idx = end - 1
        while (idx >= 0 && (bytes[idx].toInt() and 0xC0) == 0x80) {
            continuationCount++
            idx--
        }
        if (idx < 0) return 0
        val lead = bytes[idx].toInt() and 0xFF
        val expectedLength = when {
            lead and 0x80 == 0 -> 1
            lead and 0xE0 == 0xC0 -> 2
            lead and 0xF0 == 0xE0 -> 3
            lead and 0xF8 == 0xF0 -> 4
            else -> 1
        }
        val actualLength = continuationCount + 1
        return if (actualLength < expectedLength) idx else end
    }
}
