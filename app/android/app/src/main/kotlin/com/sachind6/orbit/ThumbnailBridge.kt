package com.sachind6.orbit

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.IOException
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadFactory
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.roundToInt

/// Native side of media thumbnails: one video frame or embedded audio
/// artwork pulled over Orbit's loopback stream, or a downsampled image
/// thumbnail from app-internal storage or bounded bytes, returned as JPEG.
class ThumbnailBridge(
    context: Context,
    messenger: BinaryMessenger,
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, CHANNEL_NAME)
    @Volatile
    private var disposed = false
    private val executor = ThreadPoolExecutor(
        MAX_WORKERS,
        MAX_WORKERS,
        30L,
        TimeUnit.SECONDS,
        ArrayBlockingQueue(MAX_QUEUE),
        ThreadFactory { runnable ->
            Thread(runnable, "orbit-thumbnail").apply { isDaemon = true }
        },
    )

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "videoThumbnail" -> handleExtract(call, result, video = true)
                "audioArtwork" -> handleExtract(call, result, video = false)
                "imageThumbnail" -> handleImageThumbnail(call, result)
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        disposed = true
        channel.setMethodCallHandler(null)
        executor.shutdownNow()
    }

    private fun handleExtract(
        call: MethodCall,
        result: MethodChannel.Result,
        video: Boolean,
    ) {
        if (disposed) {
            result.success(null)
            return
        }
        val url = validateUrl(call.argument<String>("url"))
        if (url == null) {
            result.error(
                "bad_url",
                "Thumbnail source must be a loopback stream URL.",
                null,
            )
            return
        }
        runTask(result) {
            if (video) extractVideo(url) else extractArtwork(url)
        }
    }

    private fun handleImageThumbnail(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        if (disposed) {
            result.success(null)
            return
        }
        val rawPath = call.argument<String>("path")
        if (rawPath != null) {
            val file = canonicalAllowedFile(rawPath)
            if (file == null) {
                result.error(
                    "bad_path",
                    "Image path must be inside app storage.",
                    null,
                )
                return
            }
            runTask(result) { extractImageFromFile(file) }
            return
        }
        val bytes = call.argument<ByteArray>("bytes")
        if (bytes == null) {
            result.error(
                "bad_args",
                "Image thumbnail requires a path or bytes.",
                null,
            )
            return
        }
        if (bytes.isEmpty() || bytes.size > MAX_IMAGE_BYTES) {
            result.error(
                "bad_bytes",
                "Image bytes must be between 1 byte and 16 MiB.",
                null,
            )
            return
        }
        runTask(result) { extractImageFromBytes(bytes) }
    }

    private fun runTask(
        result: MethodChannel.Result,
        work: () -> Map<String, Any>?,
    ) {
        val completed = AtomicBoolean(false)
        val timeout = Runnable {
            if (completed.compareAndSet(false, true)) {
                result.success(null)
            }
        }
        mainHandler.postDelayed(timeout, TIMEOUT_MS)
        try {
            executor.execute {
                var payload: Map<String, Any>? = null
                try {
                    payload = work()
                } catch (_: Exception) {
                    payload = null
                } catch (_: OutOfMemoryError) {
                    payload = null
                } finally {
                    mainHandler.post {
                        mainHandler.removeCallbacks(timeout)
                        if (completed.compareAndSet(false, true)) {
                            result.success(payload)
                        }
                    }
                }
            }
        } catch (_: RejectedExecutionException) {
            mainHandler.removeCallbacks(timeout)
            if (completed.compareAndSet(false, true)) {
                result.success(null)
            }
        }
    }

    private fun canonicalAllowedFile(rawPath: String?): File? {
        if (rawPath.isNullOrBlank()) return null
        return try {
            val candidate = File(rawPath).canonicalFile
            if (isInside(candidate, appContext.filesDir) ||
                isInside(candidate, appContext.cacheDir)
            ) {
                candidate
            } else {
                null
            }
        } catch (_: IOException) {
            null
        } catch (_: SecurityException) {
            null
        }
    }

    private fun isInside(file: File, root: File): Boolean {
        val canonicalRoot = try {
            root.canonicalFile
        } catch (_: IOException) {
            return false
        }
        return file.path.startsWith(canonicalRoot.path + File.separator)
    }

    private fun validateUrl(raw: String?): String? {
        if (raw.isNullOrBlank() || raw.length > MAX_URL_LENGTH) return null
        for (char in raw) {
            if (char.code <= 0x20 || char.code == 0x7f) return null
        }
        val uri = try {
            Uri.parse(raw)
        } catch (_: Exception) {
            return null
        }
        val scheme = uri.scheme?.lowercase() ?: return null
        if (scheme != "http" && scheme != "https") return null
        if (!uri.userInfo.isNullOrEmpty()) return null
        val host = uri.host?.lowercase() ?: return null
        val normalized = host.removePrefix("[").removeSuffix("]")
        return if (normalized in ALLOWED_HOSTS) raw else null
    }

    private fun extractVideo(url: String): Map<String, Any>? {
        val retriever = MediaMetadataRetriever()
        var source: Bitmap? = null
        try {
            retriever.setDataSource(url, emptyMap<String, String>())
            val durationMs = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_DURATION,
            )?.toLongOrNull() ?: 0L
            val targetUs = targetPositionUs(durationMs)
            var frame = if (targetUs > 0L) {
                retriever.getFrameAtTime(
                    targetUs,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                )
            } else {
                null
            }
            if (frame == null) {
                frame = retriever.getFrameAtTime(
                    0L,
                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                )
            }
            if (frame == null) {
                frame = retriever.getFrameAtTime()
            }
            source = frame
            if (frame == null) return null
            val scaled = scaleBitmap(frame)
            try {
                return encodeThumbnail(scaled)
            } finally {
                if (scaled !== frame && !scaled.isRecycled) scaled.recycle()
            }
        } catch (_: Exception) {
            return null
        } catch (_: OutOfMemoryError) {
            return null
        } finally {
            source?.let { bitmap ->
                if (!bitmap.isRecycled) bitmap.recycle()
            }
            try {
                retriever.release()
            } catch (_: Exception) {
                // Some codec error paths release the retriever already.
            }
        }
    }

    private fun targetPositionUs(durationMs: Long): Long {
        if (durationMs <= 0L) return 0L
        val tenPercent = durationMs / 10
        val targetMs = minOf(
            1000L,
            if (tenPercent > 0L) tenPercent else 1L,
        )
        val clamped = targetMs.coerceAtMost(max(0L, durationMs - 1L))
        return clamped * 1000L
    }

    private fun extractArtwork(url: String): Map<String, Any>? {
        val retriever = MediaMetadataRetriever()
        var source: Bitmap? = null
        try {
            retriever.setDataSource(url, emptyMap<String, String>())
            val artwork = retriever.embeddedPicture ?: return null
            if (artwork.isEmpty() || artwork.size > MAX_ARTWORK_BYTES) return null
            val decoded = decodeBoundedBitmap(artwork) ?: return null
            source = decoded
            val scaled = scaleBitmap(decoded)
            try {
                return encodeThumbnail(scaled)
            } finally {
                if (scaled !== decoded && !scaled.isRecycled) scaled.recycle()
            }
        } catch (_: Exception) {
            return null
        } catch (_: OutOfMemoryError) {
            return null
        } finally {
            source?.let { bitmap ->
                if (!bitmap.isRecycled) bitmap.recycle()
            }
            try {
                retriever.release()
            } catch (_: Exception) {
                // Some codec error paths release the retriever already.
            }
        }
    }

    private fun extractImageFromFile(file: File): Map<String, Any>? {
        if (!file.isFile) return null
        val size = file.length()
        if (size <= 0L || size > MAX_IMAGE_BYTES.toLong()) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        val sample = computeSampleSize(bounds, MAX_IMAGE_DIMENSION) ?: return null
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = BitmapFactory.decodeFile(file.path, options) ?: return null
        val orientation = try {
            ExifInterface(file.path).getAttributeInt(
                ExifInterface.TAG_ORIENTATION,
                ExifInterface.ORIENTATION_NORMAL,
            )
        } catch (_: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }
        return finishImageThumbnail(decoded, orientation)
    }

    private fun extractImageFromBytes(bytes: ByteArray): Map<String, Any>? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val sample = computeSampleSize(bounds, MAX_IMAGE_DIMENSION) ?: return null
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        val decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
            ?: return null
        val orientation = try {
            ByteArrayInputStream(bytes).use { stream ->
                ExifInterface(stream).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL,
                )
            }
        } catch (_: Exception) {
            ExifInterface.ORIENTATION_NORMAL
        }
        return finishImageThumbnail(decoded, orientation)
    }

    private fun finishImageThumbnail(
        decoded: Bitmap,
        orientation: Int,
    ): Map<String, Any>? {
        var oriented = decoded
        try {
            oriented = applyExifOrientation(decoded, orientation)
            val scaled = scaleBitmap(oriented)
            try {
                return encodeThumbnail(scaled)
            } finally {
                if (scaled !== oriented && !scaled.isRecycled) scaled.recycle()
            }
        } finally {
            if (oriented !== decoded && !oriented.isRecycled) oriented.recycle()
            if (!decoded.isRecycled) decoded.recycle()
        }
    }

    private fun applyExifOrientation(bitmap: Bitmap, orientation: Int): Bitmap {
        val matrix = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> matrix.setScale(-1f, 1f)
            ExifInterface.ORIENTATION_ROTATE_180 -> matrix.setRotate(180f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> matrix.setScale(1f, -1f)
            ExifInterface.ORIENTATION_TRANSPOSE -> {
                matrix.setRotate(90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_90 -> matrix.setRotate(90f)
            ExifInterface.ORIENTATION_TRANSVERSE -> {
                matrix.setRotate(-90f)
                matrix.postScale(-1f, 1f)
            }
            ExifInterface.ORIENTATION_ROTATE_270 -> matrix.setRotate(-90f)
            else -> return bitmap
        }
        return try {
            Bitmap.createBitmap(bitmap, 0, 0, bitmap.width, bitmap.height, matrix, true)
        } catch (_: OutOfMemoryError) {
            bitmap
        } catch (_: IllegalArgumentException) {
            bitmap
        }
    }

    private fun computeSampleSize(
        bounds: BitmapFactory.Options,
        maxSourceDimension: Int,
    ): Int? {
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        if (bounds.outWidth > maxSourceDimension ||
            bounds.outHeight > maxSourceDimension
        ) {
            return null
        }
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / sample >
            MAX_DECODE_DIMENSION
        ) {
            sample *= 2
        }
        return sample
    }

    private fun decodeBoundedBitmap(bytes: ByteArray): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, bounds)
        val sample = computeSampleSize(bounds, MAX_ARTWORK_DIMENSION) ?: return null
        val options = BitmapFactory.Options().apply { inSampleSize = sample }
        return BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
    }

    private fun scaleBitmap(bitmap: Bitmap): Bitmap {
        val width = bitmap.width
        val height = bitmap.height
        if (width <= 0 || height <= 0) return bitmap
        val longest = max(width, height)
        if (longest <= MAX_DIMENSION) return bitmap
        val scale = MAX_DIMENSION.toDouble() / longest.toDouble()
        val targetWidth = max(1, (width * scale).roundToInt())
        val targetHeight = max(1, (height * scale).roundToInt())
        return Bitmap.createScaledBitmap(bitmap, targetWidth, targetHeight, true)
    }

    private fun encodeThumbnail(bitmap: Bitmap): Map<String, Any>? {
        val width = bitmap.width
        val height = bitmap.height
        if (width <= 0 || height <= 0) return null
        val stream = ByteArrayOutputStream()
        if (!bitmap.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, stream)) {
            return null
        }
        val jpeg = stream.toByteArray()
        if (jpeg.isEmpty() || jpeg.size > MAX_JPEG_BYTES) return null
        val color = averageColor(bitmap) ?: return null
        return mapOf(
            "jpeg" to jpeg,
            "color" to intArrayOf(color[0], color[1], color[2]),
        )
    }

    private fun averageColor(bitmap: Bitmap): IntArray? {
        val width = bitmap.width
        val height = bitmap.height
        val total = width * height
        if (width <= 0 || height <= 0 || total <= 0) return null
        val pixels = IntArray(total)
        bitmap.getPixels(pixels, 0, width, 0, 0, width, height)
        var red = 0L
        var green = 0L
        var blue = 0L
        var count = 0
        var index = 0
        while (index < total) {
            val pixel = pixels[index]
            red += (pixel shr 16) and 0xff
            green += (pixel shr 8) and 0xff
            blue += pixel and 0xff
            count++
            index += 16
        }
        if (count == 0) return null
        return intArrayOf(
            (red / count).toInt(),
            (green / count).toInt(),
            (blue / count).toInt(),
        )
    }

    companion object {
        private const val CHANNEL_NAME = "orbit/thumbnails"
        private const val MAX_URL_LENGTH = 2048
        private const val TIMEOUT_MS = 8000L
        private const val MAX_WORKERS = 3
        private const val MAX_QUEUE = 32
        private const val MAX_DIMENSION = 256
        private const val JPEG_QUALITY = 75
        private const val MAX_JPEG_BYTES = 512 * 1024
        private const val MAX_ARTWORK_BYTES = 4 * 1024 * 1024
        private const val MAX_ARTWORK_DIMENSION = 8192
        private const val MAX_IMAGE_BYTES = 16 * 1024 * 1024
        private const val MAX_IMAGE_DIMENSION = 16384
        private const val MAX_DECODE_DIMENSION = 512
        private val ALLOWED_HOSTS = setOf("127.0.0.1", "localhost", "::1")
    }
}
