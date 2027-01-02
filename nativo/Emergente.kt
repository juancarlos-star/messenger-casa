package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.PendingIntent
import android.app.KeyguardManager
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
import android.os.Bundle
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
import org.json.JSONObject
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
    // Mientras suena una llamada, la app puede abrirse encima de la pantalla de bloqueo
    @Volatile var llamadaHasta = 0L

    fun tomarRespuesta(): String {
        val r = respuesta
        val vale = r != null && System.currentTimeMillis() < respuestaHasta
        respuesta = null
        return if (vale) r!! else ""
    }
    private var ventana: View? = null

    fun quitarLlamada(c: Context) {
        avisoVez = 0L // la próxima llamada (aunque sea enseguida) debe volver a despertar el móvil
        quitarVentana(c)
        try {
            c.getSystemService(NotificationManager::class.java).cancel(NOTI_LLAMADA)
        } catch (_: Exception) {
        }
        LlamadaActivity.cerrar()
    }

    // Lo que ocurre al pulsar Atender o Colgar (en la pantalla de llamada o en la notificación)
    fun responderLlamada(c: Context, atender: Boolean, de: String, fin: () -> Unit = {}) {
        respuesta = if (atender) "ok" else "no"
        respuestaHasta = System.currentTimeMillis() + 25000
        pendiente = null
        if (atender) {
            llamadaHasta = System.currentTimeMillis() + 60000
            try { alPulsar?.invoke(true) } catch (_: Exception) {}
            try {
                c.packageManager.getLaunchIntentForPackage(c.packageName)?.let {
                    c.startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                }
            } catch (_: Exception) {
            }
            quitarLlamada(c)
            fin()
        } else {
            try { alPulsar?.invoke(false) } catch (_: Exception) {}
            quitarLlamada(c)
            rechazarEnServidor(c, de, fin)
        }
    }

    fun silenciar() = Timbre.detener()
    fun iniciarTimbre(c: Context) = Timbre.iniciar(c, "entrante")

    private fun quitarVentana(c: Context) {
        Timbre.detener()
        ventana?.let { quitar(c.getSystemService(Context.WINDOW_SERVICE) as WindowManager, it) }
        ventana = null
    }

    private const val NOTI_LLAMADA = 7001

    // Borra los avisos de mensajes, pero deja el de la llamada que está sonando
    fun quitarNotis(c: Context) {
        try {
            val nm = c.getSystemService(NotificationManager::class.java)
            for (n in nm.activeNotifications) if (n.id != NOTI_LLAMADA) nm.cancel(n.tag, n.id)
        } catch (_: Exception) {
        }
    }

    // La app ya está delante con su pantalla de llamada: la tarjeta flotante sobra y taparía los botones
    fun alAbrirseConLlamada() {
        if (System.currentTimeMillis() >= llamadaHasta) return
        principal.post {
            try {
                ventana?.let { quitar(it.context.getSystemService(Context.WINDOW_SERVICE) as WindowManager, it) }
            } catch (_: Exception) {
            }
            ventana = null
        }
    }

    // Con el móvil bloqueado o con la pantalla apagada, una ventana superpuesta queda oculta tras el bloqueo.
    // Una notificación de pantalla completa sí lo atraviesa: enciende la pantalla y abre la app (que ya
    // se muestra sobre el bloqueo mientras suena la llamada) con los botones de Atender y Colgar.
    // Si Android no permite la pantalla completa, al menos sale como aviso de llamada en el bloqueo.
    @Volatile private var avisoVez = 0L

    private fun avisoPantalla(c: Context, nombre: String, video: Boolean) {
        // La misma llamada llega por Google y por la app: la pantalla completa se lanza solo una vez
        val ahora = System.currentTimeMillis()
        if (ahora - avisoVez < 10000) return
        avisoVez = ahora
        try {
            val nm = c.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                nm.deleteNotificationChannel("llamada_pantalla")
                val ch = NotificationChannel("llamada_entrante", "Llamada entrante", NotificationManager.IMPORTANCE_HIGH)
                ch.setSound(null, null) // el timbre ya lo pone la app; así no suena doble
                ch.enableVibration(false)
                ch.setShowBadge(false)
                ch.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                nm.createNotificationChannel(ch)
            }
            val bandera = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            // Pantalla de llamada NATIVA: aparece al instante, sin esperar a que arranque Flutter
            val ver = Intent(c, LlamadaActivity::class.java)
                .putExtra("usuario", nombre).putExtra("video", video)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pi = PendingIntent.getActivity(c, NOTI_LLAMADA, ver, bandera)
            val atender = PendingIntent.getActivity(c, NOTI_LLAMADA + 1,
                Intent(c, LlamadaActivity::class.java).setAction(LlamadaActivity.ATENDER)
                    .putExtra("usuario", nombre).putExtra("video", video).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), bandera)
            val colgar = PendingIntent.getBroadcast(c, NOTI_LLAMADA + 2,
                Intent(c, AccionLlamada::class.java).putExtra("usuario", nombre), bandera)
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, "llamada_entrante") else Notification.Builder(c)
            b.setSmallIcon(R.drawable.ic_aviso)
                .setLargeIcon(Icon.createWithResource(c, R.drawable.aviso_color))
                .setContentTitle(nombre)
                .setContentText(if (video) "Videollamada entrante" else "Llamada entrante")
                .setCategory(Notification.CATEGORY_CALL)
                .setVisibility(Notification.VISIBILITY_PUBLIC)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setAutoCancel(true)
                .setContentIntent(pi)
                .setFullScreenIntent(pi, true)
            // Con el móvil en uso, o si Android no deja la pantalla completa, la notificación sale con Atender y Colgar
            if (Build.VERSION.SDK_INT >= 31) {
                val persona = android.app.Person.Builder().setName(nombre).setImportant(true).build()
                b.setStyle(Notification.CallStyle.forIncomingCall(persona, colgar, atender))
            } else {
                b.addAction(Notification.Action.Builder(Icon.createWithResource(c, R.drawable.ic_aviso), "Atender", atender).build())
                b.addAction(Notification.Action.Builder(Icon.createWithResource(c, R.drawable.ic_aviso), "Colgar", colgar).build())
            }
            @Suppress("DEPRECATION")
            if (Build.VERSION.SDK_INT < 26) b.setPriority(Notification.PRIORITY_MAX)
            if (Build.VERSION.SDK_INT >= 26) b.setTimeoutAfter(50000)
            nm.notify(NOTI_LLAMADA, b.build())
        } catch (_: Exception) {
        }
    }

    private class Contacto(val nombre: String, val foto: Bitmap?, val estado: String, val usuario: String)

    private fun datos(c: Context, usuario: String): Contacto {
        var nick = usuario
        var nombre = usuario
        var foto: Bitmap? = null
        var estado = "offline"
        try {
            val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
            val guardados = java.io.File(c.filesDir, "contactos.json")
            if (!guardados.exists() || guardados.length() < 3L) guardados.writeBytes(bajar("contacts", token))
            val lista = JSONArray(guardados.readText())
            for (i in 0 until lista.length()) {
                val x = lista.getJSONObject(i)
                if (x.optString("username") != usuario && x.optString("display_name") != usuario) continue
                nombre = x.optString("display_name", usuario)
                estado = x.optString("status", "offline")
                nick = x.optString("username")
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
        return Contacto(nombre, foto, estado, nick)
    }


    // Imagen de los recursos de Flutter (assets/imagenes), p. ej. los marcos y los botones
    private fun recurso(c: Context, nombre: String): Bitmap? = try {
        c.assets.open("flutter_assets/assets/imagenes/$nombre").use { BitmapFactory.decodeStream(it) }
    } catch (_: Exception) {
        null
    }

    // Foto dentro del marco de cristal del color del estado (el mismo de la ventana de contactos).
    // "hueco" es donde queda el marco visible; el marco trae su propia sombra alrededor.
    private fun fotoConMarco(l: Canvas, c: Context, hueco: RectF, foto: Bitmap?, estado: String) {
        val clave = when (estado) { "busy" -> "ocupado"; "away" -> "ausente"; "available" -> "disponible"; else -> "off" }
        val marco = recurso(c, "marco_$clave.png") ?: return
        val ex = hueco.width() / 363f   // el marco visible ocupa x 18..381 de 400
        val ey = hueco.height() / 362f  // y 15..377 de 396
        val izq = hueco.left - 18f * ex
        val arr = hueco.top - 15f * ey
        val dest = RectF(izq, arr, izq + 400f * ex, arr + 396f * ey)
        val pincel = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        l.drawBitmap(marco, null, dest, pincel)
        if (foto == null) return
        val aw = dest.width()
        val ah = dest.height()
        val agujero = RectF(dest.left + aw * 0.122f, dest.top + ah * 0.112f, dest.right - aw * 0.153f, dest.bottom - ah * 0.16f)
        val lado = minOf(foto.width, foto.height)
        val x = (foto.width - lado) / 2
        val y = (foto.height - lado) / 2
        l.save()
        val recorte = Path()
        recorte.addRoundRect(agujero, aw * 0.034f, aw * 0.034f, Path.Direction.CW)
        l.clipPath(recorte)
        l.drawBitmap(foto, Rect(x, y, x + lado, y + lado), agujero, pincel)
        l.restore()
    }

    // Tarjeta de llamada entrante: mismo fondo que los avisos, con los botones Atender y Colgar de la imagen modelo
    const val BTN_Y = 350f
    const val ATENDER_X = 450f
    const val COLGAR_X = 840f
    const val BTN_W = 350f
    const val BTN_H = 120f

    // Enciende la pantalla aunque el móvil esté dormido o bloqueado
    @Suppress("DEPRECATION")
    fun despertarPantalla(c: Context, ms: Long = 30000L) {
        try {
            val pm = c.getSystemService(Context.POWER_SERVICE) as PowerManager
            val w = pm.newWakeLock(
                PowerManager.FULL_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP or PowerManager.ON_AFTER_RELEASE,
                "msn:llamada"
            )
            w.acquire(ms)
        } catch (_: Exception) {
        }
    }

    class Tarjeta(val imagen: Bitmap, val usuario: String)

    // Dibuja la tarjeta de llamada (foto con marco, nombre y botones). Hay que llamarla fuera del hilo principal.
    fun tarjeta(c: Context, usuario: String, video: Boolean): Tarjeta {
        val d = datos(c, usuario)
        val sin = BitmapFactory.Options().apply { inScaled = false; inMutable = true }
        val img = BitmapFactory.decodeResource(c.resources, R.drawable.emergente_fondo, sin)
        val l = Canvas(img)
        val pincel = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        fotoConMarco(l, c, RectF(46f, 31f, 401f, 384f), d.foto, d.estado)
        recurso(c, "btn_atender.png")?.let { l.drawBitmap(it, null, RectF(ATENDER_X, BTN_Y, ATENDER_X + BTN_W, BTN_Y + BTN_H), pincel) }
        recurso(c, "btn_colgar.png")?.let { l.drawBitmap(it, null, RectF(COLGAR_X, BTN_Y, COLGAR_X + BTN_W, BTN_Y + BTN_H), pincel) }
        val tp = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 76f; color = Color.rgb(30, 40, 60); typeface = Typeface.DEFAULT_BOLD }
        l.drawText(TextUtils.ellipsize(d.nombre, tp, 600f, TextUtils.TruncateAt.END).toString(), 450f, 150f, tp)
        val sub = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 58f; color = Color.rgb(60, 75, 95) }
        l.drawText(if (video) "Videollamada entrante" else "Llamada entrante", 450f, 250f, sub)
        return Tarjeta(img, d.usuario)
    }

    fun llamada(c: Context, usuario: String, video: Boolean) {
        llamadaHasta = System.currentTimeMillis() + 60000
        val dormido = try {
            (c.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked ||
                !(c.getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        } catch (_: Exception) {
            false
        }
        despertarPantalla(c)
        if (dormido) {
            // Bloqueado o con la pantalla apagada: una ventana superpuesta quedaría tras el bloqueo.
            // La notificación de pantalla completa abre la pantalla de llamada nativa (LlamadaActivity).
            pendiente = null
            avisoPantalla(c, usuario, video)
            Timbre.iniciar(c, "entrante")
            val marca = llamadaHasta
            principal.postDelayed({
                if (llamadaHasta == marca && ventana == null && LlamadaActivity.actual == null) Timbre.detener()
            }, 50000)
            return
        }
        if (!puede(c)) return
        pendiente = null // un chat que quedó pendiente no debe abrirse encima de la llamada
        thread {
            val t = tarjeta(c, usuario, video)
            principal.post { enLlamada(c, t.imagen, t.usuario) }
        }
    }

    private fun enLlamada(c: Context, imagen: Bitmap, de: String) {
        if (appVisible) return // la app ya está delante con los botones de Atender y Colgar
        quitarVentana(c)
        val wm = c.getSystemService(Context.WINDOW_SERVICE) as WindowManager
        // Un aviso de mensaje (p. ej. "Llamada perdida") no puede quedar tapando los botones de Atender y Colgar
        actual?.let { quitar(wm, it) }
        val ancho = (c.resources.displayMetrics.widthPixels * 0.66f).toInt()
        val alto = ancho * imagen.height / imagen.width
        val vista = ImageView(c)
        vista.setImageBitmap(imagen)
        vista.scaleType = ImageView.ScaleType.FIT_XY
        vista.translationY = alto.toFloat()
        val marco = FrameLayout(c)
        marco.addView(vista, FrameLayout.LayoutParams(ancho, alto))
        @Suppress("DEPRECATION")
        val tipo = if (Build.VERSION.SDK_INT >= 26) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY else WindowManager.LayoutParams.TYPE_PHONE
        @Suppress("DEPRECATION")
        val banderas = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
            WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED
        val p = WindowManager.LayoutParams(ancho, alto, tipo, banderas, PixelFormat.TRANSLUCENT)
        p.gravity = Gravity.BOTTOM or Gravity.END
        vista.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                val x = e.x / ancho * imagen.width
                val y = e.y / alto * imagen.height
                // La X (arriba a la derecha) solo cierra la tarjeta; la llamada sigue sonando en la app
                if (x > imagen.width * 0.83f && y < imagen.height * 0.22f) {
                    quitarLlamada(c)
                    return@setOnTouchListener true
                }
                quitarLlamada(c)
                val atender = y in BTN_Y..(BTN_Y + BTN_H) && x in ATENDER_X..(ATENDER_X + BTN_W)
                val colgar = y in BTN_Y..(BTN_Y + BTN_H) && x in COLGAR_X..(COLGAR_X + BTN_W)
                if (atender || colgar) {
                    respuesta = if (atender) "ok" else "no"
                    respuestaHasta = System.currentTimeMillis() + 25000
                }
                pendiente = null
                // Colgar: si la app ya está viva se avisa al momento; si no, Dart lo aplica cuando llegue la llamada
                if (colgar) {
                    alPulsar?.invoke(false)
                    rechazarEnServidor(c, de) // avisa al que llama aunque la app no pueda hacerlo
                }
                // Atender (y tocar fuera de los botones) abre la app; la llamada se contesta ya con la app delante
                if (atender) alPulsar?.invoke(true)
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
        Timbre.iniciar(c, "entrante") // suena en el altavoz hasta que se atienda, se cuelgue o se cierre
        vista.animate().translationY(0f).setDuration(500).start()
        principal.postDelayed({ if (ventana === marco) quitarLlamada(c) }, 50000)
    }
    private const val BASE = "https://msn.jctecnologia.xyz/api/"

    // Colgar desde la tarjeta: se le dice directamente al servidor, para que el que llama lo sepa al momento
    private fun rechazarEnServidor(c: Context, de: String, fin: () -> Unit = {}) {
        if (de.isEmpty()) {
            fin()
            return
        }
        thread {
            try {
                val real = datos(c, de).usuario // por si llegó el nombre visible en vez del usuario
                val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
                val h = URL(BASE + "llamada/rechazar").openConnection() as HttpURLConnection
                h.requestMethod = "POST"
                h.doOutput = true
                h.setRequestProperty("Authorization", "Bearer $token")
                h.setRequestProperty("Content-Type", "application/json")
                h.connectTimeout = 4000
                h.readTimeout = 4000
                h.outputStream.use { it.write(JSONObject().put("de", real).toString().toByteArray()) }
                h.responseCode
                h.disconnect()
            } catch (_: Exception) {
            } finally {
                fin()
            }
        }
    }
    private val principal = Handler(Looper.getMainLooper())
    private var actual: View? = null
    private var ultimoTexto = ""
    private var ultimaVez = 0L
    private var ultimoDeApp = false

    // Android 14+ pide activar a mano las notificaciones a pantalla completa en apps que no son de llamadas
    private fun pantallaCompleta(c: Context): Boolean =
        Build.VERSION.SDK_INT < 34 || c.getSystemService(NotificationManager::class.java).canUseFullScreenIntent()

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
        if (cual == "info") return mapOf("superponer" to puede(a), "xiaomi" to xiaomi, "bateria" to sinRestriccion(a), "pantalla" to pantallaCompleta(a), "carga" to (a.getSystemService(Context.BATTERY_SERVICE) as android.os.BatteryManager).getIntProperty(android.os.BatteryManager.BATTERY_PROPERTY_CAPACITY))
        if (cual == "pantalla") {
            if (Build.VERSION.SDK_INT >= 34 && abrir(a, Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, paquete))) return true
            return abrir(a, detalles)
        }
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
        if (ventana != null) return // hay una llamada sonando: ningún aviso encima
        if (repetida || !puede(c)) {
            if (usuario != null) Sonido.tocar(c, "mensaje") {}
            return
        }
        thread {
            var nombre = titulo ?: usuario ?: "Messenger"
            var foto: Bitmap? = null
            var estado = "offline"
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
                        estado = x.optString("status", "offline")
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
            val imagen = dibujar(c, nombre, texto, foto, estado)
            principal.post {
                if (usuario != null) Sonido.tocar(c, "mensaje") { enPantalla(c, imagen, chat ?: usuario ?: nombre) } else enPantalla(c, imagen, chat ?: usuario ?: nombre)
            }
            if (estaba) actualizar()
        }
    }

    // Medidas sobre el fondo de 1276 x 768, siguiendo la imagen "modelo"
    private fun dibujar(c: Context, nombre: String, texto: String, foto: Bitmap?, estado: String): Bitmap {
        val sin = BitmapFactory.Options().apply { inScaled = false; inMutable = true }
        val fondo = BitmapFactory.decodeResource(c.resources, R.drawable.emergente_fondo, sin)
        val lienzo = Canvas(fondo)
        val pincel = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
        val hueco = RectF(46f, 31f, 401f, 384f)
        fotoConMarco(lienzo, c, hueco, foto, estado)
        val tp = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 66f; color = Color.rgb(5, 12, 40) }
        val negrita = TextPaint(tp).apply { typeface = android.graphics.Typeface.DEFAULT_BOLD }
        val corto = TextUtils.ellipsize(nombre, negrita, 500f, TextUtils.TruncateAt.END).toString()
        lienzo.drawText(corto, 440f, 140f, negrita)
        lienzo.drawText(" dice:", 440f + negrita.measureText(corto), 140f, tp)
        lienzo.save()
        lienzo.translate(440f, 170f)
        StaticLayout.Builder.obtain(texto, 0, texto.length, tp, 720)
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setMaxLines(2)
            .setEllipsize(TextUtils.TruncateAt.END)
            .build().draw(lienzo)
        lienzo.restore()
        tp.color = Color.rgb(0, 102, 204)
        tp.textSize = 56f
        tp.textAlign = Paint.Align.LEFT
        lienzo.drawText("Opciones", 622f, 436f, tp)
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
        if (ventana != null) return // el aviso llegó tarde: la tarjeta de llamada va primero
        // Una ventana superpuesta queda escondida detrás del bloqueo: ahí hace falta una pantalla propia
        val bloqueado = try {
            (c.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked ||
                !(c.getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        } catch (_: Exception) {
            false
        }
        if (bloqueado) {
            TarjetaActivity.imagen = imagen
            TarjetaActivity.destino = destino
            despertarPantalla(c, 8000L)
            try {
                c.startActivity(Intent(c, TarjetaActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_: Exception) {
            }
            return
        }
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

    // Usuario de un contacto a partir del título del aviso (solo con lo guardado en el móvil, sin internet)
    private fun usuarioLocal(c: Context, titulo: String): String? {
        try {
            val f = java.io.File(c.filesDir, "contactos.json")
            if (!f.exists()) return null
            val lista = JSONArray(f.readText())
            for (i in 0 until lista.length()) {
                val x = lista.getJSONObject(i)
                val u = x.optString("username")
                val n = x.optString("display_name")
                if (u.isEmpty()) continue
                if (titulo == u || titulo == n) return u
                if (n.isNotEmpty() && titulo.startsWith("$n ")) return u
            }
        } catch (_: Exception) {
        }
        return null
    }

    // Envía una respuesta escrita en la notificación (sin abrir la app)
    fun enviarMensaje(c: Context, para: String, texto: String, fin: (Boolean) -> Unit) {
        thread {
            var ok = false
            try {
                val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
                val h = URL(BASE + "messages/" + Uri.encode(para)).openConnection() as HttpURLConnection
                h.requestMethod = "POST"
                h.doOutput = true
                h.setRequestProperty("Authorization", "Bearer $token")
                h.setRequestProperty("Content-Type", "application/json")
                h.connectTimeout = 8000
                h.readTimeout = 8000
                h.outputStream.use { it.write(JSONObject().put("text", texto).toString().toByteArray()) }
                ok = h.responseCode in 200..299
                h.disconnect()
            } catch (_: Exception) {
            }
            principal.post { fin(ok) }
        }
    }

    // Añade el icono a color a la notificación que ha creado Firebase, y el botón Responder
    fun ponerIcono(c: Context) {
        if (Build.VERSION.SDK_INT < 24) return
        val nm = c.getSystemService(NotificationManager::class.java)
        for (n in nm.activeNotifications) {
            if (n.id == NOTI_LLAMADA) continue
            if (n.notification.getLargeIcon() != null) continue
            val b = Notification.Builder.recoverBuilder(c, n.notification)
                .setLargeIcon(Icon.createWithResource(c, R.drawable.aviso_color))
                .setOnlyAlertOnce(true)
            try {
                val titulo = n.notification.extras.getCharSequence(Notification.EXTRA_TITLE)?.toString() ?: ""
                val para = usuarioLocal(c, titulo)
                if (para != null && n.notification.actions == null) {
                    val entrada = android.app.RemoteInput.Builder("texto").setLabel("Escribe tu respuesta").build()
                    val intento = Intent(c, RespuestaRapida::class.java)
                        .putExtra("usuario", para).putExtra("id", n.id).putExtra("tag", n.tag)
                    val bandera = PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0)
                    val pi = PendingIntent.getBroadcast(c, (n.tag?.hashCode() ?: 0) xor n.id, intento, bandera)
                    b.addAction(Notification.Action.Builder(Icon.createWithResource(c, R.drawable.ic_aviso), "Responder", pi)
                        .addRemoteInput(entrada).build())
                }
            } catch (_: Exception) {
            }
            nm.notify(n.tag, n.id, b.build())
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
        // Timbres de llamada (se repiten hasta pedir que paren)
        if (nombre.startsWith("timbre_")) {
            when (nombre) {
                "timbre_entrante" -> Timbre.iniciar(c, "entrante")
                "timbre_saliente" -> Timbre.iniciar(c, "saliente")
                else -> Timbre.detener()
            }
            alSonar()
            return
        }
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

// Timbre de las llamadas, en bucle: "entrante" (galaxy bells, por el altavoz) o "saliente" (el tono de llamando)
object Timbre {
    private var mp: android.media.MediaPlayer? = null
    private var cual = ""

    @Synchronized
    fun iniciar(c: Context, que: String) {
        if (mp != null && cual == que) return
        detener()
        try {
            val nombre = if (que == "entrante") "timbre.mp3" else "llamando.mp3"
            val f = java.io.File(c.cacheDir, nombre)
            if (!f.exists() || f.length() == 0L) {
                c.assets.open("flutter_assets/assets/sonidos/$nombre").use { i -> f.outputStream().use { o -> i.copyTo(o) } }
            }
            val usos = if (que == "entrante") AudioAttributes.USAGE_MEDIA else AudioAttributes.USAGE_VOICE_COMMUNICATION
            val p = android.media.MediaPlayer()
            p.setAudioAttributes(AudioAttributes.Builder().setUsage(usos).setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
            p.setDataSource(f.path)
            p.isLooping = true
            p.prepare()
            p.start()
            mp = p
            cual = que
        } catch (_: Exception) {
            mp = null
            cual = ""
        }
    }

    @Synchronized
    fun detener() {
        try { mp?.stop() } catch (_: Exception) {}
        try { mp?.release() } catch (_: Exception) {}
        mp = null
        cual = ""
    }
}

// La ventanita de un mensaje encima de la pantalla de bloqueo, abajo a la derecha
class TarjetaActivity : Activity() {
    companion object {
        @Volatile var imagen: Bitmap? = null
        @Volatile var destino = ""
    }

    private val principal = Handler(Looper.getMainLooper())
    private val cerrarSola = Runnable { finish() }

    override fun onCreate(estado: Bundle?) {
        super.onCreate(estado)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        @Suppress("DEPRECATION")
        window.addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
            WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        pintar()
    }

    // Llega otro mensaje mientras la ventanita está puesta
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        pintar()
    }

    private fun pintar() {
        val img = imagen ?: return finish()
        val ancho = (resources.displayMetrics.widthPixels * 0.72f).toInt()
        val alto = ancho * img.height / img.width
        val vista = ImageView(this)
        vista.setImageBitmap(img)
        vista.scaleType = ImageView.ScaleType.FIT_XY
        val fondo = FrameLayout(this)
        fondo.addView(vista, FrameLayout.LayoutParams(ancho, alto, Gravity.BOTTOM or Gravity.END))
        fondo.setOnClickListener { finish() } // tocar fuera la cierra
        vista.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) {
                // La X (arriba a la derecha) solo cierra; el resto abre el chat (Android pedirá desbloquear)
                if (!(e.x > ancho * 0.83f && e.y < alto * 0.3f)) {
                    Emergente.pendiente = destino
                    Emergente.alTocar?.invoke()
                    if (Build.VERSION.SDK_INT >= 26) {
                        (getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager).requestDismissKeyguard(this, null)
                    }
                    packageManager.getLaunchIntentForPackage(packageName)?.let {
                        startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                    }
                }
                finish()
            }
            true
        }
        setContentView(fondo)
        principal.removeCallbacks(cerrarSola)
        principal.postDelayed(cerrarSola, 8000)
    }

    override fun onDestroy() {
        principal.removeCallbacks(cerrarSola)
        super.onDestroy()
    }
}

// Recibe el aviso de Google aunque la app esté cerrada
class ReceptorEmergente : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val titulo = i.getStringExtra("gcm.notification.title") ?: i.getStringExtra("title")
        val texto = i.getStringExtra("gcm.notification.body") ?: i.getStringExtra("body") ?: return
        // Las noticias salen como aviso normal, no como ventana de chat
        if (i.getStringExtra("from")?.startsWith("/topics/noticias_") == true) return
        val app = c.applicationContext
        Recordatorios.recibir(app, texto)
        if (Emergente.appVisible) return
        val pendiente = goAsync()
        val t = texto.lowercase()
        if (t.contains("llamada entrante")) {
            Emergente.respuesta = null // lo pulsado en una llamada anterior no vale para esta
            Emergente.llamada(app, titulo ?: "", t.contains("videollamada"))
        } else {
            // El que llamaba ha colgado: se corta el timbre y se cierra la pantalla de llamada
            if (t.contains("llamada perdida")) Emergente.quitarLlamada(app)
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
