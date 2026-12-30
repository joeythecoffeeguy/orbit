package com.sachind6.orbit

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.webkit.MimeTypeMap
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.nio.file.Files
import java.util.Collections
import java.util.UUID
import java.util.WeakHashMap
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var pickerBridge: DocumentPickerBridge? = null
    private var updateBridge: UpdateBridge? = null
    private var appLockBridge: AppLockBridge? = null
    private var brightnessBridge: ScreenBrightnessBridge? = null
    private var thumbnailBridge: ThumbnailBridge? = null
    private var media3Bridge: OrbitMedia3Bridge? = null
    private var musicBridge: OrbitMusicBridge? = null
    private var ytMusicChannel: MethodChannel? = null
    private var ytMusicResult: MethodChannel.Result? = null
    private var outboundChannel: MethodChannel? = null
    private var dynamicColorChannel: MethodChannel? = null
    private var shareChannelReady = false
    private val pendingShares = mutableListOf<Map<String, String>>()
    private val handledIntents: MutableSet<Intent> =
        Collections.newSetFromMap(WeakHashMap<Intent, Boolean>())
    private val mainHandler = Handler(Looper.getMainLooper())
    private val shareExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "orbit-share-inbox").apply { isDaemon = true }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        submitBackground { cleanupStaleCache() }
        handleShareIntent(intent)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val cache = FlutterEngineCache.getInstance()
        val cached = cache.get(ENGINE_ID)
        if (cached != null) return cached
        val engine = FlutterEngine(context.applicationContext)
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault(),
        )
        cache.put(ENGINE_ID, engine)
        return engine
    }

    // Keep the Dart isolate and transfer queue alive when the activity is
    // finished or swiped away. The foreground service keeps the process
    // alive while uploads run; the same cached engine is reattached on reopen.
    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleShareIntent(intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (pickerBridge?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        if (appLockBridge?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        if (requestCode == YtMusicLoginActivity.REQUEST_CODE) {
            val cookie = data?.getStringExtra(YtMusicLoginActivity.EXTRA_COOKIE)
            ytMusicResult?.success(if (resultCode == RESULT_OK) cookie else null)
            ytMusicResult = null
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onResume() {
        super.onResume()
        appLockBridge?.onResume()
    }

    override fun onDestroy() {
        media3Bridge?.dispose()
        media3Bridge = null
        musicBridge?.dispose()
        musicBridge = null
        pickerBridge?.dispose()
        pickerBridge = null
        updateBridge?.dispose()
        updateBridge = null
        appLockBridge?.dispose()
        appLockBridge = null
        brightnessBridge?.dispose()
        brightnessBridge = null
        thumbnailBridge?.dispose()
        thumbnailBridge = null
        outboundChannel?.setMethodCallHandler(null)
        outboundChannel = null
        dynamicColorChannel?.setMethodCallHandler(null)
        dynamicColorChannel = null
        shareExecutor.shutdownNow()
        super.onDestroy()
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        media3Bridge?.onUserLeaveHint()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration?,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        media3Bridge?.onPictureInPictureModeChanged(isInPictureInPictureMode)
    }

    /// Posts a plain notification that opens the app. False when the user
    /// has notifications turned off.
    private fun showNotice(id: Int, channelName: String, title: String, text: String): Boolean {
        val manager = NotificationManagerCompat.from(this)
        if (!manager.areNotificationsEnabled()) return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                getSystemService(NotificationManager::class.java).createNotificationChannel(
                    NotificationChannel(
                        "orbit_notices",
                        channelName,
                        NotificationManager.IMPORTANCE_DEFAULT,
                    ),
                )
            }
            val open = PendingIntent.getActivity(
                this,
                0,
                packageManager.getLaunchIntentForPackage(packageName),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val notice = NotificationCompat.Builder(this, "orbit_notices")
                .setSmallIcon(R.drawable.ic_stat_orbit)
                .setContentTitle(title)
                .setContentText(text)
                .setStyle(NotificationCompat.BigTextStyle().bigText(text))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build()
            manager.notify(id, notice)
            true
        } catch (_: SecurityException) {
            false
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        pickerBridge?.dispose()
        pickerBridge = DocumentPickerBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        updateBridge?.dispose()
        updateBridge = UpdateBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        appLockBridge?.dispose()
        appLockBridge = AppLockBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        brightnessBridge?.dispose()
        brightnessBridge = ScreenBrightnessBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        thumbnailBridge?.dispose()
        thumbnailBridge = ThumbnailBridge(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        media3Bridge?.dispose()
        media3Bridge = OrbitMedia3Bridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
            flutterEngine.renderer,
        )
        musicBridge?.dispose()
        musicBridge = OrbitMusicBridge(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        ytMusicChannel?.setMethodCallHandler(null)
        val ytMusic = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "orbit/ytmusic",
        )
        ytMusicChannel = ytMusic
        ytMusic.setMethodCallHandler { call, result ->
            if (call.method == "signIn") {
                // One sign-in at a time; an earlier one is answered as cancelled.
                ytMusicResult?.success(null)
                ytMusicResult = result
                @Suppress("DEPRECATION")
                startActivityForResult(
                    Intent(this, YtMusicLoginActivity::class.java),
                    YtMusicLoginActivity.REQUEST_CODE,
                )
            } else {
                result.notImplemented()
            }
        }
        outboundChannel?.setMethodCallHandler(null)
        val outbound = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            OUTBOUND_CHANNEL_NAME,
        )
        outboundChannel = outbound
        outbound.setMethodCallHandler { call, result ->
            when (call.method) {
                "shareFiles" -> shareFilesOut(call, result)
                "openFile" -> openFileOut(call, result)
                "cleanupShared" -> result.success(cleanupSharedOut())
                else -> result.notImplemented()
            }
        }
        val torrents = TorrentEngine(applicationContext)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "orbit/torrent",
        ).setMethodCallHandler { call, result -> torrents.handle(call, result) }
        val shares = SmbBridge()
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "orbit/smb",
        ).setMethodCallHandler { call, result -> shares.handle(call, result) }
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "orbit/notify",
        ).setMethodCallHandler { call, result ->
            if (call.method == "show") {
                result.success(
                    showNotice(
                        call.argument<Int>("id") ?: 0,
                        call.argument<String>("channel") ?: "Orbit",
                        call.argument<String>("title") ?: "",
                        call.argument<String>("text") ?: "",
                    ),
                )
            } else {
                result.notImplemented()
            }
        }
        dynamicColorChannel?.setMethodCallHandler(null)
        val dynamicColor = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DYNAMIC_COLOR_CHANNEL_NAME,
        )
        dynamicColorChannel = dynamicColor
        dynamicColor.setMethodCallHandler { call, result ->
            if (call.method == "getSeedColor") {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val color = try {
                        getColor(android.R.color.system_accent1_500)
                    } catch (_: Exception) {
                        null
                    }
                    result.success(color)
                } else {
                    result.success(null)
                }
            } else {
                result.notImplemented()
            }
        }
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        )
        shareChannel = channel
        channel.setMethodCallHandler { call, result ->
            if (call.method == "getPendingShares") {
                shareChannelReady = true
                val drained = pendingShares.toList()
                pendingShares.clear()
                result.success(drained)
            } else if (call.method == "openUrl") {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.success(false)
                } else {
                    result.success(openAllowlistedUrl(url))
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun openAllowlistedUrl(url: String): Boolean {
        val uri = try {
            Uri.parse(url)
        } catch (_: Exception) {
            return false
        }
        if (!uri.scheme.equals("https", ignoreCase = true)) return false
        val host = uri.host?.lowercase() ?: return false
        if (host !in ALLOWED_OPEN_URL_HOSTS) return false
        return try {
            startActivity(Intent(Intent.ACTION_VIEW, uri))
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun shareFilesOut(call: MethodCall, result: MethodChannel.Result) {
        val paths = call.argument<List<*>>("paths")
        if (paths == null || paths.isEmpty() || paths.size > MAX_SHARE_FILES) {
            result.error("bad_args", "Share needs 1 to 50 files.", null)
            return
        }
        val rawMimes = call.argument<List<*>>("mimeTypes")
        if (rawMimes != null && rawMimes.size != paths.size) {
            result.error("bad_args", "MIME types must match the file list.", null)
            return
        }
        val files = ArrayList<File>(paths.size)
        val mimes = ArrayList<String>(paths.size)
        for ((index, rawPath) in paths.withIndex()) {
            val file = resolveOutboundFile(rawPath as? String)
            if (file == null) {
                result.error("bad_path", "Share path is outside app temp storage.", null)
                return
            }
            val rawMime = rawMimes?.getOrNull(index)
            if (rawMime != null && rawMime !is String) {
                result.error("bad_args", "MIME types must be strings.", null)
                return
            }
            files.add(file)
            mimes.add(resolveMimeType(file, rawMime as? String))
        }
        val uris = try {
            files.map { file ->
                FileProvider.getUriForFile(
                    applicationContext,
                    "${applicationContext.packageName}.outbound",
                    file,
                )
            }
        } catch (_: IllegalArgumentException) {
            result.error("bad_path", "Share path is outside app temp storage.", null)
            return
        } catch (_: Exception) {
            result.error("share_failed", "Could not prepare files to share.", null)
            return
        }
        val intent = if (uris.size == 1) {
            Intent(Intent.ACTION_SEND).apply {
                type = mimes[0]
                putExtra(Intent.EXTRA_STREAM, uris[0])
            }
        } else {
            Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                type = "*/*"
                putParcelableArrayListExtra(Intent.EXTRA_STREAM, ArrayList(uris))
            }
        }
        val clip = ClipData.newUri(contentResolver, "Orbit file", uris[0])
        for (index in 1 until uris.size) {
            clip.addItem(ClipData.Item(uris[index]))
        }
        intent.clipData = clip
        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        val title = call.argument<String>("title")?.trim()?.takeIf { it.isNotEmpty() }
            ?: "Share"
        val chooser = Intent.createChooser(intent, title).apply {
            clipData = clip
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        try {
            startOutboundIntent(chooser)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.error("no_handler", "No app can receive these files.", null)
        } catch (_: Exception) {
            result.error("share_failed", "Could not open the share sheet.", null)
        }
    }

    private fun openFileOut(call: MethodCall, result: MethodChannel.Result) {
        val file = resolveOutboundFile(call.argument<String>("path"))
        if (file == null) {
            result.error("bad_path", "Open path is outside app temp storage.", null)
            return
        }
        try {
            val uri = FileProvider.getUriForFile(
                applicationContext,
                "${applicationContext.packageName}.outbound",
                file,
            )
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, resolveMimeType(file, null))
                clipData = ClipData.newUri(contentResolver, "Orbit file", uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startOutboundIntent(intent)
            result.success(true)
        } catch (_: ActivityNotFoundException) {
            result.error("no_handler", "No app can open this file.", null)
        } catch (_: IllegalArgumentException) {
            result.error("bad_path", "Open path is outside app temp storage.", null)
        } catch (_: Exception) {
            result.error("open_failed", "Could not open the file.", null)
        }
    }

    private fun cleanupSharedOut(): Boolean {
        return try {
            val root = outboundTempRoot() ?: return false
            clearDirectoryNoFollow(root)
        } catch (_: Exception) {
            false
        }
    }

    private fun isSymbolicLink(file: File): Boolean {
        return try {
            Files.isSymbolicLink(file.toPath())
        } catch (_: Exception) {
            false
        }
    }

    private fun clearDirectoryNoFollow(dir: File): Boolean {
        if (!dir.exists() || isSymbolicLink(dir)) return true
        val rootCanonical = try {
            dir.canonicalFile.path
        } catch (_: IOException) {
            return false
        }
        val children = dir.listFiles() ?: return true
        var allDeleted = true
        for (child in children) {
            if (!deleteEntryNoFollow(child, rootCanonical)) {
                allDeleted = false
            }
        }
        return allDeleted
    }

    private fun deleteEntryNoFollow(entry: File, rootCanonical: String): Boolean {
        return try {
            if (isSymbolicLink(entry)) {
                return entry.delete()
            }
            val canonical = entry.canonicalFile
            if (!canonical.path.startsWith(rootCanonical + File.separator)) {
                return true
            }
            if (canonical.isDirectory) {
                var ok = true
                val children = canonical.listFiles() ?: emptyArray()
                for (child in children) {
                    if (!deleteEntryNoFollow(child, rootCanonical)) {
                        ok = false
                    }
                }
                if (!canonical.delete()) ok = false
                ok
            } else {
                canonical.delete()
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun clearStaleEntriesNoFollow(dir: File, cutoff: Long) {
        if (!dir.exists() || isSymbolicLink(dir)) return
        val rootCanonical = try {
            dir.canonicalFile.path
        } catch (_: IOException) {
            return
        }
        val children = dir.listFiles() ?: return
        for (child in children) {
            if (isSymbolicLink(child)) {
                child.delete()
                continue
            }
            if (child.lastModified() < cutoff) {
                deleteEntryNoFollow(child, rootCanonical)
            }
        }
    }

    private fun submitBackground(task: () -> Unit) {
        if (shareExecutor.isShutdown) return
        try {
            shareExecutor.execute(task)
        } catch (_: RejectedExecutionException) {
            // Activity is shutting down.
        }
    }

    private fun resolveOutboundFile(path: String?): File? {
        if (path.isNullOrBlank()) return null
        return try {
            val root = outboundTempRoot() ?: return null
            val canonical = File(path).canonicalFile
            if (!canonical.path.startsWith(root.path + File.separator)) return null
            if (!canonical.isFile) return null
            canonical
        } catch (_: IOException) {
            null
        } catch (_: SecurityException) {
            null
        }
    }

    private fun outboundTempRoot(): File? {
        return try {
            File(filesDir, ORBIT_TMP_DIR).canonicalFile
        } catch (_: IOException) {
            null
        } catch (_: SecurityException) {
            null
        }
    }

    private fun resolveMimeType(file: File, supplied: String?): String {
        val explicit = supplied?.trim()
        if (!explicit.isNullOrEmpty() && MIME_PATTERN.matches(explicit)) {
            return explicit
        }
        val name = file.name
        val dot = name.lastIndexOf('.')
        if (dot >= 0 && dot < name.length - 1) {
            val extension = name.substring(dot + 1).lowercase()
            MimeTypeMap.getSingleton().getMimeTypeFromExtension(extension)?.let {
                return it
            }
        }
        return DEFAULT_MIME_TYPE
    }

    private fun startOutboundIntent(intent: Intent) {
        if (!isFinishing && !isDestroyed) {
            startActivity(intent)
        } else {
            applicationContext.startActivity(
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }

    private fun cleanupStaleCache() {
        try {
            val cutoff = System.currentTimeMillis() - STALE_CACHE_MILLIS
            for (name in IMMEDIATE_SWEEP_CACHE_DIRS) {
                clearDirectoryNoFollow(File(cacheDir, name))
            }
            for (name in STALE_CACHE_DIRS) {
                clearStaleEntriesNoFollow(File(cacheDir, name), cutoff)
            }
            // Legacy PDF previews were written directly into the cache dir.
            val rootFiles = cacheDir.listFiles() ?: return
            for (file in rootFiles) {
                if (file.name.endsWith(".pdf", ignoreCase = true) &&
                    (isSymbolicLink(file) ||
                        (file.isFile && file.lastModified() < cutoff))
                ) {
                    file.delete()
                }
            }
        } catch (_: Exception) {
            // Cache cleanup is best effort and must never block startup.
        }
    }

    private fun handleShareIntent(intent: Intent?) {
        if (intent == null) return
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return
        }
        if (!handledIntents.add(intent)) return
        val uris = streamUris(intent).take(MAX_SHARE_IN_FILES)
        if (uris.isEmpty()) return
        submitBackground {
            val payload = copySharedFiles(uris)
            mainHandler.post { deliver(payload) }
        }
    }

    private fun deliver(payload: List<Map<String, String>>) {
        if (payload.isEmpty()) return
        val channel = shareChannel
        if (channel == null || !shareChannelReady) {
            pendingShares.addAll(payload)
            return
        }
        channel.invokeMethod(
            "onSharedFiles",
            payload,
            object : MethodChannel.Result {
                override fun success(result: Any?) = Unit

                override fun error(
                    errorCode: String,
                    errorMessage: String?,
                    errorDetails: Any?,
                ) {
                    pendingShares.addAll(payload)
                }

                override fun notImplemented() {
                    pendingShares.addAll(payload)
                }
            },
        )
    }

    private fun streamUris(intent: Intent): List<Uri> {
        return when (intent.action) {
            Intent.ACTION_SEND -> listOfNotNull(singleStreamUri(intent))
            Intent.ACTION_SEND_MULTIPLE -> multipleStreamUris(intent)
            else -> emptyList()
        }
    }

    private fun singleStreamUri(intent: Intent): Uri? {
        return if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        }
    }

    private fun multipleStreamUris(intent: Intent): List<Uri> {
        val uris: ArrayList<Uri>? = if (Build.VERSION.SDK_INT >= 33) {
            intent.getParcelableArrayListExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            intent.getParcelableArrayListExtra<Uri>(Intent.EXTRA_STREAM)
        }
        return uris?.toList() ?: emptyList()
    }

    private fun isAllowedIncomingShareUri(uri: Uri): Boolean {
        if (!uri.scheme.equals(ContentResolver.SCHEME_CONTENT, ignoreCase = true)) {
            return false
        }
        val pkg = applicationContext.packageName.lowercase()
        val forbidden = setOf("$pkg.outbound", "$pkg.updates")
        val authority = uri.authority?.lowercase() ?: return false
        if (authority in forbidden) return false
        val host = uri.host?.lowercase()
        if (host != null && host in forbidden) return false
        return true
    }

    private fun copySharedFiles(uris: List<Uri>): List<Map<String, String>> {
        val dir = File(cacheDir, "shared")
        if (!dir.exists()) dir.mkdirs()
        var acceptedBytes = 0L
        val results = mutableListOf<Map<String, String>>()
        for (uri in uris) {
            if (!isAllowedIncomingShareUri(uri)) {
                continue
            }
            val (displayName, knownSize) = queryMetadata(uri)
            if (knownSize != null && knownSize >= 0 &&
                knownSize > MAX_TOTAL_BYTES - acceptedBytes
            ) {
                continue
            }
            val name = displayNameFor(displayName, uri)
            val dest = File(dir, "${UUID.randomUUID()}-${sanitize(name)}")
            var copied = 0L
            var failed = false
            try {
                val input = contentResolver.openInputStream(uri)
                if (input == null) {
                    failed = true
                } else {
                    input.use { stream ->
                        FileOutputStream(dest).use { out ->
                            val buffer = ByteArray(64 * 1024)
                            while (true) {
                                val read = stream.read(buffer)
                                if (read < 0) break
                                if (read > MAX_TOTAL_BYTES - acceptedBytes - copied) {
                                    failed = true
                                    break
                                }
                                out.write(buffer, 0, read)
                                copied += read
                            }
                        }
                    }
                }
            } catch (e: Exception) {
                failed = true
            }
            if (failed || !dest.exists()) {
                dest.delete()
                continue
            }
            acceptedBytes += copied
            results.add(mapOf("path" to dest.absolutePath, "name" to name))
        }
        return results
    }

    private fun queryMetadata(uri: Uri): Pair<String?, Long?> {
        var name: String? = null
        var size: Long? = null
        try {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (nameIndex >= 0 && !cursor.isNull(nameIndex)) {
                        name = cursor.getString(nameIndex)
                    }
                    val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                    if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                        size = cursor.getLong(sizeIndex)
                    }
                }
            }
        } catch (e: Exception) {
            // Fall back to the uri name and the copy-time byte guard.
        }
        return Pair(name, size)
    }

    private fun displayNameFor(displayName: String?, uri: Uri): String {
        val candidate = displayName?.trim()?.takeIf { it.isNotEmpty() }
            ?: uri.lastPathSegment?.trim()?.takeIf { it.isNotEmpty() }
            ?: "shared-file"
        return candidate.replace('\\', '/').substringAfterLast('/').ifBlank {
            "shared-file"
        }
    }

    private fun sanitize(name: String): String {
        val cleaned = name.map { char ->
            if (char == '/' || char == '\\' || char.code < 0x20) '_' else char
        }.joinToString("")
        val trimmed = cleaned.trim().trim('.', ' ')
        return (trimmed.ifBlank { "shared-file" }).take(120)
    }

    companion object {
        private const val CHANNEL_NAME = "orbit/share_inbox"
        private const val OUTBOUND_CHANNEL_NAME = "orbit/share_out"
        private const val DYNAMIC_COLOR_CHANNEL_NAME = "orbit/dynamic_color"
        private const val ENGINE_ID = "orbit-main-engine"
        private const val ORBIT_TMP_DIR = "orbit-tmp"
        private const val MAX_SHARE_FILES = 50
        private const val MAX_SHARE_IN_FILES = 100
        private const val DEFAULT_MIME_TYPE = "application/octet-stream"
        private val MIME_PATTERN =
            Regex("^[A-Za-z0-9._+*-]+/[A-Za-z0-9._+*-]+\$")
        private val MAX_TOTAL_BYTES = 4L * 1024 * 1024 * 1024
        private const val STALE_CACHE_MILLIS = 24L * 60L * 60L * 1000L
        private val IMMEDIATE_SWEEP_CACHE_DIRS = listOf("orbit-ocr", "orbit-pdf")
        private val STALE_CACHE_DIRS = listOf("shared", "picked", "updates")
        private val ALLOWED_OPEN_URL_HOSTS = setOf(
            "my.telegram.org",
            "www.youtube.com",
            "simkl.com",
            "auth.trakt.tv",
            // Storage sign-in pages.
            "www.dropbox.com",
            "accounts.google.com",
            "login.microsoftonline.com",
            "www.microsoft.com",
            "microsoft.com",
        )
    }
}
