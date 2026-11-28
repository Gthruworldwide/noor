/// شاشة تشخيص مخفية: تُفتح فقط من «عن التطبيق» بعد تفعيل وضع المطوّر.
/// تعرض آخر ٢٠ خطأً محليًا بنوع الاستثناء ورمز HTTP واسم المضيف فقط.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/request_diagnostics.dart';

class RequestDiagnosticsScreen extends StatefulWidget {
  const RequestDiagnosticsScreen({super.key});

  @override
  State<RequestDiagnosticsScreen> createState() =>
      _RequestDiagnosticsScreenState();
}

class _RequestDiagnosticsScreenState extends State<RequestDiagnosticsScreen> {
  Future<List<RequestDiagnostic>> _entries = RequestDiagnostics.recent();

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() => _entries = RequestDiagnostics.recent());
  }

  Future<void> _clear() async {
    await RequestDiagnostics.clear();
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تشخيص الشبكة'),
        actions: [
          SizedBox(
            width: 48,
            height: 48,
            child: IconButton(
              tooltip: 'مسح السجل',
              icon: const Icon(Icons.delete_outline),
              onPressed: _clear,
            ),
          ),
        ],
      ),
      body: FutureBuilder<List<RequestDiagnostic>>(
        future: _entries,
        builder: (context, snapshot) {
          final items = snapshot.data ?? const <RequestDiagnostic>[];
          if (items.isEmpty) {
            return const Center(child: Text('لا توجد أخطاء مسجلة بعد.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            separatorBuilder: (_, index) => const Divider(height: 1),
            itemBuilder: (context, index) => Semantics(
              label: items[index].display,
              child: ListTile(
                minLeadingWidth: 24,
                leading: const Icon(Icons.error_outline),
                title: Text(
                  items[index].display,
                  style: const TextStyle(fontSize: 13),
                ),
                subtitle: const Text('أحدث الأخطاء أولًا'),
                onTap: _refresh,
              ),
            ),
          );
        },
      ),
    );
  }
}
