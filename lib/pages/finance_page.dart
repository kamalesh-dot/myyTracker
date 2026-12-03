import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../strings.dart';
import '../util.dart';
import '../widgets.dart';

class FinancePage extends StatefulWidget {
  const FinancePage({super.key});

  @override
  State<FinancePage> createState() => _FinancePageState();
}

class _FinancePageState extends State<FinancePage> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month, 1);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final key = monthKey(_month);
        final list = store.entries.where((e) => monthKey(e.date) == key).toList()
          ..sort((a, b) {
            final c = b.date.compareTo(a.date);
            return c != 0 ? c : b.id.compareTo(a.id);
          });
        final inc = store.totalFor(key, true);
        final exp = store.totalFor(key, false);
        final bal = inc - exp;

        return Scaffold(
          body: Column(
            children: [
              MonthBar(month: _month, onChanged: (m) => setState(() => _month = m)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _stat(context, tr('income'), money(inc), Colors.green),
                        _stat(context, tr('expense'), money(exp), Colors.red),
                        _stat(context, tr('balance'), money(bal), bal < 0 ? Colors.red : null),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: list.isEmpty
                    ? Center(child: Text(tr('no_entries')))
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 90),
                        itemCount: list.length,
                        itemBuilder: (context, i) {
                          final e = list[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: e.income ? Colors.green.shade100 : Colors.red.shade100,
                              child: Icon(
                                e.income ? Icons.arrow_downward : Icons.arrow_upward,
                                color: e.income ? Colors.green : Colors.red,
                              ),
                            ),
                            title: Text(tr(e.category)),
                            subtitle: Text(e.note.isEmpty ? fmtDate(e.date) : '${fmtDate(e.date)}  ·  ${e.note}'),
                            trailing: Text(
                              '${e.income ? '+' : '-'}${money(e.paise)}',
                              style: TextStyle(color: e.income ? Colors.green : Colors.red, fontWeight: FontWeight.bold),
                            ),
                            onTap: () => showSheet<void>(context, EntryForm(entry: e)),
                            onLongPress: () async {
                              if (await confirmDelete(context)) store.deleteEntry(e.id);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => showSheet<void>(context, const EntryForm()),
            icon: const Icon(Icons.add),
            label: Text(tr('add')),
          ),
        );
      },
    );
  }

  Widget _stat(BuildContext context, String label, String value, Color? color) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class EntryForm extends StatefulWidget {
  final FinEntry? entry;

  const EntryForm({super.key, this.entry});

  @override
  State<EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<EntryForm> {
  late final TextEditingController _amount;
  late final TextEditingController _note;
  bool _income = false;
  late String _cat;
  late DateTime _date;
  String? _error;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _amount = TextEditingController(text: e == null ? '' : plainAmount(e.paise));
    _note = TextEditingController(text: e?.note ?? '');
    _income = e?.income ?? false;
    _date = e?.date ?? dateOnly(DateTime.now());
    final cats = store.categories;
    if (e != null) {
      _cat = e.category;
    } else {
      _cat = cats.contains('cat_food') ? 'cat_food' : cats.first;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final p = parsePaise(_amount.text);
    if (p == null || p <= 0) {
      setState(() => _error = tr('enter_amount'));
      return;
    }
    final e = widget.entry;
    if (e == null) {
      store.addEntry(FinEntry(
        id: store.newId(),
        income: _income,
        paise: p,
        category: _cat,
        date: _date,
        note: _note.text.trim(),
      ));
    } else {
      e.income = _income;
      e.paise = p;
      e.category = _cat;
      e.date = _date;
      e.note = _note.text.trim();
      store.updateEntry(e);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cats = List<String>.of(store.categories);
    if (!cats.contains(_cat)) cats.add(_cat);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.entry == null ? tr('new_entry') : tr('edit'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        SegmentedButton<bool>(
          segments: [
            ButtonSegment<bool>(value: false, label: Text(tr('expense'))),
            ButtonSegment<bool>(value: true, label: Text(tr('income'))),
          ],
          selected: {_income},
          onSelectionChanged: (s) => setState(() => _income = s.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: deco(tr('amount')).copyWith(errorText: _error, prefixText: '₹ '),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _cat,
          decoration: deco(tr('category')),
          items: cats.map((c) => DropdownMenuItem<String>(value: c, child: Text(tr(c)))).toList(),
          onChanged: (v) => setState(() => _cat = v ?? _cat),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await pickDate(context, _date);
            if (d != null) setState(() => _date = d);
          },
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text(fmtDate(_date)),
        ),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: deco(tr('note'))),
        if (widget.entry != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                if (await confirmDelete(context)) {
                  store.deleteEntry(widget.entry!.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.delete, color: Colors.red),
              label: Text(tr('delete'), style: const TextStyle(color: Colors.red)),
            ),
          ),
        FormButtons(onSave: _save),
      ],
    );
  }
}
