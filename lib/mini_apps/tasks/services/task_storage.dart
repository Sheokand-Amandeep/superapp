import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/task_item.dart';

/// Persists all TaskItems (active + deleted) as a single JSON array
/// under SharedPreferences key [_key].
class TaskStorage {
  static const String _key = 'tasks_all_v1';

  /// Load all tasks (active and soft-deleted).
  static Future<List<TaskItem>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => TaskItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Persist the full task list.
  static Future<void> saveAll(List<TaskItem> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(tasks.map((t) => t.toJson()).toList());
    await prefs.setString(_key, encoded);
  }

  // ── Convenience mutations ──────────────────────────────────────────────────

  /// Add a brand-new task.
  static Future<void> add(TaskItem task) async {
    final tasks = await loadAll();
    tasks.add(task);
    await saveAll(tasks);
  }

  /// Replace an existing task matched by [task.id].
  static Future<void> update(TaskItem task) async {
    final tasks = await loadAll();
    final idx = tasks.indexWhere((t) => t.id == task.id);
    if (idx != -1) tasks[idx] = task;
    await saveAll(tasks);
  }

  /// Append a completion date to a task (sorted).
  static Future<void> addCompletion(String id, DateTime date) async {
    final tasks = await loadAll();
    final idx = tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    final task = tasks[idx];
    // Avoid duplicate dates on the same day
    final dateOnly = DateTime(date.year, date.month, date.day);
    final alreadyExists = task.completionDates.any((d) =>
        DateTime(d.year, d.month, d.day) == dateOnly);
    if (!alreadyExists) {
      task.completionDates.add(date);
      task.completionDates.sort();
    }
    await saveAll(tasks);
  }

  /// Remove a specific completion date from a task.
  static Future<void> removeCompletion(String id, DateTime date) async {
    final tasks = await loadAll();
    final idx = tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    tasks[idx].completionDates
        .removeWhere((d) => d.toIso8601String() == date.toIso8601String());
    await saveAll(tasks);
  }

  /// Soft-delete a task (keeps history, hides from dashboard).
  static Future<void> softDelete(String id) async {
    final tasks = await loadAll();
    final idx = tasks.indexWhere((t) => t.id == id);
    if (idx == -1) return;
    tasks[idx].deletedAt = DateTime.now();
    await saveAll(tasks);
  }

  /// Permanently remove a task and all its data.
  static Future<void> hardDelete(String id) async {
    final tasks = await loadAll();
    tasks.removeWhere((t) => t.id == id);
    await saveAll(tasks);
  }
}
