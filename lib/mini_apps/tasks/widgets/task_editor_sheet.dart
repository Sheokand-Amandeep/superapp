import 'package:material_ui/material_ui.dart';
import '../models/task_item.dart';

/// Full-screen overlay modal for creating or editing a task.
/// Disables app-level swipe navigation while open via [onNavigationLock].
class TaskEditorSheet extends StatefulWidget {
  /// Existing task when editing; null when creating new.
  final TaskItem? existing;

  /// Called with true when sheet opens, false when it closes.
  final ValueChanged<bool> onNavigationLock;

  /// Called with the saved TaskItem, or null if discarded.
  final ValueChanged<TaskItem?> onDone;

  const TaskEditorSheet({
    super.key,
    this.existing,
    required this.onNavigationLock,
    required this.onDone,
  });

  @override
  State<TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<TaskEditorSheet>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _intervalCtrl;
  late bool _notificationsEnabled;
  late final AnimationController _anim;
  late final Animation<Offset> _slideAnim;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _descCtrl = TextEditingController(text: e?.description ?? '');
    _intervalCtrl =
        TextEditingController(text: e != null ? '${e.intervalDays}' : '7');
    _notificationsEnabled = e?.notificationsEnabled ?? false;

    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));

    // Lock navigation & slide in
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onNavigationLock(true);
      _anim.forward();
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _intervalCtrl.dispose();
    _anim.dispose();
    super.dispose();
  }

  Future<void> _discard() async {
    await _anim.reverse();
    widget.onNavigationLock(false);
    widget.onDone(null);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final interval = int.tryParse(_intervalCtrl.text.trim()) ?? 7;
    final existing = widget.existing;

    final task = existing != null
        ? existing.copyWith(
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            intervalDays: interval,
            notificationsEnabled: _notificationsEnabled,
          )
        : TaskItem(
            id: DateTime.now().millisecondsSinceEpoch.toString(),
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            intervalDays: interval,
            notificationsEnabled: _notificationsEnabled,
            createdAt: DateTime.now(),
          );

    await _anim.reverse();
    widget.onNavigationLock(false);
    widget.onDone(task);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEdit = widget.existing != null;

    return SlideTransition(
      position: _slideAnim,
      child: Material(
        color: theme.colorScheme.surface,
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                // ── Header ─────────────────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer,
                    borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(0)),
                  ),
                  child: Row(
                    children: [
                      Icon(isEdit ? Icons.edit : Icons.add_task,
                          color: theme.colorScheme.onPrimaryContainer),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          isEdit ? 'Edit Task' : 'New Task',
                          style: theme.textTheme.titleLarge?.copyWith(
                            color: theme.colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        color: theme.colorScheme.onPrimaryContainer,
                        onPressed: _discard,
                        tooltip: 'Discard',
                      ),
                    ],
                  ),
                ),

                // ── Fields ─────────────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextFormField(
                          controller: _titleCtrl,
                          autofocus: true,
                          decoration: const InputDecoration(
                            labelText: 'Task Name *',
                            hintText: 'e.g. Cut nails',
                            prefixIcon: Icon(Icons.task_alt),
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Task name is required'
                                  : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _descCtrl,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Description (optional)',
                            hintText: 'Any extra notes…',
                            prefixIcon: Icon(Icons.notes),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _intervalCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Remind every (days) *',
                            hintText: 'e.g. 14',
                            prefixIcon: Icon(Icons.repeat),
                            suffixText: 'days',
                            border: OutlineInputBorder(),
                          ),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 1) {
                              return 'Enter a valid number of days (≥ 1)';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        SwitchListTile(
                          value: _notificationsEnabled,
                          onChanged: (v) =>
                              setState(() => _notificationsEnabled = v),
                          title: const Text('Enable Notifications'),
                          subtitle: const Text(
                              'Remind me when this task is due'),
                          secondary: const Icon(Icons.notifications_outlined),
                          shape: RoundedRectangleBorder(
                            side: BorderSide(
                                color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // ── Action buttons ─────────────────────────────────────
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _discard,
                          style: OutlinedButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                          ),
                          child: const Text('Discard'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _save,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(isEdit ? 'Save Changes' : 'Add Task'),
                          style: ElevatedButton.styleFrom(
                            padding:
                                const EdgeInsets.symmetric(vertical: 14),
                            textStyle: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
