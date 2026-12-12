import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/bouquet.dart';
import 'flower_engine/scene.dart';
import 'flower_engine/scene_painter.dart';
import 'flower_looks.dart';

/// Lets the tray tell the stage where a tapped stem starts its flight.
class StageLink {
  Offset? from;
}

/// The vase with the living bouquet. Shows whatever [stems] and [mood] say; knows nothing of payments.
class BouquetStage extends StatefulWidget {
  const BouquetStage({
    super.key,
    required this.stems,
    this.mood = BouquetMood.calm,
    this.wrap = WrapPaper.kraft,
    this.ribbon = Ribbon.raspberry,
    this.mouthY = .7,
    this.settled = false,
    this.link,
    this.onDrop,
    this.onTakeOut,
    this.semanticLabel,
  });

  final List<Stem> stems;
  final BouquetMood mood;
  final WrapPaper wrap;
  final Ribbon ribbon;
  final double mouthY;

  /// Start with open flowers instead of growing them.
  final bool settled;
  final StageLink? link;
  final ValueChanged<StemKind>? onDrop;

  /// The customer pulled a stem out.
  final ValueChanged<int>? onTakeOut;
  final String? semanticLabel;

  @override
  State<BouquetStage> createState() => _BouquetStageState();
}

class _BouquetStageState extends State<BouquetStage> with SingleTickerProviderStateMixin {
  final _scene = BouquetScene();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;
  Offset? _dropAt;
  int? _held;
  Offset _heldTravel = Offset.zero;
  bool _hovering = false;

  Size get _size => (context.findRenderObject() as RenderBox?)?.size ?? Size.zero;
  Offset _toScene(Offset local) => BouquetPainter.toScene(local, _size, _scene.zoom, mouthY: widget.mouthY);

  @override
  void initState() {
    super.initState();
    _scene
      ..sync([for (final s in widget.stems) specOf(s)])
      ..setMood(widget.mood);
    if (widget.settled) _scene.settle();
    _ticker.start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scene.still = MediaQuery.disableAnimationsOf(context);
    if (_scene.still) _scene.settle();
  }

  @override
  void didUpdateWidget(BouquetStage old) {
    super.didUpdateWidget(old);
    if (!identical(old.stems, widget.stems)) {
      final from = _dropAt ?? _fromTray();
      _scene.sync([for (final s in widget.stems) specOf(s)], dropAt: from);
      _dropAt = null;
      if (_scene.still) _scene.settle();
    }
    _scene.setMood(widget.mood);
    _wake();
  }

  Offset? _fromTray() {
    final at = widget.link?.from;
    widget.link?.from = null;
    final box = context.findRenderObject() as RenderBox?;
    return at == null || box == null ? null : _toScene(box.globalToLocal(at));
  }

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _onTick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    _scene.tick(dt);
    if (!_scene.busy) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    super.dispose();
  }

  void _grab(DragStartDetails d) {
    final body = widget.onTakeOut == null ? null : _scene.at(_toScene(d.localPosition));
    _held = body?.spec.id;
    _heldTravel = Offset.zero;
  }

  void _move(DragUpdateDetails d) {
    final p = _toScene(d.localPosition);
    _scene.poke(p, .35);
    if (_held == null) return;
    _heldTravel += d.delta;
    for (final b in _scene.stems) {
      if (b.spec.id == _held) {
        b
          ..pos = p
          ..vel = Offset.zero;
      }
    }
    _wake();
  }

  void _let(DragEndDetails _) {
    final id = _held;
    _held = null;
    // Up or well to the side means "out"; otherwise the stem springs back into place.
    if (id != null && (_heldTravel.dy < -70 || _heldTravel.dx.abs() > 110)) widget.onTakeOut!(id);
  }

  @override
  Widget build(BuildContext context) {
    final painter = BouquetPainter(
      _scene,
      flowerSprites,
      style: styleOf(widget.wrap, widget.ribbon),
      mouthY: widget.mouthY,
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    final vase = MouseRegion(
      onHover: (e) {
        final w = _size.width;
        if (w > 0) _scene.tilt = ((e.localPosition.dx / w) * 2 - 1).clamp(-1.0, 1.0) * .6;
        _scene.poke(_toScene(e.localPosition), .05);
        _wake();
      },
      onExit: (_) => _scene.tilt = 0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) {
          _scene.poke(_toScene(d.localPosition), .9);
          _wake();
        },
        onPanStart: widget.onTakeOut == null ? null : _grab,
        onPanUpdate: widget.onTakeOut == null ? null : _move,
        onPanEnd: widget.onTakeOut == null ? null : _let,
        child: RepaintBoundary(
          child: CustomPaint(painter: painter, size: Size.infinite, isComplex: true, willChange: true),
        ),
      ),
    );
    return Semantics(label: widget.semanticLabel, image: true, child: widget.onDrop == null ? vase : _target(vase));
  }

  Widget _target(Widget vase) => DragTarget<StemKind>(
    onWillAcceptWithDetails: (_) {
      setState(() => _hovering = true);
      return true;
    },
    onLeave: (_) => setState(() => _hovering = false),
    onAcceptWithDetails: (d) {
      final box = context.findRenderObject()! as RenderBox;
      _dropAt = _toScene(box.globalToLocal(d.offset));
      setState(() => _hovering = false);
      widget.onDrop!(d.data);
    },
    builder: (_, _, _) => AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      foregroundDecoration: BoxDecoration(
        gradient: _hovering
            ? const RadialGradient(center: Alignment(0, .3), radius: .8, colors: [Color(0x22FFE9C4), Color(0x00FFE9C4)])
            : null,
      ),
      child: vase,
    ),
  );
}
