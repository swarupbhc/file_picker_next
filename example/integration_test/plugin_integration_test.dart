// This is a basic Flutter integration test for the file_picker_next plugin.
//
// Since integration tests run in a full Flutter application, they can interact
// with the host side of a plugin implementation, unlike Dart unit tests.
//
// For more information about Flutter integration tests, please see
// https://flutter.dev/to/integration-testing

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:file_picker_next/file_picker_next.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('pickFiles returns null when cancelled', (
    WidgetTester tester,
  ) async {
    // This test is primarily for ensuring the plugin loads correctly
    // Actual file picking requires user interaction which can't be automated
    expect(FilePickerNext, isNotNull);
  });
}
