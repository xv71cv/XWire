package com.xv71cv.xwire

data class MobileIspPreset(
    val id: String,
    val name: String,
    val note: String,
    val splitPos: Int,
    val splitTlsRecord: Boolean,
    val dnsServer: String
)

object IspProfiles {
    val all = listOf(
        MobileIspPreset("turktelekom", "Türk Telekom / TT Mobil", "Fiber, VDSL ve Mobil", 1, true, "1.1.1.1"),
        MobileIspPreset("superonline", "Turkcell / Superonline", "Superonline Fiber & Turkcell Mobil", 2, true, "1.1.1.1"),
        MobileIspPreset("vodafone", "Vodafone / Vodafone Net", "Vodafone Mobil & Ev İnterneti", 1, true, "1.1.1.1"),
        MobileIspPreset("turknet", "TurkNet", "GigaFiber & VDSL", 1, false, "1.1.1.1"),
        MobileIspPreset("kablonet", "Kablonet (Türksat)", "Türksat Kablonet", 2, true, "1.1.1.1"),
        MobileIspPreset("other", "Diğer ISS", "Millenicom, Netspeed, Comnet vb.", 1, true, "1.1.1.1")
    )

    val defaultSplitPackages = listOf(
        "com.discord",
        "com.roblox.client",
        "com.android.chrome"
    )

    fun byId(id: String?): MobileIspPreset {
        return all.firstOrNull { it.id == id } ?: all.first()
    }
}
