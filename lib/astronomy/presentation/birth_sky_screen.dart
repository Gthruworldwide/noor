/// سماء تاريخ الميلاد: مواضع فلكية وطور قمر وأحداث موثّقة في ذلك اليوم فقط.
/// الوقت والمدينة اختياريان، ولا يُنتج هذا الشاشة أي تفسير للشخصية أو الحظ
/// أو الصحة أو المستقبل.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/failures.dart';
import '../../core/theme/noor_theme.dart';
import '../../widgets/common.dart';
import '../data/astronomy_repository.dart';
import '../models/sky_models.dart';
import 'astronomy_ask_screen.dart';
import 'birth_sky_share_card.dart';
import 'design/sky_design.dart';
import 'design/sky_palette.dart';
import 'sky_event_card.dart';
import 'sky_map.dart';

/// سؤال عام عن المعنى الفيزيائي فقط؛ لا يتضمن تاريخ الميلاد أو الإحداثيات.
String _aspectQuestion(String kind) => switch (kind) {
  'conjunction' => 'ما المعنى الفيزيائي للاقتران في خط الطول بين جرمين؟',
  'quadrature' => 'ما المعنى الفيزيائي للتربيع في خط الطول بين جرمين؟',
  'opposition' => 'ما المعنى الفيزيائي للاستقبال في خط الطول بين جرمين؟',
  'greatestElongation' => 'ما المعنى الفيزيائي لأقصى استطالة لكوكب؟',
  _ => 'اشرح المعنى الفيزيائي للأوضاع الهندسية بين الأجرام.',
};

class BirthSkyScreen extends StatefulWidget {
  const BirthSkyScreen({super.key, required this.repository});

  final AstronomyRepository repository;

  @override
  State<BirthSkyScreen> createState() => _BirthSkyScreenState();
}

class _BirthSkyScreenState extends State<BirthSkyScreen> {
  DateTime _date = DateTime(2000, 1, 1);
  TimeOfDay? _time;
  final TextEditingController _city = TextEditingController();
  final TextEditingController _lat = TextEditingController();
  final TextEditingController _lng = TextEditingController();
  BirthSkyResult? _result;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _city.dispose();
    _lat.dispose();
    _lng.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      locale: const Locale('ar'),
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _submit() async {
    final now = DateTime.now();
    if (_date.isAfter(now)) {
      setState(() => _error = 'لا يمكن اختيار تاريخ في المستقبل.');
      return;
    }
    final latText = _lat.text.trim();
    final lngText = _lng.text.trim();
    if (latText.isNotEmpty != lngText.isNotEmpty) {
      setState(
        () => _error = 'أدخل خط العرض وخط الطول معًا، أو اتركهما فارغين.',
      );
      return;
    }
    final latitude = double.tryParse(latText.replaceAll(',', '.'));
    final longitude = double.tryParse(lngText.replaceAll(',', '.'));
    if (latitude != null && (latitude < -90 || latitude > 90)) {
      setState(() => _error = 'خط العرض يجب أن يكون بين -90 و90.');
      return;
    }
    if (longitude != null && (longitude < -180 || longitude > 180)) {
      setState(() => _error = 'خط الطول يجب أن يكون بين -180 و180.');
      return;
    }
    final at = _time == null
        ? DateTime(_date.year, _date.month, _date.day)
        : DateTime(
            _date.year,
            _date.month,
            _date.day,
            _time!.hour,
            _time!.minute,
          );
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.repository.birthSky(
        BirthSkyInput(
          localDate: at,
          latitude: latitude,
          longitude: longitude,
          cityNameAr: _city.text.trim().isEmpty ? null : _city.text.trim(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _loading = false;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e is AppFailure ? e.message : 'تعذّر حساب سماء هذا التاريخ.';
      });
    }
  }

  Widget _formCard(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'حدّد التاريخ (الوقت والمدينة اختياريان)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today_outlined),
              label: Text('التاريخ: ${skyEventDateAr(_date)}'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule_outlined),
              label: Text(
                _time == null
                    ? 'الوقت: غير محدد (اختياري)'
                    : 'الوقت: ${_time!.format(context)}',
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _city,
            textAlign: TextAlign.right,
            decoration: const InputDecoration(
              labelText: 'المدينة (للعرض فقط، اختياري)',
              hintText: 'مثال: القاهرة',
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _lat,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'خط العرض',
                    hintText: '30.0444',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _lng,
                  keyboardType: const TextInputType.numberWithOptions(
                    signed: true,
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'خط الطول',
                    hintText: '31.2357',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'إن لم تُدخل الإحداثيات تُعرض الإحداثيات الاستوائية فقط؛ لا يُخترع موقع.',
            style: TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _loading ? null : _submit,
            icon: const Icon(Icons.visibility_outlined),
            label: Text(_loading ? 'جارٍ الحساب…' : 'اعرض سماء هذا التاريخ'),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: SkyPalette.nightStart,
      appBar: AppBar(
        title: const Text('سماء الميلاد'),
        backgroundColor: SkyPalette.nightStart,
        foregroundColor: NoorColors.sand,
      ),
      body: SkyBackground(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // بعد ظهور النتيجة يظهر التنبيه ثابتًا داخل البطاقة القابلة للمشاركة،
            // فلا يتكرر النص نفسه مرتين في الشاشة.
            if (_result == null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.errorContainer,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  kAstronomyDisclaimer,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
              ),
            const SizedBox(height: 12),
            _formCard(context),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: scheme.error)),
            ],
            if (_result != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'نتائج ${skyEventDateAr(_result!.input.localDate)}'
                        '${_result!.input.cityNameAr == null ? '' : ' — ${_result!.input.cityNameAr}'}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text('المصدر: ${_result!.sourceLabel}'),
                      Text(
                        'وقت الحساب (المحلي): ${_result!.calculatedAtUtc.toLocal()}',
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'طور القمر: ${_result!.moon.nameAr} — '
                        'الإضاءة ${_result!.moon.illuminationPercent.toStringAsFixed(1)}%',
                      ),
                      if (!_result!.input.hasLocation)
                        const Padding(
                          padding: EdgeInsets.only(top: 6),
                          child: Text(
                            'لم يُحدد موقع؛ لذلك لا تُحسب أوقات الطلوع والغروب ولا الارتفاع.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SkyEntrance(order: 1, child: BirthSkyShareCard(result: _result!)),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SkyMap(
                    positions: _result!.positions,
                    titleAr: 'خريطة مواضع الأجرام في هذا التاريخ',
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'مواضع الأجرام',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      for (final position in _result!.positions)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            '${position.nameAr}: '
                            'المطلع ${position.raHours.toStringAsFixed(2)} ساعة · '
                            'الميل ${position.decDeg.toStringAsFixed(2)}°'
                            '${position.altitudeDeg == null ? '' : ' · الارتفاع ${position.altitudeDeg!.toStringAsFixed(1)}°'}',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'الأوضاع الهندسية المحسوبة في هذا اليوم',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'تُعرض الأوضاع التي بلغت زاويتها المطلوبة فعلًا في هذا '
                        'التاريخ ضمن نطاق العرض التعليمي الموثّق، بلا أي تفسير شخصي.',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      if (_result!.aspects.isEmpty)
                        const Text(
                          'لا توجد أوضاع هندسية ضمن نطاق العرض في هذا اليوم.',
                        )
                      else
                        for (final aspect in _result!.aspects)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${aspect.kindAr}: ${aspect.firstAr} و${aspect.secondAr}',
                                ),
                                Text(
                                  'الزاوية المحسوبة ${aspect.measuredDeg.toStringAsFixed(2)}°'
                                  '${aspect.targetDeg >= 0 ? ' — الهدف ${aspect.targetDeg}°' : ''}'
                                  ' — نطاق العرض ${aspect.orbDeg.toStringAsFixed(0)}°',
                                ),
                                Text(
                                  'اللحظة (حسب توقيت الجهاز): '
                                  '${aspect.utc.toLocal()}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: TextButton.icon(
                                    onPressed: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => AstronomyAskScreen(
                                          initialQuestion: _aspectQuestion(
                                            aspect.kindWireId,
                                          ),
                                        ),
                                      ),
                                    ),
                                    icon: const Icon(Icons.menu_book_outlined),
                                    label: const Text('اشرح المعنى الفلكي'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SectionTitle('أحداث موثّقة في هذا اليوم'),
              const SizedBox(height: 10),
              if (_result!.eventsOnDate.isEmpty)
                const EmptyView(
                  'لا توجد أحداث موثّقة في هذا اليوم ضمن البيانات المتاحة.',
                  icon: Icons.event_outlined,
                )
              else
                for (final event in _result!.eventsOnDate)
                  SkyEventCard(event: event),
              const SizedBox(height: 10),
              Text(
                'هذه بيانات رصد وتقويم فقط؛ لا تستنتج منها صفات شخصية أو حظًا أو مستقبلًا.',
                style: TextStyle(color: scheme.primary, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
