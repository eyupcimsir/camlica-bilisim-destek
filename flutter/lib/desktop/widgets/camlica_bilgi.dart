// Çamlıca Bilişim Destek: müşteri ekranı ve teknisyen paneli (tek program, iki hal).
// Firma bilgileri Servis panelinden gelir (GET <panel>/api/camlica/bilgi), gelmezse
// son alınan bilgi, o da yoksa aşağıdaki varsayılanlar gösterilir.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/common/widgets/login.dart';
import 'package:flutter_hbb/models/platform_model.dart';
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

  const CamlicaBilgi({
    required this.firma,
    required this.altBaslik,
    required this.telefon,
    required this.saatler,
    required this.not,
    required this.web,
  });

  static const varsayilan = CamlicaBilgi(
    firma: 'Çamlıca Bilişim',
    altBaslik: 'UZAK DESTEK',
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

Future<void> camlicaTeknisyenGirisi() async {
  final ok = await loginDialog();
  if (ok == true && gFFI.userModel.isLogin) {
    await bind.mainSetLocalOption(key: _teknisyenAyari, value: 'Y');
    showToast('Teknisyen girişi yapıldı, program yeniden açılıyor');
    await Future.delayed(const Duration(milliseconds: 900));
    await _yenidenAc();
  }
}

Future<void> camlicaTeknisyenCikisi() async {
  try {
    await gFFI.userModel.logOut();
  } catch (_) {}
  await bind.mainSetLocalOption(key: _teknisyenAyari, value: '');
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

  Future<void> _panelden() async {
    try {
      final api = await bind.mainGetApiServer();
      if (api.isEmpty) return;
      final resp = await http
          .get(Uri.parse('$api/api/camlica/bilgi'))
          .timeout(const Duration(seconds: 8));
      if (resp.statusCode != 200) return;
      final j = jsonDecode(utf8.decode(resp.bodyBytes));
      if (j is! Map<String, dynamic>) return;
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
  @override
  void initState() {
    super.initState();
    bilgiyiYukle();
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
            Container(height: 2, color: _Renk.altin),
            _numaraKarti(b),
            _iletisimBandi(b),
            _altSatir(),
          ],
        ),
      );
    });
  }

  Widget _numaraKarti(CamlicaBilgi b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
            decoration: BoxDecoration(
              color: _Renk.krem,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _Renk.altin.withOpacity(0.28)),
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
