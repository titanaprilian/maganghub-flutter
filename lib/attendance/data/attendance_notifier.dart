enum AttendanceNotificationChannel {
  reminders(
    id: 'attendance_reminders',
    name: 'Attendance Reminders',
    description: 'Hourly reminders when daily check-in is still pending.',
    highPriority: false,
  ),
  results(
    id: 'attendance_results',
    name: 'Attendance Results',
    description:
        'Confirmations for auto-absent submissions and pool wrap-around.',
    highPriority: false,
  ),
  alerts(
    id: 'attendance_alerts',
    name: 'Attendance Alerts',
    description:
        'High-priority alerts for expired sessions, empty pools, and errors.',
    highPriority: true,
  );

  new({
    required this.id,
    required this.name,
    required this.description,
    required this.highPriority,
  });

  final String id;
  final String name;
  final String description;
  final bool highPriority;
}

abstract interface class AttendanceNotifier {
  Future<void> notify({
    required String title,
    required String body,
    bool highPriority = false,
    AttendanceNotificationChannel? channel,
  });
}
