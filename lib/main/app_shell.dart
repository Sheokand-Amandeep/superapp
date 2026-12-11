import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dashboard.dart' as dashmain;
import '../mini_apps/biggboss/dashboard.dart' as biggboss;
import '../mini_apps/tasks/dashboard.dart' as tasks;
import '../mini_apps/budget/dashboard.dart' as budget;

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  // 'main', 'biggboss', 'tasks', 'budget'
  String _activeApp = 'main';
  static const String _prefKey = 'last_active_mini_app';
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _loadSavedApp();
  }

  Future<void> _loadSavedApp() async {
    final prefs = await SharedPreferences.getInstance();
    final savedApp = prefs.getString(_prefKey) ?? 'main';
    if (mounted) {
      setState(() {
        _activeApp = savedApp;
        _initialized = true;
      });
    }
  }

  Future<void> _navigateTo(String appId) async {
    setState(() {
      _activeApp = appId;
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, appId);
  }

  @override
  Widget build(BuildContext context) {
    if (!_initialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // Determine current index for IndexedStack:
    // 0: main hub, 1: biggboss, 2: tasks, 3: budget
    int stackIndex;
    switch (_activeApp) {
      case 'biggboss':
        stackIndex = 1;
        break;
      case 'tasks':
        stackIndex = 2;
        break;
      case 'budget':
        stackIndex = 3;
        break;
      case 'main':
      default:
        stackIndex = 0;
        break;
    }

    return IndexedStack(
      index: stackIndex,
      children: [
        dashmain.Dashboard(
          onOpenMiniApp: (appId) => _navigateTo(appId),
        ),
        biggboss.Dashboard(
          onGoHome: () => _navigateTo('main'),
        ),
        tasks.Dashboard(
          onGoHome: () => _navigateTo('main'),
        ),
        budget.Dashboard(
          onGoHome: () => _navigateTo('main'),
        ),
      ],
    );
  }
}
