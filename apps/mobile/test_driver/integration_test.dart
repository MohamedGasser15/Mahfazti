import 'dart:io';
import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  await integrationDriver(
    onScreenshot: (String name, List<int> bytes, [Map<String, Object?>? args]) async {
      final dir = Directory(
        '/Users/mohamed/.gemini/antigravity/brain/5dbd2940-4124-471d-b6aa-2e6c248922e4/scratch',
      );
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File('${dir.path}/$name.png');
      final res = await Process.run('xcrun', ['simctl', 'io', 'booted', 'screenshot', file.path]);
      if (res.exitCode != 0) {
        await file.writeAsBytes(bytes);
      }
      return true;
    },
  );
}
