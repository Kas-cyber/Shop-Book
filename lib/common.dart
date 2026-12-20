import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'models.dart';

class Palette {
  static const teal = Color(0xFF00897B);
  static const tealDark = Color(0xFF00695C);
  static const tealTint = Color(0xFFE0F2F1);
  static const orange = Color(0xFFEF6C00);
  static const orangeTint = Color(0xFFFFF3E0);
  static const blue = Color(0xFF1565C0);
  static const blueTint = Color(0xFFE3F2FD);
  static const red = Color(0xFFC62828);
  static const redTint = Color(0xFFFFEBEE);
  static const purple = Color(0xFF6A1B9A);
  static const purpleTint = Color(0xFFF3E5F5);
  static const green = Color(0xFF2E7D32);
  static const greenTint = Color(0xFFE8F5E9);
}

Color statusColor(String status) => switch (status) {
      'Received' => Palette.blue,
      'Repairing' => Palette.orange,
      'Ready' => Palette.green,
      _ => Colors.grey,
    };

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: Palette.teal),
      scaffoldBackgroundColor: const Color(0xFFF4F9F8),
      appBarTheme: const AppBarTheme(
        backgroundColor: Palette.tealDark,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: Palette.orange,
        foregroundColor: Colors.white,
      ),
      navigationBarTheme:
          const NavigationBarThemeData(indicatorColor: Palette.tealTint),
    );

const numberKeys = TextInputType.numberWithOptions(decimal: true);

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

/// A simple pop-up form. Returns the typed values, or null if cancelled.
Future<List<String>?> askFields(
  BuildContext context,
  String title,
  List<String> labels, {
  List<String>? initial,
  List<TextInputType?>? types,
}) {
  final values = List.generate(labels.length, (i) => initial?[i] ?? '');
  return showDialog<List<String>>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < labels.length; i++)
              TextFormField(
                initialValue: values[i],
                keyboardType: types?[i],
                decoration: InputDecoration(labelText: labels[i]),
                onChanged: (v) => values[i] = v,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, values),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

/// A coloured summary tile such as "Sales K50.00".
class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.label,
    required this.amount,
    required this.icon,
    required this.color,
    required this.tint,
    this.note,
  });

  final String label;
  final int amount;
  final IconData icon;
  final Color color;
  final Color tint;
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(4),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: color,
                child: Icon(icon, size: 16, color: Colors.white),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text(label)),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(amount),
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(note!, style: const TextStyle(fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

/// Zambian numbers: 0971234567 and +260971234567 both become 260971234567.
String waNumber(String phone) {
  var d = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.startsWith('0')) {
    d = '260${d.substring(1)}';
  } else if (d.length == 9) {
    d = '260$d';
  }
  return d;
}

Future<void> openWhatsApp(
    BuildContext context, String phone, String message) {
  final number = waNumber(phone);
  final base = number.isEmpty ? 'https://wa.me/' : 'https://wa.me/$number';
  return _open(context, Uri.parse('$base?text=${Uri.encodeComponent(message)}'));
}

Future<void> openSms(BuildContext context, String phone, String message) {
  return _open(context,
      Uri.parse('sms:${phone.trim()}?body=${Uri.encodeComponent(message)}'));
}

Future<void> _open(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) toast(context, 'Could not open the app');
  } catch (_) {
    if (context.mounted) toast(context, 'Could not open the app');
  }
}

/// The Shop Book logo, drawn in code so it needs no image file and stays
/// sharp at any size. Same artwork as assets/icon/logo.svg.
class ShopLogo extends StatelessWidget {
  const ShopLogo({super.key, this.size = 64, this.rounded = true});
  final double size;

  /// false draws the phone and coin only, for use on a coloured background.
  final bool rounded;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _LogoPainter(rounded)),
      );
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.rounded);
  final bool rounded;

  void _bar(Canvas c, double x, double y, double w, double h, double r,
      Color color) {
    c.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
      Paint()..color = color,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 1024);

    const full = Rect.fromLTWH(0, 0, 1024, 1024);
    if (rounded) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(full, const Radius.circular(224)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF00897B), Color(0xFF004D40)],
          ).createShader(full),
      );
    }

    // Phone body and screen.
    _bar(canvas, 312, 170, 400, 684, 70, const Color(0xFFFFFFFF));
    _bar(canvas, 342, 240, 340, 520, 34, const Color(0xFFE0F2F1));
    _bar(canvas, 472, 198, 80, 14, 7, const Color(0xFFB2DFDB));
    _bar(canvas, 452, 802, 120, 12, 6, const Color(0xFFB2DFDB));

    // Ledger lines.
    for (final y in [300.0, 360.0, 420.0]) {
      _bar(canvas, 372, y, 150, 24, 12, const Color(0xFF00897B));
      _bar(canvas, 582, y, 70, 24, 12, const Color(0xFF80CBC4));
    }

    // Growing bars.
    _bar(canvas, 372, 660, 40, 70, 10, const Color(0xFF80CBC4));
    _bar(canvas, 426, 610, 40, 120, 10, const Color(0xFF4DB6AC));
    _bar(canvas, 480, 550, 40, 180, 10, const Color(0xFF00897B));

    // Kwacha coin with a soft shadow.
    canvas.drawCircle(
      const Offset(700, 738),
      150,
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawCircle(
        const Offset(700, 720), 150, Paint()..color = const Color(0xFFEF6C00));
    canvas.drawCircle(
      const Offset(700, 720),
      132,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..color = const Color(0xFFFFFFFF),
    );
    final k = TextPainter(
      text: const TextSpan(
        text: 'K',
        style: TextStyle(
          color: Color(0xFFFFFFFF),
          fontSize: 190,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    k.paint(canvas, Offset(700 - k.width / 2, 720 - k.height / 2));

    canvas.restore();
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.rounded != rounded;
}

/// iPad share sheets must know where to pop up from. Harmless on phones.
Rect? shareOrigin(BuildContext context) {
  final box = context.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return null;
  return box.localToGlobal(Offset.zero) & box.size;
}
