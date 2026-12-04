// Çamlıca Bilişim Destek: RustDesk'in Çamlıca için uyarlanmış hali.
// Bütün Çamlıca ayarları bu dosyada. Açık kaynak (AGPL-3.0), değişiklikler bu depoda açıktır.
// Gizli anahtar burada YOK ve olmamalı; yalnız sunucunun AÇIK anahtarı yazılır.

use hbb_common::config;

/// Sistem içi ad: klasör, Windows hizmeti, bağlantı öneki (camlicadestek://).
/// Yalnız harf ve rakam olmalı (Windows kurulum betikleri boşluk ve Türkçe harf kaldırmaz).
pub const APP_NAME: &str = "CamlicaDestek";

/// Ekranda görünen ad.
pub const GORUNEN_AD: &str = "Çamlıca Bilişim Destek";

/// Bizim RustDesk sunucumuz (dükkân sunucusu).
pub const SUNUCU: &str = "destek.camlicabilisim.com";

/// Sunucunun AÇIK anahtarı (/srv/kutular/rustdesk/data/id_ed25519.pub içeriği).
/// Sunucu 3 Aralık 2026 kuruldu.
pub const ACIK_ANAHTAR: &str = "gszOW3tcIzQgH11rBYZ4ZhwuwieL67HqmUVFZscniSo=";

/// Servis panelinin adresi. Program buraya /api/heartbeat ve /api/sysinfo gönderir,
/// böylece cihaz panelde kendiliğinden görünür.
pub const PANEL: &str = "https://servis.camlicabilisim.com/uzak";

/// Program açılırken bir kez çağrılır (common::load_custom_client).
pub fn uygula() {
    *config::APP_NAME.write().unwrap() = APP_NAME.to_owned();

    // Müşteri bu ayarları değiştiremez.
    let mut sabit = config::OVERWRITE_SETTINGS.write().unwrap();
    sabit.insert("custom-rendezvous-server".to_owned(), SUNUCU.to_owned());
    sabit.insert("relay-server".to_owned(), SUNUCU.to_owned());
    sabit.insert("key".to_owned(), ACIK_ANAHTAR.to_owned());
    sabit.insert("api-server".to_owned(), PANEL.to_owned());
    // Şifreyle giriş kapalı: bağlantı yalnız müşteri ekranda "Kabul" deyince açılır.
    sabit.insert("approve-mode".to_owned(), "click".to_owned());
    drop(sabit);

    let mut gomulu = config::BUILTIN_SETTINGS.write().unwrap();
    // Ayarlar ekranında sunucu bölümü gizli, numara değiştirilemez.
    gomulu.insert("hide-server-settings".to_owned(), "Y".to_owned());
    gomulu.insert("hide-proxy-settings".to_owned(), "Y".to_owned());
    gomulu.insert("disable-change-id".to_owned(), "Y".to_owned());
    gomulu.insert("disable-change-permanent-password".to_owned(), "Y".to_owned());
    drop(gomulu);

    // Müşteri programı yalnız gelen bağlantı kabul eder, kimseye bağlanamaz.
    // Teknisyen programı aynı dosyanın "teknisyen" geçen adla kopyasıdır
    // (CamlicaTeknisyen.exe): yalnız bağlanır, kendi numarasını göstermez.
    let tur = if teknisyen_mi() { "outgoing" } else { "incoming" };
    config::HARD_SETTINGS
        .write()
        .unwrap()
        .insert("conn-type".to_owned(), tur.to_owned());
}

/// Program dosyasının adında "teknisyen" geçiyorsa teknisyen programıdır.
pub fn teknisyen_mi() -> bool {
    std::env::current_exe()
        .ok()
        .and_then(|p| p.file_name().map(|n| n.to_string_lossy().to_lowercase()))
        .map_or(false, |ad| ad.contains("teknisyen"))
}
