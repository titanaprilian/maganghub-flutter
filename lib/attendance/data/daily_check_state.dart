import 'package:flutter/foundation.dart';

enum CheckRunOutcome { skipped, reminded, submitted, dryRun, error }

@immutable
final class CheckRunLogEntry {
  const new({
    required this.timestamp,
    required this.outcome,
    this.message = '',
  });

  factory fromJson(Map<String, dynamic> json) {
    final outcomeName = json['outcome'] as String? ?? 'error';
    return CheckRunLogEntry(
      timestamp: DateTime.parse(json['timestamp'] as String),
      outcome: CheckRunOutcome.values.firstWhere(
        (value) => value.name == outcomeName,
        orElse: () => CheckRunOutcome.error,
      ),
      message: json['message'] as String? ?? '',
    );
  }

  final DateTime timestamp;
  final CheckRunOutcome outcome;
  final String message;

  Map<String, Object?> toJson() => {
    'timestamp': timestamp.toUtc().toIso8601String(),
    'outcome': outcome.name,
    'message': message,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CheckRunLogEntry &&
          other.timestamp == timestamp &&
          other.outcome == outcome &&
          other.message == message;

  @override
  int get hashCode => Object.hash(timestamp, outcome, message);
}

@immutable
final class DailyCheckState {
  const new({
    required this.date,
    this.lastRemindedSlot,
    this.autoSubmittedAt,
    this.history = const [],
  });

  factory fromJson(String date, Map<String, dynamic> json) {
    final submittedRaw = json['auto_submitted_at'];
    final historyRaw = json['history'];
    return DailyCheckState(
      date: date,
      lastRemindedSlot: (json['last_reminded_slot'] as num?)?.toInt(),
      autoSubmittedAt: submittedRaw is String
          ? DateTime.tryParse(submittedRaw)
          : null,
      history: historyRaw is List
          ? historyRaw
                .whereType<Map<String, dynamic>>()
                .map(CheckRunLogEntry.fromJson)
                .toList()
          : const [],
    );
  }

  final String date;
  final int? lastRemindedSlot;
  final DateTime? autoSubmittedAt;
  final List<CheckRunLogEntry> history;

  DailyCheckState appendEntry(
    CheckRunLogEntry entry, {
    int? lastRemindedSlot,
    DateTime? autoSubmittedAt,
  }) {
    return DailyCheckState(
      date: date,
      lastRemindedSlot: lastRemindedSlot ?? this.lastRemindedSlot,
      autoSubmittedAt: autoSubmittedAt ?? this.autoSubmittedAt,
      history: List.unmodifiable([...history, entry]),
    );
  }

  Map<String, Object?> toJson() => {
    'last_reminded_slot': lastRemindedSlot,
    'auto_submitted_at': autoSubmittedAt?.toUtc().toIso8601String(),
    'history': [for (final entry in history) entry.toJson()],
  };
}

abstract interface class DailyCheckStateStore {
  Future<bool> isAuthReLoginRequired();

  Future<void> setAuthReLoginRequired(bool value);

  Future<DailyCheckState> loadDay(String wibDate);

  Future<void> saveDay(DailyCheckState state);
}
