package com.example.crowdens_app

import android.content.Context
import android.content.Intent
import android.os.Build
import android.telephony.CellInfo
import android.telephony.CellInfoLte
import android.telephony.CellInfoNr
import android.telephony.CellInfoWcdma
import android.telephony.CellInfoGsm
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
	private val CHANNEL = "crowdens/native"

	override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
		super.configureFlutterEngine(flutterEngine)

		MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
			when (call.method) {
				"getCellInfo" -> {
					try {
						val info = fetchCellInfo()
						result.success(info)
					} catch (e: Exception) {
						result.error("cell_error", e.localizedMessage, null)
					}
				}
				"startForeground" -> {
					try {
						val intent = Intent(this, ForegroundService::class.java)
						if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
							startForegroundService(intent)
						} else {
							startService(intent)
						}
						result.success(true)
					} catch (e: Exception) { result.error("fg_error", e.localizedMessage, null) }
				}
				"stopForeground" -> {
					try {
						val intent = Intent(this, ForegroundService::class.java)
						stopService(intent)
						result.success(true)
					} catch (e: Exception) { result.error("fg_error", e.localizedMessage, null) }
				}
				else -> result.notImplemented()
			}
		}
	}

	private fun fetchCellInfo(): Map<String, Any?> {
		val tm = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
		val out: MutableMap<String, Any?> = mutableMapOf()

		try {
			out["operatorName"] = tm.networkOperatorName
			out["networkOperator"] = tm.networkOperator
		} catch (_: Exception) {}

		fun tryInvokeInt(obj: Any?, method: String): Int? {
			if (obj == null) return null
			return try {
				val m = obj.javaClass.getMethod(method)
				val res = m.invoke(obj)
				when (res) {
					is Int -> res
					is Number -> res.toInt()
					else -> null
				}
			} catch (e: Exception) { null }
		}

		fun tryInvokeLong(obj: Any?, method: String): Long? {
			if (obj == null) return null
			return try {
				val m = obj.javaClass.getMethod(method)
				val res = m.invoke(obj)
				when (res) {
					is Long -> res
					is Number -> res.toLong()
					else -> null
				}
			} catch (e: Exception) { null }
		}

		fun tryInvokeString(obj: Any?, method: String): String? {
			if (obj == null) return null
			return try {
				val m = obj.javaClass.getMethod(method)
				val res = m.invoke(obj)
				res?.toString()
			} catch (e: Exception) { null }
		}

		try {
			val list: List<CellInfo>? = tm.allCellInfo
			if (list != null) {
				for (ci in list) {
					try { if (!ci.isRegistered) continue } catch (_: Exception) {}
					when (ci) {
						is CellInfoLte -> {
							val id = ci.cellIdentity
							val ss = ci.cellSignalStrength
							out["cellId"] = tryInvokeInt(id, "getCi")?.toString()
							out["pci"] = tryInvokeInt(id, "getPci")
							out["mcc"] = tryInvokeString(id, "getMccString")
							out["mnc"] = tryInvokeString(id, "getMncString")
							out["lac"] = tryInvokeInt(id, "getTac")?.toString()
							out["rsrp"] = tryInvokeInt(ss, "getRsrp")
							out["rsrq"] = tryInvokeInt(ss, "getRsrq")
							// sanitize SINR - Android APIs often return 0 when unknown
							run {
								val raw = tryInvokeInt(ss, "getRssnr") ?: tryInvokeInt(ss, "getRssi")
								out["sinr"] = if (raw != null && raw <= 0) null else raw
							}
							out["rssi"] = tryInvokeInt(ss, "getDbm") ?: tryInvokeInt(ss, "getLevel")
							out["band"] = tryInvokeInt(id, "getChannelNumber") ?: tryInvokeInt(id, "getBand")
							out["earfcn"] = tryInvokeInt(id, "getEarfcn")
							return out
						}
						is CellInfoNr -> {
							val id = ci.cellIdentity
							val ss = ci.cellSignalStrength
							out["cellId"] = tryInvokeLong(id, "getNci")?.toString()
							out["pci"] = tryInvokeInt(id, "getPci")
							out["mcc"] = tryInvokeString(id, "getMccString")
							out["mnc"] = tryInvokeString(id, "getMncString")
							out["rsrp"] = tryInvokeInt(ss, "getCsiRsrp") ?: tryInvokeInt(ss, "getRsrp")
							out["rsrq"] = tryInvokeInt(ss, "getCsiRsrq") ?: tryInvokeInt(ss, "getRsrq")
							// sanitize NR SINR as well
							run {
								val raw = tryInvokeInt(ss, "getCsiSinr") ?: tryInvokeInt(ss, "getRssi")
								out["sinr"] = if (raw != null && raw <= 0) null else raw
							}
							out["rssi"] = tryInvokeInt(ss, "getRssi")
							return out
						}
						is CellInfoWcdma -> {
							val id = ci.cellIdentity
							val ss = ci.cellSignalStrength
							out["cellId"] = tryInvokeInt(id, "getCid")?.toString()
							out["mcc"] = tryInvokeString(id, "getMccString")
							out["mnc"] = tryInvokeString(id, "getMncString")
							out["rssi"] = tryInvokeInt(ss, "getDbm")
							return out
						}
						is CellInfoGsm -> {
							val id = ci.cellIdentity
							val ss = ci.cellSignalStrength
							out["cellId"] = tryInvokeInt(id, "getCid")?.toString()
							out["mcc"] = tryInvokeString(id, "getMccString")
							out["mnc"] = tryInvokeString(id, "getMncString")
							out["rssi"] = tryInvokeInt(ss, "getDbm")
							return out
						}
						else -> {}
					}
				}
			}
		} catch (e: Exception) {
			// ignore
		}

		return out
	}
}
