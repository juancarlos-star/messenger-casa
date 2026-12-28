package xyz.jctecnologia.msn_casa

import android.app.*
import android.content.*
import android.media.*
import android.net.Uri
import android.os.Bundle
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.*

object Recordatorios {
    private fun prefs(c: Context) = c.getSharedPreferences("recordatorios", 0)
    @Synchronized fun todos(c: Context) = JSONArray(prefs(c).getString("lista", "[]"))
    private fun guardar(c: Context, a: JSONArray) { prefs(c).edit().putString("lista", a.toString()).commit() }
    fun buscar(c: Context, id: String): JSONObject? = todos(c).let { a -> (0 until a.length()).map { a.getJSONObject(it) }.find { it.getString("id") == id } }

    @Synchronized fun cambiar(c: Context, id: String, nuevo: JSONObject?) {
        val a = todos(c); val r = JSONArray()
        for (i in 0 until a.length()) if (a.getJSONObject(i).getString("id") != id) r.put(a.getJSONObject(i))
        if (nuevo != null) r.put(nuevo)
        guardar(c, r)
    }

    private fun aviso(c: Context, id: String, t: Long) = PendingIntent.getBroadcast(c, 0,
        Intent(c, ReceptorRecordatorio::class.java).setData(Uri.parse("rec://$id/$t")),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun programar(c: Context, r: JSONObject, poner: Boolean) {
        val am = c.getSystemService(AlarmManager::class.java)
        val horas = r.getJSONArray("horas")
        for (i in 0 until horas.length()) {
            val t = horas.getLong(i)
            val p = aviso(c, r.getString("id"), t)
            if (!poner) am.cancel(p)
            else if (t > System.currentTimeMillis()) try { am.setAlarmClock(AlarmManager.AlarmClockInfo(t, p), p) }
            catch (e: SecurityException) { am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, p) }
        }
    }

    fun notificar(c: Context, r: JSONObject) {
        val alarma = r.optBoolean("alarma")
        val canal = if (alarma) "rec_alarma" else "rec_aviso"
        val nm = c.getSystemService(NotificationManager::class.java)
        val ch = NotificationChannel(canal, if (alarma) "Alarmas de recordatorio" else "Recordatorios", NotificationManager.IMPORTANCE_HIGH)
        if (alarma) ch.setSound(RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM),
            AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build())
        nm.createNotificationChannel(ch)
        val id = r.getString("id")
        val ver = PendingIntent.getActivity(c, 0, Intent(c, VerRecordatorio::class.java).setData(Uri.parse("ver://$id")),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val otra = PendingIntent.getBroadcast(c, 0, Intent(c, ReceptorRecordatorio::class.java).setData(Uri.parse("otra://$id/0")),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val n = Notification.Builder(c, canal).setSmallIcon(R.drawable.ic_aviso).setContentTitle("⏰ Recordatorio")
            .setContentText(r.getString("texto")).setContentIntent(ver).setDeleteIntent(otra).setOngoing(true).setAutoCancel(false).build()
        if (alarma) n.flags = n.flags or Notification.FLAG_INSISTENT
        nm.notify(id, 7, n)
    }

    // Recordatorio compartido: 📅[rec id,fin,primero,cada,alarma] texto
    @Synchronized fun recibir(c: Context, mensaje: String) {
        val m = Regex("""📅\[rec (\w+),(\w+),(\w+),(\d+),([01])\] ([\s\S]*)""").find(mensaje) ?: return
        val (id, f, p, n, a, texto) = m.destructured
        val hechos = prefs(c).getStringSet("recibidos", emptySet())!!
        if (id in hechos) return
        val fin = f.toLong(36)
        val ahora = System.currentTimeMillis()
        val horas = mutableListOf<Long>()
        if (n.toInt() > 0) {
            val cal = java.util.Calendar.getInstance()
            cal.timeInMillis = p.toLong(36)
            while (cal.timeInMillis < fin) {
                if (cal.timeInMillis > ahora) horas.add(cal.timeInMillis)
                cal.add(java.util.Calendar.DAY_OF_MONTH, n.toInt())
            }
        }
        if (fin > ahora) horas.add(fin)
        prefs(c).edit().putStringSet("recibidos", hechos + id).commit()
        if (horas.isEmpty()) return
        val r = JSONObject().put("id", "c$id").put("texto", texto).put("fin", fin)
            .put("horas", JSONArray(horas.takeLast(60))).put("alarma", a == "1").put("nuevo", false)
        cambiar(c, "c$id", r)
        programar(c, r, true)
    }

    fun canal(c: Context, m: BinaryMessenger) {
        MethodChannel(m, "recordatorios").setMethodCallHandler { l, res ->
            when (l.method) {
                "lista" -> res.success(todos(c).toString())
                "guardar" -> { val r = JSONObject(l.arguments as String); cambiar(c, r.getString("id"), r); programar(c, r, true); res.success(null) }
                "recibir" -> { recibir(c, l.arguments as String); res.success(null) }
                "borrar", "visto" -> {
                    val id = l.arguments as String
                    buscar(c, id)?.let {
                        if (l.method == "borrar") { programar(c, it, false); cambiar(c, id, null) }
                        else cambiar(c, id, it.put("nuevo", false))
                    }
                    c.getSystemService(NotificationManager::class.java).cancel(id, 7)
                    res.success(null)
                }
                else -> res.notImplemented()
            }
        }
    }
}

class ReceptorRecordatorio : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) {
        val d = i.data
        if (d == null) { // móvil reiniciado o app actualizada
            val a = Recordatorios.todos(c)
            for (k in 0 until a.length()) a.getJSONObject(k).let {
                Recordatorios.programar(c, it, true)
                if (it.optBoolean("nuevo")) Recordatorios.notificar(c, it)
            }
            return
        }
        val r = Recordatorios.buscar(c, d.host ?: return) ?: return
        if (d.scheme == "otra") { if (r.optBoolean("nuevo")) Recordatorios.notificar(c, r); return }
        Recordatorios.cambiar(c, r.getString("id"), r.put("nuevo", true))
        Recordatorios.notificar(c, r)
        Emergente.mostrar(c.applicationContext, null, "⏰ Recordatorio", r.getString("texto"))
    }
}

class VerRecordatorio : Activity() {
    override fun onCreate(b: Bundle?) {
        super.onCreate(b)
        val id = intent.data?.host ?: return finish()
        val r = Recordatorios.buscar(this, id) ?: return finish()
        AlertDialog.Builder(this).setTitle("⏰ Recordatorio").setMessage(r.getString("texto")).setCancelable(false)
            .setPositiveButton("Visto") { _, _ ->
                Recordatorios.cambiar(this, id, r.put("nuevo", false))
                getSystemService(NotificationManager::class.java).cancel(id, 7)
                finish()
            }.show()
    }
}
