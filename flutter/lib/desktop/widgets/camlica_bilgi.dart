// Çamlıca Bilişim Destek: müşteri ekranındaki firma kartı.
// Bilgiler Servis panelinden gelir (GET <panel>/api/camlica/bilgi), gelmezse son
// alınan bilgi, o da yoksa aşağıdaki varsayılanlar gösterilir.

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_hbb/models/platform_model.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../utils/http_service.dart' as http;

const _altin = Color(0xFFB8912F);
const _altinAcik = Color(0xFFF7F0DC);
const _yazi = Color(0xFF2B2B2B);
const _soluk = Color(0xFF6B6B6B);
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
    altBaslik: 'Uzaktan teknik destek',
    telefon: '0552 532 92 92',
    saatler: '',
    not: 'Destek numaranızı teknisyenimize söyleyin. '
        'Siz kabul etmeden kimse bilgisayarınızı göremez.',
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
      altBaslik: _metin(j['alt_baslik'], v.altBaslik, 80),
      telefon: _metin(j['telefon'], v.telefon, 30),
      saatler: j['saatler'] is String
          ? _metin(j['saatler'], '', 120)
          : v.saatler,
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

class CamlicaBilgiKarti extends StatefulWidget {
  const CamlicaBilgiKarti({Key? key}) : super(key: key);

  @override
  State<CamlicaBilgiKarti> createState() => _CamlicaBilgiKartiState();
}

class _CamlicaBilgiKartiState extends State<CamlicaBilgiKarti> {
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
      if (s.isNotEmpty) {
        bilgi.value = CamlicaBilgi.fromJson(jsonDecode(s));
      }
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
        margin: const EdgeInsets.fromLTRB(14, 14, 14, 6),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _altin.withOpacity(0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Image.asset('assets/camlica-logo.png', height: 46),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.firma,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: _yazi)),
                    Text(b.altBaslik,
                        style: const TextStyle(fontSize: 12, color: _soluk)),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 12),
            _whatsappDugmesi(b),
            if (b.saatler.isNotEmpty) ...[
              const SizedBox(height: 10),
              _satir(Icons.schedule, b.saatler),
            ],
            if (b.web.isNotEmpty) ...[
              const SizedBox(height: 6),
              InkWell(
                onTap: () => launchUrl(Uri.parse(
                    b.web.startsWith('http') ? b.web : 'https://${b.web}')),
                child: _satir(Icons.language, b.web),
              ),
            ],
            if (b.not.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _altinAcik,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.verified_user_outlined,
                        size: 16, color: _altin),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(b.not,
                          style: const TextStyle(
                              fontSize: 12, color: _yazi, height: 1.35)),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    });
  }

  Widget _whatsappDugmesi(CamlicaBilgi b) {
    return Material(
      color: const Color(0xFF1FA855),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () =>
            launchUrl(Uri.parse('https://wa.me/${b.whatsappNumara}')),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(children: [
            const Icon(Icons.chat, size: 18, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('WhatsApp ve telefon',
                      style: TextStyle(fontSize: 11, color: Colors.white70)),
                  Text(b.telefon,
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: Colors.white)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _satir(IconData ikon, String yazi) {
    return Row(children: [
      Icon(ikon, size: 16, color: _altin),
      const SizedBox(width: 6),
      Expanded(
          child: Text(yazi,
              style: const TextStyle(fontSize: 12.5, color: _yazi))),
    ]);
  }
}
