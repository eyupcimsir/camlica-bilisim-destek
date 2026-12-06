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

    // Tek program, iki hal:
    // Müşteri hali (varsayılan): yalnız gelen bağlantı kabul eder, kimseye bağlanamaz.
    // Teknisyen hali: müşteri ekranındaki "Teknisyen girişi" ile Servis hesabıyla
    // giriş yapılınca açılır (yerel ayar TEKNISYEN_AYARI = "Y"), bağlanabilir.
    if !teknisyen_mi() {
        config::HARD_SETTINGS
            .write()
            .unwrap()
            .insert("conn-type".to_owned(), "incoming".to_owned());
    }
}

/// Teknisyen girişi yapılınca Flutter tarafı bu yerel ayarı "Y" yapar.
pub const TEKNISYEN_AYARI: &str = "camlica-teknisyen";

/// Teknisyen hali mi? Giriş yapılmışsa ya da (deneme için) dosya adında "teknisyen" geçiyorsa.
/// Tek dosyalı program kendini geçici bir klasöre açıp orada başka adla çalışır;
/// asıl dosya adı RUSTDESK_APPNAME ortam değişkeniyle gelir. Teknisyen olduğu
/// anlaşılınca açılan klasöre bir işaret dosyası bırakılır ve camlicadestek://
/// adresi bu programa bağlanır; Servis'teki "Bağlan" düğmesi böylece çalışır.
pub fn teknisyen_mi() -> bool {
    let teknisyen_adi = |s: &str| s.to_lowercase().contains("teknisyen");
    let exe = std::env::current_exe().ok();
    let ad_ile = std::env::var(crate::common::PORTABLE_APPNAME_RUNTIME_ENV_KEY)
        .map_or(false, |s| teknisyen_adi(&s))
        || exe
            .as_ref()
            .and_then(|p| p.file_name())
            .map_or(false, |n| teknisyen_adi(&n.to_string_lossy()));
    let isaret = exe
        .as_ref()
        .and_then(|p| p.parent())
        .map(|d| d.join("camlica-teknisyen.isaret"));
    if ad_ile {
        if let Some(i) = &isaret {
            let _ = std::fs::write(i, "1");
        }
        #[cfg(windows)]
        if let Some(e) = &exe {
            let _ = adresi_kaydet(e);
        }
        return true;
    }
    if isaret.map_or(false, |i| i.exists()) {
        return true;
    }
    if config::LocalConfig::get_option(TEKNISYEN_AYARI) == "Y" {
        #[cfg(windows)]
        if let Some(e) = &exe {
            let _ = adresi_kaydet(e);
        }
        return true;
    }
    false
}

/// camlicadestek:// adresini bu kullanıcı için teknisyen programına bağlar (yönetici gerekmez).
#[cfg(windows)]
fn adresi_kaydet(exe: &std::path::Path) -> std::io::Result<()> {
    use winreg::{enums::HKEY_CURRENT_USER, RegKey};
    let kok = RegKey::predef(HKEY_CURRENT_USER);
    let yol = format!("Software\\Classes\\{}", APP_NAME.to_lowercase());
    let (anahtar, _) = kok.create_subkey(&yol)?;
    anahtar.set_value("", &format!("URL:{}", GORUNEN_AD))?;
    anahtar.set_value("URL Protocol", &"")?;
    let (komut, _) = kok.create_subkey(format!("{}\\shell\\open\\command", yol))?;
    komut.set_value("", &format!("\"{}\" \"%1\"", exe.display()))?;
    Ok(())
}
