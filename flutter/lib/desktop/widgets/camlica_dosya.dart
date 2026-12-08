// Çamlıca Bilişim Destek: dosya aktarımı ayrı pencerede değil, uzak bağlantı
// penceresinin içinde açılan bir panelde. Sol: teknisyenin bilgisayarı, sağ: müşteri.
// Müşteri bağlantıyı zaten onayladığı için ayrıca onay istenmez (sunucu tarafı).

import 'package:flutter/material.dart';
import 'package:flutter_hbb/common.dart';
import 'package:flutter_hbb/desktop/pages/file_manager_page.dart';

const _antrasit = Color(0xFF1C1C1E);
const _altin = Color(0xFF9C7A2B);
const _altinAcik = Color(0xFFD9B865);

bool _acik = false;

Future<void> camlicaDosyaAktarimi({
  required String id,
  required String loginMethod,
  String? connToken,
}) async {
  final ctx = globalKey.currentContext;
  if (ctx == null || _acik) return;
  _acik = true;
  BuildContext? panel;
  camlicaDosyaPaneliKapat = () {
    if (panel != null && panel!.mounted) Navigator.of(panel!).pop();
  };
  try {
    await showGeneralDialog(
      context: ctx,
      barrierDismissible: false,
      barrierColor: Colors.black54,
      barrierLabel: 'Dosya aktarımı',
      transitionDuration: const Duration(milliseconds: 160),
      transitionBuilder: (context, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: 0.97, end: 1.0)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
            child: child),
      ),
      pageBuilder: (context, _, __) {
        panel = context;
        return _DosyaPaneli(
            id: id, loginMethod: loginMethod, connToken: connToken);
      },
    );
  } finally {
    _acik = false;
    camlicaDosyaPaneliKapat = null;
  }
}

class _DosyaPaneli extends StatelessWidget {
  final String id;
  final String loginMethod;
  final String? connToken;
  const _DosyaPaneli(
      {required this.id, required this.loginMethod, this.connToken});

  @override
  Widget build(BuildContext context) {
    final boyut = MediaQuery.of(context).size;
    return Center(
      child: Container(
        width: (boyut.width * 0.92).clamp(600.0, 1500.0),
        height: (boyut.height * 0.88).clamp(400.0, 1000.0),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [
            BoxShadow(
                color: Colors.black38, blurRadius: 30, offset: Offset(0, 10))
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Material(
            color: Colors.white,
            child: Column(children: [
              _baslik(context),
              Container(height: 2, color: _altin),
              _yonler(),
              const Divider(height: 1),
              Expanded(
                child: Theme(
                  data: MyTheme.lightTheme,
                  child: FileManagerPage(
                    id: id,
                    password: null,
                    isSharedPassword: null,
                    loginMethod: loginMethod,
                    connToken: connToken,
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _baslik(BuildContext context) => Container(
        height: 52,
        color: _antrasit,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: _altin.withOpacity(0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.folder_copy_rounded,
                size: 17, color: _altinAcik),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Dosya aktarımı',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
                SizedBox(height: 2),
                Text('Dosyayı seçip ok düğmesine basın ya da sürükleyip bırakın',
                    style: TextStyle(color: Colors.white60, fontSize: 11.5)),
              ],
            ),
          ),
          Tooltip(
            message: 'Kapat',
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.close_rounded, color: Colors.white70),
              ),
            ),
          ),
        ]),
      );

  Widget _yonler() => Container(
        color: const Color(0xFFFAF7F0),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          Expanded(child: _etiket(Icons.computer_rounded, 'Bu bilgisayar')),
          Expanded(
              child: _etiket(Icons.support_agent_rounded,
                  'Müşteri bilgisayarı  ·  $id')),
        ]),
      );

  Widget _etiket(IconData ikon, String yazi) => Row(children: [
        Icon(ikon, size: 16, color: _altin),
        const SizedBox(width: 8),
        Flexible(
          child: Text(yazi,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF3A3A3C))),
        ),
      ]);
}
