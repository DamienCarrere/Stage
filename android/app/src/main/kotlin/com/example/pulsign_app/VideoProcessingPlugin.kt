package com.example.pulsign_app

import android.graphics.SurfaceTexture
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMuxer
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES11Ext
import android.opengl.GLES20
import android.util.Log
import android.view.Surface
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder

object VideoProcessingPlugin {
    private const val CHANNEL = "com.pulsign/video_processing"
    private const val TAG = "VideoCrop"

    fun register(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getVideoInfo" -> {
                        val path = call.argument<String>("path")
                            ?: return@setMethodCallHandler result.error("ARGS", "path requis", null)
                        try {
                            result.success(getVideoInfo(path))
                        } catch (e: Exception) {
                            result.error("INFO_ERROR", e.message, null)
                        }
                    }
                    "cropVideo" -> {
                        val inputPath = call.argument<String>("inputPath")
                            ?: return@setMethodCallHandler result.error("ARGS", "inputPath requis", null)
                        val outputPath = call.argument<String>("outputPath")
                            ?: return@setMethodCallHandler result.error("ARGS", "outputPath requis", null)
                        val cropX = call.argument<Int>("cropX") ?: 0
                        val cropY = call.argument<Int>("cropY") ?: 0
                        val cropW = call.argument<Int>("cropWidth")
                            ?: return@setMethodCallHandler result.error("ARGS", "cropWidth requis", null)
                        val cropH = call.argument<Int>("cropHeight")
                            ?: return@setMethodCallHandler result.error("ARGS", "cropHeight requis", null)
                        val outW = call.argument<Int>("outputWidth") ?: cropW
                        val outH = call.argument<Int>("outputHeight") ?: cropH
                        val mainHandler = android.os.Handler(android.os.Looper.getMainLooper())
                        Thread {
                            try {
                                VideoProcessor(inputPath, outputPath, cropX, cropY, cropW, cropH, outW, outH).process()
                                mainHandler.post { result.success(true) }
                            } catch (e: Exception) {
                                Log.e(TAG, "cropVideo error", e)
                                try { File(outputPath).delete() } catch (_: Exception) {}
                                mainHandler.post { result.error("CROP_ERROR", e.message, null) }
                            }
                        }.start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun getVideoInfo(path: String): Map<String, Any> {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(path)
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (!mime.startsWith("video/")) continue
                return mapOf(
                    "width" to fmt.getInteger(MediaFormat.KEY_WIDTH),
                    "height" to fmt.getInteger(MediaFormat.KEY_HEIGHT),
                    "durationUs" to if (fmt.containsKey(MediaFormat.KEY_DURATION))
                        fmt.getLong(MediaFormat.KEY_DURATION) else 0L
                )
            }
        } finally {
            extractor.release()
        }
        throw Exception("Aucune piste vidéo trouvée dans $path")
    }
}

private class VideoProcessor(
    private val inputPath: String,
    private val outputPath: String,
    private val cropX: Int, private val cropY: Int,
    private val cropW: Int, private val cropH: Int,
    outW: Int, outH: Int
) {
    // Ne pas pré-aligner : MediaCodec gère l'alignement en interne et inclut
    // le crop rectangle dans le SPS/PPS pour que le player affiche les bonnes dimensions.
    private val outW = outW
    private val outH = outH
    companion object {
        private const val TAG = "VideoCrop"
        private const val TIMEOUT_US = 10_000L
    }

    // EGL
    private var eglDisplay: EGLDisplay = EGL14.EGL_NO_DISPLAY
    private var eglContext: EGLContext = EGL14.EGL_NO_CONTEXT
    private var eglSurface: EGLSurface = EGL14.EGL_NO_SURFACE

    // GL
    private var glProgram = 0
    private var texId = 0

    // MediaCodec
    private var decoder: MediaCodec? = null
    private var encoder: MediaCodec? = null
    private var muxer: MediaMuxer? = null
    private var muxerStarted = false

    // SurfaceTexture
    private var surfaceTexture: SurfaceTexture? = null
    private var decoderOutputSurface: Surface? = null

    private val frameLock = Object()
    private var frameAvailable = false
    // File des PTS décodeur → injectés dans le muxer pour conserver le timing original
    private val ptsQueue = ArrayDeque<Long>()
    private var encodedFrames = 0

    fun process() {
        val extractor = MediaExtractor()
        try {
            extractor.setDataSource(inputPath)

            var videoTrackIdx = -1
            var videoFormat: MediaFormat? = null
            for (i in 0 until extractor.trackCount) {
                val fmt = extractor.getTrackFormat(i)
                val mime = fmt.getString(MediaFormat.KEY_MIME) ?: continue
                if (mime.startsWith("video/")) { videoTrackIdx = i; videoFormat = fmt; break }
            }
            if (videoTrackIdx < 0 || videoFormat == null) throw Exception("Aucune piste vidéo")
            extractor.selectTrack(videoTrackIdx)

            val srcMime = videoFormat.getString(MediaFormat.KEY_MIME)!!
            val srcW = videoFormat.getInteger(MediaFormat.KEY_WIDTH)
            val srcH = videoFormat.getInteger(MediaFormat.KEY_HEIGHT)
            val fps = if (videoFormat.containsKey(MediaFormat.KEY_FRAME_RATE))
                videoFormat.getInteger(MediaFormat.KEY_FRAME_RATE) else 30

            // Bitrate adaptatif : on estime le bitrate source depuis taille fichier + durée,
            // puis on le scale proportionnellement à la surface croppée vs surface totale.
            val durationUs = if (videoFormat.containsKey(MediaFormat.KEY_DURATION))
                videoFormat.getLong(MediaFormat.KEY_DURATION) else 0L
            val srcFileSizeBytes = java.io.File(inputPath).length()
            val srcBitrate = if (durationUs > 0)
                (srcFileSizeBytes * 8_000_000L / durationUs).toInt()  // bits/s
            else 10_000_000  // fallback 10 Mbps
            // Scale selon ratio surface crop / surface totale
            val cropArea = cropW.toLong() * cropH
            val srcArea = srcW.toLong() * srcH
            val scaledBitrate = if (srcArea > 0)
                (srcBitrate * cropArea / srcArea).toInt()
            else srcBitrate
            val bitrate = scaledBitrate.coerceAtLeast(2_000_000).coerceAtMost(20_000_000)

            // Setup encoder → récupère la surface d'entrée
            val encFmt = MediaFormat.createVideoFormat("video/avc", outW, outH).apply {
                setInteger(MediaFormat.KEY_BIT_RATE, bitrate)
                setInteger(MediaFormat.KEY_FRAME_RATE, fps)
                setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 2)
                setInteger(MediaFormat.KEY_COLOR_FORMAT,
                    android.media.MediaCodecInfo.CodecCapabilities.COLOR_FormatSurface)
            }
            encoder = MediaCodec.createEncoderByType("video/avc")
            encoder!!.configure(encFmt, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
            Log.i(TAG, "Encode: ${outW}x${outH} @ ${bitrate/1_000_000}Mbps")
            val encoderSurface = encoder!!.createInputSurface()

            // Setup EGL (surface = encoder input → GPU pipeline)
            setupEGL(encoderSurface)
            setupGL()

            // SurfaceTexture → surface de sortie du décodeur
            surfaceTexture = SurfaceTexture(texId).also {
                it.setDefaultBufferSize(srcW, srcH)
                it.setOnFrameAvailableListener {
                    synchronized(frameLock) { frameAvailable = true; frameLock.notifyAll() }
                }
            }
            decoderOutputSurface = Surface(surfaceTexture!!)

            // Setup décodeur — essai hardware d'abord, puis software si échec.
            // Certains codecs (VP9, HEVC) ne supportent pas la sortie Surface en hardware
            // sur certains chipsets, ce qui produit des fichiers tronqués sans exception.
            decoder = createDecoder(srcMime, videoFormat, decoderOutputSurface!!)

            // Setup muxer
            File(outputPath).parentFile?.mkdirs()
            muxer = MediaMuxer(outputPath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)

            encoder!!.start()
            decoder!!.start()

            // Boucle de transcodage
            val bufInfo = MediaCodec.BufferInfo()
            var inputDone = false
            var decoderDone = false
            var encoderDone = false
            var muxerTrack = -1

            while (!encoderDone) {
                // Alimenter le décodeur
                if (!inputDone) {
                    val inIdx = decoder!!.dequeueInputBuffer(TIMEOUT_US)
                    if (inIdx >= 0) {
                        val buf = decoder!!.getInputBuffer(inIdx)!!
                        val size = extractor.readSampleData(buf, 0)
                        if (size < 0) {
                            decoder!!.queueInputBuffer(inIdx, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            decoder!!.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }

                // Récupérer frame décodée → render GL crop → encoder
                if (!decoderDone) {
                    val outIdx = decoder!!.dequeueOutputBuffer(bufInfo, TIMEOUT_US)
                    if (outIdx >= 0) {
                        val doRender = bufInfo.size > 0
                        decoder!!.releaseOutputBuffer(outIdx, doRender)
                        if (doRender) {
                            // Mémoriser le PTS avant de rendre (sera injecté dans le muxer)
                            ptsQueue.addLast(bufInfo.presentationTimeUs)
                            // Attendre la callback SurfaceTexture
                            synchronized(frameLock) {
                                val deadline = System.currentTimeMillis() + 500
                                while (!frameAvailable && System.currentTimeMillis() < deadline) {
                                    frameLock.wait(10)
                                }
                                frameAvailable = false
                            }
                            surfaceTexture!!.updateTexImage()
                            val stMat = FloatArray(16)
                            surfaceTexture!!.getTransformMatrix(stMat)
                            renderCrop(stMat, srcW, srcH)
                            EGL14.eglSwapBuffers(eglDisplay, eglSurface)
                        }
                        if (bufInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                            encoder!!.signalEndOfInputStream()
                            decoderDone = true
                        }
                    }
                }

                // Récupérer sortie encodeur → muxer
                val encIdx = encoder!!.dequeueOutputBuffer(bufInfo, TIMEOUT_US)
                when {
                    encIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        muxerTrack = muxer!!.addTrack(encoder!!.outputFormat)
                        muxer!!.start()
                        muxerStarted = true
                    }
                    encIdx >= 0 -> {
                        val buf = encoder!!.getOutputBuffer(encIdx)!!
                        val isConfig = bufInfo.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0
                        if (!isConfig && muxerStarted && bufInfo.size > 0) {
                            // Injecter le PTS original du décodeur pour conserver le timing
                            if (ptsQueue.isNotEmpty()) {
                                bufInfo.presentationTimeUs = ptsQueue.removeFirst()
                            }
                            muxer!!.writeSampleData(muxerTrack, buf, bufInfo)
                            encodedFrames++
                        }
                        encoder!!.releaseOutputBuffer(encIdx, false)
                        if (bufInfo.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                            encoderDone = true
                        }
                    }
                }
            }
            extractor.release()

            // Valider que suffisamment de frames ont été encodées.
            // Moins de 50% des frames attendues = crop tronqué (codec incompatible, etc.)
            val expectedFrames = if (durationUs > 0) (durationUs.toDouble() * fps / 1_000_000).toInt() else 0
            if (expectedFrames > 0 && encodedFrames < expectedFrames / 2) {
                throw Exception("Crop tronqué: $encodedFrames/$expectedFrames frames (codec $srcMime incompatible?)")
            }
            Log.i(TAG, "Crop OK: $outputPath ($encodedFrames frames, ${outW}x${outH} @ ${bitrate/1_000_000}Mbps)")
        } finally {
            cleanup()
        }
    }

    /**
     * Crée un décodeur pour [mime] avec sortie Surface.
     * Pour le transcodage offline, on préfère le décodeur software (OMX.google.*)
     * qui supporte toujours la sortie Surface, contrairement au HW qui peut silencieusement
     * ne produire aucun frame pour certains codecs (VP9, HEVC) sur Surface output.
     * Fallback HW si aucun SW disponible.
     */
    private fun createDecoder(mime: String, format: MediaFormat, surface: Surface): MediaCodec {
        // Essai SW d'abord (plus fiable pour Surface output en offline)
        val codecList = android.media.MediaCodecList(android.media.MediaCodecList.ALL_CODECS)
        for (info in codecList.codecInfos) {
            if (info.isEncoder) continue
            if (!info.name.startsWith("OMX.google") && !info.name.contains(".sw.")) continue
            if (info.supportedTypes.none { it.equals(mime, ignoreCase = true) }) continue
            try {
                val dec = MediaCodec.createByCodecName(info.name)
                dec.configure(format, surface, null, 0)
                Log.i(TAG, "Décodeur SW: ${info.name}")
                return dec
            } catch (e: Exception) {
                Log.w(TAG, "Décodeur SW ${info.name} échoué: ${e.message}")
            }
        }

        // Fallback HW
        try {
            val dec = MediaCodec.createDecoderByType(mime)
            dec.configure(format, surface, null, 0)
            Log.i(TAG, "Décodeur HW (fallback): ${dec.name}")
            return dec
        } catch (e: Exception) {
            Log.w(TAG, "Décodeur HW échoué ($mime): ${e.message}")
        }

        throw Exception("Aucun décodeur compatible Surface pour $mime")
    }

    private fun setupEGL(windowSurface: Surface) {
        eglDisplay = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
        EGL14.eglInitialize(eglDisplay, IntArray(2), 0, IntArray(2), 1)

        val attribs = intArrayOf(
            EGL14.EGL_RED_SIZE, 8, EGL14.EGL_GREEN_SIZE, 8,
            EGL14.EGL_BLUE_SIZE, 8, EGL14.EGL_ALPHA_SIZE, 8,
            EGL14.EGL_RENDERABLE_TYPE, EGL14.EGL_OPENGL_ES2_BIT,
            EGLExt.EGL_RECORDABLE_ANDROID, 1,
            EGL14.EGL_NONE
        )
        val cfgs = arrayOfNulls<EGLConfig>(1); val n = IntArray(1)
        EGL14.eglChooseConfig(eglDisplay, attribs, 0, cfgs, 0, 1, n, 0)
        val cfg = cfgs[0]!!

        eglContext = EGL14.eglCreateContext(eglDisplay, cfg, EGL14.EGL_NO_CONTEXT,
            intArrayOf(EGL14.EGL_CONTEXT_CLIENT_VERSION, 2, EGL14.EGL_NONE), 0)
        eglSurface = EGL14.eglCreateWindowSurface(eglDisplay, cfg, windowSurface,
            intArrayOf(EGL14.EGL_NONE), 0)
        EGL14.eglMakeCurrent(eglDisplay, eglSurface, eglSurface, eglContext)
    }

    private fun setupGL() {
        val ids = IntArray(1)
        GLES20.glGenTextures(1, ids, 0)
        texId = ids[0]
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texId)
        listOf(GLES20.GL_TEXTURE_MIN_FILTER, GLES20.GL_TEXTURE_MAG_FILTER).forEach {
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, it, GLES20.GL_LINEAR)
        }
        listOf(GLES20.GL_TEXTURE_WRAP_S, GLES20.GL_TEXTURE_WRAP_T).forEach {
            GLES20.glTexParameteri(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, it, GLES20.GL_CLAMP_TO_EDGE)
        }

        glProgram = buildProgram(
            """
            attribute vec4 aPos; attribute vec2 aUV; varying vec2 vUV;
            void main() { gl_Position = aPos; vUV = aUV; }
            """.trimIndent(),
            """
            #extension GL_OES_EGL_image_external : require
            precision mediump float;
            uniform samplerExternalOES uTex; uniform mat4 uST; varying vec2 vUV;
            void main() { gl_FragColor = texture2D(uTex, (uST * vec4(vUV, 0.0, 1.0)).xy); }
            """.trimIndent()
        )
    }

    private fun renderCrop(stMat: FloatArray, srcW: Int, srcH: Int) {
        GLES20.glViewport(0, 0, outW, outH)
        GLES20.glClearColor(0f, 0f, 0f, 1f)
        GLES20.glClear(GLES20.GL_COLOR_BUFFER_BIT)
        GLES20.glUseProgram(glProgram)

        // NDC quad (TRIANGLE_STRIP: BL, BR, TL, TR)
        val pos = floatArrayOf(-1f, -1f, 1f, -1f, -1f, 1f, 1f, 1f)

        // UV crop normalisé
        val u0 = cropX.toFloat() / srcW; val u1 = (cropX + cropW).toFloat() / srcW
        val v0 = cropY.toFloat() / srcH; val v1 = (cropY + cropH).toFloat() / srcH
        val uvs = floatArrayOf(u0, v0, u1, v0, u0, v1, u1, v1)

        fun buf(d: FloatArray) = ByteBuffer.allocateDirect(d.size * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer().also { it.put(d); it.position(0) }

        val posLoc = GLES20.glGetAttribLocation(glProgram, "aPos")
        val uvLoc  = GLES20.glGetAttribLocation(glProgram, "aUV")

        GLES20.glActiveTexture(GLES20.GL_TEXTURE0)
        GLES20.glBindTexture(GLES11Ext.GL_TEXTURE_EXTERNAL_OES, texId)
        GLES20.glUniform1i(GLES20.glGetUniformLocation(glProgram, "uTex"), 0)
        GLES20.glUniformMatrix4fv(GLES20.glGetUniformLocation(glProgram, "uST"), 1, false, stMat, 0)

        GLES20.glVertexAttribPointer(posLoc, 2, GLES20.GL_FLOAT, false, 0, buf(pos))
        GLES20.glEnableVertexAttribArray(posLoc)
        GLES20.glVertexAttribPointer(uvLoc, 2, GLES20.GL_FLOAT, false, 0, buf(uvs))
        GLES20.glEnableVertexAttribArray(uvLoc)

        GLES20.glDrawArrays(GLES20.GL_TRIANGLE_STRIP, 0, 4)
    }

    private fun buildProgram(vertSrc: String, fragSrc: String): Int {
        fun compile(type: Int, src: String) = GLES20.glCreateShader(type).also {
            GLES20.glShaderSource(it, src); GLES20.glCompileShader(it)
        }
        return GLES20.glCreateProgram().also {
            GLES20.glAttachShader(it, compile(GLES20.GL_VERTEX_SHADER, vertSrc))
            GLES20.glAttachShader(it, compile(GLES20.GL_FRAGMENT_SHADER, fragSrc))
            GLES20.glLinkProgram(it)
        }
    }

    private fun cleanup() {
        try { decoder?.stop() } catch (_: Exception) {}
        try { decoder?.release() } catch (_: Exception) {}
        try { encoder?.stop() } catch (_: Exception) {}
        try { encoder?.release() } catch (_: Exception) {}
        if (muxerStarted) try { muxer?.stop() } catch (_: Exception) {}
        try { muxer?.release() } catch (_: Exception) {}
        try { decoderOutputSurface?.release() } catch (_: Exception) {}
        try { surfaceTexture?.release() } catch (_: Exception) {}
        if (eglDisplay != EGL14.EGL_NO_DISPLAY) {
            EGL14.eglMakeCurrent(eglDisplay, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_SURFACE, EGL14.EGL_NO_CONTEXT)
            if (eglSurface != EGL14.EGL_NO_SURFACE) EGL14.eglDestroySurface(eglDisplay, eglSurface)
            if (eglContext != EGL14.EGL_NO_CONTEXT) EGL14.eglDestroyContext(eglDisplay, eglContext)
            EGL14.eglTerminate(eglDisplay)
        }
    }
}
