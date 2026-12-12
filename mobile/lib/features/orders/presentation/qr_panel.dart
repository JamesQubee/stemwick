import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:payflow/payflow.dart';
import 'package:qr/qr.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/theme.dart';
import '../../../shared/countdown_text.dart';
import '../../../shared/texts.dart';

/// A code to pay by bank transfer: scan it, or open the pretend bank on this device.
class QrPanel extends StatelessWidget {
  const QrPanel({super.key, required this.action, required this.expiresAt});

  final QrAction action;
  final DateTime? expiresAt;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 232,
            height: 232,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Palette.line),
            ),
            child: Semantics(
              label: 'QR',
              image: true,
              child: CustomPaint(painter: _QrPainter(action.payload)),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (expiresAt != null)
          CountdownText(
            until: expiresAt!,
            say: t.qrLeft,
            textAlign: TextAlign.center,
            style: Type.ui(16, weight: 600, color: Palette.ink, digits: true),
          ),
        const SizedBox(height: 14),
        Text(t.qrPhone, style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: Palette.inkDim)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => unawaited(launchUrl(action.url, mode: LaunchMode.externalApplication)),
          child: Text(t.qrOpen),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: action.payload));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.qrCopied)));
            }
          },
          child: Text(t.qrCopy),
        ),
      ],
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.data)
    : _image = QrImage(QrCode(payload: QrPayload.fromString(data), errorCorrectLevel: QrErrorCorrectLevel.medium));
  final String data;
  final QrImage _image;

  @override
  void paint(Canvas canvas, Size size) {
    final n = _image.moduleCount;
    final m = size.shortestSide / n;
    final ink = Paint()..color = Palette.stage;
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (!_image.isDark(row, col)) continue;
        // A hair of overlap, otherwise light seams show between the modules.
        canvas.drawRect(Rect.fromLTWH(col * m, row * m, m + .4, m + .4), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.data != data;
}
