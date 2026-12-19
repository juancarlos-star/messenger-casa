package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.SoundPool
import android.os.SystemClock
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageView
import org.json.JSONArray
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread

object Emergente {
    @Volatile var appVisible = false
    @Volatile var pendiente: String? = null
    var alTocar: (() -> Unit)? = null
    var alPulsar: ((Boolean) -> Unit)? = null

    // Lo que se pulsó en la tarjeta de llamada ("ok" = Atender, "no" = Colgar).
    // Dart lo recoge cuando la app ya está abierta y la llamada está sonando.
    @Volatile var respuesta: String? = null
    @Volatile var respuestaHasta = 0L

    fun tomarRespuesta(): String {
        val r = respuesta
        val vale = r != null && System.currentTimeMillis() < respuestaHasta
        respuesta = null
        return if (vale) r!! else ""
    }
    private var ventana: View? = null

    fun quitarLlamada(c: Context) {
        ventana?.let { quitar(c.getSystemService(Context.WINDOW_SERVICE) as WindowManager, it) }
        ventana = null
    }

    private fun datos(c: Context, usuario: String): Pair<String, Bitmap?> {
        var nombre = usuario
        var foto: Bitmap? = null
        try {
            val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
            val guardados = java.io.File(c.filesDir, "contactos.json")
            if (!guardados.exists() || guardados.length() < 3L) guardados.writeBytes(bajar("contacts", token))
            val lista = JSONArray(guardados.readText())
            for (i in 0 until lista.length()) {
                val x = lista.getJSONObject(i)
                if (x.optString("username") != usuario && x.optString("display_name") != usuario) continue
                nombre = x.optString("display_name", usuario)
                val nick = x.optString("username")
                val v = x.optLong("avatar", 0L)
                if (v > 0) {
                    val f = java.io.File(c.filesDir, "foto_" + nick + "_" + v)
                    if (!f.exists()) f.writeBytes(bajar("avatar/$nick?v=$v", token))
                    foto = BitmapFactory.decodeFile(f.path)
                }
                break
            }
        } catch (_: Exception) {
        }
        return Pair(nombre, foto)
    }

    // Tarjeta de llamada entrante sobre el fondo "emergente_llamada" (ya trae los botones Atender y Colgar)
    fun llamada(c: Context, usuario: String, video: Boolean) {
        if (!puede(c)) return
        pendiente = null // un chat que quedó pendiente no debe abrirse encima de la llamada
        thread {
            val (nombre, foto) = datos(c, usuario)
            val sin = BitmapFactory.Options().apply { inScaled = false; inMutable = true }
            val img = BitmapFactory.decodeResource(c.resources, R.drawable.emergente_llamada, sin)
            val l = Canvas(img)
            val pincel = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            val hueco = RectF(148f, 215f, 335f, 403f)
            if (foto == null) {
                l.drawBitmap(BitmapFactory.decodeResource(c.resources, R.drawable.emergente_usuario, sin), null, hueco, pincel)
            } else {
                val lado = minOf(foto.width, foto.height)
                val x = (foto.width - lado) / 2
                val y = (foto.height - lado) / 2
                l.drawBitmap(foto, Rect(x, y, x + lado, y + lado), hueco, pincel)
                pincel.style = Paint.Style.STROKE
                pincel.strokeWidth = 6f
                pincel.color = Color.rgb(111, 160, 190)
                l.drawRoundRect(hueco, 10f, 10f, pincel)
            }
            val tp = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 96f; color = Color.rgb(40, 40, 40) }
            l.drawText(TextUtils.ellipsize(nombre, tp, 730f, TextUtils.TruncateAt.END).toString(), 497f, 295f, tp)
            tp.textSize = 80f
            l.drawText(if (video) "Videollamada" else "Llamada", 497f, 400f, tp)
            principal.post { enLlamada(c, img) }
        }
    }

    private fun enLlamada(c: Context, imagen: Bitmap) {
        quitarLlamada(c)
        val wm = c.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        val ancho = (c.resources.displayMetrics.widthPixels * 0.8f).toInt()
        val alto = ancho * imagen.height / imagen.width
        val vista = ImageView(c)
        vista.setImageBitmap(imagen)
        vista.scaleType = ImageView.ScaleType.FIT_XY
        vista.translationY = alto.toFloat()
        val marco = FrameLayout(c)
        marco.addView(vista, FrameLayout.LayoutParams(ancho, alto))
        @Suppress("DEPRECATION")
        val tipo = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val p = WindowManager.LayoutParams(ancho, alto, tipo,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL, PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.BOTTOM or Gravity.END
        vista.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                val x = e.x / ancho * 1292f
                val y = e.y / alto * 768f
                quitarLlamada(c)
                val atender = y in 487f..683f && x in 55f..625f
                val colgar = y in 487f..683f && x in 665f..1235f
                if (atender || colgar) {
                    respuesta = if (atender) "ok" else "no"
                    respuestaHasta = System.currentTimeMillis() + 45000
                }
                pendiente = null
                // Colgar: si la app ya está viva se avisa al momento; si no, Dart lo aplica cuando llegue la llamada
                if (colgar) alPulsar?.invoke(false)
                // Atender (y tocar fuera de los botones) abre la app; la llamada se contesta ya con la app delante
                if (!colgar) {
                    c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
                        c.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                }
            }
            true
        }
        try {
            wm.addView(marco, p)
        } catch (_: Exception) {
            return
        }
        ventana = marco
        vista.animate().translationY(0f).setDuration(500).start()
        principal.postDelayed({ if (ventana === marco) quitarLlamada(c) }, 50000)
    }
    private const val BASE = "https://msn.jctecnologia.xyz/api/"
    private val principal = Handler(Looper.getMainLooper())
    private var actual: View? = null
    private var ultimoTexto = ""
    private var ultimaVez = 0L
    private var ultimoDeApp = false

    private fun puede(c: Context) = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)

    private fun abrir(a: Activity, i: Intent): Boolean = try {
        a.startActivity(i)
        true
    } catch (_: Exception) {
        false
    }

    // true si la batería de la app está en "Sin restricciones"
    private fun sinRestriccion(c: Context): Boolean =
        Build.VERSION.SDK_INT < 23 || (c.getSystemService(Context.POWER_SERVICE) as PowerManager).isIgnoringBatteryOptimizations(c.packageName)

    // Primero el aviso de Android "permitir sin restricciones"; si ya está, la pantalla de batería de la marca o los detalles de la app
    private fun pedirBateria(a: Activity, paquete: Uri, detalles: Intent, xiaomi: Boolean): Boolean {
        if (!sinRestriccion(a) && abrir(a, Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, paquete))) return true
        if (xiaomi) {
            val x = Intent().setClassName("com.miui.powerkeeper", "com.miui.powerkeeper.ui.HiddenAppsConfigActivity")
                .putExtra("package_name", a.packageName)
            if (abrir(a, x)) return true
        }
        return abrir(a, detalles)
    }

    // Abre la pantalla de Android de cada permiso
    fun ajuste(a: Activity, cual: String): Any {
        val paquete = Uri.parse("package:" + a.packageName)
        val detalles = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, paquete)
        if (cual == "respuesta") return tomarRespuesta()
        val marca = Build.MANUFACTURER.lowercase()
        val xiaomi = marca.contains("xiaomi") || marca.contains("redmi") || marca.contains("poco")
        if (cual == "info") return mapOf("superponer" to puede(a), "xiaomi" to xiaomi, "bateria" to sinRestriccion(a))
        if (cual == "bateria") return pedirBateria(a, paquete, detalles, xiaomi)
        val i = when (cual) {
            "superponer" -> Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, paquete)
            "segundo" -> Intent("miui.intent.action.APP_PERM_EDITOR")
                .setClassName("com.miui.securitycenter", "com.miui.permcenter.permissions.PermissionsEditorActivity")
                .putExtra("extra_pkgname", a.packageName)
            else -> Intent().setClassName("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity")
        }
        return abrir(a, i) || abrir(a, detalles)
    }

    private fun bajar(ruta: String, token: String): ByteArray {
        val h = URL(BASE + ruta).openConnection() as HttpURLConnection
        h.setRequestProperty("Authorization", "Bearer $token")
        h.connectTimeout = 3000
        h.readTimeout = 3000
        return h.inputStream.use { it.readBytes() }
    }

    // Busca al remitente (por usuario o por nombre) y pinta la ventana
    fun mostrar(c: Context, usuario: String?, titulo: String?, texto: String, chat: String? = null) {
        var repetida = false
        synchronized(this) {
            val ahora = System.currentTimeMillis()
            val deApp = usuario != null
            // El mismo mensaje puede llegar por la app y por Google: solo una ventana
            repetida = texto == ultimoTexto && deApp != ultimoDeApp && ahora - ultimaVez < 6000
            if (!repetida) {
                ultimoTexto = texto
                ultimaVez = ahora
                ultimoDeApp = deApp
            }
        }
        if (repetida || !puede(c)) {
            if (usuario != null) Sonido.tocar(c, "mensaje") {}
            return
        }
        thread {
            var nombre = titulo ?: usuario ?: "Messenger"
            var foto: Bitmap? = null
            val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
            val guardados = java.io.File(c.filesDir, "contactos.json")
            fun actualizar() = try {
                guardados.writeBytes(bajar("contacts", token))
            } catch (_: Exception) {
            }
            // Primero lo guardado en el móvil, para que la ventana salga sin esperar a internet
            fun buscar(): Boolean {
                try {
                    val lista = JSONArray(guardados.readText())
                    for (i in 0 until lista.length()) {
                        val x = lista.getJSONObject(i)
                        val n = x.optString("display_name")
                        val es = if (usuario != null) x.optString("username") == usuario else n.isNotEmpty() && (titulo ?: "").startsWith(n)
                        if (!es) continue
                        if (usuario != null) nombre = n
                        val v = x.optLong("avatar", 0L)
                        if (v > 0) {
                            val u = x.optString("username")
                            val f = java.io.File(c.filesDir, "foto_" + u + "_" + v)
                            if (!f.exists()) f.writeBytes(bajar("avatar/$u?v=$v", token))
                            foto = BitmapFactory.decodeFile(f.path)
                        }
                        return true
                    }
                } catch (_: Exception) {
                }
                return false
            }
            val estaba = buscar()
            if (!estaba) {
                actualizar()
                buscar()
            }
            val imagen = dibujar(c, nombre, texto, foto)
            principal.post {
                if (usuario != null) Sonido.tocar(c, "mensaje") { enPantalla(c, imagen, chat ?: usuario ?: nombre) } else enPantalla(c, imagen, chat ?: usuario ?: nombre)
            }
            if (estaba) actualizar()
        }
    }

    // Medidas sobre el fondo de 1276 x 768, siguiendo la imagen "modelo"
    private fun dibujar(c: Context, nombre: String, texto: String, foto: Bitmap?): Bitmap {
        val sin = BitmapFactory.Options().apply { inScaled = false; inMutable = true }
        val fondo = BitmapFactory.decodeResource(c.resources, R.drawable.emergente_fondo, sin)
        val lienzo = Canvas(fondo)
        val pincel = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val hueco = RectF(120f, 270f, 465f, 615f)
        if (foto == null) {
            lienzo.drawBitmap(BitmapFactory.decodeResource(c.resources, R.drawable.emergente_usuario, sin), null, hueco, pincel)
        } else {
            val lado = minOf(foto.width, foto.height)
            val x = (foto.width - lado) / 2
            val y = (foto.height - lado) / 2
            lienzo.drawBitmap(foto, Rect(x, y, x + lado, y + lado), hueco, pincel)
            pincel.style = Paint.Style.STROKE
            pincel.strokeWidth = 8f
            pincel.color = Color.rgb(111, 160, 190)
            lienzo.drawRoundRect(hueco, 14f, 14f, pincel)
        }
        val tp = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 56f; color = Color.BLACK }
        val negrita = TextPaint(tp).apply { typeface = android.graphics.Typeface.DEFAULT_BOLD }
        val corto = TextUtils.ellipsize(nombre, negrita, 500f, TextUtils.TruncateAt.END).toString()
        lienzo.drawText(corto, 525f, 343f, negrita)
        lienzo.drawText(" dice:", 525f + negrita.measureText(corto), 343f, tp)
        lienzo.save()
        lienzo.translate(525f, 365f)
        StaticLayout.Builder.obtain(texto, 0, texto.length, tp, 670)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setMaxLines(3)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build().draw(lienzo)
        lienzo.restore()
        tp.color = Color.rgb(0, 102, 204)
        tp.textSize = 66f
        tp.textAlign = Paint.Align.RIGHT
        lienzo.drawText("Opciones", 1185f, 672f, tp)
        return fondo
    }

    private fun quitar(wm: WindowManager, v: View) {
        try {
            wm.removeView(v)
        } catch (_: Exception) {
        }
        if (actual === v) actual = null
    }

    // Sube desde abajo a la derecha, se queda 2 segundos y vuelve a bajar
    private fun enPantalla(c: Context, imagen: Bitmap, destino: String) {
        val wm = c.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        actual?.let { quitar(wm, it) }
        val ancho = (c.resources.displayMetrics.widthPixels * 0.72f).toInt()
        val alto = ancho * imagen.height / imagen.width
        val vista = ImageView(c)
        vista.setImageBitmap(imagen)
        vista.scaleType = ImageView.ScaleType.FIT_XY
        vista.translationY = alto.toFloat()
        val marco = FrameLayout(c)
        marco.addView(vista, FrameLayout.LayoutParams(ancho, alto))
        @Suppress("DEPRECATION")
        val tipo = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        val p = WindowManager.LayoutParams(ancho, alto, tipo,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.BOTTOM or Gravity.END
        vista.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                // La X (arriba a la derecha) solo cierra; el resto abre la app
                if (!(e.x > ancho * 0.83f && e.y < alto * 0.3f)) {
                    pendiente = destino
                    alTocar?.invoke()
                    c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
                        c.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                }
                quitar(wm, marco)
            }
            true
        }
        try {
            wm.addView(marco, p)
        } catch (_: Exception) {
            return
        }
        actual = marco
        vista.animate().translationY(0f).setDuration(600).withEndAction {
            principal.postDelayed({
                vista.animate().translationY(alto.toFloat()).setDuration(600).withEndAction { quitar(wm, marco) }
            }, 4000)
        }
    }

    // Añade el icono a color a la notificación que ha creado Firebase
    fun ponerIcono(c: Context) {
        if (Build.VERSION.SDK_INT < 24) return
        val nm = c.getSystemService(NotificationManager::class.java)
        for (n in nm.activeNotifications) {
            if (n.notification.getLargeIcon() != null) continue
            val nueva = Notification.Builder.recoverBuilder(c, n.notification)
                .setLargeIcon(Icon.createWithResource(c, R.drawable.aviso_color))
                .setOnlyAlertOnce(true)
                .build()
            nm.notify(n.tag, n.id, nueva)
        }
    }
}

// Sonidos cargados en memoria. Si el audio está "dormido" se despierta antes,
// para que no se corte el principio; "alSonar" se ejecuta justo al empezar.
object Sonido {
    private val principal = Handler(Looper.getMainLooper())
    private var pool: SoundPool? = null
    private val ids = HashMap<String, Int>()
    private val listos = HashSet<Int>()
    private var ultimo = 0L

    private val atributos = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_MEDIA).build()

    private fun cargar(c: Context) {
        if (pool != null) return
        val p = SoundPool.Builder().setMaxStreams(3).setAudioAttributes(atributos).build()
        p.setOnLoadCompleteListener { _, id, _ -> listos.add(id) }
        ids["mensaje"] = p.load(c.applicationContext, R.raw.mensaje, 1)
        ids["zumbido"] = p.load(c.applicationContext, R.raw.zumbido, 1)
        pool = p
    }

    // Casi silencio durante un segundo: abre la salida de audio (altavoz o auriculares)
    private fun despertar() {
        try {
            val datos = ShortArray(44100) { (if (it % 2 == 0) 1 else -1).toShort() }
            val t = AudioTrack(atributos,
                AudioFormat.Builder().setSampleRate(44100).setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO).build(),
                datos.size * 2, AudioTrack.MODE_STATIC, AudioManager.AUDIO_SESSION_ID_GENERATE)
            t.write(datos, 0, datos.size)
            t.play()
            principal.postDelayed({ t.release() }, 1200)
        } catch (_: Exception) {
        }
    }

    fun tocar(c: Context, nombre: String, alSonar: () -> Unit) {
        cargar(c)
        val id = ids[nombre]
        if (id == null) {
            alSonar()
            return
        }
        val dormido = SystemClock.elapsedRealtime() - ultimo > 2500
        if (dormido) despertar()
        var intentos = 0
        fun lanzar() {
            if (id !in listos && intentos++ < 40) {
                principal.postDelayed({ lanzar() }, 25)
                return
            }
            pool?.play(id, 1f, 1f, 1, 0, 1f)
            ultimo = SystemClock.elapsedRealtime()
            alSonar()
        }
        principal.postDelayed({ lanzar() }, if (dormido) 450L else 0L)
    }
}

// Recibe el aviso de Google aunque la app esté cerrada
class ReceptorEmergente : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (Emergente.appVisible) return
        val titulo = i.getStringExtra("gcm.notification.title") ?: i.getStringExtra("title")
        val texto = i.getStringExtra("gcm.notification.body") ?: i.getStringExtra("body") ?: return
        val app = c.applicationContext
        val pendiente = goAsync()
        val t = texto.lowercase()
        if (t.contains("llamada entrante")) {
            Emergente.llamada(app, titulo ?: "", t.contains("videollamada"))
        } else {
            Emergente.mostrar(app, null, titulo, texto)
        }
        val h = Handler(Looper.getMainLooper())
        h.postDelayed({ Emergente.ponerIcono(app) }, 900)
        h.postDelayed({
            Emergente.ponerIcono(app)
            pendiente.finish()
        }, 5000)
    }
}
