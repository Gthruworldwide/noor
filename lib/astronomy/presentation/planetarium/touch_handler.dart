/// معالج الإيماءات للقبة: السحب والتكبير بإصبعين.
library;

import 'package:material_ui/material_ui.dart';

/// نتيجة معالجة الإيماءات لكل إطار.
class DomeGesture {
  const DomeGesture({
    required this.translation,
    required this.scale,
    this.onTapPosition,
  });
  final Offset translation;
  final double scale;
  final Offset? onTapPosition;
}

/// وiget يغلّف لوحة القبة ويُحيل إيماءات اللمس إلى [onGesture].
/// يدعم السحب بإصبع واحد والتكبير بإصبعين (pinch) مع حدود معقولة.
class DomeGestureZone extends StatefulWidget {
  const DomeGestureZone({
    super.key,
    required this.child,
    required this.onGesture,
    this.minScale = 0.6,
    this.maxScale = 3.0,
  });
  final Widget child;
  final void Function(DomeGesture gesture) onGesture;
  final double minScale;
  final double maxScale;

  @override
  State<DomeGestureZone> createState() => _DomeGestureZoneState();
}

class _DomeGestureZoneState extends State<DomeGestureZone> {
  Offset _translation = Offset.zero;
  double _scale = 1.0;
  double _baseScale = 1.0;

  void _onScaleStart(ScaleStartDetails details) {
    _baseScale = _scale;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      // translation is post-scale screen pixels (matches DomeProjection matrix).
      _translation += details.focalPointDelta;
      _scale = (_baseScale * details.scale).clamp(
        widget.minScale,
        widget.maxScale,
      );
    });
    widget.onGesture(DomeGesture(translation: _translation, scale: _scale));
  }

  void _onTapDown(TapDownDetails details) {
    widget.onGesture(
      DomeGesture(
        translation: _translation,
        scale: _scale,
        onTapPosition: details.localPosition,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: _onScaleStart,
      onScaleUpdate: _onScaleUpdate,
      onTapDown: _onTapDown,
      child: widget.child,
    );
  }
}

/// حقل تحويل القبة (النقل، التكبير) يُطبَّق على الرسام.
class DomeTransform {
  const DomeTransform({this.translation = Offset.zero, this.scale = 1.0});
  final Offset translation;
  final double scale;

  DomeTransform copyWith({Offset? translation, double? scale}) {
    return DomeTransform(
      translation: translation ?? this.translation,
      scale: scale ?? this.scale,
    );
  }
}
