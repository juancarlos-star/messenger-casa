package xyz.jctecnologia.msn_casa

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import io.flutter.plugin.common.MethodChannel

// Pide la huella, el PIN o el patrón del propio móvil. La app no guarda ninguna clave.
// Respuestas: "ok", "no", "sin_bloqueo" (el móvil no tiene bloqueo) o "llamada"
object Candado {
    private const val CODIGO = 7421
    private var pendiente: MethodChannel.Result? = null

    private fun responder(valor: String) {
        pendiente?.success(valor)
        pendiente = null
    }

    fun pedir(a: Activity, res: MethodChannel.Result) {
        if (System.currentTimeMillis() < Emergente.llamadaHasta) return res.success("llamada")
        val km = a.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!km.isDeviceSecure) return res.success("sin_bloqueo")
        if (pendiente != null) return res.success("no")
        pendiente = res
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                val b = BiometricPrompt.Builder(a).setTitle("Messenger Casa").setSubtitle("Desbloquea para ver tus chats")
                if (Build.VERSION.SDK_INT >= 30) {
                    b.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK or BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                } else {
                    @Suppress("DEPRECATION")
                    b.setDeviceCredentialAllowed(true)
                }
                b.build().authenticate(CancellationSignal(), a.mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = responder("ok")
                    override fun onAuthenticationError(codigo: Int, texto: CharSequence?) = responder("no")
                })
            } else {
                @Suppress("DEPRECATION")
                val i = km.createConfirmDeviceCredentialIntent("Messenger Casa", "Desbloquea para ver tus chats")
                a.startActivityForResult(i, CODIGO)
            }
        } catch (e: Exception) {
            responder("no")
        }
    }

    fun resultado(codigo: Int, respuesta: Int, datos: Intent?) {
        if (codigo == CODIGO) responder(if (respuesta == Activity.RESULT_OK) "ok" else "no")
    }
}
