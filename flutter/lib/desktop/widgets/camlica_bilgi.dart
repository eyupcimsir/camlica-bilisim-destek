// Çamlıca Bilişim Destek: müşteri programının ana ekranı.
// Firma bilgileri Servis panelinden gelir (GET <panel>/api/camlica/bilgi), gelmezse
// son alınan bilgi, o da yoksa aşağıdaki varsayılanlar gösterilir.

import 'dart:convert';
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/http_service.dart' as http;

class _Renk {
  static const murekkep = Color(0xFF1C1C1E);
  static const ikincil = Color(0xFF6E6E73);
  static const cizgi = Color(0xFFE8E6E1);
  static const zemin = Color(0xFFF7F6F3);
  static const altin = Color(0xFFA9832A);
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

/// Müşteri programının (yalnız gelen bağlantı) ana ekranı.
class CamlicaMusteriEkrani extends StatefulWidget {
  final TextEditingController numara;
  const CamlicaMusteriEkrani({Key? key, required this.numara})
      : super(key: key);

  @override
  State<CamlicaMusteriEkrani> createState() => _CamlicaMusteriEkraniState();
}

class _CamlicaMusteriEkraniState extends State<CamlicaMusteriEkrani> {
  final bilgi = Rx<CamlicaBilgi>(CamlicaBilgi.varsayilan);

  @override
  void initState() {
    super.initState();
    _onbellektenYukle();
    _panelden();
  }

  void _onbellektenYukle() {
    try {
      final s = bind.mainGetLocalOption(key: _onbellekAnahtari);
      if (s.isNotEmpty) bilgi.value = CamlicaBilgi.fromJson(jsonDecode(s));
    } catch (_) {}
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

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final b = bilgi.value;
      return Container(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _baslik(b),
            Container(height: 1, color: _Renk.cizgi),
            _numaraBolumu(b),
            _iletisimBandi(b),
          ],
        ),
      );
    });
  }

  Widget _baslik(CamlicaBilgi b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 16),
      child: Row(children: [
        Image.asset('assets/camlica-logo.png', height: 38),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(b.firma,
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _Renk.murekkep,
                      letterSpacing: -0.2)),
              const SizedBox(height: 2),
              Text(b.altBaslik,
                  style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: _Renk.altin,
                      letterSpacing: 1.4)),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _numaraBolumu(CamlicaBilgi b) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Destek numaranız',
              style: TextStyle(fontSize: 12.5, color: _Renk.ikincil)),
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
                      fontSize: 30,
                      fontWeight: FontWeight.w600,
                      color: _Renk.murekkep,
                      letterSpacing: 1.2,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Tooltip(
                  message: 'Kopyala',
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: numara.isEmpty
                        ? null
                        : () {
                            Clipboard.setData(ClipboardData(
                                text: numara.replaceAll(' ', '')));
                            showToast('Numara kopyalandı');
                          },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        border: Border.all(color: _Renk.cizgi),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.copy_rounded,
                          size: 18, color: _Renk.ikincil),
                    ),
                  ),
                ),
              ]);
            },
          ),
          const SizedBox(height: 4),
          const Text('Bu numarayı teknisyenimize iletin.',
              style: TextStyle(fontSize: 12.5, color: _Renk.ikincil)),
          if (b.not.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 1),
                  child: Icon(Icons.lock_outline_rounded,
                      size: 16, color: _Renk.altin),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(b.not,
                      style: const TextStyle(
                          fontSize: 12.5,
                          color: _Renk.murekkep,
                          height: 1.4)),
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
      padding: const EdgeInsets.fromLTRB(22, 14, 22, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('İLETİŞİM',
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _Renk.ikincil,
                  letterSpacing: 1.4)),
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () =>
                launchUrl(Uri.parse('https://wa.me/${b.whatsappNumara}')),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _Renk.cizgi),
              ),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: const BoxDecoration(
                      color: _Renk.yesil, shape: BoxShape.circle),
                  child: const Icon(Icons.chat_rounded,
                      size: 16, color: Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.telefon,
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: _Renk.murekkep)),
                      const Text('WhatsApp ve telefon',
                          style:
                              TextStyle(fontSize: 11.5, color: _Renk.ikincil)),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_ios_rounded,
                    size: 13, color: _Renk.ikincil),
              ]),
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

  Widget _satir(IconData ikon, String yazi) {
    return Row(children: [
      Icon(ikon, size: 15, color: _Renk.ikincil),
      const SizedBox(width: 8),
      Expanded(
          child: Text(yazi,
              style: const TextStyle(fontSize: 12.5, color: _Renk.murekkep))),
    ]);
  }
}
