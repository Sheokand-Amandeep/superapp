import 'package:material_ui/material_ui.dart';
import '../models/task_item.dart';
import 'package:intl/intl.dart';

/// A single task row shown on the Dashboard.
/// Shows title, cadence status, quick Done & Set-Date buttons.
/// Long-press triggers [onLongPress] for Edit/Delete menu.
class TaskTile extends StatelessWidget {
  final TaskItem task;
  final VoidCallback onDoneToday;
  final ValueChanged<DateTime> onSetDate;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const TaskTile({
    super.key,
    required this.task,
    required this.onDoneToday,
    required this.onSetDate,
    required this.onEdit,
    required this.onDelete,
  });

  Future<void> _pickDate(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: task.lastDoneDate ?? now,
      firstDate: task.createdAt,
      lastDate: now,
      helpText: 'Select completion date',
    );
    if (picked != null) {
      onSetDate(picked);
    }
  }

  void _showLongPressMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit Task'),
              onTap: () {
                Navigator.pop(context);
                onEdit();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.red),
              title: const Text('Delete Task',
                  style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                onDelete();
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Color _statusColor() {
    if (task.completionDates.isEmpty) return Colors.orange.shade300;
    if (task.isOverdue) return Colors.red.shade400;
    if (task.daysRemaining <= 2) return Colors.orange.shade400;
    return Colors.green.shade400;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = DateFormat('d MMM yyyy');
    final lastDate = task.lastDoneDate;

    return GestureDetector(
      onLongPress: () => _showLongPressMenu(context),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        elevation: 2,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 10, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Title row ──────────────────────────────────────────────
              Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _statusColor(),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      task.title,
                      style: theme.textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    'Every ${task.intervalDays}d',
                    style: theme.textTheme.labelSmall
                        ?.copyWith(color: Colors.grey.shade500),
                  ),
                ],
              ),
              const SizedBox(height: 4),

              // ── Status line ────────────────────────────────────────────
              Text(
                task.statusText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _statusColor(),
                  fontWeight: FontWeight.w500,
                ),
              ),

              if (lastDate != null) ...[
                const SizedBox(height: 2),
                Text(
                  'Last done: ${fmt.format(lastDate)}',
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: Colors.grey.shade500),
                ),
              ],

              const SizedBox(height: 10),

              // ── Action buttons ─────────────────────────────────────────
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _pickDate(context),
                    icon: const Icon(Icons.calendar_today, size: 15),
                    label: const Text('Set Date'),
                    style: OutlinedButton.styleFrom(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      textStyle: const TextStyle(fontSize: 13),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: onDoneToday,
                    icon: const Icon(Icons.check, size: 15),
                    label: const Text('Done'),
                    style: ElevatedButton.styleFrom(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      textStyle: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold),
                      visualDensity: VisualDensity.compact,
                      backgroundColor: Colors.green.shade600,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
