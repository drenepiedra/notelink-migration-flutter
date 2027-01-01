package com.dannstone.notelink

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtSession
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.media.ExifInterface
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.nio.FloatBuffer
import java.util.concurrent.Executors
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Reads the text of a photo on the phone, handwriting included. Two small
 * PP-OCRv6 models (see native/ocr/README.md): one finds the pieces of text,
 * the other reads each piece. Nothing leaves the phone.
 */
class SheetReader(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "notelink/sheet_reader")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    // Only touched on [worker].
    private var models: Models? = null

    private class Models(
        val options: OrtSession.SessionOptions,
        val detect: OrtSession,
        val read: OrtSession,
        val letters: List<String>,
    ) {
        fun close() {
            detect.close()
            read.close()
            options.close()
        }
    }

    /** A piece of text: where it starts, where its line ends and its left bottom corner. */
    private class Piece(val corners: FloatArray) {
        val width get() = hypot(corners[2] - corners[0], corners[3] - corners[1])
        val height get() = hypot(corners[6] - corners[0], corners[7] - corners[1])
    }

    private class Line(val text: String, val score: Float, val corners: FloatArray)

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "read" -> {
                    val path = call.argument<String>("path")!!
                    worker.execute {
                        // Errors too: a phone short of memory must get an answer.
                        val answer = runCatching { read(path) }
                        main.post {
                            answer.fold(
                                { result.success(it) },
                                {
                                    Log.e("SheetReader", "Could not read the photo", it)
                                    result.error("failed", it.toString(), null)
                                },
                            )
                        }
                    }
                }
                // The scanner was closed: give the memory back.
                "close" -> {
                    worker.execute {
                        models?.close()
                        models = null
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        worker.execute {
            models?.close()
            models = null
        }
        worker.shutdown()
    }

    private fun load(): Models = models ?: run {
        val env = OrtEnvironment.getEnvironment()
        val options = OrtSession.SessionOptions().apply {
            setIntraOpNumThreads(Runtime.getRuntime().availableProcessors().coerceIn(1, 4))
            // Idle threads sleep instead of burning battery.
            addConfigEntry("session.intra_op.allow_spinning", "0")
        }
        val opened = mutableListOf<OrtSession>()
        fun session(name: String) =
            env.createSession(context.assets.open("ocr/$name").use { it.readBytes() }, options).also { opened += it }
        try {
            val read = session("read.onnx")
            // Class 0 means "no letter here".
            val letters = listOf("") + read.metadata.customMetadata.getValue("character").split("\n")
            Models(options, session("detect.onnx"), read, letters).also { models = it }
        } catch (e: Throwable) {
            opened.forEach { it.close() }
            options.close()
            throw e
        }
    }

    private fun read(path: String): List<Map<String, Any>> {
        val models = load()
        var photo = decode(path)
        var lines = readUpright(models, photo) ?: emptyList()
        // Sideways or upside down: no letters, or they make no sense. Try the other ways.
        if (quality(lines) < GOOD_QUALITY) {
            for (turn in 1..3) {
                photo = Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, Matrix().apply { postRotate(90f) }, true)
                val turned = readUpright(models, photo) ?: continue
                if (quality(turned) > quality(lines)) lines = turned
                if (quality(lines) >= GOOD_QUALITY) break
            }
        }
        return lines.filter { it.score >= MIN_LINE_SCORE }.map {
            mapOf("text" to it.text, "score" to it.score.toDouble(), "corners" to it.corners.map(Float::toDouble))
        }
    }

    /** How sure the reader is, from 0 to 1; long texts count more. */
    private fun quality(lines: List<Line>): Float {
        val letters = lines.sumOf { it.text.length }
        return if (letters == 0) 0f else lines.fold(0f) { sum, l -> sum + l.score * l.text.length } / letters
    }

    private fun decode(path: String): Bitmap {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val options = BitmapFactory.Options().apply {
            inSampleSize = 1
            while (max(bounds.outWidth, bounds.outHeight) / inSampleSize > MAX_PHOTO_SIDE) inSampleSize *= 2
        }
        val photo = BitmapFactory.decodeFile(path, options) ?: error("Not an image")
        val orientation = runCatching {
            ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        }.getOrDefault(ExifInterface.ORIENTATION_NORMAL)
        val degrees = when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90f
            ExifInterface.ORIENTATION_ROTATE_180 -> 180f
            ExifInterface.ORIENTATION_ROTATE_270 -> 270f
            else -> return photo
        }
        return Bitmap.createBitmap(photo, 0, 0, photo.width, photo.height, Matrix().apply { postRotate(degrees) }, true)
    }

    /** Null when the photo has no text at all. */
    private fun readUpright(models: Models, photo: Bitmap): List<Line>? {
        val pieces = findText(models.detect, photo)
        if (pieces.isEmpty()) return null
        return pieces.mapNotNull { readPiece(models, photo, it) }
    }

    private fun findText(detect: OrtSession, photo: Bitmap): List<Piece> {
        val scale = DETECT_SIDE / max(photo.width, photo.height).toFloat()
        // The model needs sides that are multiples of 32.
        val w = max(32, (photo.width * scale / 32).roundToInt() * 32)
        val h = max(32, (photo.height * scale / 32).roundToInt() * 32)
        val small = Bitmap.createScaledBitmap(photo, w, h, true)
        val input = FloatBuffer.allocate(3 * w * h)
        fill(small, w, h, 1, input, w)
        val heat = run(detect, input, longArrayOf(1, 3, h.toLong(), w.toLong())) { buffer, _ ->
            FloatArray(w * h).also { buffer.get(it) }
        }

        val sx = photo.width / w.toFloat()
        val sy = photo.height / h.toFloat()
        val seen = BooleanArray(w * h)
        val stack = IntArray(w * h)
        val pieces = ArrayList<Piece>()
        for (start in heat.indices) {
            if (seen[start] || heat[start] <= TEXT_THRESHOLD) continue
            // Flood fill of one piece of text.
            var top = 0
            var count = 0
            var sum = 0f
            val border = ArrayList<IntArray>()
            stack[top++] = start
            seen[start] = true
            while (top > 0) {
                val at = stack[--top]
                val x = at % w
                val y = at / w
                count++
                sum += heat[at]
                var edge = false
                for (dy in -1..1) for (dx in -1..1) {
                    val nx = x + dx
                    val ny = y + dy
                    if (nx < 0 || ny < 0 || nx >= w || ny >= h) {
                        edge = true
                        continue
                    }
                    val n = ny * w + nx
                    if (heat[n] <= TEXT_THRESHOLD) {
                        edge = true
                    } else if (!seen[n]) {
                        seen[n] = true
                        stack[top++] = n
                    }
                }
                if (edge) border.add(intArrayOf(x, y))
            }
            if (count < 12 || sum / count < PIECE_THRESHOLD) continue
            boxAround(border, sx, sy)?.let(pieces::add)
            if (pieces.size >= MAX_PIECES) break
        }
        return pieces
    }

    /** The smallest tilted box around the points, with the margin the reader needs. */
    private fun boxAround(points: List<IntArray>, sx: Float, sy: Float): Piece? {
        val hull = convexHull(points)
        var area = Double.MAX_VALUE
        var angle = 0.0
        var cu = 0.0
        var cv = 0.0
        var bw = 0.0
        var bh = 0.0
        for (i in hull.indices) {
            val a = hull[i]
            val b = hull[(i + 1) % hull.size]
            // Tilt of this side, between -45 and 45 degrees.
            var t = atan2((b[1] - a[1]).toDouble(), (b[0] - a[0]).toDouble())
            while (t >= Math.PI / 4) t -= Math.PI / 2
            while (t < -Math.PI / 4) t += Math.PI / 2
            val c = cos(t)
            val s = sin(t)
            var u0 = Double.MAX_VALUE
            var u1 = -Double.MAX_VALUE
            var v0 = Double.MAX_VALUE
            var v1 = -Double.MAX_VALUE
            for (p in hull) {
                val u = p[0] * c + p[1] * s
                val v = p[1] * c - p[0] * s
                u0 = min(u0, u)
                u1 = max(u1, u)
                v0 = min(v0, v)
                v1 = max(v1, v)
            }
            val size = (u1 - u0 + 1) * (v1 - v0 + 1)
            if (size < area) {
                area = size
                angle = t
                cu = (u0 + u1) / 2
                cv = (v0 + v1) / 2
                bw = u1 - u0 + 1
                bh = v1 - v0 + 1
            }
        }
        if (min(bw, bh) < 3) return null
        // The detector marks the core of the text; this is how much it shrank it.
        val margin = bw * bh * UNCLIP / (2 * (bw + bh))
        val hw = bw / 2 + margin
        val hh = bh / 2 + margin
        val c = cos(angle)
        val s = sin(angle)
        fun corner(u: Double, v: Double) =
            floatArrayOf(((u * c - v * s) * sx).toFloat(), ((u * s + v * c) * sy).toFloat())
        return Piece(
            corner(cu - hw, cv - hh) + corner(cu + hw, cv - hh) + corner(cu + hw, cv + hh) + corner(cu - hw, cv + hh),
        )
    }

    private fun convexHull(points: List<IntArray>): List<IntArray> {
        val sorted = points.sortedWith(compareBy({ it[0] }, { it[1] }))
        if (sorted.size < 3) return sorted
        fun half(list: List<IntArray>): List<IntArray> {
            val chain = ArrayList<IntArray>()
            for (p in list) {
                while (chain.size >= 2) {
                    val a = chain[chain.size - 2]
                    val b = chain[chain.size - 1]
                    val cross = (b[0] - a[0]).toLong() * (p[1] - a[1]) - (b[1] - a[1]).toLong() * (p[0] - a[0])
                    if (cross > 0) break
                    chain.removeAt(chain.size - 1)
                }
                chain.add(p)
            }
            chain.removeAt(chain.size - 1)
            return chain
        }
        return half(sorted) + half(sorted.asReversed())
    }

    private fun readPiece(models: Models, photo: Bitmap, piece: Piece): Line? {
        if (piece.height < 4 || piece.width < 4) return null
        val width = (LINE_HEIGHT * piece.width / piece.height).roundToInt().coerceIn(8, MAX_LINE_WIDTH)
        // Cut big letters out at up to 4 times the size and average, so thin
        // pencil strokes are not lost when shrinking.
        val times = (piece.height / LINE_HEIGHT).roundToInt().coerceIn(1, 4)
        val cut = Bitmap.createBitmap(width * times, LINE_HEIGHT * times, Bitmap.Config.ARGB_8888)
        val from = piece.corners
        val right = cut.width.toFloat()
        val bottom = cut.height.toFloat()
        val matrix = Matrix()
        matrix.setPolyToPoly(
            floatArrayOf(from[0], from[1], from[2], from[3], from[6], from[7]), 0,
            floatArrayOf(0f, 0f, right, 0f, 0f, bottom), 0, 3,
        )
        Canvas(cut).apply {
            drawColor(Color.LTGRAY)
            drawBitmap(photo, matrix, Paint(Paint.FILTER_BITMAP_FLAG))
        }
        val padded = max(width, 160)
        val input = FloatBuffer.allocate(3 * LINE_HEIGHT * padded)
        fill(cut, width, LINE_HEIGHT, times, input, padded)
        return run(models.read, input, longArrayOf(1, 3, LINE_HEIGHT.toLong(), padded.toLong())) { out, shape ->
            val steps = shape[1].toInt()
            val classes = shape[2].toInt()
            val text = StringBuilder()
            var sum = 0f
            var count = 0
            var last = 0
            for (step in 0 until steps) {
                var best = 0
                var bestScore = -1f
                for (k in 0 until classes) {
                    val value = out.get(step * classes + k)
                    if (value > bestScore) {
                        bestScore = value
                        best = k
                    }
                }
                if (best != 0 && best != last) {
                    text.append(models.letters[best])
                    sum += bestScore
                    count++
                }
                last = best
            }
            if (count == 0) null else Line(text.toString().trim(), sum / count, from)
        }
    }

    /** Writes the picture as three planes (blue, green, red) from -1 to 1. */
    private fun fill(bitmap: Bitmap, w: Int, h: Int, times: Int, out: FloatBuffer, stride: Int) {
        val pixels = IntArray(bitmap.width * bitmap.height)
        bitmap.getPixels(pixels, 0, bitmap.width, 0, 0, bitmap.width, bitmap.height)
        val plane = stride * h
        val scale = 2f / (255f * times * times)
        for (y in 0 until h) for (x in 0 until w) {
            var r = 0
            var g = 0
            var b = 0
            for (dy in 0 until times) for (dx in 0 until times) {
                val p = pixels[(y * times + dy) * bitmap.width + x * times + dx]
                r += p shr 16 and 255
                g += p shr 8 and 255
                b += p and 255
            }
            val at = y * stride + x
            out.put(at, b * scale - 1f)
            out.put(plane + at, g * scale - 1f)
            out.put(2 * plane + at, r * scale - 1f)
        }
    }

    private fun <T> run(session: OrtSession, input: FloatBuffer, shape: LongArray, use: (FloatBuffer, LongArray) -> T): T =
        OnnxTensor.createTensor(OrtEnvironment.getEnvironment(), input, shape).use { tensor ->
            session.run(mapOf(session.inputNames.first() to tensor)).use { result ->
                val output = result[0] as OnnxTensor
                use(output.floatBuffer, output.info.shape)
            }
        }

    private companion object {
        const val MAX_PHOTO_SIDE = 3200
        const val DETECT_SIDE = 1280f
        const val TEXT_THRESHOLD = 0.3f
        const val PIECE_THRESHOLD = 0.5f
        const val UNCLIP = 1.6
        const val MAX_PIECES = 300
        const val LINE_HEIGHT = 48
        const val MAX_LINE_WIDTH = 1600
        const val MIN_LINE_SCORE = 0.5f
        const val GOOD_QUALITY = 0.75f
    }
}
