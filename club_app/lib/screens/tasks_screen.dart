import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'account_sheet.dart';
import 'task_details_screen.dart';

/// mine == true  → "مهامي": only tasks assigned to my position, urgent first.
/// mine == false → "كل المهام": every task in the club, with status filters.
class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.me, required this.dir, required this.mine});
  final Me me;
  final Dir dir;
  final bool mine;

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream;
  bool _showDone = false; // mine: current vs finished
  TaskStatus? _filter; // all: null = everything

  @override
  void initState() {
    super.initState();
    final tasks = db.collection('tasks');
    _stream = (widget.mine
            ? tasks.where('assignedTo', isEqualTo: widget.me.uid).orderBy('dueDate')
            : tasks.orderBy('dueDate'))
        .snapshots();
  }

  void _open(ClubTask t) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TaskDetailsScreen(task: t, me: widget.me, dir: widget.dir)),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(body: Center(child: Text('تعذّر تحميل المهام\n${errorText(snap.error!)}', textAlign: TextAlign.center)));
        }
        if (!snap.hasData) return const Loading();
        final tasks = snap.data!.docs.map(ClubTask.fromDoc).toList();
        return widget.mine ? _buildMine(tasks) : _buildAll(tasks);
      },
    );
  }

  // ---------------- مهامي ----------------
  Widget _buildMine(List<ClubTask> tasks) {
    final current = tasks.where((t) => !t.isDone).toList()..sort(byUrgencyThenDue);
    final done = tasks.where((t) => t.isDone).toList().reversed.toList();
    final list = _showDone ? done : current;

    return Scaffold(
      body: Column(children: [
        _Header(me: widget.me, remaining: current.length, done: done.length, nextEvent: widget.dir.nextEvent),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(children: [
            ChoiceChip(
              label: Text('مهامي الحالية (${current.length})'),
              selected: !_showDone,
              onSelected: (_) => setState(() => _showDone = false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('تم إنجازها (${done.length})'),
              selected: _showDone,
              onSelected: (_) => setState(() => _showDone = true),
            ),
          ]),
        ),
        Expanded(
          child: list.isEmpty
              ? _Empty(_showDone ? 'لا توجد مهام منجزة بعد' : 'ما عليك مهام حالياً 🎉')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  itemCount: list.length,
                  itemBuilder: (_, i) => TaskCard(task: list[i], dir: widget.dir, onTap: () => _open(list[i])),
                ),
        ),
      ]),
    );
  }

  // ---------------- كل المهام ----------------
  Widget _buildAll(List<ClubTask> tasks) {
    final list = (_filter == null ? tasks : tasks.where((t) => t.status == _filter)).toList()
      ..sort((a, b) {
        if (a.isDone != b.isDone) return a.isDone ? 1 : -1; // finished at the bottom
        return byUrgencyThenDue(a, b);
      });

    return Scaffold(
      appBar: AppBar(title: const Text('كل مهام النادي')),
      body: Column(children: [
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            children: [
              _filterChip(null, 'الكل (${tasks.length})'),
              for (final s in TaskStatus.values)
                _filterChip(s, '${s.label} (${tasks.where((t) => t.status == s).length})'),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const _Empty('لا توجد مهام')
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                  itemCount: list.length,
                  itemBuilder: (_, i) =>
                      TaskCard(task: list[i], dir: widget.dir, showAssignee: true, onTap: () => _open(list[i])),
                ),
        ),
      ]),
    );
  }

  Widget _filterChip(TaskStatus? s, String label) => Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: ChoiceChip(label: Text(label), selected: _filter == s, onSelected: (_) => setState(() => _filter = s)),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.me, required this.remaining, required this.done, required this.nextEvent});
  final Me me;
  final int remaining, done;
  final String? nextEvent;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 16, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text('مرحباً، ${me.title} 👋',
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
          IconButton(
            tooltip: 'حسابي',
            onPressed: () => showAccountSheet(context, me),
            icon: const Icon(Icons.account_circle_outlined, color: Colors.white),
          ),
        ]),
        const SizedBox(height: 2),
        const Text('مهامك اليومية والفعاليات', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
          child: IntrinsicHeight(
            child: Row(children: [
              _stat('مهام متبقية', '$remaining'),
              const VerticalDivider(),
              _stat('مكتملة', '$done'),
              const VerticalDivider(),
              _stat('الفعالية القادمة', nextEvent ?? '—'),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _stat(String label, String value) => Expanded(
        child: Column(children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.grey)),
          const SizedBox(height: 4),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.green)),
        ]),
      );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(text, style: const TextStyle(color: AppColors.grey, fontSize: 16)));
}
