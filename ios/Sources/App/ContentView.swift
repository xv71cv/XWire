import SwiftUI

struct ContentView: View {
    @StateObject private var vm = XWireViewModel()
    @State private var selectedTab = 0

    private let bgMain = Color(red: 16/255, green: 17/255, blue: 22/255)
    private let bgCard = Color(red: 25/255, green: 27/255, blue: 34/255)
    private let bgInput = Color(red: 36/255, green: 39/255, blue: 49/255)
    private let warpOrange = Color(red: 249/255, green: 115/255, blue: 22/255)
    private let gearBlue = Color(red: 37/255, green: 99/255, blue: 235/255)
    private let activeGreen = Color(red: 34/255, green: 197/255, blue: 94/255)

    var body: some View {
        ZStack {
            bgMain.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                    .padding(.bottom, 10)

                Picker("Sekme", selection: $selectedTab) {
                    Text("VPN & Boost").tag(0)
                    Text("Test & Ping").tag(1)
                    Text("Gelişmiş").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                .padding(.bottom, 12)

                ScrollView {
                    VStack(spacing: 14) {
                        if let notice = vm.bannerNotice {
                            noticeBanner(notice)
                        }

                        if selectedTab == 0 {
                            vpnBoostTab
                        } else if selectedTab == 1 {
                            testAndPingTab
                        } else {
                            advancedTab
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 28)
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $vm.shareFileItem) { item in
            ActivityShareSheet(url: item.url)
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            Image("XWireLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text("XWire")
                    .font(.title3.bold())
                    .foregroundColor(.white)

                Text("1.1.1.1 WARP · GearUP Booster")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.6))
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(vm.isSystemVpnActive ? activeGreen : warpOrange)
                    .frame(width: 8, height: 8)
                Text(vm.isSystemVpnActive ? "VPN AKTİF" : "HAZIR")
                    .font(.caption2.bold())
                    .foregroundColor(vm.isSystemVpnActive ? activeGreen : warpOrange)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background((vm.isSystemVpnActive ? activeGreen : warpOrange).opacity(0.16))
            .clipShape(Capsule())
        }
    }

    private func noticeBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bolt.shield.fill")
                .foregroundColor(warpOrange)
            Text(text)
                .font(.footnote)
                .foregroundColor(.white)
            Spacer()
            Button {
                vm.bannerNotice = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
        }
        .padding(12)
        .background(bgCard)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(warpOrange.opacity(0.45), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Tab 1: 1.1.1.1 + GearUP Booster

    private var vpnBoostTab: some View {
        VStack(spacing: 16) {
            // Mode Switcher
            HStack(spacing: 10) {
                ForEach(WarpTunnelMode.allCases) { mode in
                    Button {
                        vm.tunnelMode = mode
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 5) {
                                Image(systemName: mode == .turboWarp ? "bolt.fill" : "gamecontroller.fill")
                                    .font(.caption.bold())
                                Text(mode == .turboWarp ? "1.1.1.1 Turbo" : "GearUP Split")
                                    .font(.caption.bold())
                            }
                            Text(mode == .turboWarp ? "Tüm Oyun & Ses" : "Roblox & Discord")
                                .font(.caption2)
                                .foregroundColor(Color(white: 0.72))
                        }
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(vm.tunnelMode == mode ? gearBlue.opacity(0.32) : bgCard)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(vm.tunnelMode == mode ? gearBlue : Color.white.opacity(0.08), lineWidth: 1.2)
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
            }

            // Big Glowing Connect / Boost Orb
            Button {
                vm.connectOrBoost()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (vm.isSystemVpnActive ? activeGreen : warpOrange).opacity(0.28),
                                    bgCard
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: 90
                            )
                        )
                        .frame(width: 176, height: 176)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: vm.isSystemVpnActive
                                            ? [activeGreen, Color.teal]
                                            : [warpOrange, gearBlue],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 4
                                )
                        )
                        .shadow(color: (vm.isSystemVpnActive ? activeGreen : warpOrange).opacity(0.35), radius: 18)

                    VStack(spacing: 6) {
                        if vm.isPreparingWarp {
                            ProgressView()
                                .tint(.white)
                                .scaleEffect(1.2)
                            Text("HAZIRLANIYOR")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                        } else {
                            Image(systemName: vm.isSystemVpnActive ? "checkmark.shield.fill" : "power")
                                .font(.system(size: 36, weight: .bold))
                                .foregroundColor(vm.isSystemVpnActive ? activeGreen : .white)

                            Text(vm.isSystemVpnActive ? "BAĞLANDI" : "BAĞLAN / BOOST")
                                .font(.subheadline.bold())
                                .foregroundColor(.white)

                            if let ms = vm.endpointPingMs {
                                Text("\(ms) ms · \(vm.selectedEndpoint)")
                                    .font(.caption2)
                                    .foregroundColor(Color(white: 0.72))
                            } else {
                                Text("1.1.1.1 WARP · Port 500")
                                    .font(.caption2)
                                    .foregroundColor(Color(white: 0.72))
                            }
                        }
                    }
                }
            }
            .padding(.vertical, 6)
            .disabled(vm.isPreparingWarp)

            if vm.isSystemVpnActive {
                HStack(spacing: 8) {
                    Image(systemName: "lock.shield.fill")
                        .foregroundColor(activeGreen)
                    Text("VPN Tüneli Açık (\(vm.activeVpnInterface) · \(vm.activeVpnIp))")
                        .font(.caption.bold())
                        .foregroundColor(activeGreen)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(activeGreen.opacity(0.12))
                .clipShape(Capsule())
            } else if !vm.isFullVpnBuild {
                VStack(alignment: .leading, spacing: 10) {
                    Text("iPhone'da Gerçek VPN Açma (2 Adım)")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)

                    Text("Roblox (UDP) ve Discord'un sorunsuz açılması için Apple imzalı ücretsiz WireGuard sürücüsü üzerinden 1.1.1.1 WARP tüneli başlatılır.")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.72))

                    HStack(spacing: 10) {
                        Button {
                            vm.openWireGuardAppOrStore()
                        } label: {
                            Label("1) WireGuard'ı Aç / Kur", systemImage: "arrow.down.app.fill")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(bgInput)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }

                        Button {
                            vm.exportAndOpenWarpTunnel()
                        } label: {
                            Label("2) Tüneli Aktar", systemImage: "bolt.fill")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 40)
                                .background(gearBlue)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding(14)
                .background(bgCard)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }

            // GearUP Game Booster Cards
            VStack(alignment: .leading, spacing: 10) {
                Text("GearUP Oyun & Ses Hızlandırıcı")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                gameBoosterRow(
                    icon: "gamecontroller.fill",
                    color: gearBlue,
                    title: "Roblox",
                    subtitle: "UDP + TCP Oyun & Asset Tüneli",
                    pingMs: vm.robloxPingMs,
                    action: { vm.launchGame("roblox://", fallbackWeb: "https://www.roblox.com") }
                )

                gameBoosterRow(
                    icon: "waveform.and.mic",
                    color: Color(red: 88/255, green: 101/255, blue: 242/255),
                    title: "Discord",
                    subtitle: "Sesli Sohbet (RTC) + Mesajlaşma",
                    pingMs: vm.discordPingMs,
                    action: { vm.launchGame("discord://", fallbackWeb: "https://discord.com/app") }
                )
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func gameBoosterRow(
        icon: String,
        color: Color,
        title: String,
        subtitle: String,
        pingMs: Int?,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.28))
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(title)
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    if let ms = pingMs {
                        Text("\(ms) ms")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(activeGreen.opacity(0.2))
                            .foregroundColor(activeGreen)
                            .clipShape(Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(Color(white: 0.65))
            }

            Spacer()

            Button(action: action) {
                Text("Aç")
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(color)
                    .clipShape(Capsule())
            }
        }
        .padding(10)
        .background(bgInput.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Tab 2: Test & Ping

    private var testAndPingTab: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Canlı Erişim & Ping Testi")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                        Text(vm.isSystemVpnActive ? "Test sistem VPN tüneli üzerinden yapılıyor" : "Test yerel DoH + SNI Bölme üzerinden yapılıyor")
                            .font(.caption2)
                            .foregroundColor(Color(white: 0.65))
                    }
                    Spacer()
                    Button {
                        vm.runConnectionTests()
                    } label: {
                        Text(vm.isTesting ? "Test..." : "Test Et")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(gearBlue)
                            .clipShape(Capsule())
                    }
                    .disabled(vm.isTesting)
                }

                if vm.testResults.isEmpty {
                    Text("1.1.1.1 WARP, Discord ve Roblox erişimini ölçmek için 'Test Et' butonuna bas.")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                } else {
                    ForEach(vm.testResults) { item in
                        HStack {
                            Image(systemName: item.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(item.ok ? activeGreen : .red)
                            Text(item.name)
                                .font(.caption.bold())
                                .foregroundColor(.white)
                            Spacer()
                            Text(item.detail)
                                .font(.caption)
                                .foregroundColor(item.ok ? activeGreen : .red)
                        }
                        .padding(10)
                        .background(bgInput.opacity(0.6))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 10) {
                Text("Anti-Blok Sunucu Portu (Türk Telekom / Superonline)")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                ForEach(WarpVpnEngine.candidateEndpoints, id: \.label) { item in
                    let ep = "\(item.host):\(item.port)"
                    Button {
                        vm.selectedEndpoint = ep
                        vm.appendLog("Hedef sunucu seçildi: \(ep)")
                    } label: {
                        HStack {
                            Image(systemName: vm.selectedEndpoint == ep ? "largecircle.fill.circle" : "circle")
                                .foregroundColor(vm.selectedEndpoint == ep ? warpOrange : .gray)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.label)
                                    .font(.caption.bold())
                                    .foregroundColor(.white)
                                Text(ep)
                                    .font(.system(.caption2, design: .monospaced))
                                    .foregroundColor(Color(white: 0.65))
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(bgInput.opacity(vm.selectedEndpoint == ep ? 0.85 : 0.4))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    // MARK: - Tab 3: Gelişmiş & Log

    private var advancedTab: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("WARP & Şifreli DNS Ayarları")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                Picker("DNS", selection: $vm.selectedDnsId) {
                    ForEach(IspProfiles.dnsProviders) { dns in
                        Text(dns.name).tag(dns.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                HStack(spacing: 10) {
                    Button {
                        vm.installDnsProfile()
                    } label: {
                        Text("DNS Profili Kur")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(gearBlue)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    Button {
                        vm.regenerateWarpAccount()
                    } label: {
                        Text("Yeni WARP Anahtarı")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 38)
                            .background(warpOrange.opacity(0.85))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

                HStack(spacing: 10) {
                    Button {
                        vm.copyPacUrl()
                    } label: {
                        Text("PAC Proxy Kopyala")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }

                    Button {
                        vm.tryNextMethod()
                    } label: {
                        Text("SNI Yöntem Değiştir")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Canlı Loglar")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button("Temizle") {
                        vm.logs.removeAll()
                    }
                    .font(.caption)
                    .foregroundColor(.gray)
                }

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(vm.logs.enumerated()), id: \.offset) { _, line in
                            Text(line)
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundColor(Color(white: 0.82))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(minHeight: 200, maxHeight: 280)
                .padding(8)
                .background(bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }
}
