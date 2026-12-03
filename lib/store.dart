import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'notifier.dart';
import 'strings.dart';
import 'util.dart';

final AppStore store = AppStore();

const List<String> defaultCategories = [
  'cat_food',
  'cat_groceries',
  'cat_rent',
  'cat_bills',
  'cat_gas',
  'cat_transport',
  'cat_travel',
  'cat_savings',
  'cat_salary',
  'cat_other',
];

class AppStore extends ChangeNotifier {
  SharedPreferences? _p;

  List<Task> tasks = [];
  List<FinEntry> entries = [];
  List<HomeItem> items = [];
  List<String> categories = List<String>.of(defaultCategories);
  Map<String, MonthBudget> budgets = {};
  Set<String> fired = {};
  int nextId = 1;
  bool setupShown = false;

  String get lang => gLang;

  List<Map<String, dynamic>> _list(String? s) {
    if (s == null || s.isEmpty) return [];
    return (jsonDecode(s) as List).map((e) => e as Map<String, dynamic>).toList();
  }

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _p = p;
    gLang = p.getString('lang') ?? 'en';
    nextId = p.getInt('nextId') ?? 1;
    setupShown = p.getBool('setupShown') ?? false;
    try {
      tasks = _list(p.getString('tasks')).map(Task.fromJson).toList();
      entries = _list(p.getString('entries')).map(FinEntry.fromJson).toList();
      items = _list(p.getString('items')).map(HomeItem.fromJson).toList();
      final b = p.getString('budgets');
      if (b != null && b.isNotEmpty) {
        final m = jsonDecode(b) as Map<String, dynamic>;
        budgets = m.map((k, v) => MapEntry(k, MonthBudget.fromJson(v as Map<String, dynamic>)));
      }
    } catch (_) {
      // corrupted data: start clean rather than crash
    }
    categories = p.getStringList('cats') ?? List<String>.of(defaultCategories);
    fired = (p.getStringList('fired') ?? <String>[]).toSet();
  }

  Future<void> _save() async {
    final p = _p;
    if (p == null) return;
    await p.setString('lang', gLang);
    await p.setInt('nextId', nextId);
    await p.setBool('setupShown', setupShown);
    await p.setString('tasks', jsonEncode(tasks.map((e) => e.toJson()).toList()));
    await p.setString('entries', jsonEncode(entries.map((e) => e.toJson()).toList()));
    await p.setString('items', jsonEncode(items.map((e) => e.toJson()).toList()));
    await p.setString('budgets', jsonEncode(budgets.map((k, v) => MapEntry(k, v.toJson()))));
    await p.setStringList('cats', categories);
    await p.setStringList('fired', fired.toList());
  }

  void _changed() {
    _save();
    notifyListeners();
  }

  int newId() => nextId++;

  // ---------------- settings

  Future<void> setLang(String code) async {
    gLang = code;
    _changed();
    await rescheduleAll();
  }

  void markSetupShown() {
    setupShown = true;
    _changed();
  }

  Future<void> rescheduleAll() async {
    for (final t in tasks) {
      await Notifier.scheduleTask(t);
    }
    for (final i in items) {
      await Notifier.scheduleItem(i);
    }
  }

  // ---------------- tasks

  void addTask(Task t) {
    tasks.add(t);
    Notifier.scheduleTask(t);
    _changed();
  }

  void updateTask(Task t) {
    Notifier.scheduleTask(t);
    _changed();
  }

  void deleteTask(int id) {
    tasks.removeWhere((t) => t.id == id);
    Notifier.cancelTask(id);
    _changed();
  }

  Task? _task(int id) {
    for (final t in tasks) {
      if (t.id == id) return t;
    }
    return null;
  }

  DateTime _nextDue(DateTime d, int repeat) {
    if (repeat == 1) return DateTime(d.year, d.month, d.day + 1, d.hour, d.minute);
    if (repeat == 2) return DateTime(d.year, d.month, d.day + 7, d.hour, d.minute);
    return addMonths(d, 1);
  }

  void completeTask(int id) {
    final t = _task(id);
    if (t == null) return;
    if (t.repeat == 0) {
      t.done = true;
      Notifier.cancelTask(t.id);
    } else {
      var d = _nextDue(t.due, t.repeat);
      final now = DateTime.now();
      while (!d.isAfter(now)) {
        d = _nextDue(d, t.repeat);
      }
      t.due = d;
      Notifier.scheduleTask(t);
    }
    _changed();
  }

  void reopenTask(int id) {
    final t = _task(id);
    if (t == null) return;
    t.done = false;
    Notifier.scheduleTask(t);
    _changed();
  }

  void snoozeTask(int id, int minutes) {
    final t = _task(id);
    if (t == null || t.done) return;
    Notifier.scheduleTask(t, from: DateTime.now().add(Duration(minutes: minutes)));
    notifyListeners();
  }

  // ---------------- finance

  void addEntry(FinEntry e) {
    entries.add(e);
    _changed();
    _checkBudget(e);
  }

  void updateEntry(FinEntry e) {
    _changed();
    _checkBudget(e);
  }

  void deleteEntry(int id) {
    entries.removeWhere((e) => e.id == id);
    _changed();
  }

  int totalFor(String key, bool income) {
    var s = 0;
    for (final e in entries) {
      if (e.income == income && monthKey(e.date) == key) s += e.paise;
    }
    return s;
  }

  // ---------------- budget

  MonthBudget budget(String key) => budgets[key] ?? MonthBudget();

  void setSalary(String key, int paise) {
    final b = budgets.putIfAbsent(key, () => MonthBudget());
    b.salary = paise;
    _changed();
  }

  void setAlloc(String key, String cat, int paise) {
    final b = budgets.putIfAbsent(key, () => MonthBudget());
    if (paise <= 0) {
      b.alloc.remove(cat);
    } else {
      b.alloc[cat] = paise;
    }
    _changed();
  }

  int spent(String key, String cat) {
    var s = 0;
    for (final e in entries) {
      if (!e.income && e.category == cat && monthKey(e.date) == key) s += e.paise;
    }
    return s;
  }

  bool copyPrevious(String key) {
    final parts = key.split('-');
    final cur = DateTime(int.parse(parts[0]), int.parse(parts[1]), 1);
    final prev = monthKey(addMonths(cur, -1));
    final src = budgets[prev];
    if (src == null) return false;
    budgets[key] = MonthBudget(salary: src.salary, alloc: Map<String, int>.of(src.alloc));
    _changed();
    return true;
  }

  void addCategory(String name) {
    final n = name.trim();
    if (n.isEmpty || categories.contains(n)) return;
    categories.add(n);
    _changed();
  }

  void _checkBudget(FinEntry e) {
    if (e.income) return;
    final key = monthKey(e.date);
    final b = budgets[key];
    if (b == null) return;
    final alloc = b.alloc[e.category];
    if (alloc == null || alloc <= 0) return;
    final pct = spent(key, e.category) * 100 / alloc;
    final level = pct >= 100 ? 100 : (pct >= 90 ? 90 : 0);
    if (level == 0) return;
    if (fired.add('$key|${e.category}|$level')) {
      final msg = level == 100 ? tr('over_budget') : tr('used_90');
      Notifier.showBudget('${tr(e.category)}: $msg');
      _save();
    }
  }

  // ---------------- home items

  String expenseCategoryFor(String itemCat) {
    if (itemCat == 'gas') return 'cat_gas';
    if (itemCat == 'grocery') return 'cat_groceries';
    return 'cat_other';
  }

  void _addPurchaseExpense(HomeItem it, DateTime date, int paise) {
    if (paise <= 0) return;
    entries.add(FinEntry(
      id: newId(),
      income: false,
      paise: paise,
      category: expenseCategoryFor(it.category),
      date: dateOnly(date),
      note: it.name,
    ));
  }

  void addItem(HomeItem it, bool alsoExpense) {
    items.add(it);
    if (alsoExpense && it.cycles.isNotEmpty) {
      _addPurchaseExpense(it, it.cycles.last.start, it.cycles.last.paise);
    }
    Notifier.scheduleItem(it);
    _changed();
  }

  void updateItem(HomeItem it) {
    Notifier.scheduleItem(it);
    _changed();
  }

  void deleteItem(int id) {
    items.removeWhere((i) => i.id == id);
    Notifier.cancelItem(id);
    _changed();
  }

  HomeItem? itemById(int id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  void finishItem(int id, DateTime date) {
    final it = itemById(id);
    if (it == null) return;
    final a = it.active;
    if (a != null) a.end = dateOnly(date);
    Notifier.cancelItem(id);
    _changed();
  }

  void buyAgain(int id, DateTime date, double qty, int paise, bool alsoExpense) {
    final it = itemById(id);
    if (it == null) return;
    final a = it.active;
    if (a != null) a.end = dateOnly(date);
    it.cycles.add(Cycle(start: dateOnly(date), qty: qty, paise: paise));
    if (alsoExpense) _addPurchaseExpense(it, date, paise);
    Notifier.scheduleItem(it);
    _changed();
  }
}
