package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.util.Rational
import io.flutter.plugin.common.MethodChannel

// Imagen en imagen y compartir pantalla
object Pantalla {
    var pipPermitido = false
    var alCambiarPip: ((Boolean) -> Unit)? = null
    var pendiente: MethodChannel.Result? = null

    // Al salir de la app con una videollamada en marcha, se queda en una ventanita
    fun entrarPip(a: Activity) {
        if (!pipPermitido || Build.VERSION.SDK_INT < 26) return
        try {
            a.enterPictureInPictureMode(PictureInPictureParams.Builder().setAspectRatio(Rational(9, 16)).build())
        } catch (_: Exception) {}
    }

    // Android exige un servicio visible antes de capturar la pantalla; se responde cuando ya está en marcha
    fun iniciar(a: Activity, res: MethodChannel.Result) {
        pendiente = res
        try {
            val i = Intent(a, ServicioPantalla::class.java)
            if (Build.VERSION.SDK_INT >= 26) a.startForegroundService(i) else a.startService(i)
        } catch (e: Exception) {
            responder(false)
        }
    }

    fun responder(ok: Boolean) {
        pendiente?.success(ok)
        pendiente = null
    }

    fun parar(a: Activity) {
        a.stopService(Intent(a, ServicioPantalla::class.java))
    }
}

class ServicioPantalla : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            val canal = "pantalla"
            val b = if (Build.VERSION.SDK_INT >= 26) {
                getSystemService(NotificationManager::class.java)
                    .createNotificationChannel(NotificationChannel(canal, "Compartir pantalla", NotificationManager.IMPORTANCE_LOW))
                Notification.Builder(this, canal)
            } else {
                @Suppress("DEPRECATION")
                Notification.Builder(this)
            }
            val abrir = PendingIntent.getActivity(
                this, 0, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE
            )
            val n = b.setSmallIcon(applicationInfo.icon).setContentTitle("Estás compartiendo tu pantalla")
                .setContentText("Toca para volver a la llamada").setContentIntent(abrir).setOngoing(true).build()
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(31, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
            } else {
                startForeground(31, n)
            }
            Pantalla.responder(true)
        } catch (e: Exception) {
            Pantalla.responder(false)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    // Si se cierra la app, no queda el aviso colgado
    override fun onTaskRemoved(rootIntent: Intent?) {
        stopSelf()
    }
}
