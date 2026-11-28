import 'package:material_ui/material_ui.dart';

/// عنصر اختيار يحمل نصًا عربيًا قد يطول عند تكبير الخط.
class LabeledOption<T> {
  const LabeledOption(this.value, this.label);

  final T value;
  final String label;
}

/// قائمة منسدلة بتسمية خارج الحقل حتى لا تُقصّ، وبعرض كامل مع قصّ آمن للنص.
class LabeledDropdown<T> extends StatelessWidget {
  const LabeledDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final T? value;
  final List<LabeledOption<T>> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          DropdownButtonFormField<T>(
            initialValue: value,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
            items: options
                .map(
                  (o) => DropdownMenuItem<T>(
                    value: o.value,
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            o.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
