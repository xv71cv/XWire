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
                    Text("XWire Profil").tag(0)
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
                            mainBoostTab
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

                Text("1.1.1.1 DoH · GearUP SNI Tüneli")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.6))
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(vm.isRunning ? activeGreen : warpOrange)
                    .frame(width: 8, height: 8)
                Text(vm.isRunning ? "AKTİF" : "PASİF")
                    .font(.caption2.bold())
                    .foregroundColor(vm.isRunning ? activeGreen : warpOrange)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background((vm.isRunning ? activeGreen : warpOrange).opacity(0.16))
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

    // MARK: - Tab 1: XWire Native Profile + Booster

    private var mainBoostTab: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                modeCard(
                    selected: vm.turboAllTraffic,
                    icon: "bolt.fill",
                    title: "1.1.1.1 Turbo",
                    subtitle: "Tüm Trafik",
                    action: { vm.turboAllTraffic = true }
                )

                modeCard(
                    selected: !vm.turboAllTraffic,
                    icon: "gamecontroller.fill",
                    title: "GearUP Split",
                    subtitle: "Roblox & Discord",
                    action: { vm.turboAllTraffic = false }
                )
            }

            // Big Glowing Orb
            Button {
                vm.connectOrBoost()
            } label: {
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    (vm.isRunning ? activeGreen : warpOrange).opacity(0.28),
                                    bgCard
                                ],
                                center: .center,
                                startRadius: 10,
                                endRadius: 90
                            )
                        )
                        .frame(width: 170, height: 170)
                        .overlay(
                            Circle()
                                .stroke(
                                    LinearGradient(
                                        colors: vm.isRunning
                                            ? [activeGreen, Color.teal]
                                            : [warpOrange, gearBlue],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 4
                                )
                        )
                        .shadow(color: (vm.isRunning ? activeGreen : warpOrange).opacity(0.35), radius: 18)

                    VStack(spacing: 6) {
                        Image(systemName: vm.isRunning ? "checkmark.shield.fill" : "power")
                            .font(.system(size: 36, weight: .bold))
                            .foregroundColor(vm.isRunning ? activeGreen : .white)

                        Text(vm.isRunning ? "MOTOR AKTİF" : "BAŞLAT")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)

                        Text(vm.isRunning
                             ? "Paket: \(vm.splitPackets) · Bağlantı: \(vm.totalConnections)"
                             : "Dokun ve Başlat")
                            .font(.caption2)
                            .foregroundColor(Color(white: 0.72))
                    }
                }
            }
            .padding(.vertical, 4)

            if !vm.isFullVpnBuild {
                ownProfileInstallerCard
            }

            // GearUP Game Booster Cards
            VStack(alignment: .leading, spacing: 10) {
                Text("GearUP Hızlı Başlat")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                gameBoosterRow(
                    icon: "gamecontroller.fill",
                    color: gearBlue,
                    title: "Roblox",
                    subtitle: "1.1.1.1 DoH + SNI Desync",
                    pingMs: vm.robloxPingMs,
                    action: { vm.launchGame("roblox://", fallbackWeb: "https://www.roblox.com") }
                )

                gameBoosterRow(
                    icon: "waveform.and.mic",
                    color: Color(red: 88/255, green: 101/255, blue: 242/255),
                    title: "Discord",
                    subtitle: "1.1.1.1 DoH + SNI Desync",
                    pingMs: vm.discordPingMs,
                    action: { vm.launchGame("discord://", fallbackWeb: "https://discord.com/app") }
                )
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private func modeCard(
        selected: Bool,
        icon: String,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Image(systemName: icon)
                        .font(.caption.bold())
                    Text(title)
                        .font(.caption.bold())
                }
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(Color(white: 0.72))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(selected ? gearBlue.opacity(0.32) : bgCard)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? gearBlue : Color.white.opacity(0.08), lineWidth: 1.2)
            )
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    private var ownProfileInstallerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("XWire Kendi Profilini Kur (WireGuard Yok)")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)
                Spacer()
                if vm.isSystemProfileVerified {
                    Text("DOĞRULANDI")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(activeGreen.opacity(0.2))
                        .foregroundColor(activeGreen)
                        .clipShape(Capsule())
                }
            }

            Text("Wi-Fi adını yazarsan tek tıkla kendi iOS profili hem Şifreli 1.1.1.1 DNS'i hem otomatik proxy tünelini kurar. (İstersen boş bırakıp sadece DNS + PAC da kullanabilirsin.)")
                .font(.caption)
                .foregroundColor(Color(white: 0.72))

            TextField("Ev Wi-Fi Adı (SSID - isteğe bağlı)", text: $vm.wifiSsid)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .background(bgInput)
                .cornerRadius(8)
                .foregroundColor(.white)
                .font(.subheadline)

            SecureField("Wi-Fi Şifresi (boşsa açık ağ)", text: $vm.wifiPassword)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .padding(10)
                .background(bgInput)
                .cornerRadius(8)
                .foregroundColor(.white)
                .font(.subheadline)

            Button {
                vm.installOwnXWireProfile()
            } label: {
                Label("Tek Tıkla XWire Kendi Profilini Kur (.mobileconfig)", systemImage: "shield.checkered")
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(gearBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 10) {
                Button {
                    vm.copyPacUrl()
                } label: {
                    Label("Tünel Adresini Kopyala", systemImage: "doc.on.doc")
                        .font(.caption2.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button {
                    vm.installDnsOnlyProfile()
                } label: {
                    Label("Sadece DNS Profili", systemImage: "network.badge.shield.half.filled")
                        .font(.caption2.bold())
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
                        Text("4 Aşamalı Erişim & Profil Testi")
                            .font(.subheadline.bold())
                            .foregroundColor(.white)
                        Text("Hem XWire motorunu hem iPhone sistem profilini ölçer.")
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
                    Text("Discord ve Roblox erişimini ölçmek için 'Test Et' butonuna bas.")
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

            VStack(alignment: .leading, spacing: 8) {
                Text("İnternet Sağlayıcı (İSS) Profili")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                Picker("İSS", selection: $vm.selectedIspId) {
                    ForEach(IspProfiles.all) { isp in
                        Text("\(isp.name) (\(isp.note))").tag(isp.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 10))

                Button {
                    vm.tryNextMethod()
                } label: {
                    Text("Çalışmadıysa Sonraki SNI Yöntemini Dene")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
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
                Text("DNS & Arka Plan Ayarları")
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

                Toggle(isOn: $vm.keepAliveInBackground) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Arka Planda Çalışmayı Koru")
                            .font(.subheadline)
                            .foregroundColor(.white)
                        Text("Roblox veya Discord'a geçtiğinde XWire'ın kapanmasını önler.")
                            .font(.caption)
                            .foregroundColor(Color(white: 0.6))
                    }
                }
                .tint(gearBlue)

                HStack {
                    Text("Tünel Adresi (PAC)")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                    Spacer()
                    Text(vm.pacUrlString)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.blue)
                }

                HStack(spacing: 10) {
                    Button("PAC Kopyala") {
                        vm.copyPacUrl()
                    }
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 8))

                    Button("iOS Ayarlarını Aç") {
                        vm.openSystemSettings()
                    }
                    .font(.caption.bold())
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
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
