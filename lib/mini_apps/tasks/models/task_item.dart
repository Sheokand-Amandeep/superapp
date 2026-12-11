class TaskItem {
  final String id;
  String title;
  String description;
  int intervalDays;
  bool notificationsEnabled;
  final DateTime createdAt;
  DateTime? deletedAt; // null = active, non-null = soft-deleted
  List<DateTime> completionDates; // sorted ascending

  TaskItem({
    required this.id,
    required this.title,
    this.description = '',
    required this.intervalDays,
    this.notificationsEnabled = false,
    required this.createdAt,
    this.deletedAt,
    List<DateTime>? completionDates,
  }) : completionDates = completionDates ?? [];

  bool get isActive => deletedAt == null;

  DateTime? get lastDoneDate =>
      completionDates.isNotEmpty ? completionDates.last : null;

  /// Days elapsed since the last completion (or since creation if never done).
  int get elapsedDays {
    final from = lastDoneDate ?? createdAt;
    return DateTime.now().difference(from).inDays;
  }

  /// Positive = overdue by N days. Negative = N days remaining. null = never done (overdue).
  int get daysRemaining => intervalDays - elapsedDays;

  bool get isOverdue => daysRemaining <= 0;

  /// Human-readable cadence status line shown below each task tile.
  String get statusText {
    if (completionDates.isEmpty) {
      return 'Never completed • ${elapsedDays}d since created';
    }
    final elapsed = elapsedDays;
    final remaining = daysRemaining;
    if (remaining > 0) {
      return '$elapsed days since last done • Due in $remaining day${remaining == 1 ? '' : 's'}';
    } else if (remaining == 0) {
      return '$elapsed days since last done • Due today!';
    } else {
      final overdue = -remaining;
      return '$elapsed days since last done • Overdue by $overdue day${overdue == 1 ? '' : 's'}';
    }
  }

  /// Average cadence based on completion history (or null if < 2 completions).
  double? get averageCadenceDays {
    if (completionDates.length < 2) return null;
    final gaps = <int>[];
    for (int i = 1; i < completionDates.length; i++) {
      gaps.add(completionDates[i].difference(completionDates[i - 1]).inDays);
    }
    return gaps.reduce((a, b) => a + b) / gaps.length;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'intervalDays': intervalDays,
        'notificationsEnabled': notificationsEnabled,
        'createdAt': createdAt.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
        'completionDates':
            completionDates.map((d) => d.toIso8601String()).toList(),
      };

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        id: json['id'] as String,
        title: json['title'] as String,
        description: (json['description'] as String?) ?? '',
        intervalDays: json['intervalDays'] as int,
        notificationsEnabled:
            (json['notificationsEnabled'] as bool?) ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
        deletedAt: json['deletedAt'] != null
            ? DateTime.parse(json['deletedAt'] as String)
            : null,
        completionDates: (json['completionDates'] as List<dynamic>?)
                ?.map((d) => DateTime.parse(d as String))
                .toList() ??
            [],
      );

  /// Deep copy with optional field overrides.
  TaskItem copyWith({
    String? title,
    String? description,
    int? intervalDays,
    bool? notificationsEnabled,
    DateTime? deletedAt,
    List<DateTime>? completionDates,
  }) =>
      TaskItem(
        id: id,
        title: title ?? this.title,
        description: description ?? this.description,
        intervalDays: intervalDays ?? this.intervalDays,
        notificationsEnabled:
            notificationsEnabled ?? this.notificationsEnabled,
        createdAt: createdAt,
        deletedAt: deletedAt ?? this.deletedAt,
        completionDates:
            completionDates ?? List<DateTime>.from(this.completionDates),
      );

  @override
  String toString() =>
      'TaskItem($id, "$title", interval=${intervalDays}d, completions=${completionDates.length})';
}
