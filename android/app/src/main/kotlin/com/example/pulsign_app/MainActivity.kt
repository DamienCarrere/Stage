package com.example.pulsign_app

import android.app.admin.DevicePolicyManager
import android.content.ComponentName
import android.content.Context
import android.net.Uri
import android.net.wifi.WifiConfiguration
import android.net.wifi.WifiManager
import android.content.pm.ActivityInfo
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.KeyEvent
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInstaller
import android.content.res.Configuration
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.android.RenderMode
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.pulsign/device_features"
    private val ACTION_INSTALL_RESULT = "com.pulsign.INSTALL_RESULT"

    private lateinit var dpm: DevicePolicyManager
    private lateinit var adminComponent: ComponentName
    private var kioskModeActive = true
    private var installResultReceiver: InstallResultReceiver? = null

    private val handler = Handler(Looper.getMainLooper())
    private var wifiLock: WifiManager.WifiLock? = null

    override fun attachBaseContext(newBase: Context) {
        val dm = newBase.resources.displayMetrics
        // Comparer la plus grande dimension physique à 1920 : fonctionne quelle
        // que soit l'orientation rapportée par Android (landscape ou portrait).
        val largerDim = maxOf(dm.widthPixels, dm.heightPixels)
        if (largerDim > 1920) {
            val scale = largerDim / 1920f
            val newDpi = (dm.densityDpi / scale).toInt().coerceAtLeast(80)
            val config = Configuration(newBase.resources.configuration)
            config.densityDpi = newDpi
            android.util.Log.i("Pulsign", "attachBaseContext: densité ${dm.densityDpi} → $newDpi dpi (scale ${scale}x)")
            super.attachBaseContext(newBase.createConfigurationContext(config))
        } else {
            super.attachBaseContext(newBase)
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        dpm = getSystemService(Context.DEVICE_POLICY_SERVICE) as DevicePolicyManager
        adminComponent = ComponentName(this, AdminReceiver::class.java)

        installResultReceiver = InstallResultReceiver()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(installResultReceiver, IntentFilter(ACTION_INSTALL_RESULT), Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(installResultReceiver, IntentFilter(ACTION_INSTALL_RESULT))
        }

        // Étendre le contenu derrière les barres système (pas de padding pour status/nav bar)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility =
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
        }
        window.decorView.setBackgroundColor(android.graphics.Color.BLACK)

        // Forcer 1080p si WRITE_SECURE_SETTINGS est accordée (une fois via ADB) :
        // adb shell pm grant com.example.pulsign_app android.permission.WRITE_SECURE_SETTINGS
        force1080p()

        if (dpm.isDeviceOwnerApp(packageName)) {
            // Essai immédiat
            enableStrictKioskMode()

            // Réessais décalés : le système n'est pas forcément prêt au boot
            handler.postDelayed({ retryKioskSetup() }, 3000)
            handler.postDelayed({ retryKioskSetup() }, 8000)
            handler.postDelayed({ retryKioskSetup() }, 15000)
        }
    }

    private fun force1080p() {
        // Tentative 1 : WRITE_SECURE_SETTINGS accordée (via adb pm grant, une fois)
        if (checkSelfPermission("android.permission.WRITE_SECURE_SETTINGS")
                == android.content.pm.PackageManager.PERMISSION_GRANTED) {
            try {
                val smClass = Class.forName("android.os.ServiceManager")
                val binder = smClass.getMethod("getService", String::class.java)
                    .invoke(null, "window") as android.os.IBinder
                val stubClass = Class.forName("android.view.IWindowManager\$Stub")
                val wm = stubClass.getMethod("asInterface", android.os.IBinder::class.java)
                    .invoke(null, binder)!!
                // Essai signature Android récente : setForcedDisplaySize(displayId, w, h)
                try {
                    wm.javaClass
                        .getMethod("setForcedDisplaySize",
                            Int::class.javaPrimitiveType,
                            Int::class.javaPrimitiveType,
                            Int::class.javaPrimitiveType)
                        .invoke(wm, 0, 1920, 1080)
                } catch (_: NoSuchMethodException) {
                    // Fallback signature ancienne : setForcedDisplaySize(w, h)
                    wm.javaClass
                        .getMethod("setForcedDisplaySize",
                            Int::class.javaPrimitiveType,
                            Int::class.javaPrimitiveType)
                        .invoke(wm, 1920, 1080)
                }
                android.util.Log.i("Pulsign", "force1080p: 1920×1080 via IWindowManager")
                return
            } catch (e: Exception) {
                android.util.Log.e("Pulsign", "force1080p IWindowManager error: $e")
            }
        }

        // Tentative 2 : root (su) — RPi et TV boxes rootées
        try {
            val p = Runtime.getRuntime().exec(arrayOf("su", "-c", "wm size 1920x1080"))
            if (p.waitFor() == 0) {
                android.util.Log.i("Pulsign", "force1080p: 1920×1080 via su")
                return
            }
        } catch (_: Exception) {}

        android.util.Log.w("Pulsign", "force1080p: aucune méthode disponible (ni WRITE_SECURE_SETTINGS ni root)")
    }

    @Suppress("DEPRECATION")
    // TextureView au lieu de SurfaceView : reste dans la hiérarchie de vues,
    // donc scaleX/scaleY s'applique correctement → remplit l'écran 4K sans bordures
    override fun getRenderMode(): RenderMode = RenderMode.texture

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        force60fps()
        force1080pViaViewScale()
    }

    override fun onConfigurationChanged(newConfig: android.content.res.Configuration) {
        super.onConfigurationChanged(newConfig)
        // Réappliquer le scale quand l'orientation change (portrait ↔ landscape).
        // onWindowFocusChanged n'est pas appelé sur un changement de config.
        force1080pViaViewScale()
    }

    @Suppress("DEPRECATION")
    private fun force1080pViaViewScale() {
        // getMetrics() est rotation-aware : retourne 2160×3840 en portrait sur une TV 4K,
        // contrairement à getRealMetrics() qui retourne toujours 3840×2160 (physique brut).
        val metrics = android.util.DisplayMetrics()
        windowManager.defaultDisplay.getMetrics(metrics)
        val screenW = metrics.widthPixels
        val screenH = metrics.heightPixels

        // Résolution cible selon l'orientation effective
        val targetW = if (screenW >= screenH) 1920 else 1080
        val targetH = if (screenW >= screenH) 1080 else 1920

        if (screenW <= targetW && screenH <= targetH) {
            // Reset systématique pour effacer d'éventuels transforms résiduels
            // (ex: retour en paysage après un portrait qui avait appliqué un scale).
            val content = window.decorView.findViewById<View>(android.R.id.content) ?: return
            content.scaleX = 1f
            content.scaleY = 1f
            content.translationX = 0f
            content.translationY = 0f
            return
        }

        // Marge en pixels physiques de chaque côté (négatif = débordement).
        val marginPx = -5

        val content = window.decorView.findViewById<View>(android.R.id.content)

        // Reset des transforms précédents avant recalcul
        content.scaleX = 1f
        content.scaleY = 1f
        content.translationX = 0f
        content.translationY = 0f

        val lp = content.layoutParams
        lp.width = targetW
        lp.height = targetH
        content.layoutParams = lp
        content.requestLayout()

        content.viewTreeObserver.addOnGlobalLayoutListener(object : android.view.ViewTreeObserver.OnGlobalLayoutListener {
            override fun onGlobalLayout() {
                content.viewTreeObserver.removeOnGlobalLayoutListener(this)
                val w = content.width.coerceAtLeast(1)
                val h = content.height.coerceAtLeast(1)
                val loc = IntArray(2)
                content.getLocationOnScreen(loc)
                val scaleX = (screenW - 2f * marginPx) / w
                val scaleY = (screenH - 2f * marginPx) / h
                content.pivotX = 0f
                content.pivotY = 0f
                content.scaleX = scaleX
                content.scaleY = scaleY
                content.translationX = marginPx - loc[0] * scaleX
                content.translationY = marginPx - loc[1] * scaleY
                android.util.Log.i("Pulsign", "force1080pViaViewScale: ${w}×${h} @ (${loc[0]},${loc[1]}) → scale ${scaleX}x " +
                    "(${if (screenW < screenH) "portrait" else "landscape"}, margin ${marginPx}px)")
            }
        })
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            if (kioskModeActive) hideSystemBars()
            // Réappliquer après que les barres soient masquées
            // pour que le scale couvre bien les insets résiduels
            force1080pViaViewScale()
        }
    }

    @Suppress("DEPRECATION")
    private fun force60fps() {
        // 1. Forcer le mode d'affichage 60Hz via preferredDisplayModeId (fiable sur AOSP)
        //    Sur les écrans 4K avec GPU embarqué bas de gamme, préférer 1080p@60Hz
        //    plutôt que 4K@60Hz : 4× moins de pixels à rendre, gain massif de fluidité.
        try {
            val display = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                display
            } else {
                windowManager.defaultDisplay
            }
            val modes = display?.supportedModes ?: emptyArray()
            val modes60Hz = modes.filter { it.refreshRate >= 59.0f && it.refreshRate <= 61.0f }

            val target = if (modes60Hz.isNotEmpty()) {
                // Priorité : 1920×1080@60Hz (optimal signage sur GPU embarqué)
                modes60Hz.find { it.physicalWidth == 1920 && it.physicalHeight == 1080 }
                // Sinon : résolution @60Hz la plus proche de 1080p par le bas
                    ?: modes60Hz.filter { it.physicalWidth <= 1920 }
                        .maxByOrNull { it.physicalWidth * it.physicalHeight }
                // Sinon : n'importe quelle résolution @60Hz (comportement original)
                    ?: modes60Hz.maxByOrNull { it.physicalWidth * it.physicalHeight }
            } else {
                // Aucun mode 60Hz : fallback sur 1080p au taux de rafraîchissement max disponible
                modes.filter { it.physicalWidth == 1920 && it.physicalHeight == 1080 }
                    .maxByOrNull { it.refreshRate }
            }

            if (target != null) {
                window.attributes = window.attributes.also { params ->
                    params.preferredDisplayModeId = target.modeId
                }
                android.util.Log.i("Pulsign", "Display mode: ${target.physicalWidth}x${target.physicalHeight}@${target.refreshRate}Hz (id=${target.modeId})")
            } else {
                android.util.Log.w("Pulsign", "No 60Hz mode found. Available: ${modes.map { "${it.physicalWidth}x${it.physicalHeight}@${it.refreshRate}Hz" }}")
            }
        } catch (e: Exception) {
            android.util.Log.e("Pulsign", "force60fps display mode error: $e")
        }

        // 2. Fallback Samsung/Settings (ne marche pas sur AOSP mais ne coûte rien)
        try {
            Settings.System.putFloat(contentResolver, "peak_refresh_rate", 60.0f)
            Settings.System.putFloat(contentResolver, "min_refresh_rate", 60.0f)
        } catch (_: Exception) {}
    }

    @Suppress("DEPRECATION")
    private fun keepWifiAlive() {
        try {
            // WiFi sleep policy = NEVER (empêche Android de couper le WiFi en idle)
            Settings.Global.putInt(
                contentResolver,
                Settings.Global.WIFI_SLEEP_POLICY,
                Settings.Global.WIFI_SLEEP_POLICY_NEVER
            )

            // WifiLock haute performance : garde la radio WiFi active en permanence
            if (wifiLock == null) {
                val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                wifiLock = wifiManager.createWifiLock(
                    WifiManager.WIFI_MODE_FULL_HIGH_PERF,
                    "pulsign:wifi_lock"
                ).apply { setReferenceCounted(false) }
            }
            wifiLock?.acquire()
        } catch (_: Exception) {}
    }

    private fun retryKioskSetup() {
        if (!kioskModeActive) return
        hideSystemBars()
    }

    private fun hideLauncher() {
        try {
            for (pkg in arrayOf("com.android.launcher3", "com.google.android.apps.nexuslauncher")) {
                try {
                    dpm.setApplicationHidden(adminComponent, pkg, true)
                } catch (_: Exception) {}
            }
        } catch (_: Exception) {}
    }

    private fun unhideLauncher() {
        try {
            for (pkg in arrayOf("com.android.launcher3", "com.google.android.apps.nexuslauncher")) {
                if (dpm.isApplicationHidden(adminComponent, pkg)) {
                    dpm.setApplicationHidden(adminComponent, pkg, false)
                }
            }
        } catch (_: Exception) {}
    }

    private fun grantPermissions() {
        if (!dpm.isDeviceOwnerApp(packageName)) return

        // Policy globale : auto-grant toutes les permissions (évite le one-time permission kill)
        try {
            dpm.setPermissionPolicy(adminComponent, DevicePolicyManager.PERMISSION_POLICY_AUTO_GRANT)
        } catch (_: Exception) {}

        // Accorder WRITE_SETTINGS (permission spéciale, pas gérée par auto-grant)
        // Fire-and-forget : la commande échoue (exit=255) sur priv-app mais canWrite est déjà true
        try {
            Runtime.getRuntime().exec(arrayOf(
                "appops", "set", packageName, "WRITE_SETTINGS", "allow"
            ))
        } catch (_: Exception) {}
    }

    private fun enableStrictKioskMode() {
        if (!dpm.isDeviceOwnerApp(packageName)) return

        // Accorder les permissions nécessaires
        grantPermissions()

        // Garder le WiFi actif en permanence (empêche la mise en veille radio)
        keepWifiAlive()

        // Définir les packages autorisés en mode kiosk
        dpm.setLockTaskPackages(adminComponent, arrayOf(packageName))

        // Configurer les Lock Task Features pour bloquer TOUT
        // LOCK_TASK_FEATURE_NONE = 0 -> bloque barre de statut, notifications, boutons nav
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            dpm.setLockTaskFeatures(adminComponent, DevicePolicyManager.LOCK_TASK_FEATURE_NONE)
        }

        // Désactiver la barre de statut (empêche le swipe depuis le haut)
        dpm.setStatusBarDisabled(adminComponent, true)

        // Désactiver le keyguard (écran de verrouillage)
        dpm.setKeyguardDisabled(adminComponent, true)

        // Mode immersif au niveau View
        hideSystemBars()

        // Démarrer le Lock Task Mode
        startLockTask()
        kioskModeActive = true

        // Masquer le launcher avec délai pour laisser QuickSteps s'initialiser
        handler.postDelayed({ hideLauncher() }, 10000)

        // Lancer AirDroid Remote Support en background
        handler.postDelayed({
            try {
                val intent = Intent().apply {
                    component = ComponentName("com.sand.airsos", "com.sand.airsos.ui.SplashActivity")
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                }
                startActivity(intent)
                // Remettre notre app au premier plan après le lancement
                handler.postDelayed({
                    val bringBack = Intent(this, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    }
                    startActivity(bringBack)
                }, 2000)
            } catch (_: Exception) {}
        }, 5000)
    }

    @Suppress("DEPRECATION")
    private fun hideSystemBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.let { controller ->
                controller.hide(WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars())
                controller.systemBarsBehavior =
                    WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
            }
        } else {
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                or View.SYSTEM_UI_FLAG_FULLSCREEN
            )
        }

        // Re-cacher immédiatement dès que le système tente d'afficher les barres
        window.decorView.setOnSystemUiVisibilityChangeListener { visibility ->
            if (kioskModeActive && (visibility and View.SYSTEM_UI_FLAG_FULLSCREEN == 0)) {
                window.decorView.postDelayed({ if (kioskModeActive) hideSystemBars() }, 100)
            }
        }
    }

    private fun disableKioskMode() {
        if (!dpm.isDeviceOwnerApp(packageName)) return

        // Réactiver le launcher AVANT stopLockTask
        unhideLauncher()

        // Réactiver la barre de statut
        dpm.setStatusBarDisabled(adminComponent, false)

        // Réactiver le keyguard
        dpm.setKeyguardDisabled(adminComponent, false)

        // Restaurer les barres système
        window.decorView.setOnSystemUiVisibilityChangeListener(null)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.insetsController?.show(
                WindowInsets.Type.statusBars() or WindowInsets.Type.navigationBars()
            )
        } else {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = View.SYSTEM_UI_FLAG_VISIBLE
        }

        // Restaurer les features par défaut avant de quitter
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            dpm.setLockTaskFeatures(
                adminComponent,
                DevicePolicyManager.LOCK_TASK_FEATURE_SYSTEM_INFO or
                DevicePolicyManager.LOCK_TASK_FEATURE_HOME or
                DevicePolicyManager.LOCK_TASK_FEATURE_OVERVIEW or
                DevicePolicyManager.LOCK_TASK_FEATURE_GLOBAL_ACTIONS
            )
        }

        handler.removeCallbacksAndMessages(null)

        stopLockTask()
        kioskModeActive = false

        // Ouvrir Launcher3 pour permettre la navigation
        try {
            val intent = Intent()
            intent.component = ComponentName("com.android.launcher3", "com.android.launcher3.Launcher")
            intent.flags = Intent.FLAG_ACTIVITY_NEW_TASK
            startActivity(intent)
        } catch (_: Exception) {}
    }

    // Bloquer les touches physiques
    override fun onKeyDown(keyCode: Int, event: KeyEvent?): Boolean {
        if (kioskModeActive) {
            return when (keyCode) {
                KeyEvent.KEYCODE_BACK,
                KeyEvent.KEYCODE_HOME,
                KeyEvent.KEYCODE_MENU,
                KeyEvent.KEYCODE_APP_SWITCH,
                KeyEvent.KEYCODE_VOLUME_UP,
                KeyEvent.KEYCODE_VOLUME_DOWN,
                KeyEvent.KEYCODE_POWER -> true
                else -> super.onKeyDown(keyCode, event)
            }
        }
        return super.onKeyDown(keyCode, event)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        VideoProcessingPlugin.register(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startKioskMode" -> {
                    try {
                        if (dpm.isDeviceOwnerApp(packageName)) {
                            enableStrictKioskMode()
                            result.success(true)
                        } else {
                            result.error("NOT_OWNER", "L'app n'est pas device owner", null)
                        }
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", e.message, null)
                    }
                }
                "stopKioskMode" -> {
                    try {
                        disableKioskMode()
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("KIOSK_ERROR", e.message, null)
                    }
                }
                "openSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_SETTINGS).apply {
                            flags = Intent.FLAG_ACTIVITY_NEW_TASK
                        })
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SETTINGS_ERROR", e.message, null)
                    }
                }
                "openApp" -> {
                    val pkg = call.argument<String>("package")
                    val activity = call.argument<String>("activity")
                    if (pkg == null) {
                        result.error("INVALID_PKG", "Package requis", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val intent = if (activity != null) {
                            Intent().apply {
                                component = ComponentName(pkg, activity)
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
                            }
                        } else {
                            packageManager.getLaunchIntentForPackage(pkg)?.apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                        }
                        if (intent != null) {
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.error("NOT_FOUND", "App $pkg introuvable", null)
                        }
                    } catch (e: Exception) {
                        result.error("LAUNCH_ERROR", e.message, null)
                    }
                }
                "isKioskActive" -> {
                    result.success(kioskModeActive)
                }
                "wifiScan" -> {
                    Thread {
                        try {
                            val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                            @Suppress("DEPRECATION")
                            wifiManager.startScan()
                            Thread.sleep(1500)
                            val results = wifiManager.scanResults
                                .filter { it.SSID.isNotEmpty() }
                                .distinctBy { it.SSID }
                                .sortedByDescending { it.level }
                                .map { mapOf(
                                    "ssid" to it.SSID,
                                    "level" to it.level,
                                    "secure" to (it.capabilities.contains("WPA") || it.capabilities.contains("WEP"))
                                )}
                            runOnUiThread { result.success(results) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("WIFI_SCAN_ERROR", e.message, null) }
                        }
                    }.start()
                }
                "wifiConnect" -> {
                    val ssid = call.argument<String>("ssid")
                    val password = call.argument<String>("password") ?: ""
                    if (ssid == null) {
                        result.error("INVALID_SSID", "SSID requis", null)
                        return@setMethodCallHandler
                    }
                    Thread {
                        try {
                            val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                            @Suppress("DEPRECATION")
                            val conf = WifiConfiguration().apply {
                                SSID = "\"$ssid\""
                                if (password.isNotEmpty()) {
                                    preSharedKey = "\"$password\""
                                } else {
                                    allowedKeyManagement.set(WifiConfiguration.KeyMgmt.NONE)
                                }
                            }
                            @Suppress("DEPRECATION")
                            val networkId = wifiManager.addNetwork(conf)
                            @Suppress("DEPRECATION")
                            val success = if (networkId != -1) {
                                wifiManager.disconnect()
                                wifiManager.enableNetwork(networkId, true)
                                wifiManager.reconnect()
                                true
                            } else false
                            runOnUiThread { result.success(success) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("WIFI_CONNECT_ERROR", e.message, null) }
                        }
                    }.start()
                }
                "wifiGetEnabled" -> {
                    try {
                        val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                        result.success(wifiManager.isWifiEnabled)
                    } catch (e: Exception) {
                        result.error("WIFI_STATE_ERROR", e.message, null)
                    }
                }
                "wifiSetEnabled" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: true
                    try {
                        val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                        @Suppress("DEPRECATION")
                        wifiManager.setWifiEnabled(enabled)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("WIFI_SET_ERROR", e.message, null)
                    }
                }
                "wifiGetCurrent" -> {
                    try {
                        val wifiManager = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                        @Suppress("DEPRECATION")
                        val ssid = wifiManager.connectionInfo?.ssid?.removeSurrounding("\"") ?: ""
                        result.success(ssid)
                    } catch (e: Exception) {
                        result.error("WIFI_STATUS_ERROR", e.message, null)
                    }
                }
                "setOrientation" -> {
                    val orientation = call.argument<String>("orientation")

                    // Sur TV HD non-AOSP (ex: iiyama 1920×1080), SCREEN_ORIENTATION_PORTRAIT
                    // crée une fenêtre portrait letterboxée SANS pivoter l'HDMI → contenu centré avec
                    // des bandes noires. On détecte ces écrans via getRealMetrics() et on conserve le
                    // mode landscape ; Flutter applique alors un RotatedBox pour pivoter le contenu.
                    val physMetrics = android.util.DisplayMetrics()
                    @Suppress("DEPRECATION")
                    windowManager.defaultDisplay.getRealMetrics(physMetrics)
                    val physLarger = maxOf(physMetrics.widthPixels, physMetrics.heightPixels)
                    val isHDScreen = physLarger <= 1920

                    // Sur HD en mode portrait : rotation effective = 0 (landscape), Flutter pivote.
                    // Sur AOSP 4K+ en mode portrait : rotation effective = 1, le compositor pivote.
                    val effectiveRotation = if (orientation == "portrait" && !isHDScreen) 1 else 0

                    try {
                        requestedOrientation = if (effectiveRotation == 1) {
                            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
                        } else {
                            ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE
                        }
                    } catch (_: Exception) {}
                    try {
                        Settings.System.putInt(contentResolver, Settings.System.USER_ROTATION, effectiveRotation)
                        Settings.System.putInt(contentResolver, Settings.System.ACCELEROMETER_ROTATION, 0)
                    } catch (_: Exception) {}
                    // Forcer la rotation via IWindowManager (fiable sur AOSP/box HDMI)
                    try {
                        val smClass = Class.forName("android.os.ServiceManager")
                        val binder = smClass.getMethod("getService", String::class.java)
                            .invoke(null, "window") as android.os.IBinder
                        val stubClass = Class.forName("android.view.IWindowManager\$Stub")
                        val wm = stubClass.getMethod("asInterface", android.os.IBinder::class.java)
                            .invoke(null, binder)!!
                        try {
                            // Android 12+ : freezeDisplayRotation(displayId, rotation)
                            wm.javaClass.getMethod("freezeDisplayRotation", Int::class.javaPrimitiveType, Int::class.javaPrimitiveType)
                                .invoke(wm, 0, effectiveRotation)
                        } catch (_: NoSuchMethodException) {
                            // Android <12 : freezeRotation(rotation)
                            wm.javaClass.getMethod("freezeRotation", Int::class.javaPrimitiveType)
                                .invoke(wm, effectiveRotation)
                        }
                    } catch (_: Exception) {}
                    result.success(true)
                }
                "isDeviceOwner" -> {
                    result.success(dpm.isDeviceOwnerApp(packageName))
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path == null) {
                        result.error("INVALID_PATH", "Le chemin de l'APK est requis", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val apkFile = File(path)
                        if (!apkFile.exists()) {
                            result.error("FILE_NOT_FOUND", "APK introuvable : $path", null)
                            return@setMethodCallHandler
                        }


                        // Sur Android 8+, vérifier que l'app a la permission d'installer.
                        // Si non, ouvrir les réglages "Sources inconnues" pour cette app.
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            android.util.Log.w("InstallResult", "REQUEST_INSTALL_PACKAGES non accordée, ouverture réglages")
                            val settingsIntent = Intent(
                                android.provider.Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                android.net.Uri.parse("package:$packageName")
                            ).apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                            startActivity(settingsIntent)
                            result.success(false)
                            return@setMethodCallHandler
                        }

                        val installer = packageManager.packageInstaller
                        val params = PackageInstaller.SessionParams(
                            PackageInstaller.SessionParams.MODE_FULL_INSTALL
                        )
                        val sessionId = installer.createSession(params)
                        val session = installer.openSession(sessionId)

                        FileInputStream(apkFile).use { input ->
                            session.openWrite("apk", 0, apkFile.length()).use { output ->
                                input.copyTo(output)
                                session.fsync(output)
                            }
                        }

                        val intent = Intent(ACTION_INSTALL_RESULT).setPackage(packageName)
                        val pendingIntent = PendingIntent.getBroadcast(
                            this, sessionId, intent,
                            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
                        )
                        session.commit(pendingIntent.intentSender)
                        session.close()

                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        installResultReceiver?.let {
            try { unregisterReceiver(it) } catch (_: Exception) {}
        }
        try { wifiLock?.release() } catch (_: Exception) {}
        super.onDestroy()
    }

    inner class InstallResultReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            val status = intent.getIntExtra(PackageInstaller.EXTRA_STATUS, PackageInstaller.STATUS_FAILURE)
            val message = intent.getStringExtra(PackageInstaller.EXTRA_STATUS_MESSAGE) ?: ""
            when (status) {
                PackageInstaller.STATUS_SUCCESS -> {
                    android.util.Log.i("InstallResult", "Installation réussie, redémarrage")
                    try {
                        val launchIntent = context.packageManager
                            .getLaunchIntentForPackage(context.packageName)
                            ?.apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP) }
                        if (launchIntent != null) context.startActivity(launchIntent)
                    } catch (e: Exception) {
                        android.util.Log.e("InstallResult", "Erreur redémarrage: $e")
                    }
                }
                PackageInstaller.STATUS_PENDING_USER_ACTION -> {
                    val confirmIntent = intent.getParcelableExtra<Intent>(Intent.EXTRA_INTENT)
                    if (confirmIntent != null) {
                        confirmIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        context.startActivity(confirmIntent)
                    }
                }
                else ->
                    android.util.Log.e("InstallResult", "Échec installation: status=$status, msg=$message")
            }
        }
    }
}
