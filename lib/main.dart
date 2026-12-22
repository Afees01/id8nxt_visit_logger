import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'models/visit.dart';
import 'services/visit_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await VisitStore.open();
  runApp(VisitLoggerApp(store: store));
}

class VisitLoggerApp extends StatelessWidget {
  const VisitLoggerApp({super.key, required this.store});

  final VisitStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Visit Logger',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF246B62),
          surface: const Color(0xFFF7F8F5),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F8F5),
        useMaterial3: true,
      ),
      home: VisitListScreen(store: store),
    );
  }
}

class VisitListScreen extends StatefulWidget {
  const VisitListScreen({super.key, required this.store});

  final VisitStore store;

  @override
  State<VisitListScreen> createState() => _VisitListScreenState();
}

class _VisitListScreenState extends State<VisitListScreen> {
  bool _isSyncing = false;

  Future<void> _syncVisits({String? visitId}) async {
    if (_isSyncing) return;
    setState(() => _isSyncing = true);
    final result = await widget.store.sync(visitId: visitId);
    if (!mounted) return;
    setState(() => _isSyncing = false);
    final message = result.failed == 0
        ? 'Visits synced'
        : '${result.failed} visit${result.failed == 1 ? '' : 's'} failed. Tap one to retry.';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addVisit() async {
    final visit = await Navigator.of(context).push<Visit>(
      MaterialPageRoute(builder: (_) => const AddVisitScreen()),
    );
    if (visit != null) await widget.store.add(visit);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visit Logger'),
        actions: [
          IconButton(
            tooltip: 'Sync now',
            onPressed: _isSyncing ? null : () => _syncVisits(),
            icon: _isSyncing
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ValueListenableBuilder<Box<Visit>>(
        valueListenable: widget.store.listenable,
        builder: (context, box, _) {
          final visits = box.values.toList()
            ..sort((a, b) => b.visitedAt.compareTo(a.visitedAt));
          if (visits.isEmpty) {
            return const Center(
              child: Text('No visits yet', style: TextStyle(fontSize: 16)),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: visits.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final visit = visits[index];
              return _VisitTile(
                visit: visit,
                onRetry: visit.syncStatus == SyncStatus.failed
                    ? () => _syncVisits(visitId: visit.id)
                    : null,
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addVisit,
        tooltip: 'Add visit',
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _VisitTile extends StatelessWidget {
  const _VisitTile({required this.visit, required this.onRetry});

  final Visit visit;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final statusColor = switch (visit.syncStatus) {
      SyncStatus.pending => Colors.blueGrey,
      SyncStatus.syncing => Colors.blue,
      SyncStatus.synced => Colors.green.shade700,
      SyncStatus.failed => Colors.red.shade700,
    };
    return ListTile(
      tileColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      title:
          Text(visit.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (visit.note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(visit.note),
          ],
          const SizedBox(height: 6),
          Text(_formatDate(context, visit.visitedAt)),
          const SizedBox(height: 5),
          Row(
            children: [
              Chip(
                label: Text(visit.syncStatus.label),
                visualDensity: VisualDensity.compact,
                labelStyle: TextStyle(color: statusColor, fontSize: 12),
                side: BorderSide(color: statusColor.withValues(alpha: 0.35)),
                backgroundColor: statusColor.withValues(alpha: 0.08),
                padding: EdgeInsets.zero,
              ),
              if (visit.retryCount > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('${visit.retryCount} retries'),
                ),
            ],
          ),
        ],
      ),
      trailing: onRetry == null
          ? null
          : IconButton(
              tooltip: 'Retry sync',
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
            ),
    );
  }
}

class AddVisitScreen extends StatefulWidget {
  const AddVisitScreen({super.key});

  @override
  State<AddVisitScreen> createState() => _AddVisitScreenState();
}

class _AddVisitScreenState extends State<AddVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime _visitedAt = DateTime.now();

  @override
  void dispose() {
    _nameController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _chooseDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _visitedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_visitedAt),
    );
    if (time == null) return;
    setState(() {
      _visitedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      Visit(
        id: Visit.newId(),
        name: _nameController.text.trim(),
        note: _noteController.text.trim(),
        visitedAt: _visitedAt,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add visit')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.words,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Name is required'
                  : null,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                border: OutlineInputBorder(),
              ),
              minLines: 2,
              maxLines: 4,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _chooseDateTime,
              icon: const Icon(Icons.calendar_today),
              label: Text(_formatDate(context, _visitedAt)),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Save visit'),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatDate(BuildContext context, DateTime value) {
  final date =
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  final time = TimeOfDay.fromDateTime(value).format(context);
  return '$date at $time';
}
