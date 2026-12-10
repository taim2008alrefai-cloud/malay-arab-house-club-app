import 'package:club_app/models.dart';
import 'package:club_app/theme.dart';
import 'package:flutter_test/flutter_test.dart';

ClubTask task(String id, {bool urgent = false, DateTime? due, TaskStatus status = TaskStatus.notStarted}) => ClubTask(
      id: id,
      title: id,
      description: '',
      assignedTo: 'events_lead',
      createdBy: 'president',
      category: 'فعالية',
      priority: urgent ? 'urgent' : 'normal',
      eventId: null,
      dueDate: due,
      status: status,
      checklist: [],
      notes: '',
    );

void main() {
  final now = DateTime(2026, 12, 10, 9);

  test('formatDue: today / tomorrow / other day, 12h Arabic', () {
    expect(formatDue(DateTime(2026, 12, 10, 16, 0), now: now), 'اليوم، 4:00 مساءً');
    expect(formatDue(DateTime(2026, 12, 11, 12, 30), now: now), 'غداً، 12:30 مساءً');
    expect(formatDue(DateTime(2026, 12, 15, 9, 5), now: now), '15/12، 9:05 صباحاً');
    expect(formatDue(null), 'بدون موعد');
  });

  test('My tasks order: urgent first, then nearest due date', () {
    final list = [
      task('late-normal', due: DateTime(2026, 12, 20)),
      task('soon-normal', due: DateTime(2026, 12, 11)),
      task('late-urgent', urgent: true, due: DateTime(2026, 12, 25)),
    ]..sort(byUrgencyThenDue);
    expect(list.map((t) => t.id), ['late-urgent', 'soon-normal', 'late-normal']);
  });

  test('status ids match the server rules', () {
    expect(TaskStatus.values.map((s) => s.id), ['not_started', 'in_progress', 'waiting', 'done']);
    expect(TaskStatus.fromId('bogus'), TaskStatus.notStarted);
  });

  test('admins manage members; only the owner manages admins; nobody resets self', () {
    const owner = Me(uid: 'owner', title: 'المالك', role: 'owner');
    const president = Me(uid: 'president', title: 'رئيس النادي', role: 'admin');
    expect(owner.canManage('president', 'admin'), isTrue);
    expect(president.canManage('treasurer', 'member'), isTrue);
    expect(president.canManage('vice_president', 'admin'), isFalse);
    expect(president.canManage('president', 'admin'), isFalse);
  });
}
