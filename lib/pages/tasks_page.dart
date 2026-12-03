import 'package:flutter/material.dart';

import '../models.dart';
import '../store.dart';
import '../strings.dart';
import '../util.dart';
import '../widgets.dart';

class TasksPage extends StatelessWidget {
  const TasksPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final now = DateTime.now();
        final today0 = dateOnly(now);
        final open = store.tasks.where((t) => !t.done).toList()..sort((a, b) => a.due.compareTo(b.due));
        final overdue = open.where((t) => t.due.isBefore(now)).toList();
        final today = open.where((t) => !t.due.isBefore(now) && dateOnly(t.due) == today0).toList();
        final later = open.where((t) => !t.due.isBefore(now) && dateOnly(t.due).isAfter(today0)).toList();
        final done = store.tasks.where((t) => t.done).toList()..sort((a, b) => b.due.compareTo(a.due));

        final children = <Widget>[];
        void section(String key, List<Task> list, Color? color) {
          if (list.isEmpty) return;
          children.add(SectionTitle(tr(key), color: color));
          for (final t in list) {
            children.add(_TaskTile(task: t));
          }
        }

        section('overdue', overdue, Colors.red);
        section('today', today, null);
        section('upcoming', later, null);
        section('completed', done, Colors.grey);

        return Scaffold(
          body: children.isEmpty
              ? Center(child: Text(tr('no_tasks')))
              : ListView(padding: const EdgeInsets.only(bottom: 90), children: children),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: null,
            onPressed: () => showSheet<void>(context, const TaskForm()),
            icon: const Icon(Icons.add),
            label: Text(tr('add')),
          ),
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  final Task task;

  const _TaskTile({required this.task});

  String _repeatText() {
    if (task.repeat == 1) return tr('daily');
    if (task.repeat == 2) return tr('weekly');
    if (task.repeat == 3) return tr('monthly');
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final isLate = !task.done && task.due.isBefore(DateTime.now());
    final parts = <String>['${fmtDate(task.due)}  ${fmtTime(task.due)}'];
    final r = _repeatText();
    if (r.isNotEmpty) parts.add(r);
    return ListTile(
      leading: Checkbox(
        value: task.done,
        onChanged: (v) {
          if (task.done) {
            store.reopenTask(task.id);
          } else {
            store.completeTask(task.id);
          }
        },
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              task.title,
              style: TextStyle(
                decoration: task.done ? TextDecoration.lineThrough : null,
                color: isLate ? Colors.red : null,
              ),
            ),
          ),
          if (task.high) const Padding(padding: EdgeInsets.only(left: 6), child: Icon(Icons.notifications_active, size: 18, color: Colors.orange)),
        ],
      ),
      subtitle: Text(parts.join('  ·  ')),
      onTap: () => showSheet<void>(context, TaskForm(task: task)),
      trailing: PopupMenuButton<String>(
        onSelected: (v) async {
          if (v == 'edit') {
            showSheet<void>(context, TaskForm(task: task));
          } else if (v == 'delete') {
            if (await confirmDelete(context)) store.deleteTask(task.id);
          } else if (v.startsWith('s')) {
            store.snoozeTask(task.id, int.parse(v.substring(1)));
          }
        },
        itemBuilder: (_) => [
          PopupMenuItem(value: 'edit', child: Text(tr('edit'))),
          if (!task.done) PopupMenuItem(value: 's5', child: Text('${tr('snooze')} 5 ${tr('minutes')}')),
          if (!task.done) PopupMenuItem(value: 's10', child: Text('${tr('snooze')} 10 ${tr('minutes')}')),
          if (!task.done) PopupMenuItem(value: 's30', child: Text('${tr('snooze')} 30 ${tr('minutes')}')),
          PopupMenuItem(value: 'delete', child: Text(tr('delete'))),
        ],
      ),
    );
  }
}

class TaskForm extends StatefulWidget {
  final Task? task;

  const TaskForm({super.key, this.task});

  @override
  State<TaskForm> createState() => _TaskFormState();
}

class _TaskFormState extends State<TaskForm> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late DateTime _due;
  int _repeat = 0;
  bool _high = false;
  int _pre = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.task;
    _title = TextEditingController(text: t?.title ?? '');
    _note = TextEditingController(text: t?.note ?? '');
    _due = t?.due ?? DateTime.now().add(const Duration(minutes: 30));
    _repeat = t?.repeat ?? 0;
    _high = t?.high ?? false;
    _pre = t?.preMin ?? 0;
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await pickDate(context, _due);
    if (d != null) {
      setState(() => _due = DateTime(d.year, d.month, d.day, _due.hour, _due.minute));
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: _due.hour, minute: _due.minute));
    if (t != null) {
      setState(() => _due = DateTime(_due.year, _due.month, _due.day, t.hour, t.minute));
    }
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = tr('enter_title'));
      return;
    }
    final t = widget.task;
    if (t == null) {
      store.addTask(Task(
        id: store.newId(),
        title: title,
        note: _note.text.trim(),
        due: _due,
        repeat: _repeat,
        high: _high,
        preMin: _pre,
      ));
    } else {
      t.title = title;
      t.note = _note.text.trim();
      t.due = _due;
      t.repeat = _repeat;
      t.high = _high;
      t.preMin = _pre;
      store.updateTask(t);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.task == null ? tr('new_task') : tr('edit'), style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        TextField(controller: _title, decoration: deco(tr('title')).copyWith(errorText: _error)),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: deco(tr('note'))),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(fmtDate(_due)),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickTime,
                icon: const Icon(Icons.access_time, size: 18),
                label: Text(fmtTime(_due)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: _repeat,
          decoration: deco(tr('repeat')),
          items: [
            DropdownMenuItem(value: 0, child: Text(tr('none'))),
            DropdownMenuItem(value: 1, child: Text(tr('daily'))),
            DropdownMenuItem(value: 2, child: Text(tr('weekly'))),
            DropdownMenuItem(value: 3, child: Text(tr('monthly'))),
          ],
          onChanged: (v) => setState(() => _repeat = v ?? 0),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          value: _pre,
          decoration: deco(tr('pre_reminder')),
          items: [
            DropdownMenuItem(value: 0, child: Text(tr('none'))),
            DropdownMenuItem(value: 10, child: Text('10 ${tr('minutes')}')),
            DropdownMenuItem(value: 30, child: Text('30 ${tr('minutes')}')),
            DropdownMenuItem(value: 60, child: Text('60 ${tr('minutes')}')),
          ],
          onChanged: (v) => setState(() => _pre = v ?? 0),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _high,
          title: Text(tr('high_priority')),
          onChanged: (v) => setState(() => _high = v),
        ),
        FormButtons(onSave: _save),
      ],
    );
  }
}
