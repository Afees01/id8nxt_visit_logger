import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:id8nxt_visit_logger/models/visit.dart';
import 'package:id8nxt_visit_logger/services/visit_store.dart';

void main() {
  late Directory tempDirectory;
  late Box<Visit> box;

  setUp(() async {
    tempDirectory = await Directory.systemTemp.createTemp('visit-logger-test');
    Hive.init(tempDirectory.path);
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(VisitAdapter());
    box = await Hive.openBox<Visit>('visits');
  });

  tearDown(() async {
    await Hive.close();
    await tempDirectory.delete(recursive: true);
  });

  test('saved visits survive closing and reopening the Hive box', () async {
    final visitedAt = DateTime(2026, 12, 22, 10, 30);
    final store = VisitStore(box);
    await store.add(
      Visit(
        id: 'visit-1',
        name: 'Alex',
        note: 'Quarterly check-in',
        visitedAt: visitedAt,
      ),
    );

    await box.close();
    box = await Hive.openBox<Visit>('visits');

    final saved = box.get('visit-1');
    expect(saved?.name, 'Alex');
    expect(saved?.note, 'Quarterly check-in');
    expect(saved?.visitedAt, visitedAt);
    expect(saved?.syncStatus, SyncStatus.pending);
  });

  test('failed visits can be retried and become synced', () async {
    var attempts = 0;
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(
          request.url.toString(), 'https://jsonplaceholder.typicode.com/posts');
      expect(jsonDecode(request.body)['title'], 'Alex');
      attempts++;
      return http.Response('', attempts == 1 ? 503 : 201);
    });
    final store = VisitStore(box, client: client);
    await store.add(
      Visit(id: 'visit-2', name: 'Alex', visitedAt: DateTime(2026)),
    );

    final firstResult = await store.sync();
    expect(firstResult.failed, 1);
    expect(box.get('visit-2')?.syncStatus, SyncStatus.failed);
    expect(box.get('visit-2')?.retryCount, 1);

    final retryResult = await store.sync(visitId: 'visit-2');
    expect(retryResult.sent, 1);
    expect(box.get('visit-2')?.syncStatus, SyncStatus.synced);
    expect(box.get('visit-2')?.retryCount, 1);
    expect(attempts, 2);
    client.close();
  });
}
