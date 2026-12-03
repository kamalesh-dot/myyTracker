import 'util.dart';

class Task {
  int id;
  String title;
  String note;
  DateTime due;
  int repeat; // 0 none, 1 daily, 2 weekly, 3 monthly
  bool high;
  int preMin;
  bool done;

  Task({
    required this.id,
    required this.title,
    this.note = '',
    required this.due,
    this.repeat = 0,
    this.high = false,
    this.preMin = 0,
    this.done = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'due': due.toIso8601String(),
        'repeat': repeat,
        'high': high,
        'preMin': preMin,
        'done': done,
      };

  factory Task.fromJson(Map<String, dynamic> j) => Task(
        id: j['id'] as int,
        title: j['title'] as String,
        note: (j['note'] ?? '') as String,
        due: DateTime.parse(j['due'] as String),
        repeat: (j['repeat'] ?? 0) as int,
        high: (j['high'] ?? false) as bool,
        preMin: (j['preMin'] ?? 0) as int,
        done: (j['done'] ?? false) as bool,
      );
}

class FinEntry {
  int id;
  bool income;
  int paise;
  String category;
  DateTime date;
  String note;

  FinEntry({
    required this.id,
    required this.income,
    required this.paise,
    required this.category,
    required this.date,
    this.note = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'income': income,
        'paise': paise,
        'category': category,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory FinEntry.fromJson(Map<String, dynamic> j) => FinEntry(
        id: j['id'] as int,
        income: j['income'] as bool,
        paise: j['paise'] as int,
        category: j['category'] as String,
        date: DateTime.parse(j['date'] as String),
        note: (j['note'] ?? '') as String,
      );
}

class Cycle {
  DateTime start;
  DateTime? end;
  double qty;
  int paise;

  Cycle({required this.start, this.end, this.qty = 1, this.paise = 0});

  Map<String, dynamic> toJson() => {
        'start': start.toIso8601String(),
        'end': end?.toIso8601String(),
        'qty': qty,
        'paise': paise,
      };

  factory Cycle.fromJson(Map<String, dynamic> j) => Cycle(
        start: DateTime.parse(j['start'] as String),
        end: j['end'] == null ? null : DateTime.parse(j['end'] as String),
        qty: ((j['qty'] ?? 1) as num).toDouble(),
        paise: (j['paise'] ?? 0) as int,
      );
}

class HomeItem {
  int id;
  String name;
  String category; // gas, grocery, toiletries, other
  String unit; // kg, litre, piece, cylinder
  String shop;
  int expectedDays;
  int remindBefore;
  List<Cycle> cycles;

  HomeItem({
    required this.id,
    required this.name,
    this.category = 'grocery',
    this.unit = 'kg',
    this.shop = '',
    this.expectedDays = 30,
    this.remindBefore = 3,
    List<Cycle>? cycles,
  }) : cycles = cycles ?? [];

  Cycle? get active {
    if (cycles.isNotEmpty && cycles.last.end == null) return cycles.last;
    return null;
  }

  List<Cycle> get completed => cycles.where((c) => c.end != null).toList();

  int cycleDays(Cycle c) {
    final e = c.end ?? dateOnly(DateTime.now());
    final d = dateOnly(e).difference(dateOnly(c.start)).inDays;
    return d < 1 ? 1 : d;
  }

  int get avgDays {
    final c = completed;
    if (c.isEmpty) return expectedDays < 1 ? 1 : expectedDays;
    var sum = 0;
    for (final x in c) {
      sum += cycleDays(x);
    }
    final v = (sum / c.length).round();
    return v < 1 ? 1 : v;
  }

  DateTime? get dueDate {
    final a = active;
    if (a == null) return null;
    final s = dateOnly(a.start);
    return DateTime(s.year, s.month, s.day + avgDays);
  }

  int? get daysLeft {
    final d = dueDate;
    if (d == null) return null;
    return d.difference(dateOnly(DateTime.now())).inDays;
  }

  int? get costPerDayPaise {
    final c = completed;
    if (c.isEmpty) return null;
    var days = 0;
    var paise = 0;
    for (final x in c) {
      days += cycleDays(x);
      paise += x.paise;
    }
    if (days == 0 || paise == 0) return null;
    return (paise / days).round();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'shop': shop,
        'expectedDays': expectedDays,
        'remindBefore': remindBefore,
        'cycles': cycles.map((c) => c.toJson()).toList(),
      };

  factory HomeItem.fromJson(Map<String, dynamic> j) => HomeItem(
        id: j['id'] as int,
        name: j['name'] as String,
        category: (j['category'] ?? 'grocery') as String,
        unit: (j['unit'] ?? 'kg') as String,
        shop: (j['shop'] ?? '') as String,
        expectedDays: (j['expectedDays'] ?? 30) as int,
        remindBefore: (j['remindBefore'] ?? 3) as int,
        cycles: ((j['cycles'] ?? <dynamic>[]) as List)
            .map((e) => Cycle.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MonthBudget {
  int salary;
  Map<String, int> alloc;

  MonthBudget({this.salary = 0, Map<String, int>? alloc}) : alloc = alloc ?? {};

  int get assigned {
    var s = 0;
    for (final v in alloc.values) {
      s += v;
    }
    return s;
  }

  Map<String, dynamic> toJson() => {'salary': salary, 'alloc': alloc};

  factory MonthBudget.fromJson(Map<String, dynamic> j) {
    final raw = (j['alloc'] ?? <String, dynamic>{}) as Map<String, dynamic>;
    final m = <String, int>{};
    raw.forEach((k, v) {
      m[k] = (v as num).toInt();
    });
    return MonthBudget(salary: (j['salary'] ?? 0) as int, alloc: m);
  }
}
