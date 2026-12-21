package xyz.jctecnologia.msn_casa

import android.app.NotificationManager
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.widget.Toast

// Respuesta escrita directamente en la notificación de un mensaje
class RespuestaRapida : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val texto = RemoteInput.getResultsFromIntent(i)?.getCharSequence("texto")?.toString()?.trim() ?: ""
        val para = i.getStringExtra("usuario") ?: ""
        if (texto.isEmpty() || para.isEmpty()) return
        val id = i.getIntExtra("id", 0)
        val tag = i.getStringExtra("tag")
        val app = c.applicationContext
        val espera = goAsync()
        Emergente.enviarMensaje(app, para, texto) { ok ->
            try {
                if (ok) app.getSystemService(NotificationManager::class.java).cancel(tag, id)
                else Toast.makeText(app, "No se pudo enviar la respuesta", Toast.LENGTH_LONG).show()
            } catch (_: Exception) {
            }
            espera.finish()
        }
    }
}
