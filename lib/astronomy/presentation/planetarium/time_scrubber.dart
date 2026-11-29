/// شريط التقديم الزمني التفاعلي (± ٢٤ ساعة) مع زر "الآن".
library;

import 'package:material_ui/material_ui.dart';

import '../design/sky_design.dart';
import '../design/sky_numbers.dart';

/// نتيجة تحريك الشريط.
typedef TimeScrubberChanged = void Function(DateTime atLocal);

/// شريط زمني سلس يتيح تحريك الوقت إلى الأمام أو الخلف.
class TimeScrubber extends StatefulWidget {
  const TimeScrubber({
    super.key,
    required this.baseTime,
    required this.shownTime,
    required this.onChanged,
    required this.nowLabel,
    this.maxOffsetMinutes = 24 * 60,
    this.enabled = true,
  });

  /// الوقت المرجعي (أساس التحريك).
  final DateTime baseTime;

  /// الوقت المُظهر حاليًا.
  final DateTime shownTime;
  final TimeScrubberChanged onChanged;

  /// نص زر العودة إلى الوقت الحالي.
  final String nowLabel;

  /// أقصى إزاحة بالدقائق لكل اتجاه.
  final int maxOffsetMinutes;
  final bool enabled;

  @override
  State<TimeScrubber> createState() => _TimeScrubberState();
}

class _TimeScrubberState extends State<TimeScrubber> {
  late double _value;

  int get _offsetMinutes =>
      widget.shownTime.difference(widget.baseTime).inMinutes;

  @override
  void initState() {
    super.initState();
    _value = _offsetMinutes.toDouble();
  }

  @override
  void didUpdateWidget(covariant TimeScrubber old) {
    super.didUpdateWidget(old);
    if (widget.shownTime != old.shownTime || widget.baseTime != old.baseTime) {
      _value = _offsetMinutes.toDouble();
    }
  }

  void _onChanged(double value) {
    widget.onChanged(widget.baseTime.add(Duration(minutes: value.round())));
  }

  void _resetNow() {
    widget.onChanged(DateTime.now());
  }

  String _label(DateTime time) {
    final date = SkyNumerals.digits(
      '${time.year}/${time.month.toString().padLeft(2, '0')}/${time.day.toString().padLeft(2, '0')}',
    );
    final t = SkyNumerals.digits(TimeOfDay.fromDateTime(time).format(context));
    return '$date — $t';
  }

  @override
  Widget build(BuildContext context) {
    final offset = _offsetMinutes.clamp(
      -widget.maxOffsetMinutes,
      widget.maxOffsetMinutes,
    );
    final canScrub = widget.enabled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Slider(
                value: _value.clamp(
                  -widget.maxOffsetMinutes.toDouble(),
                  widget.maxOffsetMinutes.toDouble(),
                ),
                min: -widget.maxOffsetMinutes.toDouble(),
                max: widget.maxOffsetMinutes.toDouble(),
                divisions: 48,
                label: '${SkyNumerals.format(offset)} دقيقة',
                onChanged: canScrub ? _onChanged : null,
                activeColor: const Color(0xFFE3B55A),
                inactiveColor: const Color(0xFF2A3D66),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: skyTouchTarget,
              child: FilledButton.icon(
                onPressed: canScrub ? _resetNow : null,
                icon: const Icon(Icons.my_location_outlined, size: 18),
                label: Text(widget.nowLabel),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _label(widget.shownTime),
          style: const TextStyle(
            color: Color(0xFFA9C7E8),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.center,
        ),
        if (!canScrub)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'تحريك الوقت غير متاح في هذا العرض.',
              style: TextStyle(color: Color(0xFFA9C7E8), fontSize: 11),
            ),
          ),
      ],
    );
  }
}
