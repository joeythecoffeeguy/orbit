package com.sachind6.orbit

import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.ForwardingPlayer
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.HttpDataSource
import androidx.media3.datasource.ResolvingDataSource
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.DefaultMediaNotificationProvider
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

internal data class OrbitMusicRequest(
    val url: String,
    val title: String,
    val artist: String,
    val artUrl: String?,
)

/** Where the Flutter side and the service meet; both live in one process. */
internal object OrbitMusicHub {
    @Volatile
    var pending: OrbitMusicRequest? = null

    @Volatile
    var service: OrbitMusicService? = null

    @Volatile
    var listener: ((Map<String, Any?>) -> Unit)? = null

    fun emit(event: Map<String, Any?>) {
        listener?.invoke(event)
    }
}

/**
 * Plays songs for the Music library. The queue lives on the Flutter side:
 * this service plays one song, reports when it ends, and passes lock-screen
 * next and previous presses on, so the screen can be off the whole time.
 */
@OptIn(UnstableApi::class)
class OrbitMusicService : MediaSessionService() {
    private var player: ExoPlayer? = null
    private var mediaSession: MediaSession? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var ticker: Runnable? = null

    /** Shows next and previous, and hands them to the queue. */
    private class QueuePlayer(player: Player) : ForwardingPlayer(player) {
        override fun getAvailableCommands(): Player.Commands =
            super.getAvailableCommands().buildUpon()
                .add(Player.COMMAND_SEEK_TO_NEXT)
                .add(Player.COMMAND_SEEK_TO_NEXT_MEDIA_ITEM)
                .add(Player.COMMAND_SEEK_TO_PREVIOUS)
                .add(Player.COMMAND_SEEK_TO_PREVIOUS_MEDIA_ITEM)
                .build()

        override fun isCommandAvailable(command: Int): Boolean =
            availableCommands.contains(command)

        override fun hasNextMediaItem(): Boolean = true

        override fun hasPreviousMediaItem(): Boolean = true

        override fun seekToNext() = skip("next")

        override fun seekToNextMediaItem() = skip("next")

        override fun seekToPrevious() = skip("previous")

        override fun seekToPreviousMediaItem() = skip("previous")

        private fun skip(type: String) {
            OrbitMusicHub.emit(mapOf("type" to type))
        }
    }

    override fun onCreate() {
        super.onCreate()
        val attributes = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MUSIC)
            .build()
        val exo = ExoPlayer.Builder(this)
            .setMediaSourceFactory(
                DefaultMediaSourceFactory(
                    DefaultHttpDataSource.Factory()
                        .setConnectTimeoutMs(15_000)
                        .setReadTimeoutMs(120_000)
                        .setAllowCrossProtocolRedirects(false)
                        .let { http ->
                            // YouTube serves a stream only to the app that
                            // asked for it, named in the address.
                            ResolvingDataSource.Factory(http) { spec ->
                                val agent = youtubeUserAgent(spec.uri)
                                if (agent == null) {
                                    spec
                                } else {
                                    spec.withAdditionalHeaders(
                                        mapOf(
                                            "User-Agent" to agent,
                                            "Accept" to "*/*",
                                            "Accept-Encoding" to "identity",
                                        ),
                                    )
                                }
                            }
                        },
                ),
            )
            .setAudioAttributes(attributes, true)
            .setHandleAudioBecomingNoisy(true)
            // Keeps the processor awake while a song plays with the screen off.
            .setWakeMode(C.WAKE_MODE_LOCAL)
            .build()
        exo.addListener(object : Player.Listener {
            override fun onIsPlayingChanged(isPlaying: Boolean) = emitState()

            override fun onPlaybackStateChanged(playbackState: Int) {
                emitState()
                if (playbackState == Player.STATE_ENDED) {
                    OrbitMusicHub.emit(mapOf("type" to "ended"))
                }
            }

            override fun onPlayerError(error: PlaybackException) {
                val http = error.cause as? HttpDataSource.InvalidResponseCodeException
                val message = if (http != null) {
                    "Stream refused (${http.responseCode})"
                } else {
                    error.errorCodeName
                }
                OrbitMusicHub.emit(mapOf("type" to "error", "message" to message))
            }
        })
        player = exo

        val provider = DefaultMediaNotificationProvider.Builder(this)
            .setChannelId(CHANNEL_ID)
            .setChannelName(R.string.orbit_playback_channel_name)
            .build()
        provider.setSmallIcon(R.drawable.ic_stat_orbit)
        setMediaNotificationProvider(provider)

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
            ?: Intent(this, MainActivity::class.java)
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
        val session = MediaSession.Builder(this, QueuePlayer(exo))
            .setId(SESSION_ID)
            .setSessionActivity(
                PendingIntent.getActivity(this, 1, launchIntent, pendingFlags),
            )
            .build()
        mediaSession = session
        addSession(session)

        val tick = object : Runnable {
            override fun run() {
                if (player?.isPlaying == true) emitState()
                mainHandler.postDelayed(this, TICK_MS)
            }
        }
        ticker = tick
        mainHandler.postDelayed(tick, TICK_MS)
        OrbitMusicHub.service = this
    }

    override fun onGetSession(
        controllerInfo: MediaSession.ControllerInfo,
    ): MediaSession? = mediaSession

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        super.onStartCommand(intent, flags, startId)
        if (intent?.action == ACTION_PLAY) startPending()
        return START_NOT_STICKY
    }

    /** Plays the song the Flutter side asked for last. */
    fun startPending() {
        val exo = player ?: return
        val request = OrbitMusicHub.pending ?: return
        OrbitMusicHub.pending = null
        val metadata = MediaMetadata.Builder()
            .setTitle(request.title)
            .setArtist(request.artist.ifEmpty { null })
            .setArtworkUri(request.artUrl?.let(Uri::parse))
            .setIsBrowsable(false)
            .setIsPlayable(true)
            .build()
        val item = MediaItem.Builder()
            .setUri(request.url)
            .setMediaId(request.url)
            .setMediaMetadata(metadata)
            .build()
        exo.setMediaItem(item)
        exo.playWhenReady = true
        exo.prepare()
    }

    fun pause() {
        player?.pause()
    }

    fun resume() {
        val exo = player ?: return
        if (exo.playbackState == Player.STATE_IDLE) exo.prepare()
        exo.play()
    }

    fun seekTo(positionMs: Long) {
        player?.seekTo(positionMs.coerceAtLeast(0L))
    }

    private fun emitState() {
        val exo = player ?: return
        val duration = exo.duration
        OrbitMusicHub.emit(
            mapOf(
                "type" to "state",
                "playing" to exo.isPlaying,
                "buffering" to (
                    exo.playWhenReady &&
                        exo.playbackState == Player.STATE_BUFFERING
                    ),
                "positionMs" to exo.currentPosition.coerceAtLeast(0L),
                "durationMs" to if (duration == C.TIME_UNSET) 0L else duration,
            ),
        )
    }

    // The songs are served by the app itself, so nothing can play once the
    // app is swiped away.
    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }

    override fun onDestroy() {
        ticker?.let { mainHandler.removeCallbacks(it) }
        ticker = null
        if (OrbitMusicHub.service === this) OrbitMusicHub.service = null
        OrbitMusicHub.emit(mapOf("type" to "stopped"))
        mediaSession?.let { session ->
            removeSession(session)
            session.release()
        }
        mediaSession = null
        player?.release()
        player = null
        super.onDestroy()
    }

    companion object {
        /** The user agent YouTube expects for a stream address, by its `c=`. */
        fun youtubeUserAgent(uri: Uri): String? {
            val host = uri.host ?: return null
            if (!host.endsWith(".googlevideo.com")) return null
            val version = uri.getQueryParameter("cver")
            return when (uri.getQueryParameter("c")) {
                "VISIONOS" -> if (version == "1.06") {
                    "com.google.visionosyoutube/1.06 (RealityDevice14,1; U; " +
                        "CPU visionOS 27_2 like Mac OS X; en_US) gzip"
                } else {
                    "Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) " +
                        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
                }
                else -> "com.google.android.apps.youtube.vr.oculus/1.65.10 " +
                    "(Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip"
            }
        }

        const val ACTION_PLAY = "com.sachind6.orbit.action.PLAY_MUSIC"
        private const val CHANNEL_ID = "orbit_playback"
        private const val SESSION_ID = "orbit_music"
        private const val TICK_MS = 500L
    }
}

/** The `orbit/music` channel: commands in, playback events out. */
class OrbitMusicBridge(context: Context, messenger: BinaryMessenger) {
    private val appContext: Context = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, "orbit/music")

    init {
        channel.setMethodCallHandler(::onCall)
        OrbitMusicHub.listener = { event ->
            mainHandler.post { channel.invokeMethod("event", event) }
        }
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> result.success(play(call))
            "pause" -> {
                OrbitMusicHub.service?.pause()
                result.success(null)
            }
            "resume" -> {
                OrbitMusicHub.service?.resume()
                result.success(null)
            }
            "seek" -> {
                val position = call.argument<Number>("positionMs")?.toLong() ?: 0L
                OrbitMusicHub.service?.seekTo(position)
                result.success(null)
            }
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** A cover may come from the web, or from the app's own files. */
    private fun isOwnArt(url: String): Boolean {
        if (url.startsWith("https://")) return true
        val uri = Uri.parse(url)
        val path = uri.path
        if (uri.scheme != "file" || path == null) return false
        val own = appContext.filesDir.canonicalPath + File.separator
        return File(path).canonicalPath.startsWith(own)
    }

    private fun play(call: MethodCall): Boolean {
        val url = call.argument<String>("url") ?: return false
        // Only the app's own loopback server and YouTube's stream servers
        // may be played.
        val uri = Uri.parse(url)
        val host = uri.host ?: return false
        val own = host == "127.0.0.1" || host == "localhost"
        val youtube = uri.scheme == "https" && host.endsWith(".googlevideo.com")
        if (!own && !youtube) return false
        OrbitMusicHub.pending = OrbitMusicRequest(
            url = url,
            title = call.argument<String>("title") ?: "",
            artist = call.argument<String>("artist") ?: "",
            artUrl = call.argument<String>("artUrl")?.takeIf(::isOwnArt),
        )
        val running = OrbitMusicHub.service
        if (running != null) {
            running.startPending()
            return true
        }
        val intent = Intent(appContext, OrbitMusicService::class.java)
            .setAction(OrbitMusicService.ACTION_PLAY)
        return try {
            ContextCompat.startForegroundService(appContext, intent)
            true
        } catch (_: Exception) {
            OrbitMusicHub.pending = null
            false
        }
    }

    private fun stop() {
        OrbitMusicHub.pending = null
        try {
            appContext.stopService(Intent(appContext, OrbitMusicService::class.java))
        } catch (_: Exception) {
            // Already stopped.
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        OrbitMusicHub.listener = null
        stop()
    }
}
