package online.cartica.cartica_pos

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Telephony
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Puente con Android para dos cosas:
 *
 * - Abrir el instalador con el APK ya descargado y verificado (spec 009,
 *   RF-009-04). La caja nunca instala sin que la persona confirme.
 * - Leer los SMS que llegan mientras la app esta abierta, para confirmar
 *   cobros Bre-B (spec 014). El permiso se pide solo cuando el dueno activa
 *   la funcion y el texto nunca sale del equipo: la app saca el valor y lo
 *   descarta.
 */
class MainActivity : FlutterActivity() {
    private var smsReceiver: BroadcastReceiver? = null
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "cartica_pos/installer")
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")
                val file = path?.let { File(it) }
                if (file == null || !file.exists() || file.parentFile?.canonicalPath != cacheDir.canonicalPath) {
                    result.error("bad_path", "El archivo no esta en la carpeta de descargas", null)
                    return@setMethodCallHandler
                }
                val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
                val intent = Intent(Intent.ACTION_VIEW).apply {
                    setDataAndType(uri, "application/vnd.android.package-archive")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                result.success(null)
            }

        MethodChannel(messenger, "cartica_pos/sms").setMethodCallHandler { call, result ->
            when (call.method) {
                "granted" -> result.success(smsGranted())
                "request" -> {
                    if (smsGranted()) {
                        result.success(true)
                    } else {
                        pendingPermission = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECEIVE_SMS),
                            SMS_REQUEST,
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "cartica_pos/sms/events").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    stopSms()
                    val receiver = object : BroadcastReceiver() {
                        override fun onReceive(context: Context, intent: Intent) {
                            val parts = Telephony.Sms.Intents.getMessagesFromIntent(intent) ?: return
                            if (parts.isEmpty()) return
                            val body = parts.joinToString("") { it.messageBody ?: "" }
                            events.success(
                                mapOf(
                                    "sender" to (parts[0].originatingAddress ?: ""),
                                    "body" to body,
                                    "received_at" to parts[0].timestampMillis,
                                ),
                            )
                        }
                    }
                    val filter = IntentFilter(Telephony.Sms.Intents.SMS_RECEIVED_ACTION)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        registerReceiver(receiver, filter, Context.RECEIVER_EXPORTED)
                    } else {
                        registerReceiver(receiver, filter)
                    }
                    smsReceiver = receiver
                }

                override fun onCancel(arguments: Any?) = stopSms()
            },
        )
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == SMS_REQUEST) {
            pendingPermission?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
            pendingPermission = null
        }
    }

    override fun onDestroy() {
        stopSms()
        super.onDestroy()
    }

    private fun smsGranted() =
        ContextCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED

    private fun stopSms() {
        smsReceiver?.let { unregisterReceiver(it) }
        smsReceiver = null
    }

    companion object {
        private const val SMS_REQUEST = 4711
    }
}
