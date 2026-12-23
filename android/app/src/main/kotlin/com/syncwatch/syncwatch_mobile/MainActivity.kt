package com.syncwatch.syncwatch_mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        creerCanal()
    }

    /**
     * Sans canal à elle, l'app recevrait ses notifications dans « Divers »,
     * sans bandeau en haut de l'écran. Idempotent : Android garde les réglages
     * d'un canal qui existe déjà.
     */
    private fun creerCanal() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                getString(R.string.canal_id),
                getString(R.string.canal_nom),
                NotificationManager.IMPORTANCE_HIGH,
            ),
        )
    }
}
