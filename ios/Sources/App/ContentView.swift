import SwiftUI

struct ContentView: View {
    @StateObject private var vm = XWireViewModel()
    @State private var selectedTab = 0
    @State private var showProfileForm = true

    private let bgMain = Color(red: 11/255, green: 14/255, blue: 20/255)       // #0B0E14
    private let bgCard = Color(red: 19/255, green: 24/255, blue: 34/255)       // #131822
    private let bgInput = Color(red: 28/255, green: 35/255, blue: 49/255)      // #1C2331
    private let neonGreen = Color(red: 0/255, green: 230/255, blue: 118/255)   // #00E676
    private let cyberCyan = Color(red: 0/255, green: 176/255, blue: 255/255)   // #00B0FF
    private let warnOrange = Color(red: 255/255, green: 145/255, blue: 0/255)

    var body: some View {
        ZStack {
            bgMain.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 10)

                Picker("Sekme", selection: $selectedTab) {
                    Text("Boost").tag(0)
                    Text("Test & Ping").tag(1)
                    Text("Ayarlar").tag(2)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)

                ScrollView {
                    VStack(spacing: 14) {
                        if let notice = vm.bannerNotice {
                            noticeBanner(notice)
                        }

                        if selectedTab == 0 {
                            gearUpBoostTab
                        } else if selectedTab == 1 {
                            testAndPingTab
                        } else {
                            advancedTab
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.bottom, 28)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: vm.isSystemProfileVerified) { verified in
            if verified {
                showProfileForm = false
            }
        }
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            Image("XWireLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 40, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("XWire")
                        .font(.title3.bold())
                        .foregroundColor(.white)

                    Text("GEARUP BOOST")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(neonGreen.opacity(0.18))
                        .foregroundColor(neonGreen)
                        .clipShape(Capsule())
                }

                Text("1.1.1.1 DoH · 3-Byte SNI Shredder")
                    .font(.caption2)
                    .foregroundColor(Color(white: 0.62))
            }

            Spacer()

            Button {
                vm.connectOrBoost()
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(vm.isRunning ? neonGreen : warnOrange)
                        .frame(width: 8, height: 8)
                    Text(vm.isRunning ? "AKTİF" : "PASİF")
                        .font(.caption2.bold())
                        .foregroundColor(vm.isRunning ? neonGreen : warnOrange)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background((vm.isRunning ? neonGreen : warnOrange).opacity(0.15))
                .clipShape(Capsule())
            }
        }
    }

    private func noticeBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "bolt.circle.fill")
                .foregroundColor(cyberCyan)
            Text(text)
                .font(.caption)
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
                .stroke(cyberCyan.opacity(0.45), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Tab 1: GearUP Game Booster

    private var gearUpBoostTab: some View {
        VStack(spacing: 14) {
            if !vm.isFullVpnBuild {
                profileSetupBanner
            }

            activeBoostGaugeCard

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Oyun & Uygulama Kütüphanesi")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Text("TR Anti-DPI")
                        .font(.caption2.bold())
                        .foregroundColor(cyberCyan)
                }

                gearUpGameRow(
                    id: "roblox",
                    icon: "gamecontroller.fill",
                    accent: cyberCyan,
                    title: "Roblox",
                    subtitle: "Oyun Sunucuları · Asset & Thumbnail",
                    pingMs: vm.robloxPingMs,
                    launchScheme: "roblox://",
                    fallbackWeb: "https://www.roblox.com"
                )

                gearUpGameRow(
                    id: "discord",
                    icon: "waveform.and.mic",
                    accent: Color(red: 88/255, green: 101/255, blue: 242/255),
                    title: "Discord",
                    subtitle: "Sesli Sohbet · Medya · Görseller",
                    pingMs: vm.discordPingMs,
                    launchScheme: "discord://",
                    fallbackWeb: "https://discord.com/app"
                )

                gearUpGameRow(
                    id: "all",
                    icon: "globe",
                    accent: neonGreen,
                    title: "Tüm İnternet (Turbo)",
                    subtitle: "Safari ve Tüm Uygulamalar",
                    pingMs: nil,
                    launchScheme: "",
                    fallbackWeb: ""
                )
            }
            .padding(14)
            .background(bgCard)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }

    private var profileSetupBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation {
                    showProfileForm.toggle()
                }
            } label: {
                HStack {
                    Image(systemName: vm.isSystemProfileVerified ? "checkmark.seal.fill" : "shield.lefthalf.filled")
                        .foregroundColor(vm.isSystemProfileVerified ? neonGreen : cyberCyan)
                    Text(vm.isSystemProfileVerified
                         ? "XWire iOS Tünel Profili Aktif (Yenile)"
                         : "XWire Kendi Profilini Kur (1 Kez)")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Image(systemName: showProfileForm ? "chevron.up" : "chevron.down")
                        .font(.caption)
                        .foregroundColor(.gray)
                }
            }

            if showProfileForm {
                Text("Güncellemeyi kurduktan sonra Wi-Fi adını yazıp profile bas (veya boş bırakıp PAC kopyala), iOS 27.2 yeni v4 tünel kurallarını alsın.")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.7))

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

                HStack(spacing: 8) {
                    Button {
                        vm.installOwnXWireProfile()
                    } label: {
                        Label("Tek Tıkla Profili Kur", systemImage: "arrow.down.doc.fill")
                            .font(.caption.bold())
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(neonGreen)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }

                    Button {
                        vm.copyPacUrl()
                    } label: {
                        Label("PAC Kopyala", systemImage: "doc.on.doc")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .background(bgInput)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
        .padding(14)
        .background(bgCard)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke((vm.isSystemProfileVerified ? neonGreen : cyberCyan).opacity(0.3), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var activeBoostGaugeCard: some View {
        let gameId = vm.activeBoostedGame ?? "roblox"
        let gameTitle: String = {
            switch gameId {
            case "discord": return "Discord Boosted"
            case "all": return "Tüm İnternet Turbo"
            default: return "Roblox Boosted"
            }
        }()
        let activePing: Int? = (gameId == "discord") ? vm.discordPingMs : vm.robloxPingMs
        let progress = vm.isRunning ? (vm.isBoostingAnim ? vm.boostProgress : 1.0) : 0.0

        return VStack(spacing: 14) {
            HStack(spacing: 16) {
                ZStack {
                    Circle()
                        .stroke(bgInput, lineWidth: 9)
                        .frame(width: 94, height: 94)

                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            AngularGradient(
                                colors: [cyberCyan, neonGreen, cyberCyan],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 9, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .frame(width: 94, height: 94)
                        .animation(.easeOut(duration: 0.35), value: progress)

                    VStack(spacing: 1) {
                        if vm.isBoostingAnim {
                            Text("\(Int(progress * 100))%")
                                .font(.headline.bold())
                                .foregroundColor(neonGreen)
                        } else if let ms = activePing {
                            Text("\(ms)")
                                .font(.title2.bold())
                                .foregroundColor(neonGreen)
                            Text("ms")
                                .font(.caption2.bold())
                                .foregroundColor(Color(white: 0.7))
                        } else {
                            Image(systemName: "bolt.fill")
                                .font(.title2)
                                .foregroundColor(vm.isRunning ? neonGreen : warnOrange)
                            Text(vm.isRunning ? "HAZIR" : "KAPALI")
                                .font(.caption2.bold())
                                .foregroundColor(.white)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(gameTitle)
                        .font(.headline.bold())
                        .foregroundColor(.white)

                    Text("iPhone ──⚡ 1.1.1.1 DoH ──▶ Sunucu")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundColor(cyberCyan)

                    HStack(spacing: 10) {
                        Label("%0 Kayıp", systemImage: "checkmark.circle.fill")
                            .font(.caption2.bold())
                            .foregroundColor(neonGreen)
                        Label("\(vm.splitPackets) SNI", systemImage: "scissors")
                            .font(.caption2.bold())
                            .foregroundColor(Color(white: 0.75))
                    }
                }
                Spacer()
            }

            if gameId == "roblox" || gameId == "discord" {
                Button {
                    if !vm.isRunning {
                        vm.boostGame(gameId)
                    } else {
                        vm.launchGame(
                            gameId == "discord" ? "discord://" : "roblox://",
                            fallbackWeb: gameId == "discord" ? "https://discord.com/app" : "https://www.roblox.com"
                        )
                    }
                } label: {
                    HStack {
                        Image(systemName: "play.fill")
                        Text(gameId == "discord" ? "Discord'u Başlat" : "Roblox'u Başlat")
                    }
                    .font(.subheadline.bold())
                    .foregroundColor(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        LinearGradient(
                            colors: [neonGreen, cyberCyan],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
        .padding(16)
        .background(bgCard)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(neonGreen.opacity(0.28), lineWidth: 1.2)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func gearUpGameRow(
        id: String,
        icon: String,
        accent: Color,
        title: String,
        subtitle: String,
        pingMs: Int?,
        launchScheme: String,
        fallbackWeb: String
    ) -> some View {
        let isBoosted = (vm.activeBoostedGame == id) || (id == "all" && vm.turboAllTraffic)

        return HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.white)
                .frame(width: 42, height: 42)
                .background(accent.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 11))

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
                            .background(neonGreen.opacity(0.18))
                            .foregroundColor(neonGreen)
                            .clipShape(Capsule())
                    }
                }
                Text(subtitle)
                    .font(.caption2)
                    .foregroundColor(Color(white: 0.65))
            }

            Spacer()

            Button {
                vm.boostGame(id)
                if !launchScheme.isEmpty && isBoosted {
                    vm.launchGame(launchScheme, fallbackWeb: fallbackWeb)
                }
            } label: {
                Text(isBoosted ? "BOOSTED" : "BOOST")
                    .font(.caption.bold())
                    .foregroundColor(isBoosted ? .black : .white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(isBoosted ? neonGreen : bgInput)
                    .overlay(
                        Capsule()
                            .stroke(isBoosted ? Color.clear : accent.opacity(0.6), lineWidth: 1)
                    )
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
                        Text("Hem XWire motorunu hem iPhone sistem profilini paralel ölçer.")
                            .font(.caption2)
                            .foregroundColor(Color(white: 0.65))
                    }
                    Spacer()
                    Button {
                        vm.runConnectionTests()
                    } label: {
                        Text(vm.isTesting ? "Test..." : "Test Et")
                            .font(.caption.bold())
                            .foregroundColor(.black)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(neonGreen)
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
                                .foregroundColor(item.ok ? neonGreen : .red)
                            Text(item.name)
                                .font(.caption.bold())
                                .foregroundColor(.white)
                            Spacer()
                            Text(item.detail)
                                .font(.caption)
                                .foregroundColor(item.ok ? neonGreen : .red)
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

    // MARK: - Tab 3: Ayarlar & Log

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
                .tint(neonGreen)

                HStack {
                    Text("Tünel Adresi (PAC)")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                    Spacer()
                    Text(vm.pacUrlString)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(cyberCyan)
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
