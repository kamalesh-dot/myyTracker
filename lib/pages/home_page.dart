import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../strings.dart';
import '../util.dart';
import '../widgets.dart';

IconData _iconFor(String cat) {
  if (cat == 'gas') return Icons.local_fire_department;
  if (cat == 'grocery') return Icons.shopping_basket;
  if (cat == 'toiletries') return Icons.cleaning_services;
  return Icons.inventory_2;
}

Color _colorFor(HomeItem it) {
  final d = it.daysLeft;
  if (d == null) return Colors.grey;
  if (d < 0) return Colors.red;
  if (d <= it.remindBefore) return Colors.orange;
  return Colors.green;
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = List<HomeItem>.of(store.items)
          ..sort((a, b) {
            final x = a.daysLeft;
            final y = b.daysLeft;
            if (x == null && y == null) return a.name.compareTo(b.name);
            if (x == null) return 1;
            if (y == null) return -1;
            return x.compareTo(y);
          });
        return Scaffold(
          body: list.isEmpty
              ? Center(child: Text(tr('no_items')))
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final it = list[i];
                    final d = it.daysLeft;
                    final c = _colorFor(it);
                    return ListTile(
                      leading: CircleAvatar(backgroundColor: c.withOpacity(0.2), child: Icon(_iconFor(it.category), color: c)),
                      title: Text(it.name),
                      subtitle: Text(d == null
                          ? tr('not_in_stock')
                          : '${tr('next_due')}: ${fmtDate(it.dueDate!)}'),
                      trailing: Text(
                        d == null ? '' : daysLeftText(d),
                        style: TextStyle(color: c, fontWeight: FontWeight.bold),
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => ItemDetailPage(itemId: it.id)),
                      ),
                    );
                  },
                ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => showSheet<void>(context, const ItemForm()),
            icon: const Icon(Icons.add),
            label: Text(tr('add')),
          ),
        );
      },
    );
  }
}

class ItemDetailPage extends StatelessWidget {
  final int itemId;

  const ItemDetailPage({super.key, required this.itemId});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final it = store.itemById(itemId);
        if (it == null) {
          return Scaffold(appBar: AppBar());
        }
        final active = it.active;
        final cpd = it.costPerDayPaise;
        final done = it.completed.reversed.toList();
        return Scaffold(
          appBar: AppBar(
            title: Text(it.name),
            actions: [
              IconButton(
                icon: const Icon(Icons.edit),
                onPressed: () => showSheet<void>(context, ItemForm(item: it)),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () async {
                  if (await confirmDelete(context)) {
                    store.deleteItem(it.id);
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _row(tr('avg_days'), '${it.avgDays} ${tr('days')}'),
                      if (active != null) _row(tr('next_due'), fmtDate(it.dueDate!)),
                      if (active != null) _row(tr('started'), fmtDate(active.start)),
                      if (cpd != null) _row(tr('cost_per_day'), money(cpd)),
                      _row(tr('remind_before'), '${it.remindBefore}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  if (active != null)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => store.finishItem(it.id, DateTime.now()),
                        icon: const Icon(Icons.check),
                        label: Text(tr('finished')),
                      ),
                    ),
                  if (active != null) const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => showSheet<void>(context, BuyForm(item: it)),
                      icon: const Icon(Icons.shopping_cart),
                      label: Text(tr('buy_again')),
                    ),
                  ),
                ],
              ),
              SectionTitle(tr('history')),
              if (active != null)
                ListTile(
                  leading: const Icon(Icons.hourglass_bottom),
                  title: Text('${fmtDate(active.start)}  →  ${tr('in_use')}'),
                  subtitle: Text('${plainQty(active.qty)} ${tr('unit_${it.unit}')}  ·  ${money(active.paise)}'),
                  trailing: Text('${it.cycleDays(active)} ${tr('days')}'),
                ),
              if (done.isEmpty && active == null) Padding(padding: const EdgeInsets.all(16), child: Text(tr('no_history'))),
              for (final c in done)
                ListTile(
                  leading: const Icon(Icons.history),
                  title: Text('${fmtDate(c.start)}  →  ${fmtDate(c.end!)}'),
                  subtitle: Text('${plainQty(c.qty)} ${tr('unit_${it.unit}')}  ·  ${money(c.paise)}'),
                  trailing: Text('${it.cycleDays(c)} ${tr('days')}'),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String a, String b) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(a), Text(b, style: const TextStyle(fontWeight: FontWeight.bold))],
      ),
    );
  }
}

const List<String> _itemCats = ['gas', 'grocery', 'toiletries', 'other'];
const List<String> _units = ['kg', 'litre', 'piece', 'cylinder'];

class ItemForm extends StatefulWidget {
  final HomeItem? item;

  const ItemForm({super.key, this.item});

  @override
  State<ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<ItemForm> {
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _price;
  late final TextEditingController _shop;
  late final TextEditingController _expected;
  late final TextEditingController _remind;
  String _cat = 'grocery';
  String _unit = 'kg';
  DateTime _date = dateOnly(DateTime.now());
  bool _alsoExpense = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it?.name ?? '');
    _qty = TextEditingController(text: '1');
    _price = TextEditingController();
    _shop = TextEditingController(text: it?.shop ?? '');
    _expected = TextEditingController(text: '${it?.expectedDays ?? 30}');
    _remind = TextEditingController(text: '${it?.remindBefore ?? 3}');
    _cat = it?.category ?? 'grocery';
    _unit = it?.unit ?? 'kg';
  }

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    _price.dispose();
    _shop.dispose();
    _expected.dispose();
    _remind.dispose();
    super.dispose();
  }

  void _suggest(String name, String cat, String unit, int days) {
    setState(() {
      _name.text = name;
      _cat = cat;
      _unit = unit;
      _expected.text = '$days';
    });
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tr('enter_title'));
      return;
    }
    final expected = int.tryParse(_expected.text.trim()) ?? 30;
    final remind = int.tryParse(_remind.text.trim()) ?? 3;
    final it = widget.item;
    if (it != null) {
      it.name = name;
      it.category = _cat;
      it.unit = _unit;
      it.shop = _shop.text.trim();
      it.expectedDays = expected < 1 ? 1 : expected;
      it.remindBefore = remind < 0 ? 0 : remind;
      store.updateItem(it);
    } else {
      final qty = double.tryParse(_qty.text.trim()) ?? 1;
      final paise = parsePaise(_price.text) ?? 0;
      final item = HomeItem(
        id: store.newId(),
        name: name,
        category: _cat,
        unit: _unit,
        shop: _shop.text.trim(),
        expectedDays: expected < 1 ? 1 : expected,
        remindBefore: remind < 0 ? 0 : remind,
        cycles: [Cycle(start: _date, qty: qty, paise: paise)],
      );
      store.addItem(item, _alsoExpense);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.item != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isEdit ? tr('edit') : tr('new_item'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        if (!isEdit)
          Wrap(
            spacing: 6,
            children: [
              ActionChip(label: Text(tr('sug_gas')), onPressed: () => _suggest(tr('sug_gas'), 'gas', 'cylinder', 45)),
              ActionChip(label: Text(tr('sug_rice')), onPressed: () => _suggest(tr('sug_rice'), 'grocery', 'kg', 30)),
              ActionChip(label: Text(tr('sug_oil')), onPressed: () => _suggest(tr('sug_oil'), 'grocery', 'litre', 30)),
              ActionChip(label: Text(tr('sug_milk')), onPressed: () => _suggest(tr('sug_milk'), 'grocery', 'litre', 1)),
              ActionChip(label: Text(tr('sug_sugar')), onPressed: () => _suggest(tr('sug_sugar'), 'grocery', 'kg', 30)),
              ActionChip(label: Text(tr('sug_dal')), onPressed: () => _suggest(tr('sug_dal'), 'grocery', 'kg', 30)),
            ],
          ),
        if (!isEdit) const SizedBox(height: 12),
        TextField(controller: _name, decoration: deco(tr('item_name')).copyWith(errorText: _error)),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _cat,
                decoration: deco(tr('category')),
                items: _itemCats.map((c) => DropdownMenuItem<String>(value: c, child: Text(tr('item_$c')))).toList(),
                onChanged: (v) => setState(() => _cat = v ?? _cat),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: DropdownButtonFormField<String>(
                value: _unit,
                decoration: deco(tr('unit')),
                items: _units.map((u) => DropdownMenuItem<String>(value: u, child: Text(tr('unit_$u')))).toList(),
                onChanged: (v) => setState(() => _unit = v ?? _unit),
              ),
            ),
          ],
        ),
        if (!isEdit) const SizedBox(height: 12),
        if (!isEdit)
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _qty,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: deco(tr('quantity')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: deco(tr('price')).copyWith(prefixText: '₹ '),
                ),
              ),
            ],
          ),
        if (!isEdit) const SizedBox(height: 12),
        if (!isEdit)
          OutlinedButton.icon(
            onPressed: () async {
              final d = await pickDate(context, _date);
              if (d != null) setState(() => _date = d);
            },
            icon: const Icon(Icons.calendar_today, size: 18),
            label: Text('${tr('purchase_date')}: ${fmtDate(_date)}'),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _expected,
                keyboardType: TextInputType.number,
                decoration: deco(tr('expected_days')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _remind,
                keyboardType: TextInputType.number,
                decoration: deco(tr('remind_before')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(controller: _shop, decoration: deco(tr('shop'))),
        if (!isEdit)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _alsoExpense,
            title: Text(tr('also_expense')),
            onChanged: (v) => setState(() => _alsoExpense = v),
          ),
        FormButtons(onSave: _save),
      ],
    );
  }
}

class BuyForm extends StatefulWidget {
  final HomeItem item;

  const BuyForm({super.key, required this.item});

  @override
  State<BuyForm> createState() => _BuyFormState();
}

class _BuyFormState extends State<BuyForm> {
  late final TextEditingController _qty;
  late final TextEditingController _price;
  DateTime _date = dateOnly(DateTime.now());
  bool _alsoExpense = true;

  @override
  void initState() {
    super.initState();
    final last = widget.item.cycles.isNotEmpty ? widget.item.cycles.last : null;
    _qty = TextEditingController(text: last == null ? '1' : plainQty(last.qty));
    _price = TextEditingController(text: last == null || last.paise == 0 ? '' : plainAmount(last.paise));
  }

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final qty = double.tryParse(_qty.text.trim()) ?? 1;
    final paise = parsePaise(_price.text) ?? 0;
    store.buyAgain(widget.item.id, _date, qty, paise, _alsoExpense);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${tr('buy_again')}: ${widget.item.name}', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: deco(tr('quantity')),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _price,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: deco(tr('price')).copyWith(prefixText: '₹ '),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () async {
            final d = await pickDate(context, _date);
            if (d != null) setState(() => _date = d);
          },
          icon: const Icon(Icons.calendar_today, size: 18),
          label: Text('${tr('purchase_date')}: ${fmtDate(_date)}'),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _alsoExpense,
          title: Text(tr('also_expense')),
          onChanged: (v) => setState(() => _alsoExpense = v),
        ),
        FormButtons(onSave: _save),
      ],
    );
  }
}
