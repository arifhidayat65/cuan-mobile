package com.cuan.app

import android.Manifest
import android.annotation.SuppressLint
import android.bluetooth.BluetoothManager
import android.content.pm.PackageManager
import android.os.Build
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread

@SuppressLint("MissingPermission")
class ThermalPrinter(private val activity: MainActivity) : MethodChannel.MethodCallHandler {
    private val serial = UUID.fromString("00001101-0000-1000-8000-00805f9b34fb")
    private val busy = AtomicBoolean()
    private var pending: MethodChannel.Result? = null
    private val permission = activity.registerForActivityResult(ActivityResultContracts.RequestPermission()) { ok ->
        val result = pending ?: return@registerForActivityResult
        pending = null
        if (ok) execute(null, result) else result.error("PERMISSION", "Bluetooth", null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in setOf("devices", "print")) return result.notImplemented()
        if (pending != null) return result.error("BUSY", "Bluetooth", null)
        if (Build.VERSION.SDK_INT >= 31 &&
            activity.checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {
            if (call.method != "devices") return result.error("PERMISSION", "Bluetooth", null)
            pending = result
            permission.launch(Manifest.permission.BLUETOOTH_CONNECT)
            return
        }
        execute(if (call.method == "devices") null else call, result)
    }

    private fun execute(call: MethodCall?, result: MethodChannel.Result) {
        if (!busy.compareAndSet(false, true)) return result.error("BUSY", "Bluetooth", null)
        thread(name = "cuan-thermal") {
            var error: String? = null
            var value: Any? = null
            try {
                val adapter = activity.getSystemService(BluetoothManager::class.java)?.adapter
                if (adapter == null || !adapter.isEnabled) {
                    error = "OFF"
                } else {
                    val devices = adapter.bondedDevices.filter { device ->
                        device.uuids?.any { it.uuid == serial } ?: true
                    }
                    if (call == null) {
                        value = devices.map { mapOf("name" to (it.name ?: "Printer"), "id" to it.address) }
                    } else {
                        val device = devices.single { it.address == call.argument<String>("id") }
                        val bytes = requireNotNull(call.argument<ByteArray>("bytes"))
                        require(bytes.size in 1..8192)
                        device.createRfcommSocketToServiceRecord(serial).use { socket ->
                            val timer = Executors.newSingleThreadScheduledExecutor()
                            try {
                                timer.schedule(Runnable { runCatching { socket.close() } }, 15, TimeUnit.SECONDS)
                                socket.connect()
                                socket.outputStream.write(bytes)
                                socket.outputStream.flush()
                                Thread.sleep(500)
                                value = true
                            } finally {
                                timer.shutdownNow()
                            }
                        }
                    }
                }
            } catch (_: SecurityException) {
                error = "PERMISSION"
            } catch (_: Exception) {
                error = "IO"
            } finally {
                busy.set(false)
                activity.runOnUiThread {
                    val code = error
                    if (code == null) result.success(value) else result.error(code, "Bluetooth", null)
                }
            }
        }
    }
}
