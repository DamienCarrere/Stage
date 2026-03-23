package com.example.pulsign_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class AutoStartReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_MY_PACKAGE_REPLACED) {
            android.util.Log.i("AutoStart", "Package remplacé, redémarrage automatique")
            try {
                val launchIntent = context.packageManager
                    .getLaunchIntentForPackage(context.packageName)
                    ?.apply { addFlags(Intent.FLAG_ACTIVITY_NEW_TASK) }
                if (launchIntent != null) context.startActivity(launchIntent)
            } catch (e: Exception) {
                android.util.Log.e("AutoStart", "Erreur redémarrage: $e")
            }
        }
    }
}
