package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.*
import android.graphics.drawable.Icon
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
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
    private const val BASE = "https://msn.jctecnologia.xyz/api/"
    private val principal = Handler(Looper.getMainLooper())
    private var actual: View? = null
    private var ultimoTexto = ""
    private var ultimaVez = 0L

    private fun puede(c: Context) = Build.VERSION.SDK_INT < 23 || Settings.canDrawOverlays(c)

    fun pedirPermiso(a: Activity) {
        if (puede(a)) return
        a.startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION, Uri.parse("package:" + a.packageName)))
    }

    private fun bajar(ruta: String, token: String): ByteArray {
        val h = URL(BASE + ruta).openConnection() as HttpURLConnection
        h.setRequestProperty("Authorization", "Bearer $token")
        h.connectTimeout = 3000
        h.readTimeout = 3000
        return h.inputStream.use { it.readBytes() }
    }

    // Busca al remitente (por usuario o por nombre) y pinta la ventana
    fun mostrar(c: Context, usuario: String?, titulo: String?, texto: String) {
        synchronized(this) {
            val ahora = System.currentTimeMillis()
            if (texto == ultimoTexto && ahora - ultimaVez < 6000) return
            ultimoTexto = texto
            ultimaVez = ahora
        }
        if (!puede(c)) return
        thread {
            var nombre = titulo ?: usuario ?: "Messenger"
            var foto: Bitmap? = null
            try {
                val token = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE).getString("flutter.token", "") ?: ""
                val lista = JSONArray(String(bajar("contacts", token)))
                for (i in 0 until lista.length()) {
                    val x = lista.getJSONObject(i)
                    val n = x.optString("display_name")
                    val es = if (usuario != null) x.optString("username") == usuario else n.isNotEmpty() && (titulo ?: "").startsWith(n)
                    if (!es) continue
                    if (usuario != null) nombre = n
                    val v = x.optInt("avatar", 0)
                    if (v > 0) {
                        val datos = bajar("avatar/" + x.optString("username") + "?v=" + v, token)
                        foto = BitmapFactory.decodeByteArray(datos, 0, datos.size)
                    }
                    break
                }
            } catch (_: Exception) {
            }
            val imagen = dibujar(c, nombre, texto, foto)
            principal.post { enPantalla(c, imagen) }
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
        lienzo.drawText(TextUtils.ellipsize(nombre, tp, 660f, TextUtils.TruncateAt.END).toString(), 525f, 343f, tp)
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
    private fun enPantalla(c: Context, imagen: Bitmap) {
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
            }, 2000)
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

// Recibe el aviso de Google aunque la app esté cerrada
class ReceptorEmergente : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        if (Emergente.appVisible) return
        val titulo = i.getStringExtra("gcm.notification.title") ?: i.getStringExtra("title")
        val texto = i.getStringExtra("gcm.notification.body") ?: i.getStringExtra("body") ?: return
        val app = c.applicationContext
        val pendiente = goAsync()
        Emergente.mostrar(app, null, titulo, texto)
        val h = Handler(Looper.getMainLooper())
        h.postDelayed({ Emergente.ponerIcono(app) }, 900)
        h.postDelayed({
            Emergente.ponerIcono(app)
            pendiente.finish()
        }, 5000)
    }
}
