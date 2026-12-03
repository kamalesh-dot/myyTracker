import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import 'notifier.dart';
import 'pages/budget_page.dart';
import 'pages/finance_page.dart';
import 'pages/home_page.dart';
import 'pages/tasks_page.dart';
import 'store.dart';
import 'strings.dart';
import 'widgets.dart';

void onNotificationResponse(NotificationResponse r) {
  final p = r.payload ?? '';
  if (!p.startsWith('task:')) return;
  final id = int.tryParse(p.substring(5));
  if (id == null) return;
  if (r.actionId == 'done') {
    store.completeTask(id);
  } else if (r.actionId == 'snooze') {
    store.snoozeTask(id, 10);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.load();
  try {
    await Notifier.init(onNotificationResponse);
  } catch (_) {}
  runApp(const TrackerApp());
  try {
    final d = await Notifier.plugin.getNotificationAppLaunchDetails();
    final resp = d?.notificationResponse;
    if (d != null && d.didNotificationLaunchApp && resp != null) {
      onNotificationResponse(resp);
    }
  } catch (_) {}
}

class TrackerApp extends StatelessWidget {
  const TrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'My Tracker',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
          home: const HomeShell(),
        );
      },
    );
  }
}

Future<void> showSetupDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: Text(tr('setup_title')),
      content: Text(tr('setup_body')),
      actions: [
        TextButton(
          onPressed: () {
            store.markSetupShown();
            Navigator.pop(ctx);
          },
          child: Text(tr('later')),
        ),
        TextButton(
          onPressed: () {
            openAppSettings();
          },
          child: Text(tr('open_settings')),
        ),
        FilledButton(
          onPressed: () async {
            await Notifier.requestPermissions();
            try {
              await Permission.ignoreBatteryOptimizations.request();
            } catch (_) {}
            store.markSetupShown();
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: Text(tr('allow')),
        ),
      ],
    ),
  );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!store.setupShown && mounted) showSetupDialog(context);
    });
  }

  Future<void> _menu(String v) async {
    if (v == 'en' || v == 'ta') {
      await store.setLang(v);
    } else if (v == 'setup') {
      await showSetupDialog(context);
    } else if (v == 'test') {
      await Notifier.requestPermissions();
      await Notifier.testAlarm();
      if (mounted) snack(context, tr('test_set'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = [tr('title_tasks'), tr('title_finance'), tr('title_home'), tr('title_budget')];
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_index]),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            onSelected: _menu,
            itemBuilder: (_) => [
              PopupMenuItem(value: 'en', child: Text('English${gLang == 'en' ? '  ✓' : ''}')),
              PopupMenuItem(value: 'ta', child: Text('தமிழ்${gLang == 'ta' ? '  ✓' : ''}')),
              PopupMenuItem(value: 'setup', child: Text(tr('alert_setup'))),
              PopupMenuItem(value: 'test', child: Text(tr('test_alarm'))),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: const [TasksPage(), FinancePage(), HomePage(), BudgetPage()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.checklist), label: tr('nav_tasks')),
          NavigationDestination(icon: const Icon(Icons.account_balance_wallet), label: tr('nav_finance')),
          NavigationDestination(icon: const Icon(Icons.shopping_basket), label: tr('nav_home')),
          NavigationDestination(icon: const Icon(Icons.pie_chart), label: tr('nav_budget')),
        ],
      ),
    );
  }
}
