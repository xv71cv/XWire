package com.xv71cv.xwire

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.net.ProxyInfo
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor

class XWireVpnService : VpnService() {

    companion object {
        const val ACTION_START = "com.xv71cv.xwire.START"
        const val ACTION_STOP = "com.xv71cv.xwire.STOP"
        const val EXTRA_ISP_ID = "isp_id"
        const val EXTRA_SPLIT_ONLY = "split_only"
        const val LOCAL_PROXY_PORT = 10808
        private const val CHANNEL_ID = "xwire_vpn"
        private const val NOTIF_ID = 7101

        @Volatile
        var isRunning: Boolean = false
            private set

        @Volatile
        var activeIspName: String = ""
            private set
    }

    private var vpnInterface: ParcelFileDescriptor? = null
    private var proxy: DpiBypassProxy? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopXWire()
            return START_NOT_STICKY
        }

        val isp = IspProfiles.byId(intent?.getStringExtra(EXTRA_ISP_ID))
        val splitOnly = intent?.getBooleanExtra(EXTRA_SPLIT_ONLY, true) ?: true

        startForeground(NOTIF_ID, buildNotification(isp.name))
        startXWire(isp, splitOnly)
        return START_STICKY
    }

    private fun startXWire(isp: MobileIspPreset, splitOnly: Boolean) {
        stopTunnelOnly()

        proxy = DpiBypassProxy(
            port = LOCAL_PROXY_PORT,
            splitPos = isp.splitPos,
            splitTlsRecord = isp.splitTlsRecord,
            protectSocket = { sock -> protect(sock) }
        )
        proxy?.start()

        val builder = Builder()
            .setSession("XWire (${isp.name})")
            .setMtu(1500)
            .addAddress("10.71.0.2", 32)
            .addDnsServer(isp.dnsServer)
            .addDnsServer("1.0.0.1")
            .addRoute("0.0.0.0", 0)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            builder.setHttpProxy(ProxyInfo.buildDirectProxy("127.0.0.1", LOCAL_PROXY_PORT))
        }

        if (splitOnly) {
            for (pkg in IspProfiles.defaultSplitPackages) {
                try {
                    builder.addAllowedApplication(pkg)
                } catch (_: Exception) {
                    // Package not installed on device; skip safely
                }
            }
        } else {
            try { builder.addDisallowedApplication(packageName) } catch (_: Exception) {}
        }

        vpnInterface = builder.establish()
        activeIspName = isp.name
        isRunning = vpnInterface != null
    }

    private fun stopTunnelOnly() {
        try { proxy?.stop() } catch (_: Exception) {}
        proxy = null
        try { vpnInterface?.close() } catch (_: Exception) {}
        vpnInterface = null
        isRunning = false
        activeIspName = ""
    }

    private fun stopXWire() {
        stopTunnelOnly()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    override fun onDestroy() {
        stopTunnelOnly()
        super.onDestroy()
    }

    private fun buildNotification(ispName: String): Notification {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val ch = NotificationChannel(CHANNEL_ID, "XWire Bağlantısı", NotificationManager.IMPORTANCE_LOW)
            val nm = getSystemService(NotificationManager::class.java)
            nm?.createNotificationChannel(ch)
        }
        val pi = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(this, CHANNEL_ID) else Notification.Builder(this)
        return b
            .setContentTitle("XWire Aktif")
            .setContentText("$ispName · DPI Bypass & DNS 1.1.1.1")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentIntent(pi)
            .setOngoing(true)
            .build()
    }
}
