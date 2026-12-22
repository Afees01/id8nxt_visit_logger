// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter_test/flutter_test.dart';
import 'package:id8nxt_visit_logger/models/visit.dart';

void main() {
  test('visit defaults to pending with no retries', () {
    final visit = Visit(id: 'visit-1', name: 'Alex', visitedAt: DateTime(2026));

    expect(visit.syncStatus, SyncStatus.pending);
    expect(visit.retryCount, 0);
    expect(visit.note, isEmpty);
  });
}
