import 'package:flutter/material.dart';

import 'strings.dart';
import 'util.dart';

InputDecoration deco(String label) => InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    );

Future<T?> showSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  );
}

Future<DateTime?> pickDate(BuildContext context, DateTime initial) {
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2020),
    lastDate: DateTime(2100),
  );
}

Future<bool> confirmDelete(BuildContext context) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(tr('confirm_delete')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('delete'))),
      ],
    ),
  );
  return r ?? false;
}

Future<int?> askAmount(BuildContext context, String title, int current) {
  final c = TextEditingController(text: current > 0 ? plainAmount(current) : '');
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: deco(tr('amount')),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
        TextButton(
          onPressed: () {
            final v = parsePaise(c.text);
            if (v != null) Navigator.pop(ctx, v);
          },
          child: Text(tr('save')),
        ),
      ],
    ),
  );
}

Future<int?> askBudget(BuildContext context, String cat, int salary, int current) {
  final c = TextEditingController(text: current > 0 ? plainAmount(current) : '');
  var pct = false;
  return showDialog<int>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(tr(cat)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: deco(tr('amount_or_percent')),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(label: const Text('₹'), selected: !pct, onSelected: (_) => setState(() => pct = false)),
                ChoiceChip(label: const Text('%'), selected: pct, onSelected: (_) => setState(() => pct = true)),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
          TextButton(
            onPressed: () {
              final v = double.tryParse(c.text.trim().replaceAll(',', ''));
              if (v == null) return;
              final paise = pct ? (salary * v / 100).round() : (v * 100).round();
              Navigator.pop(ctx, paise);
            },
            child: Text(tr('save')),
          ),
        ],
      ),
    ),
  );
}

Future<String?> askText(BuildContext context, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(controller: c, autofocus: true, decoration: deco(tr('category_name'))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('cancel'))),
        TextButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(tr('save'))),
      ],
    ),
  );
}

void snack(BuildContext context, String msg) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
}

class MonthBar extends StatelessWidget {
  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  const MonthBar({super.key, required this.month, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(onPressed: () => onChanged(addMonths(month, -1)), icon: const Icon(Icons.chevron_left)),
        Text(monthLabel(monthKey(month)), style: Theme.of(context).textTheme.titleMedium),
        IconButton(onPressed: () => onChanged(addMonths(month, 1)), icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Color? color;

  const SectionTitle(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class FormButtons extends StatelessWidget {
  final VoidCallback onSave;

  const FormButtons({super.key, required this.onSave});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(tr('cancel'))),
          const SizedBox(width: 8),
          FilledButton(onPressed: onSave, child: Text(tr('save'))),
        ],
      ),
    );
  }
}
