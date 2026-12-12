import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../shared/texts.dart';
import '../../bouquet/domain/bouquet.dart';
import '../../bouquet/presentation/flower_thumb.dart';
import '../domain/flower_class.dart';

/// The table seen from above, with the flowers of this class in the middle and the seats around it.
class RoundTable extends StatelessWidget {
  const RoundTable({super.key, required this.session, this.onPick, this.waitingFor});

  final ClassSession session;

  /// Null makes the table a picture.
  final ValueChanged<int>? onPick;

  /// The seat that is being asked for right now.
  final int? waitingFor;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.min(box.maxWidth, box.maxHeight);
      final seat = (side * .17).clamp(10.0, 52.0);
      final ring = side / 2 - seat / 2;
      return Center(
        child: SizedBox.square(
          dimension: side,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.square(
                dimension: side - seat * 1.75,
                child: const CustomPaint(painter: _TablePainter()),
              ),
              ..._flowers(side - seat * 1.75),
              for (final (i, s) in session.seats.indexed)
                Transform.translate(
                  offset: Offset.fromDirection(-math.pi / 2 + i * 2 * math.pi / session.seats.length, ring),
                  child: _SeatMark(
                    seat: s,
                    size: seat,
                    asking: waitingFor == s.number,
                    onTap: onPick == null || s.state != SeatState.free ? null : () => onPick!(s.number),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  /// What lies on the table: a loose bunch, a low line, or a wreath.
  List<Widget> _flowers(double table) {
    final List<(StemKind, Offset, double)> spots = switch (session.item) {
      'class:wreath' => [
        for (var i = 0; i < 12; i++)
          (
            const [StemKind.chamomile, StemKind.eucalyptus, StemKind.anemone, StemKind.eucalyptus][i % 4],
            Offset.fromDirection(i * math.pi / 6, .27),
            i.isEven ? .19 : .2,
          ),
      ],
      'class:table' => const [
        (StemKind.eucalyptus, Offset(-.29, .02), .26),
        (StemKind.anemone, Offset(-.17, -.03), .24),
        (StemKind.lavender, Offset(0, -.1), .24),
        (StemKind.peony, Offset(.02, .03), .28),
        (StemKind.anemone, Offset(.19, .0), .22),
        (StemKind.eucalyptus, Offset(.3, .03), .24),
      ],
      _ => const [
        (StemKind.eucalyptus, Offset(-.18, -.14), .28),
        (StemKind.tulip, Offset(.17, -.15), .26),
        (StemKind.peony, Offset(-.07, -.02), .32),
        (StemKind.chamomile, Offset(.16, .06), .24),
        (StemKind.tulip, Offset(-.2, .13), .24),
        (StemKind.anemone, Offset(.02, .18), .24),
      ],
    };
    return [
      for (final (kind, at, size) in spots)
        Transform.translate(
          offset: at * table,
          child: ExcludeSemantics(child: FlowerThumb(kind, size: size * table)),
        ),
    ];
  }
}

class _SeatMark extends StatelessWidget {
  const _SeatMark({required this.seat, required this.size, required this.asking, required this.onTap});
  final Seat seat;
  final double size;
  final bool asking;
  final VoidCallback? onTap;

  static const _guestColors = [Color(0xFF6C5CA8), Color(0xFF9A6A1F), Color(0xFF2F7A68), Color(0xFF9C4666)];

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final small = size < 24;
    final own = seat.state == SeatState.mine || seat.state == SeatState.booked;
    final (fill, edge) = switch (seat.state) {
      SeatState.free => (Colors.transparent, asking ? Palette.berryLight : Palette.leafLight),
      SeatState.taken => (_guestColors[seat.number % _guestColors.length], Colors.transparent),
      SeatState.held => (Palette.stageRaised, Palette.honeyLight),
      SeatState.mine || SeatState.booked => (Palette.berry, Palette.berryLight),
    };
    final label = switch (seat.state) {
      SeatState.free => t.seatFree(seat.number),
      SeatState.taken => t.seatTaken(seat.number, seat.guest ?? ''),
      SeatState.held => t.seatHeld(seat.number),
      SeatState.mine || SeatState.booked => t.seatMine(seat.number),
    };
    final content = small
        ? null
        : switch (seat.state) {
            SeatState.taken => Text(
              (seat.guest ?? '').characters.take(1).toString(),
              style: Type.ui(size * .38, weight: 600, color: Colors.white),
            ),
            SeatState.held => Icon(Icons.hourglass_bottom, size: size * .42, color: Palette.honeyLight),
            SeatState.mine || SeatState.booked => Icon(Icons.local_florist, size: size * .54, color: Colors.white),
            SeatState.free => Text(
              '${seat.number}',
              style: Type.ui(size * .38, weight: 600, color: Palette.onStage, digits: true),
            ),
          };
    final mark = AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutBack,
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: edge, width: small ? 1.5 : (own ? 3 : 2)),
      ),
      child: content,
    );
    if (small) return mark;
    return Semantics(
      button: seat.state == SeatState.free,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Tooltip(
          message: label,
          excludeFromSemantics: true,
          // At least 48 logical pixels to hit, whatever the size of the drawing.
          child: SizedBox.square(
            dimension: math.max(size, 48),
            child: Center(child: mark),
          ),
        ),
      ),
    );
  }
}

/// Oiled wood in the light of the stage.
class _TablePainter extends CustomPainter {
  const _TablePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final c = size.center(Offset.zero);
    canvas
      ..drawCircle(
        c + Offset(0, r * .05),
        r * 1.02,
        Paint()
          ..color = const Color(0x99000000)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07),
      )
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)))
      ..drawCircle(
        c,
        r,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-.35, -.4),
            radius: 1.15,
            colors: [Color(0xFF9A7350), Color(0xFF6B4A31), Color(0xFF42301F)],
            stops: [0, .6, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    // Planks with a little grain. Fixed numbers, so the table never flickers.
    const planks = 5;
    for (var i = 1; i < planks; i++) {
      final y = c.dy - r + 2 * r * i / planks;
      canvas.drawLine(
        Offset(c.dx - r, y),
        Offset(c.dx + r, y),
        Paint()
          ..color = const Color(0x40231509)
          ..strokeWidth = r * .012,
      );
    }
    final grain = Paint()
      ..color = const Color(0x1AFFE2BD)
      ..strokeWidth = r * .006
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 26; i++) {
      final y = c.dy - r + 2 * r * ((i * .618 + .07) % 1);
      final x = c.dx - r + 2 * r * ((i * .377 + .19) % 1);
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..relativeQuadraticBezierTo(r * .18, r * .012 * (i.isEven ? 1 : -1), r * (.3 + (i % 4) * .07), 0),
        grain,
      );
    }
    canvas
      ..restore()
      ..drawCircle(
        c,
        r - r * .012,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .024
          ..color = const Color(0x33FFE2BD),
      );
  }

  @override
  bool shouldRepaint(_TablePainter old) => false;
}
