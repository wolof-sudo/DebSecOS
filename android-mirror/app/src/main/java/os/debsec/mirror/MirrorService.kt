package os.debsec.mirror

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.view.WindowManager
import org.json.JSONObject
import java.io.BufferedOutputStream
import java.io.DataOutputStream
import java.net.InetAddress
import java.net.InetSocketAddress
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import kotlin.math.max
import kotlin.math.roundToInt

/** Captures the screen, encodes H.264 in hardware and streams it to the paired desktop. */
class MirrorService : Service() {

    enum class State { IDLE, CONNECTING, MIRRORING, FAILED }

    companion object {
        const val ACTION_START = "start"
        const val ACTION_STOP = "stop"
        const val EXTRA_RESULT_CODE = "resultCode"
        const val EXTRA_RESULT_DATA = "resultData"
        const val EXTRA_HOST = "host"
        const val EXTRA_PORT = "port"
        const val EXTRA_NAME = "name"
        const val EXTRA_CODE = "code"

        private const val CHANNEL = "mirror"
        private const val NOTIFICATION_ID = 1
        private const val MAX_LONG_SIDE = 1920
        private const val BITRATE = 6_000_000
        private const val FPS = 30

        @Volatile var state: State = State.IDLE
            private set
        @Volatile var lastError: String? = null
            private set
        var listener: ((State) -> Unit)? = null

        private val main = Handler(Looper.getMainLooper())
        private fun publish(s: State, err: String? = null) {
            state = s; lastError = err
            main.post { listener?.invoke(s) }
        }
    }

    private var projection: MediaProjection? = null
    private var display: VirtualDisplay? = null
    private var codec: MediaCodec? = null
    private var socket: SSLSocket? = null
    private var worker: Thread? = null
    @Volatile private var running = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_STOP -> { stopMirroring(); return START_NOT_STICKY }
            ACTION_START -> start(intent)
        }
        return START_NOT_STICKY
    }

    private fun start(intent: Intent) {
        if (running) return
        // Must be foreground with type mediaProjection before getMediaProjection() (Android 14+).
        startForeground(NOTIFICATION_ID, notification(), ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)

        val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
        val data: Intent? = if (Build.VERSION.SDK_INT >= 33) intent.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
            else @Suppress("DEPRECATION") intent.getParcelableExtra<Intent>(EXTRA_RESULT_DATA)
        val host = intent.getStringExtra(EXTRA_HOST)
        val name = intent.getStringExtra(EXTRA_NAME)
        val port = intent.getIntExtra(EXTRA_PORT, 0)
        if (data == null || host == null || name == null || port == 0) { fail("missing data"); return }

        val mpm = getSystemService(MediaProjectionManager::class.java)
        val mp = mpm.getMediaProjection(resultCode, data) ?: run { fail("screen capture denied"); return }
        projection = mp
        mp.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() = stopMirroring()
        }, main)

        running = true
        publish(State.CONNECTING)
        val code = intent.getStringExtra(EXTRA_CODE)
        worker = Thread({ run(InetAddress.getByName(host), port, name, code) }, "mirror").apply { start() }
    }

    private fun run(host: InetAddress, port: Int, desktop: String, code: String?) {
        val trust = TrustStore(this)
        try {
            val tm = PinningTrustManager(trust.pinnedFingerprint(desktop))
            val ctx = SSLContext.getInstance("TLSv1.3").apply { init(null, arrayOf(tm), null) }
            val s = ctx.socketFactory.createSocket() as SSLSocket
            socket = s
            s.connect(InetSocketAddress(host, port), 5000)
            s.soTimeout = 10_000
            s.tcpNoDelay = true
            s.startHandshake()
            val fp = Protocol.fingerprint(tm.seen ?: error("no certificate"))

            val secret = trust.deviceKey(desktop) ?: code ?: error("pairing code needed")
            val (w, h) = captureSize()
            val hello = JSONObject()
                .put("v", Protocol.VERSION).put("id", trust.deviceId)
                .put("name", Build.MODEL).put("w", w).put("h", h)
                .put("auth", Protocol.authTag(secret, fp))
            val out = DataOutputStream(BufferedOutputStream(s.outputStream, 64 * 1024))
            out.write((hello.toString() + "\n").toByteArray()); out.flush()

            val reply = JSONObject(s.inputStream.bufferedReader().readLine() ?: error("no reply"))
            if (!reply.optBoolean("ok")) {
                if (trust.isPaired(desktop)) trust.forget(desktop)
                error(reply.optString("reason", "rejected"))
            }
            reply.optString("key").takeIf { it.isNotEmpty() }?.let { trust.savePairing(desktop, fp.toHex(), it) }
            s.soTimeout = 0

            stream(out, w, h)
        } catch (e: Exception) {
            if (running) fail(e.message ?: e.javaClass.simpleName)
        } finally {
            main.post { cleanup() }
        }
    }

    private fun stream(out: DataOutputStream, w: Int, h: Int) {
        val format = MediaFormat.createVideoFormat(MediaFormat.MIMETYPE_VIDEO_AVC, w, h).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            setInteger(MediaFormat.KEY_BIT_RATE, BITRATE)
            setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
            setLong(MediaFormat.KEY_REPEAT_PREVIOUS_FRAME_AFTER, 100_000) // keep sending on still screens
        }
        val c = MediaCodec.createEncoderByType(MediaFormat.MIMETYPE_VIDEO_AVC)
        codec = c
        c.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val surface = c.createInputSurface()
        c.start()
        display = projection?.createVirtualDisplay(
            "debsecos-mirror", w, h, resources.displayMetrics.densityDpi,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR, surface, null, null
        ) ?: error("projection stopped")
        publish(State.MIRRORING)

        val info = MediaCodec.BufferInfo()
        var chunk = ByteArray(256 * 1024)
        while (running) {
            val index = c.dequeueOutputBuffer(info, 50_000)
            if (index < 0) continue
            val buf = c.getOutputBuffer(index)
            if (buf != null && info.size > 0) {
                if (chunk.size < info.size) chunk = ByteArray(info.size)
                buf.position(info.offset); buf.get(chunk, 0, info.size)
                var flags = 0
                if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) flags = flags or Protocol.FLAG_CONFIG
                if (info.flags and MediaCodec.BUFFER_FLAG_KEY_FRAME != 0) flags = flags or Protocol.FLAG_KEYFRAME
                Protocol.writePacket(out, info.presentationTimeUs, flags, chunk, info.size)
                out.flush()
            }
            c.releaseOutputBuffer(index, false)
            if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) break
        }
    }

    /** Screen size scaled to max 1920 px on the long side, both sides multiples of 16 (encoder friendly). */
    private fun captureSize(): Pair<Int, Int> {
        val (sw, sh) = if (Build.VERSION.SDK_INT >= 30) {
            val b = getSystemService(WindowManager::class.java).maximumWindowMetrics.bounds
            b.width() to b.height()
        } else {
            val m = android.util.DisplayMetrics()
            @Suppress("DEPRECATION")
            getSystemService(DisplayManager::class.java).getDisplay(android.view.Display.DEFAULT_DISPLAY).getRealMetrics(m)
            m.widthPixels to m.heightPixels
        }
        val scale = minOf(1.0, MAX_LONG_SIDE.toDouble() / max(sw, sh))
        fun align(v: Int) = max(16, ((v * scale) / 16.0).roundToInt() * 16)
        return align(sw) to align(sh)
    }

    private fun fail(message: String) {
        publish(State.FAILED, message)
    }

    /** Ask the worker to end; it cleans up itself. Safe to call from any state. */
    private fun stopMirroring() {
        running = false
        runCatching { socket?.close() }
        if (worker?.isAlive != true) cleanup()
    }

    private fun cleanup() {
        running = false
        runCatching { display?.release() }
        runCatching { codec?.stop() }
        runCatching { codec?.release() }
        runCatching { projection?.stop() }
        runCatching { socket?.close() }
        socket = null; display = null; codec = null; projection = null; worker = null
        if (state != State.FAILED) publish(State.IDLE)
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        running = false
        runCatching { socket?.close() }
        super.onDestroy()
    }

    private fun notification(): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        nm.createNotificationChannel(NotificationChannel(CHANNEL, getString(R.string.channel_name), NotificationManager.IMPORTANCE_LOW))
        val stop = PendingIntent.getService(
            this, 0, Intent(this, MirrorService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_IMMUTABLE
        )
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE
        )
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_mirror)
            .setContentTitle(getString(R.string.mirroring))
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, getString(R.string.stop), stop).build())
            .build()
    }
}
