import SwiftUI

struct ContentView: View {
    @StateObject private var vm = XWireViewModel()
    @State private var selectedTab = 0

    private let bgMain = Color(red: 24/255, green: 24/255, blue: 27/255)      // #18181B
    private let bgCard = Color(red: 31/255, green: 31/255, blue: 35/255)      // #1F1F23
    private let bgInput = Color(red: 39/255, green: 39/255, blue: 44/255)     // #27272C
    private let accentBlue = Color(red: 37/255, green: 99/255, blue: 235/255) // #2563EB

    var body: some View {
        ZStack {
            bgMain.ignoresSafeArea()

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 10)

                Picker("Sekme", selection: $selectedTab) {
                    Text("Hızlı Kurulum").tag(0)
                    Text("DNS & Proxy").tag(1)
                    Text("Test & Log").tag(2)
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
                            quickSetupTab
                        } else if selectedTab == 1 {
                            dnsAndProxyTab
                        } else {
                            testAndLogsTab
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 24)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var headerView: some View {
        HStack(spacing: 12) {
            Image("XWireLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 42, height: 42)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("XWire iOS")
                        .font(.title3.bold())
                        .foregroundColor(.white)

                    Text(vm.isFullVpnBuild ? "FULL VPN" : "SIDELOAD")
                        .font(.caption2.bold())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(vm.isFullVpnBuild ? Color.green.opacity(0.25) : accentBlue.opacity(0.25))
                        .foregroundColor(vm.isFullVpnBuild ? .green : .blue)
                        .clipShape(Capsule())
                }

                Text("Developer: xv71cv")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.55))
            }

            Spacer()

            Circle()
                .fill(vm.isRunning ? Color.green : Color.gray)
                .frame(width: 10, height: 10)
        }
    }

    private func noticeBanner(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill")
                .foregroundColor(.blue)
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
                .stroke(accentBlue.opacity(0.45), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Tab 1: Hızlı Kurulum

    private var quickSetupTab: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(vm.isRunning ? "Durum: Aktif (\(vm.selectedIsp.name))" : "Durum: Pasif")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(vm.isRunning ? .green : .white)

                Text("Aktif Mod: \(vm.activeSplitConfig.label)")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.65))

                if vm.isRunning && !vm.isFullVpnBuild {
                    Text("Bağlantılar: \(vm.totalConnections) · Bölünen Paket: \(vm.splitPackets)")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 8) {
                Text("1. İnternet Sağlayıcını Seç")
                    .font(.footnote.weight(.medium))
                    .foregroundColor(Color(white: 0.7))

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

                Toggle(isOn: $vm.splitOnly) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Sadece Discord ve Roblox için uygula")
                            .font(.subheadline)
                            .foregroundColor(.white)
                        Text("Split-Tunnel açıkken diğer siteler doğrudan bağlanır.")
                            .font(.caption)
                            .foregroundColor(Color(white: 0.6))
                    }
                }
                .tint(accentBlue)
                .padding(.top, 6)
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            Button {
                vm.toggleConnection()
            } label: {
                Text(vm.isRunning ? "Durdur" : "Kur ve Başlat")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(vm.isRunning ? Color.red.opacity(0.85) : accentBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }

            Button {
                vm.tryNextMethod()
            } label: {
                Text("Çalışmadıysa Sonraki Yöntemi Dene")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(bgInput)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if !vm.isFullVpnBuild {
                sideloadStepsCard
            }
        }
    }

    private var sideloadStepsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("iPhone'da Trafiği Yönlendirme (Tek Seferlik)")
                .font(.subheadline.bold())
                .foregroundColor(.white)

            Text("1) Önce tek tıkla Şifreli DNS profilini kur (Ayarlar > Genel > VPN ve Aygıt Yönetimi).")
                .font(.caption)
                .foregroundColor(Color(white: 0.78))

            Text("2) Wi-Fi ağının yanındaki (i) simgesine dokun > Proxy'yi Ayarla > Otomatik seç > aşağıdaki URL'yi yapıştır:")
                .font(.caption)
                .foregroundColor(Color(white: 0.78))

            Text(vm.pacUrlString)
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.blue)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 10) {
                Button {
                    vm.installDnsProfile()
                } label: {
                    Label("DNS Profili Kur", systemImage: "shield.lefthalf.filled")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(accentBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                Button {
                    vm.copyPacUrl()
                } label: {
                    Label("Proxy URL Kopyala", systemImage: "doc.on.doc")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(bgInput)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(14)
        .background(bgCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    // MARK: - Tab 2: DNS & Proxy

    private var dnsAndProxyTab: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Şifreli DNS (DoH) Sağlayıcısı")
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

                Text("URL: \(vm.selectedDns.dohUrl)")
                    .font(.caption)
                    .foregroundColor(Color(white: 0.6))

                Button {
                    vm.installDnsProfile()
                } label: {
                    Text("Bu DNS Profilini iPhone'a Yükle (.mobileconfig)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(accentBlue)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 10) {
                Text("Proxy & Arka Plan Ayarları")
                    .font(.subheadline.bold())
                    .foregroundColor(.white)

                Toggle(isOn: $vm.keepAliveInBackground) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Arka Planda Çalışmayı Koru")
                            .font(.subheadline)
                            .foregroundColor(.white)
                        Text("Discord / Roblox'a geçtiğinde yerel proxy'nin kapanmasını önler.")
                            .font(.caption)
                            .foregroundColor(Color(white: 0.6))
                    }
                }
                .tint(accentBlue)

                HStack {
                    Text("Yerel DPI Proxy")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.65))
                    Spacer()
                    Text("127.0.0.1:\(vm.proxyPort)")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundColor(.white)
                }

                HStack {
                    Text("Otomatik Proxy (PAC)")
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
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }

    // MARK: - Tab 3: Test & Loglar

    private var testAndLogsTab: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Bağlantı Testi")
                        .font(.subheadline.bold())
                        .foregroundColor(.white)
                    Spacer()
                    Button {
                        vm.runConnectionTests()
                    } label: {
                        Text(vm.isTesting ? "Test Ediliyor..." : "Testi Başlat")
                            .font(.caption.bold())
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(accentBlue)
                            .clipShape(Capsule())
                    }
                    .disabled(vm.isTesting)
                }

                if vm.testResults.isEmpty {
                    Text("Discord, Roblox ve Cloudflare erişimini test etmek için butona dokun.")
                        .font(.caption)
                        .foregroundColor(Color(white: 0.6))
                } else {
                    ForEach(vm.testResults) { item in
                        HStack {
                            Image(systemName: item.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                                .foregroundColor(item.ok ? .green : .red)
                            Text(item.name)
                                .font(.caption.bold())
                                .foregroundColor(.white)
                            Spacer()
                            Text(item.detail)
                                .font(.caption)
                                .foregroundColor(Color(white: 0.7))
                        }
                        .padding(.vertical, 2)
                    }
                }
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))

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
                                .foregroundColor(Color(white: 0.8))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(minHeight: 220, maxHeight: 320)
                .padding(8)
                .background(bgInput)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .padding(14)
            .background(bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
}
