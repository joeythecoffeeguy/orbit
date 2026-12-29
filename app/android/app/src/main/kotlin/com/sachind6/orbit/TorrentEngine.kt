package com.sachind6.orbit

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.libtorrent4j.Priority
import org.libtorrent4j.SessionHandle
import org.libtorrent4j.SessionManager
import org.libtorrent4j.Sha1Hash
import org.libtorrent4j.TorrentFlags
import org.libtorrent4j.TorrentHandle
import org.libtorrent4j.TorrentInfo
import java.io.File
import java.net.URLEncoder
import java.util.concurrent.Executors

/**
 * Fetches a torrent's video in playing order so the player can read it
 * while it arrives. Files live in the app's cache and are deleted when
 * playback stops; nothing is kept or shared after that.
 */
class TorrentEngine(private val context: Context) {
    private class Failure(val code: String) : Exception(code)

    private class Playing(
        val handle: TorrentHandle,
        val offset: Long,
        val pieceLength: Int,
        val pieces: Int,
    )

    private val executor = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())
    private val playing = HashMap<Int, Playing>()
    private var session: SessionManager? = null
    private var nextId = 1

    private fun folder() = File(context.cacheDir, "torrents")

    @Synchronized
    private fun session(): SessionManager {
        session?.let { return it }
        // Whatever an earlier run left behind.
        folder().deleteRecursively()
        folder().mkdirs()
        val started = SessionManager()
        started.start()
        session = started
        return started
    }

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "start" -> run(result) {
                start(
                    call.argument<String>("hash") ?: "",
                    call.argument<Int>("index"),
                    call.argument<String>("name"),
                    call.argument<List<String>>("trackers") ?: emptyList(),
                )
            }
            "ensure" -> run(result) {
                ensure(
                    call.argument<Int>("id") ?: 0,
                    (call.argument<Number>("offset") ?: 0).toLong(),
                    (call.argument<Number>("n") ?: 0).toLong(),
                )
                null
            }
            "stop" -> run(result) {
                stop(call.argument<Int>("id") ?: 0)
                null
            }
            else -> result.notImplemented()
        }
    }

    private fun run(result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            try {
                val value = block()
                main.post { result.success(value) }
            } catch (failure: Failure) {
                main.post { result.error(failure.code, null, null) }
            } catch (error: Throwable) {
                // Also when the native library is missing for this device.
                main.post { result.error("unavailable", error.javaClass.simpleName, null) }
            }
        }
    }

    private fun start(
        hash: String,
        wantedIndex: Int?,
        wantedName: String?,
        trackers: List<String>,
    ): Map<String, Any> {
        if (!Regex("[0-9a-f]{40}").matches(hash)) throw Failure("nofile")
        val session = session()
        val magnet = buildString {
            append("magnet:?xt=urn:btih:").append(hash)
            for (tracker in trackers.take(20)) {
                append("&tr=").append(URLEncoder.encode(tracker, "UTF-8"))
            }
        }
        val data = session.fetchMagnet(magnet, 45, folder()) ?: throw Failure("metadata")
        val info = TorrentInfo.bdecode(data)
        val files = info.files()
        val count = info.numFiles()
        val video = Regex("\\.(mkv|mp4|m4v|avi|mov|webm|ts|m2ts|wmv|mpg|mpeg)$", RegexOption.IGNORE_CASE)
        var index = -1
        if (wantedIndex != null && wantedIndex in 0 until count) index = wantedIndex
        if (index < 0 && !wantedName.isNullOrEmpty()) {
            index = (0 until count).firstOrNull { files.filePath(it).endsWith(wantedName) } ?: -1
        }
        if (index < 0) {
            index = (0 until count)
                .filter { video.containsMatchIn(files.filePath(it)) }
                .maxByOrNull { files.fileSize(it) } ?: -1
        }
        if (index < 0) throw Failure("nofile")

        session.download(info, folder())
        var handle: TorrentHandle? = null
        for (attempt in 0 until 100) {
            handle = session.find(Sha1Hash.parseHex(hash))
            if (handle != null && handle.isValid) break
            Thread.sleep(100)
        }
        if (handle == null || !handle.isValid) throw Failure("metadata")
        handle.prioritizeFiles(
            Array(count) { if (it == index) Priority.DEFAULT else Priority.IGNORE },
        )
        handle.setFlags(TorrentFlags.SEQUENTIAL_DOWNLOAD)

        val id = synchronized(this) {
            val id = nextId++
            playing[id] = Playing(handle, files.fileOffset(index), info.pieceLength(), info.numPieces())
            id
        }
        val path = files.filePath(index)
        return mapOf(
            "id" to id,
            "path" to File(folder(), path).absolutePath,
            "length" to files.fileSize(index),
            "name" to path.substringAfterLast('/'),
        )
    }

    /** Asks for the pieces holding these bytes first and waits for them. */
    private fun ensure(id: Int, offset: Long, length: Long) {
        val item = synchronized(this) { playing[id] } ?: throw Failure("stopped")
        val first = ((item.offset + offset) / item.pieceLength).toInt()
        val last = minOf(
            item.pieces - 1,
            ((item.offset + offset + maxOf(1L, length) - 1) / item.pieceLength).toInt(),
        )
        var asked = false
        val deadline = System.currentTimeMillis() + 120_000
        while (true) {
            if (!item.handle.isValid) throw Failure("stopped")
            val missing = (first..last).filter { !item.handle.havePiece(it) }
            if (missing.isEmpty()) return
            if (!asked) {
                asked = true
                for ((place, piece) in missing.withIndex()) {
                    item.handle.setPieceDeadline(piece, place * 100)
                }
                // What the player will want right after.
                for (piece in last + 1..minOf(item.pieces - 1, last + 8)) {
                    if (!item.handle.havePiece(piece)) {
                        item.handle.setPieceDeadline(piece, 2000 + (piece - last) * 250)
                    }
                }
            }
            if (System.currentTimeMillis() > deadline) throw Failure("stalled")
            if (synchronized(this) { playing[id] } == null) throw Failure("stopped")
            Thread.sleep(150)
        }
    }

    private fun stop(id: Int) {
        val item: Playing?
        val idle: SessionManager?
        synchronized(this) {
            item = playing.remove(id)
            idle = if (playing.isEmpty()) session else null
            if (idle != null) session = null
        }
        val owner = idle ?: session
        if (item != null && item.handle.isValid) {
            owner?.remove(item.handle, SessionHandle.DELETE_FILES)
        }
        if (idle != null) {
            Thread.sleep(500)
            idle.stop()
            folder().deleteRecursively()
        }
    }
}
