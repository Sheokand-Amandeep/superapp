import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'models/task_item.dart';
import 'services/task_storage.dart';

class SummaryPage extends StatefulWidget {
  const SummaryPage({super.key});

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  List<TaskItem> _allTasks = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadAllTasks();
  }

  Future<void> _loadAllTasks() async {
    final list = await TaskStorage.loadAll();
    if (mounted) {
      setState(() {
        _allTasks = list;
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteCompletionDate(TaskItem task, DateTime date) async {
    final fmt = DateFormat('d MMM yyyy, h:mm a');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Completion Record?'),
        content: Text(
          'Remove completion date "${fmt.format(date)}" from "${task.title}"? This cannot be undone.',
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
      await TaskStorage.removeCompletion(task.id, date);
      await _loadAllTasks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Completion date removed.'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _permanentDeleteTask(TaskItem task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Permanently Delete Task?'),
        content: Text(
          'Are you sure you want to PERMANENTLY delete "${task.title}" and ALL its recorded completion dates?\n\nThis action cannot be recovered.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Permanently Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await TaskStorage.hardDelete(task.id);
      await _loadAllTasks();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Permanently deleted "${task.title}".'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  Future<void> _restoreTask(TaskItem task) async {
    task.deletedAt = null;
    await TaskStorage.update(task);
    await _loadAllTasks();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Restored "${task.title}" to Dashboard.'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmtDate = DateFormat('d MMM yyyy');
    final fmtTime = DateFormat('h:mm a');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tasks Summary & History'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAllTasks,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _allTasks.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.history, size: 64, color: Colors.grey.shade400),
                      const SizedBox(height: 16),
                      Text(
                        'No tasks history found',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _allTasks.length,
                  itemBuilder: (context, index) {
                    final task = _allTasks[index];
                    final isSoftDeleted = !task.isActive;
                    final avgCadence = task.averageCadenceDays;

                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: isSoftDeleted
                            ? BorderSide(color: Colors.red.shade200, width: 1.5)
                            : BorderSide.none,
                      ),
                      elevation: 1.5,
                      child: ExpansionTile(
                        leading: Icon(
                          isSoftDeleted
                              ? Icons.delete_outline
                              : Icons.task_alt,
                          color: isSoftDeleted ? Colors.red : theme.primaryColor,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                task.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  decoration: isSoftDeleted
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                            ),
                            if (isSoftDeleted)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'DELETED',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.red.shade800,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              'Target: Every ${task.intervalDays} days • Total completions: ${task.completionDates.length}',
                              style: theme.textTheme.bodySmall,
                            ),
                            if (avgCadence != null)
                              Text(
                                'Avg actual cadence: ${avgCadence.toStringAsFixed(1)} days',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.teal.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                          ],
                        ),
                        children: [
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (task.description.isNotEmpty) ...[
                                  Text(
                                    'Description: ${task.description}',
                                    style: theme.textTheme.bodyMedium,
                                  ),
                                  const SizedBox(height: 6),
                                ],
                                Text(
                                  'Created on: ${fmtDate.format(task.createdAt)} at ${fmtTime.format(task.createdAt)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                                if (task.deletedAt != null)
                                  Text(
                                    'Deleted on: ${fmtDate.format(task.deletedAt!)} at ${fmtTime.format(task.deletedAt!)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: Colors.red.shade600,
                                    ),
                                  ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Completion History (tap ✕ to remove date):',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (task.completionDates.isEmpty)
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 8),
                                    child: Text(
                                      'No completions recorded yet.',
                                      style: TextStyle(
                                        fontStyle: FontStyle.italic,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  )
                                else
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: task.completionDates.reversed
                                        .map((date) {
                                      return Chip(
                                        label: Text(fmtDate.format(date)),
                                        deleteIcon: const Icon(Icons.close,
                                            size: 16),
                                        onDeleted: () =>
                                            _deleteCompletionDate(task, date),
                                        backgroundColor:
                                            Colors.green.shade50,
                                        side: BorderSide(
                                            color: Colors.green.shade200),
                                        labelStyle: TextStyle(
                                          fontSize: 12,
                                          color: Colors.green.shade900,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    if (isSoftDeleted) ...[
                                      OutlinedButton.icon(
                                        onPressed: () => _restoreTask(task),
                                        icon: const Icon(Icons.restore, size: 16),
                                        label: const Text('Restore to Dashboard'),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    ElevatedButton.icon(
                                      onPressed: () =>
                                          _permanentDeleteTask(task),
                                      icon: const Icon(Icons.delete_forever,
                                          size: 16),
                                      label: const Text('Permanently Delete'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.red.shade700,
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
