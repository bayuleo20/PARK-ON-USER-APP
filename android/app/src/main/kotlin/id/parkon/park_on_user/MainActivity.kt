package id.parkon.park_on_user

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.NfcA
import android.nfc.tech.NfcB
import android.nfc.tech.NfcV
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

/**
 * Pembaca UID kartu RFID lewat NFC bawaan HP. Hanya UID yang dibaca, isi kartu tidak disentuh,
 * jadi tidak butuh kunci sektor. Sisi Dart: lib/device/card_reader.dart.
 *
 * Event yang dikirim: {"status": "on" | "off" | "unsupported"} atau {"uid": hex, "type": "A" | "B" | "V"}.
 */
class MainActivity : FlutterActivity(), EventChannel.StreamHandler, NfcAdapter.ReaderCallback {
    private val nfc: NfcAdapter? by lazy { NfcAdapter.getDefaultAdapter(applicationContext) }
    private var sink: EventChannel.EventSink? = null

    // NFC bisa dinyalakan dari panel cepat tanpa app meninggalkan layar.
    private val stateReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val state = intent.getIntExtra(NfcAdapter.EXTRA_ADAPTER_STATE, NfcAdapter.STATE_OFF)
            if (state == NfcAdapter.STATE_ON || state == NfcAdapter.STATE_OFF) startReading()
        }
    }
    private var receiverRegistered = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "id.parkon/nfc/events").setStreamHandler(this)
        MethodChannel(messenger, "id.parkon/nfc").setMethodCallHandler { call, result ->
            if (call.method == "openSettings") {
                try {
                    startActivity(Intent(Settings.ACTION_NFC_SETTINGS))
                    result.success(null)
                } catch (e: android.content.ActivityNotFoundException) {
                    result.error("no_settings", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        if (!receiverRegistered && nfc != null) {
            registerReceiver(stateReceiver, IntentFilter(NfcAdapter.ACTION_ADAPTER_STATE_CHANGED))
            receiverRegistered = true
        }
        startReading()
    }

    override fun onCancel(arguments: Any?) = stopReading()

    override fun onResume() {
        super.onResume()
        startReading()
    }

    override fun onDestroy() {
        stopReading()
        super.onDestroy()
    }

    private fun startReading() {
        val out = sink ?: return
        val adapter = nfc
        if (adapter == null) {
            out.success(mapOf("status" to "unsupported"))
            return
        }
        if (!adapter.isEnabled) {
            out.success(mapOf("status" to "off"))
            return
        }
        adapter.enableReaderMode(
            this,
            this,
            NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_B or
                NfcAdapter.FLAG_READER_NFC_V or NfcAdapter.FLAG_READER_SKIP_NDEF_CHECK,
            null,
        )
        out.success(mapOf("status" to "on"))
    }

    private fun stopReading() {
        sink = null
        if (receiverRegistered) {
            unregisterReceiver(stateReceiver)
            receiverRegistered = false
        }
        if (!isDestroyed) nfc?.disableReaderMode(this)
    }

    /** Dipanggil dari thread binder, bukan thread UI. */
    override fun onTagDiscovered(tag: Tag) {
        val techs = tag.techList
        val type = when {
            NfcA::class.java.name in techs -> "A"
            NfcV::class.java.name in techs -> "V"
            NfcB::class.java.name in techs -> "B"
            else -> "other"
        }
        // Android memberi UID ISO 15693 dari byte terakhir; dibalik supaya sama dengan yang tercetak (E0...).
        val id = if (type == "V") tag.id.reversedArray() else tag.id
        val uid = id.joinToString("") { "%02X".format(it.toInt() and 0xFF) }
        runOnUiThread { sink?.success(mapOf("uid" to uid, "type" to type)) }
    }
}
