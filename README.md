# XWire

Türkiye internet sağlayıcıları için tek tıkla DPI aşım ve ayrık tünelleme (split-tunneling) aracı.  
**Developer:** `xv71cv`

## Kullanım (2 Adım)

1. `dist\XWire.exe` dosyasını aç.
2. **Hızlı Kurulum** ekranında internet sağlayıcını seç (**Türk Telekom**, **Superonline**, **TurkNet**, **Kablonet**, **Vodafone Net**, **Millenicom / Netspeed / Diğer**, **Mobil / Hotspot** veya **Sadece Discord / Uygulama**) ve **Kur ve Başlat** butonuna bas.
   - İlk ayar çalışmazsa **Çalışmadıysa Sonraki Yöntemi Dene** butonuna basman yeterli — o internet sağlayıcısı için sonraki en iyi yöntemi (GoodbyeDPI alternatifleri, WireSock + WARP veya ByeDPI Split-Tunnel) otomatik dener.

## Sekmeler

- **Hızlı Kurulum:** İnternet sağlayıcısı seçimi, tek tıkla kurulum, otomatik alternatif geçişi, bağlantı testi ve tek tıkla kaldırma.
- **DNS & Uygulamalar:** Cloudflare / Google / Quad9 / AdGuard / Yandex DNS & Windows 11 DoH yönetimi + Split-Tunnel uygulama listesi.
- **Discord Onarım:** Önbellek temizliği, güncelleme takılma onarımı, Discord PTB / Standart indiricisi ve yedekli `hosts` kontrolü.
- **Gelişmiş:** Windows servisleri, tam temizlik, manuel GoodbyeDPI / ByeDPI ayarları, TR/EN dil seçimi ve canlı loglar.

## İndirme & Doğrulama

- **Windows (Doğrudan Çalıştır):** [Releases](https://github.com/xv71cv/XWire/releases) sayfasından `XWire.exe` veya taşınabilir `XWire-Windows-x64.zip` dosyasını indir.
- **Bütünlük Kontrolü:** Tüm Windows dosyalarının SHA-256 özetleri `dist/SHA256SUMS.txt` içinde paylaşılır.
- **Şeffaflık:** Proje tamamen açık kaynaklıdır; dilersen aşağıdaki komutla kendi bilgisayarında sıfırdan derleyebilirsin.

## Derleme ve Doğrulama

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
