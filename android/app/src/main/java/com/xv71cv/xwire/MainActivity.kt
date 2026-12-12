package com.xv71cv.xwire

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import android.os.Bundle
import android.widget.ArrayAdapter
import android.widget.Button
import android.widget.CheckBox
import android.widget.Spinner
import android.widget.TextView
import androidx.appcompat.app.AppCompatActivity
import androidx.core.content.ContextCompat

class MainActivity : AppCompatActivity() {

    private val vpnRequestCode = 7102
    private lateinit var spinnerIsp: Spinner
    private lateinit var chkSplitOnly: CheckBox
    private lateinit var btnToggle: Button
    private lateinit var txtStatus: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContentView(R.layout.activity_main)

        spinnerIsp = findViewById(R.id.spinnerIsp)
        chkSplitOnly = findViewById(R.id.chkSplitOnly)
        btnToggle = findViewById(R.id.btnToggle)
        txtStatus = findViewById(R.id.txtStatus)

        val names = IspProfiles.all.map { "${it.name} (${it.note})" }
        val adapter = ArrayAdapter(this, android.R.layout.simple_spinner_dropdown_item, names)
        spinnerIsp.adapter = adapter

        btnToggle.setOnClickListener {
            if (XWireVpnService.isRunning) {
                val stopIntent = Intent(this, XWireVpnService::class.java).apply {
                    action = XWireVpnService.ACTION_STOP
                }
                startService(stopIntent)
                txtStatus.text = "Durum: Pasif"
                btnToggle.text = "Kur ve Başlat"
            } else {
                val prep = VpnService.prepare(this)
                if (prep != null) {
                    startActivityForResult(prep, vpnRequestCode)
                } else {
                    startVpnNow()
                }
            }
        }

        refreshUi()
    }

    override fun onResume() {
        super.onResume()
        refreshUi()
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == vpnRequestCode && resultCode == Activity.RESULT_OK) {
            startVpnNow()
        }
    }

    private fun startVpnNow() {
        val selected = IspProfiles.all[spinnerIsp.selectedItemPosition]
        val startIntent = Intent(this, XWireVpnService::class.java).apply {
            action = XWireVpnService.ACTION_START
            putExtra(XWireVpnService.EXTRA_ISP_ID, selected.id)
            putExtra(XWireVpnService.EXTRA_SPLIT_ONLY, chkSplitOnly.isChecked)
        }
        ContextCompat.startForegroundService(this, startIntent)
        txtStatus.text = "Durum: Aktif (${selected.name})"
        btnToggle.text = "Durdur"
    }

    private fun refreshUi() {
        if (XWireVpnService.isRunning) {
            txtStatus.text = "Durum: Aktif (${XWireVpnService.activeIspName})"
            btnToggle.text = "Durdur"
        } else {
            txtStatus.text = "Durum: Pasif"
            btnToggle.text = "Kur ve Başlat"
        }
    }
}
