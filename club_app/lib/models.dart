import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

enum TaskStatus {
  notStarted('not_started', 'لم تبدأ', AppColors.grey, AppColors.greySoft),
  inProgress('in_progress', 'قيد التنفيذ', Color(0xFF9A7A10), AppColors.goldSoft),
  waiting('waiting', 'بانتظار', Color(0xFFB4571A), Color(0xFFFCE7D6)),
  done('done', 'مكتملة', AppColors.green, AppColors.greenSoft);

  const TaskStatus(this.id, this.label, this.color, this.background);
  final String id;
  final String label;
  final Color color;
  final Color background;

  static TaskStatus fromId(String? id) =>
      TaskStatus.values.firstWhere((s) => s.id == id, orElse: () => TaskStatus.notStarted);
}

class ChecklistItem {
  ChecklistItem(this.text, this.done);
  final String text;
  bool done;

  factory ChecklistItem.fromMap(Map<String, dynamic> m) =>
      ChecklistItem((m['text'] ?? '') as String, (m['done'] ?? false) as bool);
  Map<String, dynamic> toMap() => {'text': text, 'done': done};
}

class ClubTask {
  ClubTask({
    required this.id,
    required this.title,
    required this.description,
    required this.assignedTo,
    required this.createdBy,
    required this.category,
    required this.priority,
    required this.eventId,
    required this.dueDate,
    required this.status,
    required this.checklist,
    required this.notes,
  });

  final String id, title, description, assignedTo, createdBy, category, priority, notes;
  final String? eventId;
  final DateTime? dueDate;
  final TaskStatus status;
  final List<ChecklistItem> checklist;

  bool get isUrgent => priority == 'urgent';
  bool get isDone => status == TaskStatus.done;
  bool get isOverdue => !isDone && dueDate != null && dueDate!.isBefore(DateTime.now());

  factory ClubTask.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ClubTask(
      id: doc.id,
      title: (d['title'] ?? '') as String,
      description: (d['description'] ?? '') as String,
      assignedTo: (d['assignedTo'] ?? '') as String,
      createdBy: (d['createdBy'] ?? '') as String,
      category: (d['category'] ?? 'مهمة') as String,
      priority: (d['priority'] ?? 'normal') as String,
      eventId: d['eventId'] as String?,
      dueDate: (d['dueDate'] as Timestamp?)?.toDate(),
      status: TaskStatus.fromId(d['status'] as String?),
      checklist: ((d['checklist'] ?? []) as List)
          .map((e) => ChecklistItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: (d['notes'] ?? '') as String,
    );
  }
}

/// Urgent first, then nearest due date.
int byUrgencyThenDue(ClubTask a, ClubTask b) {
  if (a.isUrgent != b.isUrgent) return a.isUrgent ? -1 : 1;
  final far = DateTime(3000);
  return (a.dueDate ?? far).compareTo(b.dueDate ?? far);
}

/// The signed-in position.
class Me {
  const Me({required this.uid, required this.title, required this.role});
  final String uid, title, role;
  bool get isOwner => role == 'owner';
  bool get isAdmin => role == 'owner' || role == 'admin';

  /// Same rule as the server: admins manage members, only the owner manages admins.
  bool canManage(String targetId, String targetRole) {
    if (targetId == uid) return false;
    if (isOwner) return true;
    return role == 'admin' && targetRole == 'member';
  }
}

String roleLabel(String role) => switch (role) {
      'owner' => 'المالك',
      'admin' => 'مسؤول',
      _ => 'عضو',
    };

/// Position titles and event titles, loaded once after login.
class Dir {
  Dir(this.positions, this.events, this.nextEvent);
  final Map<String, String> positions; // id -> title (ordered)
  final Map<String, String> events; // id -> title
  final String? nextEvent;

  String pos(String? id) => positions[id] ?? '—';
  String? event(String? id) => id == null ? null : events[id];

  static Future<Dir> load() async {
    final db = FirebaseFirestore.instance;
    final p = await db.collection('publicPositions').orderBy('order').get();
    final e = await db.collection('events').orderBy('date').get();
    final now = DateTime.now();
    String? next;
    for (final doc in e.docs) {
      final date = (doc.data()['date'] as Timestamp?)?.toDate();
      if (date != null && date.isAfter(now)) {
        next = doc.data()['title'] as String?;
        break;
      }
    }
    return Dir(
      {for (final d in p.docs) d.id: (d.data()['title'] ?? d.id) as String},
      {for (final d in e.docs) d.id: (d.data()['title'] ?? '') as String},
      next,
    );
  }
}
