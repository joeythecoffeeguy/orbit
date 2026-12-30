package com.sachind6.orbit

import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.IntentFilter
import android.graphics.drawable.Icon
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Rational
import android.view.WindowManager
import java.util.concurrent.atomic.AtomicLong
import androidx.annotation.OptIn
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.common.text.CueGroup
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink
import java.nio.ByteBuffer
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.ForwardingRenderer
import androidx.media3.exoplayer.Renderer
import androidx.media3.exoplayer.text.TextOutput
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.view.TextureRegistry
import kotlin.math.roundToInt

/**
 * Loopback requests can wait for the first decrypted chunk while the gateway
 * fetches the range from Telegram. Keep the player's read timeout above the
 * gateway's 60 second download timeout so slow remote ranges do not fail early.
 */
@OptIn(UnstableApi::class)
internal fun orbitStreamMediaSourceFactory(): DefaultMediaSourceFactory {
    val httpFactory = DefaultHttpDataSource.Factory()
        .setConnectTimeoutMs(15_000)
        .setReadTimeoutMs(120_000)
        .setAllowCrossProtocolRedirects(false)
    return DefaultMediaSourceFactory(httpFactory)
}

@OptIn(UnstableApi::class)
internal fun orbitStreamLoadControl(level: Int = 1): DefaultLoadControl {
    // How far ahead to load: little for slow or metered links, a lot to ride
    // out a patchy one.
    val (min, max) = when (level) {
        0 -> 8_000 to 20_000
        2 -> 30_000 to 120_000
        else -> 15_000 to 50_000
    }
    return DefaultLoadControl.Builder()
        .setBufferDurationsMs(min, max, 500, 1_500)
        .setPrioritizeTimeOverSizeThresholds(true)
        .build()
}

@OptIn(UnstableApi::class)
class OrbitMedia3Bridge(
    activity: Activity,
    messenger: BinaryMessenger,
    private val textureRegistry: TextureRegistry,
) {
    private val appContext: Context = activity.applicationContext
    @Volatile
    private var host: Activity? = activity
    private val mainHandler = Handler(Looper.getMainLooper())
    private val channel = MethodChannel(messenger, CHANNEL_NAME)

    private var disposed = false
    private var player: ExoPlayer? = null

    /// How much later than the picture subtitles show, in microseconds.
    private val subtitleDelayUs = AtomicLong(0)
    private val audioDelayUs = AtomicLong(0)
    private var surfaceProducer: TextureRegistry.SurfaceProducer? = null
    private var textureId: Long? = null
    private var currentUrl: String? = null
    private var lastError: String? = null
    private var pip = false

    /// Whether leaving the app while a video plays shrinks it to a window.
    private var autoPip = false
    private var pipReceiverOn = false
    private val pipReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != PIP_TOGGLE_ACTION) return
            val exo = player ?: return
            if (exo.isPlaying) exo.pause() else exo.play()
        }
    }
    private var audioTracks: List<Map<String, Any?>> = emptyList()
    private var subtitleTracks: List<Map<String, Any?>> = emptyList()
    private var selectedAudio: Map<String, Any?>? = null
    private var selectedText: Map<String, Any?>? = null
    private var surfaceWidth = 0
    private var surfaceHeight = 0
    private var emitScheduled = false
    private var tickerRunning = false
    private var keepScreenOn = false

    private val playerListener = object : Player.Listener {
        override fun onEvents(player: Player, events: Player.Events) {
            if (events.containsAny(
                    Player.EVENT_TRACKS_CHANGED,
                    Player.EVENT_TRACK_SELECTION_PARAMETERS_CHANGED,
                )
            ) {
                refreshTracks(player)
            }
            scheduleEmit()
        }

        override fun onPlayerError(error: PlaybackException) {
            lastError = formatPlayerError(error)
            scheduleEmit()
        }

        override fun onPlaybackStateChanged(playbackState: Int) {
            syncTicker()
            scheduleEmit()
        }

        override fun onIsPlayingChanged(isPlaying: Boolean) {
            syncPipParams()
            syncTicker()
            scheduleEmit()
        }

        override fun onVideoSizeChanged(videoSize: VideoSize) {
            updateSurfaceSize(videoSize)
            syncPipParams()
            scheduleEmit()
        }

        override fun onCues(cueGroup: CueGroup) {
            scheduleEmit()
        }

        override fun onPositionDiscontinuity(
            oldPosition: Player.PositionInfo,
            newPosition: Player.PositionInfo,
            reason: Int,
        ) {
            scheduleEmit()
        }
    }

    private val positionTicker = object : Runnable {
        override fun run() {
            if (disposed || !tickerRunning) return
            val current = player
            if (!shouldRunTicker(current)) {
                stopTicker()
                return
            }
            emitStateNow()
            if (tickerRunning) {
                mainHandler.postDelayed(this, POSITION_UPDATE_MS)
            }
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            onMain { handleCall(call, result) }
        }
        pip = currentPipFlag()
    }

    fun dispose() {
        if (Looper.myLooper() != Looper.getMainLooper()) {
            mainHandler.post { disposeOnMain() }
            return
        }
        disposeOnMain()
    }

    private fun disposeOnMain() {
        if (disposed) return
        disposed = true
        channel.setMethodCallHandler(null)
        applyKeepScreenOn(false)
        host = null
        releasePlayerInternal()
        mainHandler.removeCallbacksAndMessages(null)
        emitScheduled = false
    }

    /// The person pressed Home or switched apps. Android 12 and later shrink
    /// the video by themselves; older ones are asked to here.
    fun onUserLeaveHint() {
        if (disposed || !autoPip) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        ) {
            return
        }
        val activity = host ?: return
        val exo = player ?: return
        if (!exo.isPlaying || exo.videoSize.width <= 0) return
        try {
            activity.enterPictureInPictureMode(pipParams(false))
        } catch (_: Exception) {
            // The device has no small window; the video pauses as before.
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun pipParams(auto: Boolean): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(pipAspectRatio())
        val playing = player?.isPlaying == true
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_IMMUTABLE
            } else {
                0
            }
        val toggle = PendingIntent.getBroadcast(
            appContext,
            0,
            Intent(PIP_TOGGLE_ACTION).setPackage(appContext.packageName),
            flags,
        )
        val label = if (playing) "Pause" else "Play"
        builder.setActions(
            listOf(
                RemoteAction(
                    Icon.createWithResource(
                        appContext,
                        if (playing) {
                            android.R.drawable.ic_media_pause
                        } else {
                            android.R.drawable.ic_media_play
                        },
                    ),
                    label,
                    label,
                    toggle,
                ),
            ),
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(auto)
            builder.setSeamlessResizeEnabled(true)
        }
        return builder.build()
    }

    /// Keeps the small window's shape, button and auto-enter up to date.
    private fun syncPipParams() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || disposed) return
        val activity = host ?: return
        if (activity.isFinishing || activity.isDestroyed) return
        val exo = player
        val auto = autoPip && exo != null && exo.isPlaying &&
            exo.videoSize.width > 0
        try {
            if (exo != null && !pipReceiverOn) {
                ContextCompat.registerReceiver(
                    appContext,
                    pipReceiver,
                    IntentFilter(PIP_TOGGLE_ACTION),
                    ContextCompat.RECEIVER_NOT_EXPORTED,
                )
                pipReceiverOn = true
            }
            activity.setPictureInPictureParams(pipParams(auto))
        } catch (_: Exception) {
            // No small window on this device.
        }
    }

    private fun dropPip() {
        autoPip = false
        if (pipReceiverOn) {
            try {
                appContext.unregisterReceiver(pipReceiver)
            } catch (_: Exception) {
                // Already gone.
            }
            pipReceiverOn = false
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val activity = host ?: return
            try {
                activity.setPictureInPictureParams(
                    PictureInPictureParams.Builder()
                        .setAutoEnterEnabled(false)
                        .build(),
                )
            } catch (_: Exception) {
                // Nothing to switch off.
            }
        }
    }

    fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean) {
        onMain {
            if (disposed) return@onMain
            val changed = pip != isInPictureInPictureMode
            pip = isInPictureInPictureMode
            if (changed) scheduleEmit()
        }
    }

    private fun onMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action()
        } else {
            mainHandler.post(action)
        }
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        if (disposed) {
            result.error("disposed", "Player bridge disposed.", null)
            return
        }
        when (call.method) {
            "create" -> createPlayer(call, result)
            "open" -> openMedia(call, result)
            "play" -> play(result)
            "pause" -> pause(result)
            "seekTo" -> seekTo(call, result)
            "setSpeed" -> setSpeed(call, result)
            "setVolume" -> setVolume(call, result)
            "release" -> {
                stopBackgroundInternal()
                releasePlayerInternal()
                result.success(true)
            }
            "getTracks" -> getTracks(result)
            "selectTrack" -> selectTrack(call, result)
            "setTextEnabled" -> setTextEnabled(call, result)
            "setSubtitleDelay" -> {
                val ms = parseInt(call.argument<Any>("ms"))
                if (ms == null) {
                    result.error("bad_args", "Invalid subtitle delay.", null)
                } else {
                    subtitleDelayUs.set(ms.coerceIn(-60_000, 60_000) * 1000L)
                    result.success(true)
                }
            }
            "setAudioDelay" -> {
                val ms = parseInt(call.argument<Any>("ms"))
                if (ms == null) {
                    result.error("bad_args", "Invalid audio delay.", null)
                } else {
                    val us = ms.coerceIn(-10_000, 10_000) * 1000L
                    if (audioDelayUs.getAndSet(us) != us) {
                        // The delay is applied where the sound restarts.
                        player?.let { it.seekTo(it.currentPosition) }
                    }
                    result.success(true)
                }
            }
            "enterPip" -> enterPip(result)
            "setAutoPip" -> {
                autoPip = call.argument<Boolean>("on") == true
                syncPipParams()
                result.success(true)
            }
            "isInPip" -> result.success(isInPipNow())
            "setSkipSilence" -> {
                player?.skipSilenceEnabled = call.argument<Boolean>("on") == true
                result.success(player != null)
            }
            "setBoost" -> result.success(setBoost(parseInt(call.argument<Any>("db")) ?: 0))
            "eqPresets" -> result.success(eqPresets())
            "setStable" -> result.success(setStable(call.argument<Boolean>("on") == true))
            "saveFrame" -> saveFrame(result)
            "previewFrame" -> previewFrame(parseInt(call.argument<Any>("ms")) ?: 0, result)
            "setEq" -> result.success(setEq(parseInt(call.argument<Any>("preset")) ?: -1))
            "startBackground" -> startBackground(result)
            "stopBackground" -> {
                stopBackgroundInternal()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun createPlayer(call: MethodCall, result: MethodChannel.Result) {
        if (player != null) {
            result.success(textureId)
            return
        }
        var producer: TextureRegistry.SurfaceProducer? = null
        try {
            val createdProducer = textureRegistry.createSurfaceProducer()
            producer = createdProducer
            val attributes = AudioAttributes.Builder()
                .setUsage(C.USAGE_MEDIA)
                .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
                .build()
            subtitleDelayUs.set(0)
            audioDelayUs.set(0)
            val buffer = parseInt(call.argument<Any>("buffer")) ?: 1
            val audioLanguage = languageArg(call, "audioLanguage") ?: "en"
            val textLanguage = languageArg(call, "subtitleLanguage")
            val renderers = DelayedRenderersFactory(appContext, subtitleDelayUs, audioDelayUs)
            // Sound the phone cannot decode itself is decoded in software, so
            // the wanted language is not skipped for one the phone can play.
            renderers.setExtensionRendererMode(
                DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON,
            )
            renderers.setEnableDecoderFallback(true)
            val exo = ExoPlayer.Builder(appContext, renderers)
                .setMediaSourceFactory(orbitStreamMediaSourceFactory())
                .setLoadControl(orbitStreamLoadControl(buffer))
                .setAudioAttributes(attributes, true)
                .setHandleAudioBecomingNoisy(true)
                .build()
            // Start on the chosen languages where a file has them. Picking a
            // track overrides.
            exo.trackSelectionParameters = exo.trackSelectionParameters
                .buildUpon()
                .setPreferredAudioLanguage(audioLanguage.ifEmpty { null })
                .setPreferredTextLanguage(textLanguage?.ifEmpty { null })
                .build()
            surfaceProducer = createdProducer
            player = exo
            textureId = createdProducer.id()
            createdProducer.setCallback(object : TextureRegistry.SurfaceProducer.Callback {
                override fun onSurfaceCreated() {
                    onMain {
                        if (disposed) return@onMain
                        val current = player ?: return@onMain
                        val active = surfaceProducer ?: return@onMain
                        if (active.id() != createdProducer.id()) return@onMain
                        try {
                            current.setVideoSurface(active.surface)
                        } catch (_: Exception) {
                            // The surface can disappear while the player is backgrounded.
                        }
                    }
                }

                override fun onSurfaceDestroyed() {
                    onMain {
                        if (disposed) return@onMain
                        val current = player ?: return@onMain
                        val active = surfaceProducer ?: return@onMain
                        if (active.id() != createdProducer.id()) return@onMain
                        try {
                            current.clearVideoSurface()
                        } catch (_: Exception) {
                            // Already detached.
                        }
                    }
                }
            })
            exo.addListener(playerListener)
            try {
                exo.setVideoSurface(createdProducer.surface)
            } catch (_: Exception) {
                // Surface can be unavailable until the first frame.
            }
            result.success(textureId)
        } catch (_: Exception) {
            try {
                producer?.release()
            } catch (_: Exception) {
                // Ignore cleanup failure.
            }
            releasePlayerInternal()
            result.error("create_failed", "Could not start the native player.", null)
        }
    }

    /// A language code from Dart: letters only, or empty for no preference.
    private fun languageArg(call: MethodCall, name: String): String? {
        val value = call.argument<Any>(name) as? String ?: return null
        return value.takeIf { it.length <= 8 && it.all(Char::isLetter) }
    }

    private fun validateLoopbackMediaUri(raw: String?): Uri? {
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
        if (scheme !in ALLOWED_SCHEMES) return null
        if (!uri.userInfo.isNullOrEmpty()) return null
        val host = uri.host?.lowercase() ?: return null
        val normalized = host.removePrefix("[").removeSuffix("]")
        return if (normalized in ALLOWED_HOSTS) uri else null
    }

    private fun openMedia(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val url = call.argument<Any>("url") as? String
        val uri = validateLoopbackMediaUri(url)
        if (url == null || uri == null) {
            result.error("bad_args", "Media URL must use a loopback stream URL.", null)
            return
        }
        val rawStart = call.argument<Any>("startPositionMs")
        val startMs: Long = if (rawStart == null) {
            0L
        } else {
            parseNonNegativeLong(rawStart)
                ?: run {
                    result.error("bad_args", "Invalid start position.", null)
                    return
                }
        }
        val rawAutoPlay = call.argument<Any>("autoPlay")
        val autoPlay: Boolean = if (rawAutoPlay == null) {
            true
        } else if (rawAutoPlay is Boolean) {
            rawAutoPlay
        } else {
            result.error("bad_args", "Invalid autoPlay flag.", null)
            return
        }
        currentUrl = url
        lastError = null
        audioTracks = emptyList()
        subtitleTracks = emptyList()
        selectedAudio = null
        selectedText = null
        val item = MediaItem.Builder().setUri(uri).build()
        exo.setMediaItem(item, startMs)
        exo.playWhenReady = autoPlay
        exo.prepare()
        refreshTracks(exo)
        syncTicker()
        scheduleEmit()
        result.success(true)
    }

    private fun play(result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        if (OrbitBackgroundHandoff.active) stopBackgroundInternal()
        exo.play()
        scheduleEmit()
        result.success(true)
    }

    private fun pause(result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        if (OrbitBackgroundHandoff.active) stopBackgroundInternal()
        exo.pause()
        scheduleEmit()
        result.success(true)
    }

    private fun seekTo(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val ms = parseNonNegativeLong(call.argument<Any>("ms"))
        if (ms == null) {
            result.error("bad_args", "Invalid seek position.", null)
            return
        }
        if (OrbitBackgroundHandoff.active) stopBackgroundInternal()
        exo.seekTo(ms)
        scheduleEmit()
        result.success(true)
    }

    private fun setSpeed(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val speed = parseFiniteDouble(call.argument<Any>("speed"))
        if (speed == null || speed < MIN_SPEED || speed > MAX_SPEED) {
            result.error("bad_args", "Invalid playback speed.", null)
            return
        }
        exo.playbackParameters = PlaybackParameters(speed.toFloat())
        scheduleEmit()
        result.success(true)
    }

    private fun setVolume(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val volume = parseFiniteDouble(call.argument<Any>("volume"))
        if (volume == null || volume < 0.0 || volume > 1.0) {
            result.error("bad_args", "Invalid volume.", null)
            return
        }
        exo.volume = volume.toFloat()
        scheduleEmit()
        result.success(true)
    }

    private fun getTracks(result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        refreshTracks(exo)
        result.success(
            mapOf(
                "audioTracks" to audioTracks,
                "subtitleTracks" to subtitleTracks,
                "selectedAudio" to selectedAudio,
                "selectedText" to selectedText,
            ),
        )
    }

    private fun selectTrack(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val type = call.argument<Any>("type") as? String
        if (type != "audio" && type != "text") {
            result.error("bad_args", "Track type must be audio or text.", null)
            return
        }
        val groupIndex = parseInt(call.argument<Any>("groupIndex"))
        if (groupIndex == null) {
            result.error("bad_args", "Invalid track group.", null)
            return
        }
        val rawTrackIndex = call.argument<Any>("trackIndex")
        val trackIndex: Int? = if (rawTrackIndex == null) {
            null
        } else {
            parseInt(rawTrackIndex)
                ?: run {
                    result.error("bad_args", "Invalid track index.", null)
                    return
                }
        }
        val expectedType = if (type == "audio") {
            C.TRACK_TYPE_AUDIO
        } else {
            C.TRACK_TYPE_TEXT
        }
        var builder = exo.trackSelectionParameters.buildUpon()
        if (type == "text" && trackIndex == null) {
            builder = builder
                .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
                .clearOverridesOfType(C.TRACK_TYPE_TEXT)
        } else {
            if (trackIndex == null) {
                result.error("bad_args", "Audio track index is required.", null)
                return
            }
            val groups = exo.currentTracks.groups
            if (groupIndex !in groups.indices) {
                result.error("bad_args", "Track group not found.", null)
                return
            }
            val group = groups[groupIndex]
            if (group.type != expectedType) {
                result.error("bad_args", "Track type does not match group.", null)
                return
            }
            if (trackIndex !in 0 until group.length) {
                result.error("bad_args", "Track not found.", null)
                return
            }
            if (expectedType == C.TRACK_TYPE_TEXT) {
                builder = builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
            }
            builder = builder
                .clearOverridesOfType(expectedType)
                .setOverrideForType(
                    TrackSelectionOverride(group.mediaTrackGroup, trackIndex),
                )
        }
        exo.trackSelectionParameters = builder.build()
        refreshTracks(exo)
        scheduleEmit()
        result.success(true)
    }

    private fun setTextEnabled(call: MethodCall, result: MethodChannel.Result) {
        val exo = player
        if (exo == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        val enabled = call.argument<Any>("enabled") as? Boolean
        if (enabled == null) {
            result.error("bad_args", "Invalid subtitles flag.", null)
            return
        }
        var builder = exo.trackSelectionParameters.buildUpon()
        builder = if (enabled) {
            builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
        } else {
            builder
                .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
                .clearOverridesOfType(C.TRACK_TYPE_TEXT)
        }
        exo.trackSelectionParameters = builder.build()
        refreshTracks(exo)
        scheduleEmit()
        result.success(true)
    }

    private fun enterPip(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.success(false)
            return
        }
        enterPipInternal(result)
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun enterPipInternal(result: MethodChannel.Result) {
        val activity = host
        if (activity == null || activity.isFinishing || activity.isDestroyed) {
            result.success(false)
            return
        }
        if (!activity.packageManager.hasSystemFeature(
                PackageManager.FEATURE_PICTURE_IN_PICTURE,
            )
        ) {
            result.success(false)
            return
        }
        if (player == null) {
            result.error("no_player", "Player is not created.", null)
            return
        }
        try {
            syncPipParams()
            result.success(activity.enterPictureInPictureMode(pipParams(false)))
        } catch (_: Exception) {
            result.success(false)
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun isInPipInternal(): Boolean {
        val activity = host ?: return pip
        if (activity.isFinishing || activity.isDestroyed) return pip
        return try {
            activity.isInPictureInPictureMode
        } catch (_: Exception) {
            pip
        }
    }

    private fun isInPipNow(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return isInPipInternal()
    }

    private fun currentPipFlag(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        return try {
            host?.isInPictureInPictureMode ?: false
        } catch (_: Exception) {
            false
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun pipAspectRatio(): Rational {
        val size = player?.videoSize
        val width = size?.width ?: 0
        val height = size?.height ?: 0
        if (width <= 0 || height <= 0) return Rational(16, 9)
        val ratio = (width.toDouble() / height.toDouble())
            .coerceIn(1.0 / 2.39, 2.39)
        return if (ratio >= 1.0) {
            Rational((ratio * 1000).roundToInt().coerceAtLeast(1), 1000)
        } else {
            Rational(1000, (1000.0 / ratio).roundToInt().coerceAtLeast(1))
        }
    }

    private fun startBackground(result: MethodChannel.Result) {
        val exo = player
        val url = currentUrl
        if (exo == null || url == null || exo.mediaItemCount == 0) {
            result.success(false)
            return
        }
        if (OrbitBackgroundHandoff.active) {
            result.success(true)
            return
        }
        val state = exo.playbackState
        if (!exo.playWhenReady ||
            state == Player.STATE_ENDED ||
            state == Player.STATE_IDLE
        ) {
            result.success(false)
            return
        }
        val request = OrbitBackgroundRequest(
            url = url,
            positionMs = exo.currentPosition.coerceAtLeast(0L),
            speed = exo.playbackParameters.speed,
            volume = exo.volume,
        )
        OrbitBackgroundHandoff.pendingRequest = request
        OrbitBackgroundHandoff.lastPositionMs = request.positionMs
        val intent = Intent(appContext, OrbitPlaybackService::class.java)
            .setAction(OrbitPlaybackService.ACTION_START)
        try {
            ContextCompat.startForegroundService(appContext, intent)
        } catch (_: Exception) {
            OrbitBackgroundHandoff.pendingRequest = null
            result.success(false)
            return
        }
        OrbitBackgroundHandoff.active = true
        exo.pause()
        scheduleEmit()
        result.success(true)
    }

    private fun stopBackgroundInternal() {
        val wasActive = OrbitBackgroundHandoff.active
        val exo = player
        if (wasActive && exo != null && exo.mediaItemCount > 0) {
            val position = OrbitBackgroundHandoff.lastPositionMs
            if (position > 0) {
                try {
                    exo.seekTo(position)
                } catch (_: Exception) {
                    // Keep the local position if the seek fails.
                }
            }
        }
        OrbitBackgroundHandoff.pendingRequest = null
        OrbitBackgroundHandoff.active = false
        try {
            appContext.stopService(Intent(appContext, OrbitPlaybackService::class.java))
        } catch (_: Exception) {
            // Service was already stopped.
        }
        if (wasActive) scheduleEmit()
    }

    private fun refreshTracks(exo: Player) {
        val audio = ArrayList<Map<String, Any?>>()
        val text = ArrayList<Map<String, Any?>>()
        var selectedAudioTrack: Map<String, Any?>? = null
        var selectedTextTrack: Map<String, Any?>? = null
        var groups: List<Tracks.Group>? = null
        try {
            groups = exo.currentTracks.groups
        } catch (_: Exception) {
            groups = null
        }
        if (groups != null) {
            for ((groupIndex, group) in groups.withIndex()) {
                val type = group.type
                if (type != C.TRACK_TYPE_AUDIO && type != C.TRACK_TYPE_TEXT) continue
                val target = if (type == C.TRACK_TYPE_AUDIO) audio else text
                for (trackIndex in 0 until group.length) {
                    val format = group.getTrackFormat(trackIndex)
                    val selected = group.isTrackSelected(trackIndex)
                    val entry = linkedMapOf<String, Any?>(
                        "index" to target.size,
                        "groupIndex" to groupIndex,
                        "trackIndex" to trackIndex,
                        "language" to format.language,
                        "label" to format.label,
                        "codec" to (format.sampleMimeType ?: format.codecs ?: ""),
                        "selected" to selected,
                        "supported" to group.isTrackSupported(trackIndex),
                    )
                    target.add(entry)
                    if (selected) {
                        val selection = mapOf<String, Any?>(
                            "groupIndex" to groupIndex,
                            "trackIndex" to trackIndex,
                        )
                        if (type == C.TRACK_TYPE_AUDIO && selectedAudioTrack == null) {
                            selectedAudioTrack = selection
                        } else if (type == C.TRACK_TYPE_TEXT && selectedTextTrack == null) {
                            selectedTextTrack = selection
                        }
                    }
                }
            }
        }
        audioTracks = audio
        subtitleTracks = text
        selectedAudio = selectedAudioTrack
        selectedText = selectedTextTrack
    }

    private fun updateSurfaceSize(videoSize: VideoSize) {
        val width = videoSize.width
        val height = videoSize.height
        if (width <= 0 || height <= 0) return
        if (width == surfaceWidth && height == surfaceHeight) return
        surfaceWidth = width
        surfaceHeight = height
        try {
            surfaceProducer?.setSize(width, height)
        } catch (_: Exception) {
            // Texture resizing is best effort.
        }
    }

    private fun shouldRunTicker(exo: Player?): Boolean {
        if (disposed || exo == null) return false
        return exo.isPlaying || exo.playbackState == Player.STATE_BUFFERING
    }

    private fun syncTicker() {
        if (shouldRunTicker(player)) {
            startTicker()
        } else {
            stopTicker()
        }
    }

    private fun startTicker() {
        if (disposed || tickerRunning) return
        tickerRunning = true
        mainHandler.postDelayed(positionTicker, POSITION_UPDATE_MS)
    }

    private fun stopTicker() {
        if (!tickerRunning) return
        tickerRunning = false
        mainHandler.removeCallbacks(positionTicker)
    }

    private fun scheduleEmit() {
        if (disposed || player == null || emitScheduled) return
        emitScheduled = true
        mainHandler.post {
            emitScheduled = false
            if (disposed || player == null) return@post
            emitStateNow()
        }
    }

    private fun applyKeepScreenOn(enabled: Boolean) {
        if (keepScreenOn == enabled) return
        keepScreenOn = enabled
        val activity = host ?: return
        try {
            val window = activity.window
            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        } catch (_: Exception) {
            // Keeping the screen on is best effort while the activity detaches.
        }
    }

    private fun emitStateNow() {
        if (disposed) return
        val exo = player ?: return
        val videoSize = exo.videoSize
        applyKeepScreenOn(
            exo.isPlaying &&
                videoSize.width > 0 &&
                videoSize.height > 0 &&
                !OrbitBackgroundHandoff.active,
        )
        val duration = exo.duration
        val playbackState = exo.playbackState
        val state = linkedMapOf<String, Any?>(
            "playing" to exo.isPlaying,
            "playbackState" to playbackState,
            "isBuffering" to (playbackState == Player.STATE_BUFFERING),
            "ended" to (playbackState == Player.STATE_ENDED),
            "positionMs" to exo.currentPosition.coerceAtLeast(0L),
            "durationMs" to if (duration == C.TIME_UNSET || duration < 0) 0L else duration,
            "bufferedMs" to exo.bufferedPosition.coerceAtLeast(0L),
            "speed" to exo.playbackParameters.speed.toDouble(),
            "videoWidth" to videoSize.width,
            "videoHeight" to videoSize.height,
            "pip" to isInPipNow(),
            "error" to lastError,
            "cues" to currentCueTexts(exo),
            "audioTracks" to audioTracks,
            "subtitleTracks" to subtitleTracks,
            "selectedAudio" to selectedAudio,
            "selectedText" to selectedText,
        )
        try {
            channel.invokeMethod(EVENT_METHOD, state)
        } catch (_: Exception) {
            // The Dart isolate may be detached.
        }
    }

    private fun currentCueTexts(exo: Player): List<String> {
        val cues = try {
            exo.currentCues.cues
        } catch (_: Exception) {
            return emptyList()
        }
        if (cues.isEmpty()) return emptyList()
        val texts = ArrayList<String>(cues.size)
        for (cue in cues) {
            val text = cue.text?.toString()?.trim()
            if (!text.isNullOrEmpty()) texts.add(text)
        }
        return if (texts.isEmpty()) emptyList() else texts
    }

    private var loudness: android.media.audiofx.LoudnessEnhancer? = null
    private var equalizer: android.media.audiofx.Equalizer? = null

    /** Makes quiet sound louder by [db] decibels; 0 turns it off. */
    private fun setBoost(db: Int): Boolean {
        val exo = player ?: return false
        return try {
            val effect = loudness
                ?: android.media.audiofx.LoudnessEnhancer(exo.audioSessionId).also { loudness = it }
            effect.setTargetGain(db.coerceIn(0, 12) * 100)
            effect.enabled = db > 0
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun equalizerOrNull(): android.media.audiofx.Equalizer? {
        val exo = player ?: return null
        return try {
            equalizer ?: android.media.audiofx.Equalizer(0, exo.audioSessionId).also { equalizer = it }
        } catch (_: Throwable) {
            null
        }
    }

    /** The sound presets this phone offers, by name. */
    private fun eqPresets(): List<String> {
        val effect = equalizerOrNull() ?: return emptyList()
        return try {
            (0 until effect.numberOfPresets.toInt()).map { effect.getPresetName(it.toShort()) }
        } catch (_: Throwable) {
            emptyList()
        }
    }

    /** Uses one of [eqPresets]; -1 turns the equalizer off. */
    private fun setEq(preset: Int): Boolean {
        val effect = equalizerOrNull() ?: return false
        return try {
            if (preset < 0 || preset >= effect.numberOfPresets.toInt()) {
                effect.enabled = false
            } else {
                effect.usePreset(preset.toShort())
                effect.enabled = true
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private var dynamics: android.media.audiofx.DynamicsProcessing? = null

    /** Holds loud moments down and lifts the rest, so the volume stays even. */
    private fun setStable(on: Boolean): Boolean {
        if (android.os.Build.VERSION.SDK_INT < 28) return false
        val exo = player ?: return false
        return try {
            if (!on) {
                dynamics?.enabled = false
                return true
            }
            val effect = dynamics ?: run {
                val config = android.media.audiofx.DynamicsProcessing.Config.Builder(
                    android.media.audiofx.DynamicsProcessing.VARIANT_FAVOR_FREQUENCY_RESOLUTION,
                    2, false, 0, false, 0, false, 0, true,
                ).build()
                android.media.audiofx.DynamicsProcessing(0, exo.audioSessionId, config).also {
                    val limiter = android.media.audiofx.DynamicsProcessing.Limiter(
                        true, true, 0, 1f, 60f, 10f, -14f, 8f,
                    )
                    it.setLimiterAllChannelsTo(limiter)
                    dynamics = it
                }
            }
            effect.enabled = true
            true
        } catch (_: Throwable) {
            false
        }
    }

    private val previewWorker = java.util.concurrent.Executors.newSingleThreadExecutor()
    private val previewBusy = java.util.concurrent.atomic.AtomicBoolean(false)
    private var previewRetriever: android.media.MediaMetadataRetriever? = null
    private var previewUrl: String? = null

    /** A small picture of the video near [ms], for the seek preview. */
    private fun previewFrame(ms: Int, result: MethodChannel.Result) {
        val url = currentUrl
        // One at a time: a drag asks far more often than frames can be read.
        if (url == null || !previewBusy.compareAndSet(false, true)) {
            result.success(null)
            return
        }
        previewWorker.execute {
            var bytes: ByteArray? = null
            try {
                var retriever = previewRetriever
                if (retriever == null || previewUrl != url) {
                    try { retriever?.release() } catch (_: Throwable) {}
                    retriever = android.media.MediaMetadataRetriever()
                    retriever.setDataSource(url, HashMap<String, String>())
                    previewRetriever = retriever
                    previewUrl = url
                }
                val atUs = ms.toLong() * 1000L
                val option = android.media.MediaMetadataRetriever.OPTION_CLOSEST_SYNC
                val frame = if (android.os.Build.VERSION.SDK_INT >= 27) {
                    retriever.getScaledFrameAtTime(atUs, option, 320, 180)
                } else {
                    retriever.getFrameAtTime(atUs, option)
                }
                if (frame != null) {
                    val out = java.io.ByteArrayOutputStream()
                    frame.compress(android.graphics.Bitmap.CompressFormat.JPEG, 70, out)
                    frame.recycle()
                    bytes = out.toByteArray()
                }
            } catch (_: Throwable) {
                bytes = null
            } finally {
                previewBusy.set(false)
            }
            mainHandler.post {
                try { result.success(bytes) } catch (_: Throwable) {}
            }
        }
    }

    private fun dropPreview() {
        previewWorker.execute {
            try { previewRetriever?.release() } catch (_: Throwable) {}
            previewRetriever = null
            previewUrl = null
        }
    }

    /** Saves the picture on screen now to the phone's Pictures folder. */
    private fun saveFrame(result: MethodChannel.Result) {
        val exo = player
        val url = currentUrl
        if (exo == null || url == null || android.os.Build.VERSION.SDK_INT < 29) {
            result.success(false)
            return
        }
        val atUs = exo.currentPosition * 1000L
        Thread {
            var saved = false
            val retriever = android.media.MediaMetadataRetriever()
            try {
                retriever.setDataSource(url, HashMap<String, String>())
                val frame = retriever.getFrameAtTime(
                    atUs,
                    android.media.MediaMetadataRetriever.OPTION_CLOSEST,
                )
                if (frame != null) {
                    val values = android.content.ContentValues().apply {
                        put(
                            android.provider.MediaStore.Images.Media.DISPLAY_NAME,
                            "Orbit-" + System.currentTimeMillis() + ".jpg",
                        )
                        put(android.provider.MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                        put(
                            android.provider.MediaStore.Images.Media.RELATIVE_PATH,
                            android.os.Environment.DIRECTORY_PICTURES + "/Orbit",
                        )
                    }
                    val resolver = appContext.contentResolver
                    val target = resolver.insert(
                        android.provider.MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                        values,
                    )
                    if (target != null) {
                        resolver.openOutputStream(target)?.use {
                            saved = frame.compress(android.graphics.Bitmap.CompressFormat.JPEG, 92, it)
                        }
                    }
                    frame.recycle()
                }
            } catch (_: Throwable) {
                saved = false
            } finally {
                try { retriever.release() } catch (_: Throwable) {}
            }
            mainHandler.post { result.success(saved) }
        }.start()
    }

    private fun dropAudioEffects() {
        try { dynamics?.release() } catch (_: Throwable) {}
        dynamics = null
        try { loudness?.release() } catch (_: Throwable) {}
        try { equalizer?.release() } catch (_: Throwable) {}
        loudness = null
        equalizer = null
    }

    private fun releasePlayerInternal() {
        dropAudioEffects()
        dropPreview()
        dropPip()
        stopTicker()
        tickerRunning = false
        applyKeepScreenOn(false)
        mainHandler.removeCallbacks(positionTicker)
        val exo = player
        player = null
        if (exo != null) {
            try {
                exo.removeListener(playerListener)
            } catch (_: Exception) {
                // Listener already removed.
            }
            try {
                exo.clearVideoSurface()
            } catch (_: Exception) {
                // Surface already detached.
            }
            try {
                exo.release()
            } catch (_: Exception) {
                // Ignore release failure.
            }
        }
        val producer = surfaceProducer
        surfaceProducer = null
        if (producer != null) {
            try {
                producer.setCallback(null)
            } catch (_: Exception) {
                // Ignore callback cleanup failure.
            }
            try {
                producer.release()
            } catch (_: Exception) {
                // Texture already released.
            }
        }
        textureId = null
        currentUrl = null
        lastError = null
        audioTracks = emptyList()
        subtitleTracks = emptyList()
        selectedAudio = null
        selectedText = null
        surfaceWidth = 0
        surfaceHeight = 0
        emitScheduled = false
    }

    private fun formatPlayerError(error: PlaybackException): String {
        val code = error.errorCodeName
        val detail = sanitizeErrorText(error.message)
        return if (detail.isEmpty()) code else "$code: $detail"
    }

    private fun sanitizeErrorText(raw: String?): String {
        if (raw.isNullOrBlank()) return ""
        var text = raw.trim()
        text = LOOPBACK_URL_REGEX.replace(text, "[redacted local URL]")
        text = HTTP_URL_REGEX.replace(text, "[redacted URL]")
        text = FILE_URL_REGEX.replace(text, "[redacted path]")
        text = UNIX_PATH_REGEX.replace(text, "[redacted path]")
        text = WINDOWS_PATH_REGEX.replace(text, "[redacted path]")
        text = TOKEN_REGEX.replace(text, "token=[redacted]")
        text = LONG_TOKEN_REGEX.replace(text, "[redacted]")
        return text.trim().take(MAX_ERROR_LENGTH)
    }

    private fun parseNonNegativeLong(value: Any?): Long? {
        val longValue: Long = when (value) {
            is Int -> value.toLong()
            is Long -> value
            is Short -> value.toLong()
            is Byte -> value.toLong()
            is Double -> {
                if (!value.isFinite() || value < 0.0 ||
                    value != Math.floor(value) || value > MAX_SAFE_DOUBLE_LONG
                ) {
                    return null
                }
                value.toLong()
            }
            is Float -> {
                val doubleValue = value.toDouble()
                if (!doubleValue.isFinite() || doubleValue < 0.0 ||
                    doubleValue != Math.floor(doubleValue) ||
                    doubleValue > MAX_SAFE_DOUBLE_LONG
                ) {
                    return null
                }
                doubleValue.toLong()
            }
            else -> return null
        }
        return if (longValue < 0L) null else longValue
    }

    private fun parseInt(value: Any?): Int? {
        val longValue: Long = when (value) {
            is Int -> return value
            is Long -> value
            is Short -> return value.toInt()
            is Byte -> return value.toInt()
            is Double -> {
                if (!value.isFinite() || value != Math.floor(value) ||
                    value < Int.MIN_VALUE.toDouble() || value > Int.MAX_VALUE.toDouble()
                ) {
                    return null
                }
                return value.toInt()
            }
            is Float -> {
                val doubleValue = value.toDouble()
                if (!doubleValue.isFinite() ||
                    doubleValue != Math.floor(doubleValue) ||
                    doubleValue < Int.MIN_VALUE.toDouble() ||
                    doubleValue > Int.MAX_VALUE.toDouble()
                ) {
                    return null
                }
                return doubleValue.toInt()
            }
            else -> return null
        }
        if (longValue < Int.MIN_VALUE.toLong() || longValue > Int.MAX_VALUE.toLong()) {
            return null
        }
        return longValue.toInt()
    }

    private fun parseFiniteDouble(value: Any?): Double? {
        val number = value as? Number ?: return null
        val doubleValue = number.toDouble()
        return if (doubleValue.isFinite()) doubleValue else null
    }

    companion object {
        private const val CHANNEL_NAME = "orbit/media3"
        private const val PIP_TOGGLE_ACTION = "com.joeythecoffeeguy.orbit.PIP_TOGGLE"
        private const val EVENT_METHOD = "onMediaEvent"
        private const val POSITION_UPDATE_MS = 200L
        private const val MAX_URL_LENGTH = 8192
        private const val MIN_SPEED = 0.25
        private const val MAX_SPEED = 4.0
        private const val MAX_ERROR_LENGTH = 500
        private const val MAX_SAFE_DOUBLE_LONG = 9_007_199_254_740_991.0
        private val ALLOWED_SCHEMES = setOf("http", "https")
        private val ALLOWED_HOSTS = setOf("127.0.0.1", "localhost", "::1")
        private val LOOPBACK_URL_REGEX = Regex(
            """https?://(?:127\.0\.0\.1|localhost|\[::1\])(?::\d+)?[^\s]*""",
            RegexOption.IGNORE_CASE,
        )
        private val HTTP_URL_REGEX = Regex(
            """https?://[^\s]+""",
            RegexOption.IGNORE_CASE,
        )
        private val FILE_URL_REGEX = Regex(
            """file://[^\s]+""",
            RegexOption.IGNORE_CASE,
        )
        private val UNIX_PATH_REGEX = Regex(
            """(?:/Users/|/home/|/data/|/storage/|/var/|/tmp/|/private/|/mnt/|/sdcard/|/cache/|/files/)[^\s,;:)\]]*""",
        )
        private val WINDOWS_PATH_REGEX = Regex(
            """[A-Za-z]:\\[^\s,;:)\]]*""",
        )
        private val TOKEN_REGEX = Regex(
            """token\s*[=:]\s*[^\s&,;)\]]+""",
            RegexOption.IGNORE_CASE,
        )
        private val LONG_TOKEN_REGEX = Regex(
            """\b[A-Za-z0-9_-]{24,}\b""",
        )
    }
}

/// Shows subtitles earlier or later by telling the text renderer a shifted
/// playback position. With no delay it behaves exactly as the stock one.
@OptIn(UnstableApi::class)
private class DelayedTextRenderer(
    renderer: Renderer,
    private val delayUs: AtomicLong,
) : ForwardingRenderer(renderer) {
    override fun render(positionUs: Long, elapsedRealtimeUs: Long) {
        super.render(positionUs - delayUs.get(), elapsedRealtimeUs)
    }

    // Delayed subtitles must not hold back the end of playback.
    override fun isEnded(): Boolean =
        super.isEnded() || (delayUs.get() != 0L && hasReadStreamToEnd())
}

/// Plays the sound later than the picture by leading with silence, or
/// earlier by dropping the first of it, each time the sound restarts.
@OptIn(UnstableApi::class)
internal class AudioDelayProcessor(private val delayUs: AtomicLong) : BaseAudioProcessor() {
    private var silenceBytes = 0L
    private var dropBytes = 0L

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        val encoding = inputAudioFormat.encoding
        // Zero bytes are silence in these two encodings only.
        return if (encoding == C.ENCODING_PCM_16BIT || encoding == C.ENCODING_PCM_FLOAT) {
            inputAudioFormat
        } else {
            AudioProcessor.AudioFormat.NOT_SET
        }
    }

    override fun onFlush() {
        val us = delayUs.get()
        val frames = Math.abs(us) * inputAudioFormat.sampleRate / 1_000_000L
        val bytes = frames * inputAudioFormat.bytesPerFrame
        silenceBytes = if (us > 0) bytes else 0
        dropBytes = if (us < 0) bytes else 0
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        if (dropBytes > 0) {
            val drop = minOf(dropBytes, inputBuffer.remaining().toLong()).toInt()
            inputBuffer.position(inputBuffer.position() + drop)
            dropBytes -= drop
        }
        val silence = silenceBytes.toInt()
        silenceBytes = 0
        val size = silence + inputBuffer.remaining()
        if (size == 0) return
        val out = replaceOutputBuffer(size)
        if (silence > 0) out.put(ByteArray(silence))
        out.put(inputBuffer)
        out.flip()
    }
}

@OptIn(UnstableApi::class)
private class DelayedRenderersFactory(
    context: Context,
    private val delayUs: AtomicLong,
    private val audioDelayUs: AtomicLong,
) : DefaultRenderersFactory(context) {
    override fun buildAudioSink(
        context: Context,
        enableFloatOutput: Boolean,
        enableAudioTrackPlaybackParams: Boolean,
    ): AudioSink =
        DefaultAudioSink.Builder(context)
            .setEnableFloatOutput(enableFloatOutput)
            .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
            .setAudioProcessors(arrayOf<AudioProcessor>(AudioDelayProcessor(audioDelayUs)))
            .build()

    override fun buildTextRenderers(
        context: Context,
        output: TextOutput,
        outputLooper: Looper,
        extensionRendererMode: Int,
        out: ArrayList<Renderer>,
    ) {
        val first = out.size
        super.buildTextRenderers(context, output, outputLooper, extensionRendererMode, out)
        for (index in first until out.size) {
            out[index] = DelayedTextRenderer(out[index], delayUs)
        }
    }
}
