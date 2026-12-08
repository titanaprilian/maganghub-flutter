import 'package:auto_attendance/app/app.dart';
import 'package:auto_attendance/bootstrap.dart';

Future<void> main() async {
  await bootstrap(() => const App());
}
