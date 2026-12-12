package dev.so1ve.bitree

import android.content.Intent
import android.content.res.Configuration
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var themeChannel: MethodChannel? = null
    private var campusCardChannel: MethodChannel? = null
    private var pendingLaunchTarget: String? = null
    private var dartReady = false
    private var savedBrightness: Float? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        CampusCardShortcuts.syncDynamicShortcuts(this)
        if (savedInstanceState == null) recordLaunchTarget(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == CampusCardShortcuts.ACTION_OPEN_CAMPUS_CARD) {
            val channel = campusCardChannel
            if (dartReady && channel != null) {
                channel.invokeMethod("open", null)
            } else {
                pendingLaunchTarget = "campus_card"
            }
        }
    }

    override fun onResume() {
        super.onResume()
        // Wallpaper colours may have changed while the app was in the background.
        themeChannel?.invokeMethod("changed", null)
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        TimetableWidget.updateAll(this)
        CampusCardShortcuts.syncDynamicShortcuts(this)
        themeChannel?.invokeMethod("changed", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        themeChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "dev.so1ve.bitree/theme",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "getSystemPalette") {
                    result.success(SystemPalette.read(this))
                } else {
                    result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dev.so1ve.bitree/widget")
            .setMethodCallHandler { call, result ->
                if (call.method == "update") {
                    call.argument<Map<String, List<Number>>>("lightCourseColors")?.let {
                        BuildingColors.savePalette(this, false, it)
                    }
                    call.argument<Map<String, List<Number>>>("darkCourseColors")?.let {
                        BuildingColors.savePalette(this, true, it)
                    }
                    call.argument<Boolean>("useSystemPalette")?.let {
                        WidgetColors.saveUseSystemPalette(this, it)
                    }
                    TimetableWidget.updateAll(this)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
        campusCardChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "dev.so1ve.bitree/campus_card",
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLaunchTarget" -> {
                        dartReady = true
                        val target = pendingLaunchTarget
                        pendingLaunchTarget = null
                        result.success(target)
                    }
                    "getCapabilities" -> result.success(
                        mapOf(
                            "canPinShortcut" to CampusCardShortcuts.isPinSupported(this),
                            "canRequestTile" to CampusCardShortcuts.canRequestAddTile(),
                        ),
                    )
                    "pinShortcut" -> result.success(CampusCardShortcuts.requestPin(this))
                    "requestAddTile" -> CampusCardShortcuts.requestAddTile(this) { status ->
                        result.success(status)
                    }
                    "setMaxBrightness" -> {
                        setMaxBrightness(call.arguments as? Boolean ?: false)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        setMaxBrightness(false)
        themeChannel?.setMethodCallHandler(null)
        themeChannel = null
        campusCardChannel?.setMethodCallHandler(null)
        campusCardChannel = null
        dartReady = false
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun recordLaunchTarget(intent: Intent?) {
        if (intent?.action == CampusCardShortcuts.ACTION_OPEN_CAMPUS_CARD) {
            pendingLaunchTarget = "campus_card"
        }
    }

    private fun setMaxBrightness(enabled: Boolean) {
        val attributes = window.attributes
        if (enabled) {
            if (savedBrightness == null) {
                savedBrightness = attributes.screenBrightness
            }
            attributes.screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_FULL
            window.attributes = attributes
        } else {
            val previous = savedBrightness ?: return
            savedBrightness = null
            attributes.screenBrightness = previous
            window.attributes = attributes
        }
    }
}
