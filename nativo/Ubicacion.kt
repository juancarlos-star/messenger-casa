package xyz.jctecnologia.msn_casa

import android.annotation.SuppressLint
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import java.net.HttpURLConnection
import java.net.URL

// Envía la posición cada 30 s mientras dura el plazo, aunque la app esté cerrada
class ServicioUbicacion : Service(), LocationListener {
    private val reloj = Handler(Looper.getMainLooper())
    private var ultima: Location? = null
    private var url = ""
    private var token = ""
    private var fin = 0L
    private var enviada = false

    private val ciclo = object : Runnable {
        override fun run() {
            if (System.currentTimeMillis() >= fin) return stopSelf()
            enviar()
            reloj.postDelayed(this, 30000)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    @SuppressLint("MissingPermission")
    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        url = intent.getStringExtra("url") ?: ""
        token = intent.getStringExtra("token") ?: ""
        val minutos = intent.getIntExtra("minutos", 15)
        fin = System.currentTimeMillis() + minutos * 60000L
        enviada = false
        try {
            aviso()
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            lm.removeUpdates(this)
            for (p in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
                if (!lm.allProviders.contains(p)) continue
                lm.requestLocationUpdates(p, 10000L, 0f, this, Looper.getMainLooper())
                val vieja = lm.getLastKnownLocation(p)
                if (vieja != null && System.currentTimeMillis() - vieja.time < 120000) onLocationChanged(vieja)
            }
            reloj.removeCallbacks(ciclo)
            reloj.postDelayed(ciclo, 30000)
        } catch (e: Exception) {
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun aviso() {
        val canal = "ubicacion"
        val b = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java)
                .createNotificationChannel(NotificationChannel(canal, "Ubicación en directo", NotificationManager.IMPORTANCE_LOW))
            Notification.Builder(this, canal)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        val abrir = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE
        )
        val n = b.setSmallIcon(applicationInfo.icon).setContentTitle("Estás compartiendo tu ubicación")
            .setContentText("Toca para abrir la app y detenerlo").setContentIntent(abrir).setOngoing(true).build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(32, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
        } else {
            startForeground(32, n)
        }
    }

    override fun onLocationChanged(l: Location) {
        // No se cambia una posición precisa y reciente por otra mucho peor
        val a = ultima
        if (a != null && l.accuracy > a.accuracy * 3 && l.time - a.time < 60000) return
        ultima = l
        if (!enviada) enviar()
    }

    private fun enviar() {
        val l = ultima ?: return
        enviada = true
        val destino = url
        val clave = token
        Thread {
            try {
                val c = URL(destino).openConnection() as HttpURLConnection
                c.requestMethod = "PUT"
                c.connectTimeout = 15000
                c.readTimeout = 15000
                c.doOutput = true
                c.setRequestProperty("Content-Type", "application/json")
                c.setRequestProperty("Authorization", "Bearer $clave")
                c.outputStream.use { it.write("{\"lat\":${l.latitude},\"lon\":${l.longitude}}".toByteArray()) }
                val codigo = c.responseCode
                c.disconnect()
                // Terminada o borrada desde el servidor
                if (destino == url && (codigo == 410 || codigo == 404 || codigo == 401 || codigo == 403)) reloj.post { stopSelf() }
            } catch (_: Exception) {}
        }.start()
    }

    @Deprecated("Android antiguo lo exige")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {}

    override fun onDestroy() {
        reloj.removeCallbacks(ciclo)
        (getSystemService(Context.LOCATION_SERVICE) as LocationManager).removeUpdates(this)
        super.onDestroy()
    }
}
