package com.sachind6.orbit

import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.session.DefaultMediaNotificationProvider
import androidx.media3.session.MediaSession
import androidx.media3.session.MediaSessionService

internal data class OrbitBackgroundRequest(
    val url: String,
    val positionMs: Long,
    val speed: Float,
    val volume: Float,
)

internal object OrbitBackgroundHandoff {
    @Volatile
    var pendingRequest: OrbitBackgroundRequest? = null

    @Volatile
    var active: Boolean = false

    @Volatile
    var lastPositionMs: Long = 0L
}

/**
 * Minimal background audio host. It owns a separate ExoPlayer and MediaSession
 * so the foreground bridge can hand off an active stream; there is no video
 * surface or track selection transfer in this mode.
 */
@OptIn(UnstableApi::class)
class OrbitPlaybackService : MediaSessionService() {
    private var player: ExoPlayer? = null
    private var mediaSession: MediaSession? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var positionTicker: Runnable? = null

    override fun onCreate() {
        super.onCreate()
        val attributes = AudioAttributes.Builder()
            .setUsage(C.USAGE_MEDIA)
            .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
            .build()
        val exo = ExoPlayer.Builder(this)
            .setMediaSourceFactory(orbitStreamMediaSourceFactory())
            .setLoadControl(orbitStreamLoadControl())
            .setAudioAttributes(attributes, true)
            .setHandleAudioBecomingNoisy(true)
            .build()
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
        val sessionActivity = PendingIntent.getActivity(
            this,
            0,
            launchIntent,
            pendingFlags,
        )
        val session = MediaSession.Builder(this, exo)
            .setId(SESSION_ID)
            .setSessionActivity(sessionActivity)
            .build()
        mediaSession = session
        addSession(session)

        val ticker = object : Runnable {
            override fun run() {
                val current = player ?: return
                OrbitBackgroundHandoff.lastPositionMs =
                    current.currentPosition.coerceAtLeast(0L)
                mainHandler.postDelayed(this, POSITION_TICK_MS)
            }
        }
        positionTicker = ticker
        mainHandler.postDelayed(ticker, POSITION_TICK_MS)
    }

    override fun onGetSession(
        controllerInfo: MediaSession.ControllerInfo,
    ): MediaSession? = mediaSession

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        super.onStartCommand(intent, flags, startId)
        when (intent?.action) {
            ACTION_START -> startFromHandoff()
            ACTION_STOP -> stopSelf()
            else -> Unit
        }
        return START_NOT_STICKY
    }

    private fun startFromHandoff() {
        val exo = player ?: return
        val request = OrbitBackgroundHandoff.pendingRequest
        if (request == null) {
            if (exo.mediaItemCount == 0) stopSelf()
            return
        }
        OrbitBackgroundHandoff.pendingRequest = null
        val startMs = request.positionMs.coerceAtLeast(0L)
        OrbitBackgroundHandoff.active = true
        OrbitBackgroundHandoff.lastPositionMs = startMs

        val metadata = MediaMetadata.Builder()
            .setTitle(getString(R.string.orbit_playback_notification_title))
            .setIsBrowsable(false)
            .setIsPlayable(true)
            .build()
        val item = MediaItem.Builder()
            .setUri(request.url)
            .setMediaId("orbit-background")
            .setMediaMetadata(metadata)
            .build()
        exo.setMediaItem(item, startMs)
        exo.playbackParameters = PlaybackParameters(
            request.speed.coerceIn(0.25f, 4f),
        )
        exo.volume = request.volume.coerceIn(0f, 1f)
        exo.playWhenReady = true
        exo.prepare()
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        val exo = player
        if (exo == null || !exo.playWhenReady ||
            exo.mediaItemCount == 0 ||
            exo.playbackState == Player.STATE_ENDED
        ) {
            stopSelf()
        }
    }

    override fun onDestroy() {
        positionTicker?.let { mainHandler.removeCallbacks(it) }
        positionTicker = null
        val exo = player
        if (exo != null) {
            OrbitBackgroundHandoff.lastPositionMs =
                exo.currentPosition.coerceAtLeast(0L)
        }
        OrbitBackgroundHandoff.active = false
        OrbitBackgroundHandoff.pendingRequest = null
        mediaSession?.let { session ->
            removeSession(session)
            session.release()
        }
        mediaSession = null
        player = null
        exo?.release()
        super.onDestroy()
    }

    companion object {
        const val ACTION_START = "com.sachind6.orbit.action.START_BACKGROUND"
        const val ACTION_STOP = "com.sachind6.orbit.action.STOP_BACKGROUND"
        private const val CHANNEL_ID = "orbit_playback"
        private const val SESSION_ID = "orbit_playback"
        private const val POSITION_TICK_MS = 500L
    }
}
