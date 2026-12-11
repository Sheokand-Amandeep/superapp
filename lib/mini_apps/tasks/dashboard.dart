import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'models/task_item.dart';
import 'services/task_storage.dart';
import 'widgets/task_tile.dart';
import 'widgets/task_editor_sheet.dart';
import 'controls.dart';
import 'summary.dart';

class Dashboard extends StatefulWidget {
  final ValueNotifier<bool>? navLockNotifier;
  final VoidCallback? onGoHome;

  const Dashboard({super.key, this.navLockNotifier, this.onGoHome});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  List<TaskItem> _tasks = [];
  bool _isLoading = true;
  bool _isEditorOpen = false;
  TaskItem? _editingTask;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    final all = await TaskStorage.loadAll();
    if (mounted) {
      setState(() {
        _tasks = all.where((t) => t.isActive).toList();
        _isLoading = false;
      });
    }
  }

  void _setNavLock(bool locked) {
    setState(() {
      _isEditorOpen = locked;
    });
    widget.navLockNotifier?.value = locked;
  }

  void _openEditor([TaskItem? task]) {
    setState(() {
      _editingTask = task;
    });
    _setNavLock(true);
  }

  Future<void> _onEditorDone(TaskItem? task) async {
    _setNavLock(false);
    if (task != null) {
      if (_editingTask != null) {
        await TaskStorage.update(task);
      } else {
        await TaskStorage.add(task);
      }
      await _loadTasks();
    }
    setState(() {
      _editingTask = null;
    });
  }

  Future<void> _recordDoneToday(TaskItem task) async {
    final now = DateTime.now();
    await TaskStorage.addCompletion(task.id, now);
    await _loadTasks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Marked "${task.title}" as done today!'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _recordDate(TaskItem task, DateTime date) async {
    await TaskStorage.addCompletion(task.id, date);
    await _loadTasks();
    if (mounted) {
      final fmt = DateFormat('d MMM yyyy');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Marked "${task.title}" done on ${fmt.format(date)}!'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _deleteTask(TaskItem task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Task?'),
        content: Text(
          'Move "${task.title}" to deleted tasks? You can still view its history or restore it in Summary.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TaskStorage.softDelete(task.id);
      await _loadTasks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted "${task.title}". View in Summary below.'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: widget.onGoHome != null
            ? IconButton(
                icon: const Icon(Icons.home),
                tooltip: 'Main Hub',
                onPressed: widget.onGoHome,
              )
            : null,
        title: const Text('Tasks Cadence'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Summary & History',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SummaryPage()),
              ).then((_) => _loadTasks());
            },
          ),
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Tasks Controls',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const Controls()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadTasks,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: Stack(
        children: [
          if (_isLoading)
            const Center(child: CircularProgressIndicator())
          else if (_tasks.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.checklist, size: 64, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  Text(
                    'No active tasks yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Add a recurring task like "Cut nails" or "Water plants"',
                    style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: () => _openEditor(),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Task'),
                  ),
                ],
              ),
            )
          else
            ListView.builder(
              padding: const EdgeInsets.only(top: 8, bottom: 80),
              itemCount: _tasks.length,
              itemBuilder: (context, index) {
                final task = _tasks[index];
                return TaskTile(
                  key: ValueKey(task.id),
                  task: task,
                  onDoneToday: () => _recordDoneToday(task),
                  onSetDate: (date) => _recordDate(task, date),
                  onEdit: () => _openEditor(task),
                  onDelete: () => _deleteTask(task),
                );
              },
            ),

          // Modal Editor Overlay
          if (_isEditorOpen)
            Positioned.fill(
              child: TaskEditorSheet(
                existing: _editingTask,
                onNavigationLock: _setNavLock,
                onDone: _onEditorDone,
              ),
            ),
        ],
      ),
      floatingActionButton: _isEditorOpen
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _openEditor(),
              icon: const Icon(Icons.add),
              label: const Text('New Task'),
            ),
    );
  }
}
