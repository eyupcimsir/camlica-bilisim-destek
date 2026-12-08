// Çamlıca Bilişim Destek: müşteri ekranı ve teknisyen paneli (tek program, iki hal).
// Firma bilgileri Servis panelinden gelir (GET <panel>/api/camlica/bilgi), gelmezse
// son alınan bilgi, o da yoksa aşağıdaki varsayılanlar gösterilir.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/hbbs/hbbs.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:flutter_hbb/models/server_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/http_service.dart' as http;

class _Renk {
  static const murekkep = Color(0xFF1C1C1E);
  static const ikincil = Color(0xFF6E6E73);
  static const cizgi = Color(0xFFE8E6E1);
  static const zemin = Color(0xFFF7F6F3);
  static const altin = Color(0xFF9C7A2B);
  static const altinParlak = Color(0xFFD9B865);
  static const krem = Color(0xFFFBF7EE);
  static const yesil = Color(0xFF1E9E52);
}

const _onbellekAnahtari = 'camlica-bilgi';

class CamlicaBilgi {
  final String firma;
  final String altBaslik;
  final String telefon; // aynı zamanda WhatsApp
  final String saatler;
  final String not;
  final String web;
  final String musteri; // panel bu numaranın sahibini tanıyorsa: "Ahmet Bey"

  const CamlicaBilgi({
    required this.firma,
    required this.altBaslik,
    required this.telefon,
    required this.saatler,
    required this.not,
    required this.web,
    this.musteri = '',
  });

  static const varsayilan = CamlicaBilgi(
    firma: 'Çamlıca Bilişim',
    altBaslik: 'ÖZEL DESTEK HATTI',
    telefon: '0552 532 92 92',
    saatler: '',
    not: 'Bağlantı yalnız sizin onayınızla başlar. '
        'Dilediğiniz an sonlandırabilirsiniz.',
    web: 'camlicabilisim.com',
  );

  static String _metin(dynamic v, String yedek, int sinir) {
    if (v is! String) return yedek;
    final t = v.trim();
    if (t.isEmpty) return yedek;
    return t.length > sinir ? t.substring(0, sinir) : t;
  }

  factory CamlicaBilgi.fromJson(Map<String, dynamic> j) {
    const v = varsayilan;
    return CamlicaBilgi(
      firma: _metin(j['firma'], v.firma, 60),
      altBaslik: _metin(j['alt_baslik'], v.altBaslik, 40),
      telefon: _metin(j['telefon'], v.telefon, 30),
      saatler:
          j['saatler'] is String ? _metin(j['saatler'], '', 120) : v.saatler,
      not: _metin(j['not'], v.not, 240),
      web: _metin(j['web'], v.web, 80),
      musteri: _metin(j['musteri'], '', 60),
    );
  }

  /// 0552 532 92 92 -> 905525329292
  String get whatsappNumara {
    var d = telefon.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.startsWith('0')) d = '9$d';
    if (!d.startsWith('90')) d = '90$d';
    return d;
  }
}


/// Teknisyen girişi ya da çıkışı sonrası program yeni haliyle yeniden açılır.
Future<void> _yenidenAc() async {
  try {
    await Process.start(Platform.resolvedExecutable, const [],
        mode: ProcessStartMode.detached);
  } catch (_) {}
  exit(0);
}

const _teknisyenAyari = 'camlica-teknisyen';

/// Teknisyen girişi: kullanıcı adı ve şifre. Önce Servis hesabıyla giriş denenir
/// (adres defteri bu hesapla açılır). Servis'e ulaşılamazsa ya da hesap yoksa
/// ortak teknisyen şifresi de kabul edilir. Başarılı girişten sonra bu bilgisayar
/// kalıcı olarak teknisyen haline geçer ("Teknisyen çıkışı" denene kadar).
Future<void> camlicaTeknisyenGirisi() async {
  final kullanici = TextEditingController();
  final sifre = TextEditingController();
  final hata = ''.obs;
  final bekliyor = false.obs;
  gFFI.dialogManager.show((setState, close, context) {
    Future<void> teknisyenYap(String mesaj) async {
      await bind.mainSetLocalOption(key: _teknisyenAyari, value: 'Y');
      // Kurulu bilgisayarda arka plandaki hizmet de bilsin (şifreyle bağlanma için).
      try {
        await bind.mainSetOption(key: _teknisyenAyari, value: 'Y');
      } catch (_) {}
      close();
      showToast(mesaj);
      await Future.delayed(const Duration(milliseconds: 1200));
      await _yenidenAc();
    }

    Future<void> dene() async {
      if (bekliyor.value) return;
      final ad = kullanici.text.trim();
      final s = sifre.text;
      if (s.isEmpty) return;
      bekliyor.value = true;
      hata.value = '';
      String? hesapHatasi;
      if (ad.isNotEmpty) {
        try {
          final cevap = await gFFI.userModel.login(LoginRequest(
              username: ad,
              password: s,
              id: await bind.mainGetMyId(),
              uuid: await bind.mainGetUuid(),
              autoLogin: true,
              type: HttpType.kAuthReqTypeAccount));
          if (cevap.type == HttpType.kAuthResTypeToken &&
              cevap.access_token != null) {
            await bind.mainSetLocalOption(
                key: 'access_token', value: cevap.access_token!);
            await bind.mainSetLocalOption(
                key: 'user_info', value: jsonEncode(cevap.user ?? {}));
            await teknisyenYap('Hoş geldiniz $ad, program yeniden açılıyor');
            return;
          }
          hesapHatasi = 'Bu hesapla giriş yapılamadı.';
        } on RequestException catch (_) {
          hesapHatasi = 'Kullanıcı adı ya da şifre yanlış.';
        } catch (_) {
          hesapHatasi = 'Servis paneline ulaşılamadı.';
        }
      }
      // Ortak teknisyen şifresi (Servis hesabı olmadan, adres defteri açılmaz).
      final ortak = await bind.mainGetCommon(key: 'camlica-teknisyen-sifre:$s');
      if (ortak == 'Y') {
        await teknisyenYap(ad.isEmpty
            ? 'Teknisyen girişi yapıldı, program yeniden açılıyor'
            : 'Teknisyen girişi yapıldı. Adres defteri için Servis hesabı gerekir.');
        return;
      }
      // Yanlış şifrede kısa bekleme: art arda deneme zorlaşsın.
      await Future.delayed(const Duration(seconds: 2));
      sifre.clear();
      hata.value = hesapHatasi ?? 'Şifre yanlış.';
      bekliyor.value = false;
    }

    InputDecoration alan(String etiket) => InputDecoration(
          labelText: etiket,
          border: const OutlineInputBorder(),
          isDense: true,
        );

    return CustomAlertDialog(
      title: const Text('Teknisyen girişi'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
              'Servis hesabınızla girin. Bu bilgisayar bir kez giriş yapınca hep teknisyen olarak açılır.',
              style: TextStyle(fontSize: 12.5, color: _Renk.ikincil)),
          const SizedBox(height: 12),
          TextField(
            controller: kullanici,
            autofocus: true,
            decoration: alan('Kullanıcı adı'),
            onSubmitted: (_) => dene(),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: sifre,
            obscureText: true,
            decoration: alan('Şifre'),
            onSubmitted: (_) => dene(),
          ),
          Obx(() => hata.value.isEmpty
              ? const SizedBox(height: 4)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(hata.value,
                      style: const TextStyle(
                          fontSize: 12.5, color: Color(0xFFC62828))),
                )),
        ],
      ),
      actions: [
        dialogButton('Vazgeç', onPressed: close, isOutline: true),
        Obx(() => dialogButton(bekliyor.value ? 'Bakılıyor...' : 'Giriş',
            onPressed: bekliyor.value ? null : dene)),
      ],
      onSubmit: dene,
      onCancel: close,
    );
  });
}

Future<void> camlicaTeknisyenCikisi() async {
  try {
    await gFFI.userModel.logOut();
  } catch (_) {}
  await bind.mainSetLocalOption(key: _teknisyenAyari, value: '');
  try {
    await bind.mainSetOption(key: _teknisyenAyari, value: '');
  } catch (_) {}
  await _yenidenAc();
}

mixin _BilgiYukleyici<T extends StatefulWidget> on State<T> {
  final bilgi = Rx<CamlicaBilgi>(CamlicaBilgi.varsayilan);

  void bilgiyiYukle() {
    try {
      final s = bind.mainGetLocalOption(key: _onbellekAnahtari);
      if (s.isNotEmpty) bilgi.value = CamlicaBilgi.fromJson(jsonDecode(s));
    } catch (_) {}
    _panelden();
  }

  /// [id] verilirse panel bu destek numarasının müşterisini tanıyıp adını döndürebilir.
  Future<void> _panelden([String id = '']) async {
    try {
      final api = await bind.mainGetApiServer();
      if (api.isEmpty) return;
      final soru = id.isEmpty ? '' : '?id=${Uri.encodeQueryComponent(id)}';
      final resp = await http
          .get(Uri.parse('$api/api/camlica/bilgi$soru'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is! Map<String, dynamic>) return;
      // Numarasız soru, numaralı sorudan sonra dönerse müşteri adı kaybolmasın.
      if (id.isEmpty &&
          (j['musteri'] ?? '').toString().isEmpty &&
          bilgi.value.musteri.isNotEmpty) {
        j['musteri'] = bilgi.value.musteri;
      }
      bilgi.value = CamlicaBilgi.fromJson(j);
      await bind.mainSetLocalOption(
          key: _onbellekAnahtari, value: jsonEncode(j));
    } catch (_) {
      // Panel kapalıysa son bilgi ya da varsayılan kalır.
    }
  }
}

Widget _baslikBandi(CamlicaBilgi b, String etiket) {
  return Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF232327), Color(0xFF121214)],
      ),
    ),
    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _Renk.altinParlak.withOpacity(0.35)),
        ),
        child: Image.asset('assets/camlica-logo.png', height: 40),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.firma,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: -0.2)),
            const SizedBox(height: 3),
            Text(etiket,
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: _Renk.altinParlak,
                    letterSpacing: 1.6)),
          ],
        ),
      ),
    ]),
  );
}

/// Müşteri hali: yalnız gelen bağlantı. Program açılınca görünen ana ekran.
class CamlicaMusteriEkrani extends StatefulWidget {
  final TextEditingController numara;
  const CamlicaMusteriEkrani({Key? key, required this.numara})
      : super(key: key);

  @override
  State<CamlicaMusteriEkrani> createState() => _CamlicaMusteriEkraniState();
}

class _CamlicaMusteriEkraniState extends State<CamlicaMusteriEkrani>
    with _BilgiYukleyici<CamlicaMusteriEkrani> {
  String _sorulanNumara = '';
  final _sonDestek = Rx<CamlicaSonDestek?>(null);
  final _cevrimici = false.obs;
  Timer? _sayac;

  /// Sunucuya bağlı mı? (müşteri halinde sağdaki bağlanma ekranı yok, durum burada sorulur)
  Future<void> _durumuSor() async {
    try {
      final d = jsonDecode(await bind.mainGetConnectStatus());
      _cevrimici.value = d is Map && d['status_num'] == 1;
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    bilgiyiYukle();
    widget.numara.addListener(_numaraDegisti);
    _numaraDegisti();
    _sonDestek.value = CamlicaSonDestek.oku();
    _durumuSor();
    // Destek bitince kabul penceresi kaydı yazar; ana ekran birkaç saniyede görür.
    _sayac = Timer.periodic(const Duration(seconds: 3), (_) {
      _durumuSor();
      final s = CamlicaSonDestek.oku();
      if (s?.bitis != _sonDestek.value?.bitis) _sonDestek.value = s;
    });
  }

  @override
  void dispose() {
    _sayac?.cancel();
    widget.numara.removeListener(_numaraDegisti);
    super.dispose();
  }

  /// Numara belli olunca panel, müşteriyi tanıyorsa adını göndersin diye bir kez daha sorulur.
  void _numaraDegisti() {
    final n = widget.numara.text.replaceAll(' ', '').trim();
    if (n.isEmpty || n == _sorulanNumara) return;
    _sorulanNumara = n;
    _panelden(n);
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final b = bilgi.value;
      return Container(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _baslikBandi(b, b.altBaslik),
            Container(
              height: 2,
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [
                  _Renk.altin,
                  _Renk.altinParlak,
                  _Renk.altin,
                ]),
              ),
            ),
            _karsilama(b),
            _numaraKarti(b),
            if (_sonDestek.value != null) _sonDestekSatiri(_sonDestek.value!),
            _iletisimBandi(b),
            _altSatir(),
          ],
        ),
      );
    });
  }

  /// "İyi akşamlar, Ahmet Bey" ve hattın hazır olduğu bilgisi.
  Widget _karsilama(CamlicaBilgi b) {
    final selam = _gunSelami();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.musteri.isEmpty ? selam : '$selam, ${b.musteri}',
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: _Renk.murekkep,
                        letterSpacing: -0.3)),
                const SizedBox(height: 3),
                const Text('Size özel destek hattınız hazır.',
                    style: TextStyle(fontSize: 12.5, color: _Renk.ikincil)),
              ],
            ),
          ),
          Obx(() {
            final hazir = _cevrimici.value;
            return Container(
              margin: const EdgeInsets.only(top: 3),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: hazir ? const Color(0xFFEAF6EE) : _Renk.zemin,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: hazir ? _Renk.yesil : const Color(0xFFB0ADA6),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(hazir ? 'Çevrim içi' : 'Bağlanıyor',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: hazir ? _Renk.yesil : _Renk.ikincil)),
              ]),
            );
          }),
        ],
      ),
    );
  }

  Widget _sonDestekSatiri(CamlicaSonDestek s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: _Renk.zemin,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          const Icon(Icons.task_alt_rounded, size: 17, color: _Renk.yesil),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Son desteğiniz tamamlandı',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _Renk.murekkep)),
                Text(
                    '${camlicaTarihYazi(s.baslangic)}  ·  ${camlicaSureYazi(s.sure)}',
                    style:
                        const TextStyle(fontSize: 11.5, color: _Renk.ikincil)),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _numaraKarti(CamlicaBilgi b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // İnce altın çerçeve: dışta altın geçişi, içte krem kart.
          Container(
            padding: const EdgeInsets.all(1.2),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(15),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  _Renk.altinParlak,
                  _Renk.altin.withOpacity(0.35),
                  _Renk.altinParlak,
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: _Renk.altin.withOpacity(0.12),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: BoxDecoration(
              color: _Renk.krem,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('DESTEK NUMARANIZ',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _Renk.altin,
                        letterSpacing: 1.4)),
                const SizedBox(height: 6),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: widget.numara,
                  builder: (_, v, __) {
                    final numara = v.text.trim();
                    return Row(children: [
                      Expanded(
                        child: SelectableText(
                          numara.isEmpty ? '...' : numara,
                          style: const TextStyle(
                            fontSize: 31,
                            fontWeight: FontWeight.w600,
                            color: _Renk.murekkep,
                            letterSpacing: 1.5,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Kopyala',
                        child: Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                            side: BorderSide(
                                color: _Renk.altin.withOpacity(0.3)),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: numara.isEmpty
                                ? null
                                : () {
                                    Clipboard.setData(ClipboardData(
                                        text: numara.replaceAll(' ', '')));
                                    showToast('Numara kopyalandı');
                                  },
                            child: const Padding(
                              padding: EdgeInsets.all(9),
                              child: Icon(Icons.copy_rounded,
                                  size: 18, color: _Renk.altin),
                            ),
                          ),
                        ),
                      ),
                    ]);
                  },
                ),
                const SizedBox(height: 4),
                const Text('Bu numarayı teknisyenimize iletin.',
                    style: TextStyle(fontSize: 12.5, color: _Renk.ikincil)),
              ],
            ),
          ),
          ),
          if (b.not.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                      color: _Renk.krem,
                      borderRadius: BorderRadius.circular(8)),
                  child: const Icon(Icons.verified_user_outlined,
                      size: 15, color: _Renk.altin),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(b.not,
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: _Renk.murekkep,
                          height: 1.45)),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _iletisimBandi(CamlicaBilgi b) {
    return Container(
      decoration: const BoxDecoration(
        color: _Renk.zemin,
        border: Border(top: BorderSide(color: _Renk.cizgi)),
      ),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('BİZE ULAŞIN',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _Renk.ikincil,
                  letterSpacing: 1.4)),
          const SizedBox(height: 10),
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: _Renk.cizgi),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () =>
                  launchUrl(Uri.parse('https://wa.me/${b.whatsappNumara}')),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: const BoxDecoration(
                        color: _Renk.yesil, shape: BoxShape.circle),
                    child: const Icon(Icons.chat_rounded,
                        size: 17, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.telefon,
                            style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: _Renk.murekkep,
                                fontFeatures: [
                                  FontFeature.tabularFigures()
                                ])),
                        const Text('WhatsApp ve telefon',
                            style: TextStyle(
                                fontSize: 11.5, color: _Renk.ikincil)),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_ios_rounded,
                      size: 13, color: _Renk.ikincil),
                ]),
              ),
            ),
          ),
          if (b.saatler.isNotEmpty) ...[
            const SizedBox(height: 10),
            _satir(Icons.schedule_rounded, b.saatler),
          ],
          if (b.web.isNotEmpty) ...[
            const SizedBox(height: 8),
            InkWell(
              onTap: () => launchUrl(Uri.parse(
                  b.web.startsWith('http') ? b.web : 'https://${b.web}')),
              child: _satir(Icons.language_rounded, b.web),
            ),
          ],
        ],
      ),
    );
  }

  Widget _altSatir() {
    return Container(
      color: _Renk.zemin,
      padding: const EdgeInsets.fromLTRB(18, 0, 10, 6),
      child: Row(children: [
        const Expanded(
          child: Text('Güvenli uçtan uca şifreli bağlantı',
              style: TextStyle(fontSize: 11, color: _Renk.ikincil)),
        ),
        TextButton(
          onPressed: camlicaTeknisyenGirisi,
          style: TextButton.styleFrom(
            foregroundColor: _Renk.ikincil,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 30),
          ),
          child: const Text('Teknisyen girişi',
              style: TextStyle(fontSize: 11.5)),
        ),
      ]),
    );
  }
}

Widget _satir(IconData ikon, String yazi) {
  return Row(children: [
    Icon(ikon, size: 15, color: _Renk.ikincil),
    const SizedBox(width: 8),
    Expanded(
        child: Text(yazi,
            style: const TextStyle(fontSize: 12.5, color: _Renk.murekkep))),
  ]);
}

/// Teknisyen hali: ana pencerenin sol tarafı. Sağda bağlanma ekranı durur.
class CamlicaTeknisyenPaneli extends StatefulWidget {
  const CamlicaTeknisyenPaneli({Key? key}) : super(key: key);

  @override
  State<CamlicaTeknisyenPaneli> createState() => _CamlicaTeknisyenPaneliState();
}

class _CamlicaTeknisyenPaneliState extends State<CamlicaTeknisyenPaneli>
    with _BilgiYukleyici<CamlicaTeknisyenPaneli> {
  @override
  void initState() {
    super.initState();
    bilgiyiYukle();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final b = bilgi.value;
      final ad = gFFI.userModel.displayNameOrUserName;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _baslikBandi(b, 'TEKNİSYEN'),
          Container(height: 2, color: _Renk.altin),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 8),
            child: Row(children: [
              Container(
                width: 38,
                height: 38,
                decoration: const BoxDecoration(
                    color: _Renk.krem, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(
                  ad.isEmpty ? 'T' : ad.characters.first.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _Renk.altin),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ad.isEmpty ? 'Teknisyen' : ad,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: _Renk.murekkep)),
                    const Text('Bağlantı yapabilir',
                        style:
                            TextStyle(fontSize: 11.5, color: _Renk.ikincil)),
                  ],
                ),
              ),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 6, 18, 0),
            child: Text(
              'Müşteriden destek numarasını alın, sağdaki kutuya yazıp bağlanın. '
              'Müşteri ekranında kabul edince bağlantı açılır.',
              style: TextStyle(
                  fontSize: 12.5, color: _Renk.ikincil, height: 1.45),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: camlicaTeknisyenCikisi,
                style: TextButton.styleFrom(foregroundColor: _Renk.ikincil),
                icon: const Icon(Icons.logout_rounded, size: 16),
                label: const Text('Teknisyen çıkışı',
                    style: TextStyle(fontSize: 12.5)),
              ),
            ),
          ),
        ],
      );
    });
  }
}


// ---------------------------------------------------------------------------
// Destek oturumu: süre, son destek kaydı, kabul ve bitiş kartları.
// Kabul penceresi (cm) ayrı bir işlemdir; son destek kaydı küçük bir dosyayla
// ana ekrana aktarılır.
// ---------------------------------------------------------------------------

String _gunSelami() {
  final s = DateTime.now().hour;
  if (s >= 5 && s < 12) return 'Günaydın';
  if (s >= 12 && s < 18) return 'İyi günler';
  return 'İyi akşamlar';
}

const _aylar = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'
];

String _ikiHane(int n) => n.toString().padLeft(2, '0');

String camlicaSaatYazi(DateTime t) => '${_ikiHane(t.hour)}:${_ikiHane(t.minute)}';

String camlicaTarihYazi(DateTime t) =>
    '${t.day} ${_aylar[t.month - 1]} ${camlicaSaatYazi(t)}';

/// 45 sn -> "1 dakikadan kısa", 18 dk -> "18 dakika", 72 dk -> "1 saat 12 dakika"
String camlicaSureYazi(Duration d) {
  final dk = d.inMinutes;
  if (dk < 1) return '1 dakikadan kısa';
  if (dk < 60) return '$dk dakika';
  final sa = dk ~/ 60;
  final kalan = dk % 60;
  return kalan == 0 ? '$sa saat' : '$sa saat $kalan dakika';
}

class CamlicaSonDestek {
  final DateTime baslangic;
  final DateTime bitis;
  final String teknisyen;
  const CamlicaSonDestek(this.baslangic, this.bitis, this.teknisyen);

  Duration get sure => bitis.difference(baslangic);

  static File? _dosya() {
    final kok = Platform.environment['APPDATA'] ??
        Platform.environment['HOME'] ??
        Directory.systemTemp.path;
    try {
      return File('$kok${Platform.pathSeparator}CamlicaDestek'
          '${Platform.pathSeparator}camlica-son-destek.json');
    } catch (_) {
      return null;
    }
  }

  static CamlicaSonDestek? oku() {
    try {
      final f = _dosya();
      if (f == null || !f.existsSync()) return null;
      final j = jsonDecode(f.readAsStringSync());
      return CamlicaSonDestek(
        DateTime.parse(j['baslangic'] as String),
        DateTime.parse(j['bitis'] as String),
        (j['teknisyen'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  void yaz() {
    try {
      final f = _dosya();
      if (f == null) return;
      f.parent.createSync(recursive: true);
      f.writeAsStringSync(jsonEncode({
        'baslangic': baslangic.toIso8601String(),
        'bitis': bitis.toIso8601String(),
        'teknisyen': teknisyen,
      }));
    } catch (_) {}
  }
}

/// Kabul penceresindeki bağlantıların başlangıç ve bitiş saatleri.
class CamlicaOturum {
  static final Map<int, DateTime> _baslangic = {};
  static final Map<int, DateTime> _bitis = {};

  static void basladi(int id) =>
      _baslangic.putIfAbsent(id, () => DateTime.now());

  static void bitti(Client c) {
    final b = _baslangic[c.id];
    if (b == null || _bitis.containsKey(c.id)) return;
    final s = DateTime.now();
    _bitis[c.id] = s;
    CamlicaSonDestek(b, s, c.name).yaz();
  }

  static void unut(int id) {
    _baslangic.remove(id);
    _bitis.remove(id);
  }

  static DateTime? baslangic(int id) => _baslangic[id];
  static DateTime? bitis(int id) => _bitis[id];
}

/// Kabul penceresi: teknisyen bağlanmak istediğinde görünen açıklama.
class CamlicaIstekKarti extends StatelessWidget {
  const CamlicaIstekKarti({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 2, 5, 0),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: _Renk.krem,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Renk.altin.withOpacity(0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.support_agent_rounded,
                size: 20, color: _Renk.altin),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Teknisyenimiz bağlanmak istiyor',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: _Renk.murekkep)),
            ),
          ]),
          const SizedBox(height: 8),
          const Text(
            'Kabul ederseniz ekranınızı görüp size yardımcı olacak. '
            'Bağlantıyı dilediğiniz an bu pencereden sonlandırabilirsiniz.',
            style: TextStyle(fontSize: 12.5, color: _Renk.ikincil, height: 1.45),
          ),
          const SizedBox(height: 10),
          Row(children: const [
            Icon(Icons.lock_outline_rounded, size: 14, color: _Renk.yesil),
            SizedBox(width: 6),
            Text('Uçtan uca şifreli, yalnız sizin onayınızla',
                style: TextStyle(fontSize: 11.5, color: _Renk.yesil)),
          ]),
        ],
      ),
    );
  }
}

/// Kabul penceresi: bağlantı bitince "Destek tamamlandı" ve süre.
class CamlicaDestekOzeti extends StatelessWidget {
  final Client client;
  const CamlicaDestekOzeti({Key? key, required this.client}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final bas = CamlicaOturum.baslangic(client.id);
    final bit = CamlicaOturum.bitis(client.id) ?? DateTime.now();
    final sure = bas == null ? null : bit.difference(bas);
    return Container(
      margin: const EdgeInsets.fromLTRB(5, 2, 5, 0),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _Renk.cizgi),
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
                color: Color(0xFFEAF6EE), shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 26, color: _Renk.yesil),
          ),
          const SizedBox(height: 10),
          const Text('Destek tamamlandı',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: _Renk.murekkep)),
          const SizedBox(height: 4),
          if (sure != null)
            Text('Teknisyenimiz ${camlicaSureYazi(sure)} bağlı kaldı.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _Renk.ikincil)),
          if (bas != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _saatKutusu('Başlangıç', camlicaSaatYazi(bas))),
              const SizedBox(width: 8),
              Expanded(child: _saatKutusu('Bitiş', camlicaSaatYazi(bit))),
              const SizedBox(width: 8),
              Expanded(
                  child: _saatKutusu('Süre', _dkYazi(sure))),
            ]),
          ],
          const SizedBox(height: 12),
          const Text('Bizi tercih ettiğiniz için teşekkür ederiz.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: _Renk.altin)),
        ],
      ),
    );
  }

  String _dkYazi(Duration? d) {
    final dk = d?.inMinutes ?? 0;
    return dk < 1 ? '<1 dk' : '$dk dk';
  }

  Widget _saatKutusu(String baslik, String deger) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: _Renk.zemin,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(children: [
        Text(baslik,
            style: const TextStyle(fontSize: 10.5, color: _Renk.ikincil)),
        const SizedBox(height: 2),
        Text(deger,
            style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: _Renk.murekkep,
                fontFeatures: [FontFeature.tabularFigures()])),
      ]),
    );
  }
}


/// Kurulmamış (tek dosya) müşteri programında en altta küçük kurulum satırı.
class CamlicaKurulumKarti extends StatelessWidget {
  final VoidCallback onKur;
  const CamlicaKurulumKarti({Key? key, required this.onKur}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _Renk.zemin,
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _Renk.cizgi),
        ),
        child: Row(children: [
          const Icon(Icons.download_done_rounded,
              size: 18, color: _Renk.altin),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Kalıcı kurarsanız her seferinde açmanız gerekmez.',
              style: TextStyle(
                  fontSize: 11.5, color: _Renk.ikincil, height: 1.35),
            ),
          ),
          const SizedBox(width: 6),
          TextButton(
            onPressed: onKur,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: _Renk.altin,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 30),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Kur',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
  }
}
