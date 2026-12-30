package com.codeneedscoffee.steeped

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Bundle
import android.os.PowerManager
import android.os.StatFs
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Log
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import com.google.mlkit.vision.barcode.common.Barcode
import com.google.mlkit.vision.codescanner.GmsBarcodeScannerOptions
import com.google.mlkit.vision.codescanner.GmsBarcodeScanning
import androidx.annotation.NonNull
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    private val channelName = "steeped/device_storage"
    private val reminderChannelName = "steeped/reminders"
    private val preciseChannelName = "steeped/precise"
    private val precise by lazy { PreciseRecognizer(this) }
    private var preciseChannel: MethodChannel? = null

    // Debug builds only: adb can start a recognition test with
    //   am start -n .../.MainActivity --es precise_url URL --el precise_start MS
    //     --el precise_dur MS --es precise_lang en-US
    // and read the outcome from `logcat -s PreciseSpike`.
    private fun runPreciseSpike(intent: Intent?) {
        val url = intent?.getStringExtra("precise_url") ?: return
        if (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) return
        val start = intent.getLongExtra("precise_start", 0)
        val dur = intent.getLongExtra("precise_dur", 30000)
        val lang = intent.getStringExtra("precise_lang") ?: "en-US"
        Log.i("PreciseSpike", "available=${precise.available()}")
        precise.start(0, url, start, dur, lang, {}) { r -> Log.i("PreciseSpike", "result=$r") }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        runPreciseSpike(intent)
    }

    override fun onPostResume() {
        super.onPostResume()
        runPreciseSpike(intent)
        intent?.removeExtra("precise_url")
    }

    // Choosing several files at once, for uploading a book in parts. They are
    // copied into the cache, where Dart can read them like any other file.
    private var picking: MethodChannel.Result? = null
    private val pickRequest = 4713

    private fun pickFiles(result: MethodChannel.Result) {
        if (picking != null) {
            result.error("busy", "Already choosing files", null)
            return
        }
        picking = result
        try {
            startActivityForResult(
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("*/*")
                    .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true),
                pickRequest,
            )
        } catch (e: ActivityNotFoundException) {
            picking = null
            result.error("no_picker", "No app to choose files with", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != pickRequest) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = picking ?: return
        picking = null
        val clip = data?.clipData
        val chosen = when {
            resultCode != Activity.RESULT_OK || data == null -> emptyList()
            clip != null -> (0 until clip.itemCount).map { clip.getItemAt(it).uri }
            else -> listOfNotNull(data.data)
        }
        Thread {
            val answer = runCatching {
                val now = System.currentTimeMillis()
                // copies from days ago are of no more use
                File(cacheDir, "chosen").listFiles()?.forEach {
                    if (now - (it.name.toLongOrNull() ?: 0) > 2 * 86_400_000L) it.deleteRecursively()
                }
                val folder = File(cacheDir, "chosen/$now")
                chosen.mapIndexed { i, uri ->
                    // only the last part of the name: another app chose it
                    val name = File(nameOf(uri) ?: "file$i").name
                    val copy = File(folder, "$i/$name")
                    copy.parentFile!!.mkdirs()
                    contentResolver.openInputStream(uri)!!.use { from ->
                        copy.outputStream().use { from.copyTo(it) }
                    }
                    copy.path
                }
            }
            runOnUiThread {
                answer.fold(
                    { result.success(it) },
                    { result.error("copy", it.message, null) },
                )
            }
        }.start()
    }

    private fun nameOf(uri: Uri): String? =
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null }

    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Apple and Google sign-in happen in a browser tab over the app, which
        // comes back through the steeped://app/percolate link.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "steeped/signin")
            .setMethodCallHandler { call, result ->
                val url = call.arguments as? String
                if (call.method != "open" || url == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    // The empty session is what asks the browser for a tab
                    // over this app rather than a switch to the browser.
                    val tab = Intent(Intent.ACTION_VIEW, Uri.parse(url)).putExtras(
                        Bundle().apply {
                            putBinder("android.support.customtabs.extra.SESSION", null)
                        },
                    )
                    startActivity(tab)
                    result.success(null)
                } catch (e: ActivityNotFoundException) {
                    result.error("no_browser", "No browser to sign in with", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "steeped/files")
            .setMethodCallHandler { call, result ->
                if (call.method == "pick") pickFiles(result) else result.notImplemented()
            }
        // The barcode on a book: Google Play services shows the camera and
        // hands back only the number, so the app needs no permission for it.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "steeped/scan")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(
                        GoogleApiAvailability.getInstance()
                            .isGooglePlayServicesAvailable(this) == ConnectionResult.SUCCESS,
                    )
                    "isbn" -> GmsBarcodeScanning.getClient(
                        this,
                        GmsBarcodeScannerOptions.Builder()
                            .setBarcodeFormats(Barcode.FORMAT_EAN_13)
                            .enableAutoZoom()
                            .build(),
                    ).startScan()
                        .addOnSuccessListener { result.success(it.rawValue) }
                        .addOnCanceledListener { result.success(null) }
                        .addOnFailureListener { result.error("scan", it.message, null) }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "freeBytes" -> {
                        val stat = StatFs(filesDir.path)
                        result.success(stat.availableBytes)
                    }
                    // True when the active network is metered (cellular, or a
                    // Wi-Fi hotspot marked as metered). ACCESS_NETWORK_STATE
                    // is already merged in via connectivity_plus.
                    "isMetered" -> {
                        val cm = getSystemService(Context.CONNECTIVITY_SERVICE)
                            as ConnectivityManager
                        result.success(cm.isActiveNetworkMetered)
                    }
                    // Battery optimization, read and opened without the
                    // REQUEST_IGNORE_BATTERY_OPTIMIZATIONS permission (a Play
                    // policy risk for media apps): the user picks Steeped in
                    // the system list and chooses "Don't optimize".
                    "isIgnoringBatteryOptimizations" -> {
                        val pm = getSystemService(Context.POWER_SERVICE)
                            as PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "openBatteryOptimizationSettings" -> {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            // Some OEM builds lack this screen; fall back to
                            // the app's own system info page.
                            try {
                                startActivity(
                                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                        .setData(android.net.Uri.parse("package:$packageName"))
                                )
                                result.success(true)
                            } catch (e2: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        preciseChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, preciseChannelName)
        preciseChannel!!.setMethodCallHandler { call, result ->
                when (call.method) {
                    "available" -> result.success(precise.available())
                    "recognize" -> precise.start(
                        (call.argument<Number>("id") ?: 0).toInt(),
                        call.argument<String>("url") ?: "",
                        (call.argument<Number>("startMs") ?: 0).toLong(),
                        (call.argument<Number>("durMs") ?: 30000).toLong(),
                        call.argument<String>("lang") ?: "en-US",
                        { m -> preciseChannel?.invokeMethod("partial", m) },
                    ) { r ->
                        Log.i("PreciseSpike", "recognize result=$r")
                        result.success(r)
                    }
                    "cancel" -> {
                        precise.cancel((call.argument<Number>("id") ?: 0).toInt())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // Streak reminders (PLAN.md G7): one inexact alarm. Inexact on
        // purpose: `setAndAllowWhileIdle` needs no exact-alarm permission and
        // a reminder a few minutes late is fine. Alarms do not survive a
        // reboot; Dart reschedules on the next app start.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, reminderChannelName)
            .setMethodCallHandler { call, result ->
                val alarms = getSystemService(Context.ALARM_SERVICE) as AlarmManager
                // The test reminder gets its own request code so it never
                // replaces the real one.
                fun pending(extras: Map<String, String?>, test: Boolean = false): PendingIntent {
                    val intent = Intent(this, ReminderReceiver::class.java)
                    extras.forEach { (k, v) -> intent.putExtra(k, v) }
                    return PendingIntent.getBroadcast(
                        this, if (test) 4712 else 4711, intent,
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
                    )
                }
                when (call.method) {
                    "schedule" -> {
                        val at = (call.argument<Number>("at") ?: 0).toLong()
                        alarms.setAndAllowWhileIdle(
                            AlarmManager.RTC,
                            at,
                            pending(
                                mapOf(
                                    "title" to call.argument<String>("title"),
                                    "body" to call.argument<String>("body"),
                                    "channelName" to call.argument<String>("channelName"),
                                ),
                                call.argument<Boolean>("test") == true,
                            ),
                        )
                        result.success(null)
                    }
                    "cancel" -> {
                        alarms.cancel(pending(emptyMap()))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
