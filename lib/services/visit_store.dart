import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;

import '../models/visit.dart';

class SyncResult {
  const SyncResult({required this.sent, required this.failed});

  final int sent;
  final int failed;
}

class VisitStore {
  VisitStore(this._box, {http.Client? client})
      : _client = client ?? http.Client();

  static const _endpoint = 'https://jsonplaceholder.typicode.com/posts';

  final Box<Visit> _box;
  final http.Client _client;
  bool _isSyncing = false;

  ValueListenable<Box<Visit>> get listenable => _box.listenable();

  static Future<VisitStore> open() async {
    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(0)) Hive.registerAdapter(VisitAdapter());
    return VisitStore(await Hive.openBox<Visit>('visits'));
  }

  Future<void> add(Visit visit) => _box.put(visit.id, visit);

  Future<SyncResult> sync({String? visitId}) async {
    if (_isSyncing) return const SyncResult(sent: 0, failed: 0);
    _isSyncing = true;
    var sent = 0;
    var failed = 0;
    try {
      final visits = _box.values.where((visit) {
        final eligible = visit.syncStatus == SyncStatus.pending ||
            visit.syncStatus == SyncStatus.failed;
        return eligible && (visitId == null || visit.id == visitId);
      }).toList();
      for (final visit in visits) {
        await _box.put(
            visit.id, visit.copyWith(syncStatus: SyncStatus.syncing));
        try {
          final response = await _client.post(
            Uri.parse(_endpoint),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'title': visit.name,
              'body': visit.note,
              'visitedAt': visit.visitedAt.toIso8601String(),
              'id': visit.id,
            }),
          );
          if (response.statusCode >= 200 && response.statusCode < 300) {
            await _box.put(
              visit.id,
              visit.copyWith(syncStatus: SyncStatus.synced),
            );
            sent++;
          } else {
            await _markFailed(visit);
            failed++;
          }
        } catch (_) {
          await _markFailed(visit);
          failed++;
        }
      }
    } finally {
      _isSyncing = false;
    }
    return SyncResult(sent: sent, failed: failed);
  }

  Future<void> _markFailed(Visit visit) => _box.put(
        visit.id,
        visit.copyWith(
          syncStatus: SyncStatus.failed,
          retryCount: visit.retryCount + 1,
        ),
      );
}
