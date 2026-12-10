import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';
import 'task_details_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.me, required this.dir});
  final Me me;
  final Dir dir;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _stream = db
      .collection('notifications')
      .where('to', isEqualTo: widget.me.uid)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots();

  static IconData _icon(String? type) => switch (type) {
        'task_assigned' => Icons.assignment_add,
        'task_status' => Icons.published_with_changes,
        'task_due' => Icons.alarm,
        'device_request' => Icons.phonelink_lock,
        'announcement' => Icons.campaign_outlined,
        _ => Icons.notifications_outlined,
      };

  Future<void> _markAllRead(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) async {
    final batch = db.batch();
    for (final d in docs.where((d) => d.data()['read'] != true)) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }

  Future<void> _open(QueryDocumentSnapshot<Map<String, dynamic>> doc) async {
    if (doc.data()['read'] != true) await doc.reference.update({'read': true});
    final taskId = doc.data()['taskId'] as String?;
    if (taskId == null) return;
    final snap = await db.doc('tasks/$taskId').get();
    if (!mounted) return;
    if (!snap.exists) {
      showSnack(context, 'هذه المهمة لم تعد موجودة');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TaskDetailsScreen(task: ClubTask.fromDoc(snap), me: widget.me, dir: widget.dir),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _stream,
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        return Scaffold(
          appBar: AppBar(
            title: const Text('الإشعارات'),
            actions: [
              if (docs.any((d) => d.data()['read'] != true))
                TextButton(
                  onPressed: () => _markAllRead(docs),
                  child: const Text('قراءة الكل', style: TextStyle(color: Colors.white)),
                ),
            ],
          ),
          body: snap.hasError
              ? Center(child: Text(errorText(snap.error!)))
              : !snap.hasData
                  ? const Center(child: CircularProgressIndicator())
                  : docs.isEmpty
                      ? const Center(child: Text('لا توجد إشعارات', style: TextStyle(color: AppColors.grey)))
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: docs.length,
                          separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
                          itemBuilder: (_, i) {
                            final d = docs[i].data();
                            final unread = d['read'] != true;
                            final at = (d['createdAt'] as Timestamp?)?.toDate();
                            return ListTile(
                              tileColor: unread ? AppColors.greenSoft.withValues(alpha: 0.5) : null,
                              leading: CircleAvatar(
                                backgroundColor: AppColors.greenSoft,
                                child: Icon(_icon(d['type'] as String?), color: AppColors.green),
                              ),
                              title: Text(
                                (d['title'] ?? '') as String,
                                style: TextStyle(fontWeight: unread ? FontWeight.w800 : FontWeight.w500),
                              ),
                              subtitle: Text('${d['body'] ?? ''}\n${formatDue(at)}'),
                              isThreeLine: true,
                              trailing: unread
                                  ? const CircleAvatar(radius: 5, backgroundColor: AppColors.gold)
                                  : null,
                              onTap: () => _open(docs[i]),
                            );
                          },
                        ),
        );
      },
    );
  }
}
