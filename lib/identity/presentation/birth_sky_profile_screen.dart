/// سماء الميلاد التفصيلية. لا تُفعَّل إلا إذا طلب المستخدم ذلك صراحةً،
/// وكل الحسابات محلية. لا وجود لأي تفسير شخصي أو تنجيمي في هذه الشاشة.
library;

import 'package:material_ui/material_ui.dart';

import '../../astronomy/models/sky_models.dart';
import '../../astronomy/presentation/sky_map.dart';
import '../models/birth_profile.dart';
import '../repositories/identity_repository.dart';
import '../services/birth_sky_service.dart';

class BirthSkyProfileScreen extends StatefulWidget {
  const BirthSkyProfileScreen({
    super.key,
    required this.repository,
    required this.service,
  });

  final IdentityRepository repository;
  final BirthSkyService service;

  @override
  State<BirthSkyProfileScreen> createState() => _BirthSkyProfileScreenState();
}

class _BirthSkyProfileScreenState extends State<BirthSkyProfileScreen> {
  static const List<String> _zones = <String>[
    'Africa/Cairo',
    'Asia/Riyadh',
    'Asia/Dubai',
    'Europe/London',
    'UTC',
  ];

  final TextEditingController _date = TextEditingController();
  final TextEditingController _hour = TextEditingController();
  final TextEditingController _minute = TextEditingController();
  final TextEditingController _city = TextEditingController();
  final TextEditingController _lat = TextEditingController();
  final TextEditingController _lng = TextEditingController();
  BirthTimeCertainty _certainty = BirthTimeCertainty.unknown;
  String _zone = 'Africa/Cairo';
  bool _enabled = false;
  bool _loading = true;
  String? _error;
  BirthSkyCalculation? _calculation;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final identity = await widget.repository.load();
    final profile = identity.birthProfile;
    if (!mounted) return;
    if (profile != null) {
      _enabled = true;
      _date.text =
          '${profile.date.year.toString().padLeft(4, '0')}-'
          '${profile.date.month.toString().padLeft(2, '0')}-'
          '${profile.date.day.toString().padLeft(2, '0')}';
      _hour.text = profile.hour?.toString() ?? '';
      _minute.text = profile.minute?.toString() ?? '';
      _city.text = profile.cityNameAr ?? '';
      _lat.text = profile.latitude?.toString() ?? '';
      _lng.text = profile.longitude?.toString() ?? '';
      _certainty = profile.certainty;
      if (_zones.contains(profile.timeZoneName)) _zone = profile.timeZoneName;
    }
    setState(() => _loading = false);
  }

  BirthProfile? _readProfile() {
    final parts = _date.text.trim().split('-');
    if (parts.length != 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    final lat = double.tryParse(_lat.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lng.text.trim().replaceAll(',', '.'));
    return BirthProfile(
      date: DateTime(year, month, day),
      certainty: _certainty,
      hour: _certainty == BirthTimeCertainty.unknown
          ? null
          : int.tryParse(_hour.text.trim()),
      minute: _certainty == BirthTimeCertainty.unknown
          ? null
          : int.tryParse(_minute.text.trim()),
      timeZoneName: _zone,
      cityNameAr: _city.text.trim().isEmpty ? null : _city.text.trim(),
      latitude: lat,
      longitude: lng,
    );
  }

  Future<void> _save() async {
    final profile = _readProfile();
    if (profile == null) {
      setState(() => _error = 'اكتب التاريخ بصيغة سنة-شهر-يوم.');
      return;
    }
    final errors = BirthProfileValidator().validate(profile);
    if (errors.isNotEmpty) {
      setState(() => _error = errors.join('\n'));
      return;
    }
    final identity = await widget.repository.load();
    await widget.repository.save(identity.copyWith(birthProfile: profile));
    if (!mounted) return;
    setState(() {
      _error = null;
      _calculation = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('حُفظت بيانات الميلاد على هذا الجهاز فقط')),
    );
  }

  Future<void> _clear() async {
    final identity = await widget.repository.load();
    await widget.repository.save(identity.copyWith(clearBirthProfile: true));
    if (!mounted) return;
    setState(() {
      _enabled = false;
      _calculation = null;
      _error = null;
      for (final controller in [_date, _hour, _minute, _city, _lat, _lng]) {
        controller.clear();
      }
      _certainty = BirthTimeCertainty.unknown;
    });
  }

  Future<void> _calculate() async {
    final profile = _readProfile();
    if (profile == null) {
      setState(() => _error = 'اكتب التاريخ بصيغة سنة-شهر-يوم.');
      return;
    }
    setState(() => _error = null);
    try {
      final result = await widget.service.calculate(profile);
      if (!mounted) return;
      setState(() => _calculation = result);
    } on ArgumentError catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('سماء الميلاد — بيانات اختيارية')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
              children: [
                const Text(
                  'هذه الميزة متوقفة افتراضيًا. تُجمَع بيانات الميلاد فقط إن فعّلتها أنت، '
                  'ولا تُرسل إلى أي خادم، ولا تُستخدم لتخصيص الهوية.',
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  key: const ValueKey('enable-birth-sky'),
                  title: const Text('تفعيل حساب سماء الميلاد'),
                  value: _enabled,
                  onChanged: (value) => setState(() => _enabled = value),
                ),
                if (!_enabled)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'لم تُفعّل؛ لا تُجمع ولا تُحفظ أي بيانات ميلاد.',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                if (_enabled) ...[
                  TextField(
                    key: const ValueKey('birth-date'),
                    controller: _date,
                    decoration: const InputDecoration(
                      labelText: 'تاريخ الميلاد (مطلوب لهذه الميزة)',
                      hintText: '2000-01-31',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<BirthTimeCertainty>(
                    initialValue: _certainty,
                    decoration: const InputDecoration(
                      labelText: 'حالة وقت الميلاد',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final value in BirthTimeCertainty.values)
                        DropdownMenuItem(
                          value: value,
                          child: Text(birthTimeCertaintyAr(value)),
                        ),
                    ],
                    onChanged: (value) => setState(
                      () => _certainty = value ?? BirthTimeCertainty.unknown,
                    ),
                  ),
                  if (_certainty != BirthTimeCertainty.unknown) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _hour,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'الساعة',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _minute,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'الدقيقة',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _zone,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'المنطقة الزمنية',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final zone in _zones)
                        DropdownMenuItem(value: zone, child: Text(zone)),
                    ],
                    onChanged: (value) =>
                        setState(() => _zone = value ?? _zone),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _city,
                    decoration: const InputDecoration(
                      labelText: 'المدينة (اختيارية)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _lat,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'خط العرض (اختياري)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _lng,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'خط الطول (اختياري)',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _save,
                    child: const Text('حفظ البيانات محليًا'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    onPressed: _calculate,
                    child: const Text('احسب سماء ذلك اليوم'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _clear,
                    child: const Text('حذف بيانات الميلاد'),
                  ),
                ],
                if (_calculation != null) ...[
                  const Divider(),
                  _calculationCard(_calculation!),
                ],
                const Divider(),
                const Text(
                  'لا أبراج، ولا تحليل شخصية، ولا تنبؤ بالصحة أو الحظ أو المستقبل. '
                  'النتائج مواضع فلكية وطور قمر وأحداث موثّقة فقط.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
    );
  }

  Widget _calculationCard(BirthSkyCalculation calculation) {
    final result = calculation.result;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'دقة الحساب وحدوده',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(calculation.accuracyAr),
                Text(calculation.timeNoteAr),
                for (final note in calculation.limitationsAr)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('• $note'),
                  ),
                const SizedBox(height: 8),
                Text('المصدر: ${calculation.sourceAr}'),
                Text(calculation.disclaimerAr),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'القمر',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  '${result.moon.nameAr} — إضاءة '
                  '${result.moon.illuminationPercent.toStringAsFixed(1)}٪',
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'مواضع الشمس والقمر والكواكب',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final position in result.positions)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${position.nameAr}: مطلع مستقيم '
                      '${position.raHours.toStringAsFixed(2)} ساعة، '
                      'ميل ${position.decDeg.toStringAsFixed(2)}°'
                      '${position.altitudeDeg == null ? '' : '، ارتفاع ${position.altitudeDeg!.toStringAsFixed(1)}°'}',
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (calculation.canDrawChart)
          Card(
            child: SkyMap(
              positions: result.positions,
              titleAr: 'خريطة مواضع ذلك اليوم',
            ),
          ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'أحداث موثّقة في ذلك اليوم',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                if (result.eventsOnDate.isEmpty)
                  const Text('لا توجد أحداث موثّقة في الكتالوج لهذا اليوم.'),
                for (final event in result.eventsOnDate)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${event.nameAr} — ${_eventTimeLabel(event)}\nالمصدر: ${event.sourceName}',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _eventTimeLabel(SkyEvent event) {
    final date =
        '${event.startsAtLocal.year}/${event.startsAtLocal.month.toString().padLeft(2, '0')}/${event.startsAtLocal.day.toString().padLeft(2, '0')}';
    return switch (event.timePrecision) {
      SkyEventTimePrecision.exactLocal =>
        '$date — ${event.startsAtLocal.hour.toString().padLeft(2, '0')}:${event.startsAtLocal.minute.toString().padLeft(2, '0')}',
      SkyEventTimePrecision.sourceNight => 'ليلة $date — دون ساعة',
      SkyEventTimePrecision.sourceDateOnly => '$date — دون ساعة',
    };
  }
}
