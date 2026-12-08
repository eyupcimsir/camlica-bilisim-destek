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
    drop(sabit);

    let mut gomulu = config::BUILTIN_SETTINGS.write().unwrap();
    // Ayarlar ekranında sunucu bölümü gizli, numara değiştirilemez.
    gomulu.insert("hide-server-settings".to_owned(), "Y".to_owned());
    gomulu.insert("hide-proxy-settings".to_owned(), "Y".to_owned());
    gomulu.insert("disable-change-id".to_owned(), "Y".to_owned());
    drop(gomulu);

    // Bağlanınca karşının sesi kapalı gelir; gerekirse oturumdaki ses düğmesiyle açılır.
    config::DEFAULT_DISPLAY_SETTINGS
        .write()
        .unwrap()
        .insert("disable_audio".to_owned(), "Y".to_owned());

    // Tek program, iki hal:
    // Müşteri hali (varsayılan): yalnız gelen bağlantı kabul eder, kimseye bağlanamaz.
    // Teknisyen hali: müşteri ekranındaki "Teknisyen girişi" ile Servis hesabıyla
    // giriş yapılınca açılır (yerel ayar TEKNISYEN_AYARI = "Y"), bağlanabilir.
    // Teknisyen bilgisayarında şifreyle bağlanma da açıktır: kendi aramızda bağlanırken
    // teknisyen kendi sabit şifresini belirler, belirlemezse tek seferlik şifre her seferinde değişir.
    if !teknisyen_mi() {
        // Müşteride şifreyle giriş kapalı: bağlantı yalnız müşteri "Kabul" deyince açılır.
        config::OVERWRITE_SETTINGS
            .write()
            .unwrap()
            .insert("approve-mode".to_owned(), "click".to_owned());
        config::BUILTIN_SETTINGS
            .write()
            .unwrap()
            .insert("disable-change-permanent-password".to_owned(), "Y".to_owned());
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
    // Kurulu bilgisayarda gelen bağlantıları arka plandaki hizmet karşılar; o yerel
    // ayarı göremez, bu yüzden giriş sırasında aynı bilgi genel ayara da yazılır.
    if config::LocalConfig::get_option(TEKNISYEN_AYARI) == "Y"
        || config::Config::get_option(TEKNISYEN_AYARI) == "Y"
    {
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

// Uzaktan yeniden başlatma: teknisyen onaylı bağlantıdayken "yeniden başlat" derse
// bilgisayar açılınca aynı teknisyen oturumu müşteri onayı beklemeden geri bağlanır.
// Bilet yalnız bir kez ve 15 dakika geçerlidir; aynı teknisyen numarası ve aynı
// oturum numarası (teknisyen programının rastgele ürettiği, dışarıdan bilinmeyen sayı) gerekir.
const YB_SURE_SN: u64 = 15 * 60;

fn yb_dosya() -> std::path::PathBuf {
    config::Config::file().with_file_name("camlica-yb-bilet.txt")
}

fn simdi_sn() -> u64 {
    std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.as_secs())
}

/// Yeniden başlatmadan hemen önce çağrılır.
pub fn yeniden_baslatma_bileti_yaz(peer_id: &str, session_id: u64) {
    let _ = std::fs::write(
        yb_dosya(),
        format!("{}|{}|{}", peer_id, session_id, simdi_sn()),
    );
}

/// Açılıştan sonra gelen bağlantıda: bilet bu oturuma aitse true döner ve bilet silinir.
pub fn yeniden_baslatma_bileti_kullan(peer_id: &str, session_id: u64) -> bool {
    let yol = yb_dosya();
    let Ok(icerik) = std::fs::read_to_string(&yol) else {
        return false;
    };
    let p: Vec<&str> = icerik.trim().split('|').collect();
    let zaman = p.get(2).and_then(|z| z.parse::<u64>().ok()).unwrap_or(0);
    if p.len() != 3 || simdi_sn().saturating_sub(zaman) > YB_SURE_SN {
        let _ = std::fs::remove_file(&yol);
        return false;
    }
    if session_id != 0 && p[0] == peer_id && p[1] == session_id.to_string() {
        let _ = std::fs::remove_file(&yol);
        return true;
    }
    false
}

// Teknisyen şifresi: müşteri ekranındaki "Teknisyen girişi" yalnız bu şifreyi sorar.
// Burada şifrenin kendisi YOK, yalnız özeti var (PBKDF2-HMAC-SHA256, 100000 tur).
// Özeti Eyüp kendi bilgisayarında üretir (DURUM.md'deki komut); boşsa giriş kapalıdır.
// Teknisyen hali yalnız dışarı bağlanmayı açar; müşteri yine "Kabul Et" demeden giremez.
pub const TEKNISYEN_SIFRE_OZETI: &str = "a4178285e3cfffabda3700e31bc2079106185161252535f869fdd3927fb77c23";
const TEKNISYEN_TUZ: &[u8] = b"camlica-teknisyen-2026";
const TEKNISYEN_TUR: u32 = 100_000;

fn hmac_sha256(anahtar: &[u8], veri: &[u8]) -> [u8; 32] {
    use sha2::{Digest, Sha256};
    let mut k = [0u8; 64];
    if anahtar.len() > 64 {
        k[..32].copy_from_slice(&Sha256::digest(anahtar));
    } else {
        k[..anahtar.len()].copy_from_slice(anahtar);
    }
    let mut ic = Sha256::new();
    ic.update(k.iter().map(|b| b ^ 0x36).collect::<Vec<u8>>());
    ic.update(veri);
    let ic = ic.finalize();
    let mut dis = Sha256::new();
    dis.update(k.iter().map(|b| b ^ 0x5c).collect::<Vec<u8>>());
    dis.update(ic);
    dis.finalize().into()
}

/// PBKDF2-HMAC-SHA256, tek blok (32 bayt), onaltılık metin.
fn pbkdf2_ozet(sifre: &str) -> String {
    let mut ilk = TEKNISYEN_TUZ.to_vec();
    ilk.extend_from_slice(&1u32.to_be_bytes());
    let mut u = hmac_sha256(sifre.as_bytes(), &ilk);
    let mut t = u;
    for _ in 1..TEKNISYEN_TUR {
        u = hmac_sha256(sifre.as_bytes(), &u);
        for (a, b) in t.iter_mut().zip(u.iter()) {
            *a ^= b;
        }
    }
    t.iter().map(|b| format!("{:02x}", b)).collect()
}

/// Flutter'dan `mainGetCommon("camlica-teknisyen-sifre:<şifre>")` ile çağrılır: "Y" ya da "N".
pub fn teknisyen_sifresi_dogru_mu(sifre: &str) -> bool {
    let beklenen = TEKNISYEN_SIFRE_OZETI.trim().to_lowercase();
    if beklenen.len() != 64 || sifre.is_empty() {
        return false;
    }
    let bulunan = pbkdf2_ozet(sifre);
    // Sabit süreli karşılaştırma.
    bulunan
        .bytes()
        .zip(beklenen.bytes())
        .fold(0u8, |f, (a, b)| f | (a ^ b))
        == 0
}
