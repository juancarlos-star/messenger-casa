package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.MotionEvent
import android.view.ViewGroup
import android.view.WindowManager
import android.widget.Button
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.concurrent.thread

// Pantalla de llamada entrante 100 % nativa. Android la abre encima del bloqueo y enciende la pantalla
// (notificación de pantalla completa), y sale al instante porque no espera a que arranque Flutter.
// Atender abre la app con la llamada ya contestada; Colgar rechaza la llamada en el servidor.
class LlamadaActivity : Activity() {
    companion object {
        const val ATENDER = "xyz.jctecnologia.msn_casa.ATENDER"
        @Volatile var actual: LlamadaActivity? = null

        fun cerrar() {
            val a = actual ?: return
            a.runOnUiThread { a.cerrarPantalla() }
        }
    }

    private val principal = Handler(Looper.getMainLooper())
    private var usuario = ""
    private var video = false
    private var resuelto = false
    private var reanudada = false
    private var accion = ""
    private var vez = 0
    private lateinit var raiz: FrameLayout

    private val limite = Runnable {
        if (!resuelto) {
            resuelto = true
            Emergente.quitarLlamada(applicationContext)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        actual = this
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        }
        @Suppress("DEPRECATION")
        val banderas = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON or
            (if (Build.VERSION.SDK_INT < 27) WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON else 0)
        window.addFlags(banderas)
        raiz = FrameLayout(this)
        raiz.fitsSystemWindows = true
        val fondo = GradientDrawable(GradientDrawable.Orientation.TOP_BOTTOM, intArrayOf(Color.rgb(11, 42, 74), Color.rgb(21, 101, 168)))
        raiz.background = fondo
        setContentView(raiz)
        procesar(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        procesar(intent)
        if (reanudada) ejecutarPendiente()
    }

    override fun onResume() {
        super.onResume()
        reanudada = true
        ejecutarPendiente()
    }

    override fun onPause() {
        reanudada = false
        super.onPause()
    }

    override fun onDestroy() {
        principal.removeCallbacks(limite)
        if (actual === this) actual = null
        // Si se cierra sin haber contestado ni colgado (atrás, tarjeta cerrada con la X), el timbre se calla
        if (!resuelto) Emergente.silenciar()
        super.onDestroy()
    }

    @Deprecated("Atrás solo cierra esta pantalla; la notificación sigue con Atender y Colgar")
    override fun onBackPressed() {
        cerrarPantalla()
    }

    private fun procesar(i: Intent?) {
        usuario = i?.getStringExtra("usuario") ?: ""
        video = i?.getBooleanExtra("video", false) == true
        resuelto = false
        accion = i?.action ?: ""
        // Atender desde la notificación: se ejecuta en onResume, con la pantalla ya delante
        if (accion == ATENDER) return
        Emergente.iniciarTimbre(applicationContext)
        principal.removeCallbacks(limite)
        principal.postDelayed(limite, 50000)
        sencilla()
        val mia = ++vez
        thread {
            try {
                val t = Emergente.tarjeta(applicationContext, usuario, video)
                principal.post { if (mia == vez && !resuelto && !isFinishing) conTarjeta(t) }
            } catch (_: Exception) {
            }
        }
    }

    private fun ejecutarPendiente() {
        val a = accion
        accion = ""
        if (a == ATENDER) atender()
    }

    // Lo primero que se ve (al instante): nombre y dos botones grandes
    private fun sencilla() {
        raiz.removeAllViews()
        val col = LinearLayout(this)
        col.orientation = LinearLayout.VERTICAL
        col.gravity = Gravity.CENTER
        val nombre = TextView(this)
        nombre.text = usuario
        nombre.setTextColor(Color.WHITE)
        nombre.textSize = 34f
        nombre.typeface = Typeface.DEFAULT_BOLD
        nombre.gravity = Gravity.CENTER
        val sub = TextView(this)
        sub.text = if (video) "Videollamada entrante" else "Llamada entrante"
        sub.setTextColor(Color.rgb(208, 228, 247))
        sub.textSize = 20f
        sub.gravity = Gravity.CENTER
        sub.setPadding(0, 12, 0, 80)
        val fila = LinearLayout(this)
        fila.orientation = LinearLayout.HORIZONTAL
        fila.addView(boton("Colgar", Color.rgb(211, 47, 47)) { colgar() })
        fila.addView(boton("Atender", Color.rgb(46, 158, 79)) { atender() })
        col.addView(nombre)
        col.addView(sub)
        col.addView(fila, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT))
        raiz.addView(col, FrameLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
    }

    private fun boton(texto: String, color: Int, alPulsar: () -> Unit): Button {
        val b = Button(this)
        b.text = texto
        b.setTextColor(Color.WHITE)
        b.textSize = 20f
        b.isAllCaps = false
        val f = GradientDrawable()
        f.setColor(color)
        f.cornerRadius = 90f
        b.background = f
        b.setOnClickListener { alPulsar() }
        val p = LinearLayout.LayoutParams(0, 190, 1f)
        p.setMargins(28, 0, 28, 0)
        b.layoutParams = p
        return b
    }

    // Cuando está lista, la tarjeta con tu diseño (foto con marco y botones) sustituye a la sencilla
    private fun conTarjeta(t: Emergente.Tarjeta) {
        usuario = t.usuario
        val img = t.imagen
        val ancho = (resources.displayMetrics.widthPixels * 0.94f).toInt()
        val alto = ancho * img.height / img.width
        val v = ImageView(this)
        v.setImageBitmap(img)
        v.scaleType = ImageView.ScaleType.FIT_XY
        v.setOnTouchListener { _, e ->
            if (e.action == MotionEvent.ACTION_UP) tocar(e.x / ancho * img.width, e.y / alto * img.height, img.width.toFloat(), img.height.toFloat())
            true
        }
        raiz.removeAllViews()
        raiz.addView(v, FrameLayout.LayoutParams(ancho, alto, Gravity.CENTER))
    }

    private fun tocar(x: Float, y: Float, w: Float, h: Float) {
        if (x > w * 0.83f && y < h * 0.22f) { // la X: solo cierra la pantalla
            cerrarPantalla()
            return
        }
        val dentro = y >= Emergente.BTN_Y && y <= Emergente.BTN_Y + Emergente.BTN_H
        if (dentro && x >= Emergente.ATENDER_X && x <= Emergente.ATENDER_X + Emergente.BTN_W) atender()
        else if (dentro && x >= Emergente.COLGAR_X && x <= Emergente.COLGAR_X + Emergente.BTN_W) colgar()
    }

    private fun atender() {
        if (resuelto) return
        resuelto = true
        principal.removeCallbacks(limite)
        Emergente.responderLlamada(applicationContext, true, usuario)
        cerrarPantalla()
    }

    private fun colgar() {
        if (resuelto) return
        resuelto = true
        principal.removeCallbacks(limite)
        Emergente.responderLlamada(applicationContext, false, usuario)
        cerrarPantalla()
    }

    fun cerrarPantalla() {
        if (!isFinishing) finishAndRemoveTask()
    }
}

// Botón Colgar de la notificación de llamada: rechaza sin abrir la app
class AccionLlamada : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val de = i.getStringExtra("usuario") ?: ""
        val espera = goAsync()
        Emergente.responderLlamada(c.applicationContext, false, de) { espera.finish() }
    }
}
