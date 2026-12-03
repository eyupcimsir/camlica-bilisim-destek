# Çamlıca Bilişim Destek

Bu depo [RustDesk](https://github.com/rustdesk/rustdesk) uzak masaüstü programının Çamlıca Bilişim için uyarlanmış kopyasıdır.
Lisans: AGPL-3.0 (RustDesk ile aynı). Bütün değişiklikler bu depoda açıktır.

## Değişenler
- `src/camlica.rs`: program adı, sunucu adresi, sunucunun açık anahtarı, panel adresi, yalnız "tıkla ve kabul et" ile bağlanma.
- `src/lib.rs`, `src/common.rs`: açılışta `camlica::uygula()` çağrılır.
- `src/lang.rs`, `src/flutter_ffi.rs`: ekranda görünen ad.
- Simgeler: `camlica/simgeler.py` ile `camlica/logo-kaynak.png` dosyasından üretilir.
- Derleme: `.github/workflows/camlica-build.yml` (yalnız Windows x64), `camlica/akis-uret.py` ile üretilir.

## Derleme
GitHub'da Actions > "Camlica Bilisim Destek (Windows)" > Run workflow. Çıktı "camlica" etiketli sürüm sayfasına düşer.

## RustDesk güncellenince
1. Upstream'den birleştir (`git fetch upstream && git merge upstream/master`).
2. `python camlica/akis-uret.py` ve gerekirse `python camlica/simgeler.py`.
3. Derlemeyi yeniden çalıştır.
