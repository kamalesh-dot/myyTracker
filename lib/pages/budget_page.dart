import 'package:flutter/material.dart';

import '../store.dart';
import '../strings.dart';
import '../util.dart';
import '../widgets.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final key = monthKey(_month);
        final b = store.budget(key);
        final unassigned = b.salary - b.assigned;
        final over = unassigned < 0;
        final theme = Theme.of(context);

        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            MonthBar(month: _month, onChanged: (m) => setState(() => _month = m)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Card(
                child: InkWell(
                  onTap: () async {
                    final v = await askAmount(context, tr('set_salary'), b.salary);
                    if (v != null) store.setSalary(key, v);
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(tr('salary'), style: theme.textTheme.titleMedium),
                            Text(money(b.salary), style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(tr('assigned')),
                            Text(money(b.assigned)),
                          ],
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(tr('unassigned')),
                            Text(money(unassigned), style: TextStyle(color: over ? Colors.red : Colors.green, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        if (over)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(tr('over_salary'), style: const TextStyle(color: Colors.red)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        final ok = store.copyPrevious(key);
                        if (!ok) snack(context, tr('nothing_to_copy'));
                      },
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(tr('copy_last')),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final n = await askText(context, tr('add_category'));
                        if (n != null) store.addCategory(n);
                      },
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(tr('add_category')),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            for (final cat in store.categories.where((c) => c != 'cat_salary')) _catTile(context, key, cat, b.salary, b.alloc[cat] ?? 0),
          ],
        );
      },
    );
  }

  Widget _catTile(BuildContext context, String key, String cat, int salary, int alloc) {
    final spent = store.spent(key, cat);
    final left = alloc - spent;
    final ratio = alloc <= 0 ? (spent > 0 ? 1.0 : 0.0) : (spent / alloc).clamp(0.0, 1.0).toDouble();
    Color color = Colors.green;
    if (alloc > 0 && spent >= alloc) {
      color = Colors.red;
    } else if (alloc > 0 && spent * 100 >= alloc * 90) {
      color = Colors.orange;
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Card(
        child: InkWell(
          onTap: () async {
            final v = await askBudget(context, cat, salary, alloc);
            if (v != null) store.setAlloc(key, cat, v);
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(tr(cat), style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
                    Text('${tr('budgeted')}: ${money(alloc)}'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: ratio, color: color, minHeight: 8, borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${tr('spent')}: ${money(spent)}'),
                    Text('${tr('remaining')}: ${money(left)}', style: TextStyle(color: left < 0 ? Colors.red : null, fontWeight: FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
