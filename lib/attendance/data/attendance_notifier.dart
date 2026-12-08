abstract interface class AttendanceNotifier {
  Future<void> notify({
    required String title,
    required String body,
    bool highPriority = false,
  });
}
