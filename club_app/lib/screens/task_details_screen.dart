import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({super.key, required this.task, required this.me, required this.dir});
  final ClubTask task;
  final Me me;
  final Dir dir;

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  late TaskStatus _status = widget.task.status;
  late final List<ChecklistItem> _checklist =
      widget.task.checklist.map((c) => ChecklistItem(c.text, c.done)).toList();
  late final _notes = TextEditingController(text: widget.task.notes);
  bool _saving = false;

  bool get _canEdit => widget.me.isAdmin || widget.task.assignedTo == widget.me.uid;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final t = widget.task;
      await db.doc('tasks/${t.id}').update({
        'status': _status.id,
        'checklist': _checklist.map((c) => c.toMap()).toList(),
        'notes': _notes.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      final statusChanged = _status != t.status;
      if (statusChanged) {
        // Assignee updated → tell the admin who created it. Admin updated → tell the assignee.
        final to = widget.me.uid == t.assignedTo ? t.createdBy : t.assignedTo;
        await Session.notify(
          to: to,
          type: 'task_status',
          title: '${_status.label}: ${t.title}',
          body: '${widget.me.title} حدّث حالة المهمة',
          taskId: t.id,
        );
      }
      if (!mounted) return;
      showSnack(context, statusChanged ? 'تم التحديث وإشعار المسؤول ✓' : 'تم الحفظ ✓');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, 'تعذّر الحفظ: ${errorText(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('حذف المهمة؟'),
        content: Text('سيتم حذف "${widget.task.title}" نهائياً.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حذف', style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true) return;
    await db.doc('tasks/${widget.task.id}').delete();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final dir = widget.dir;
    final event = dir.event(t.eventId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تفاصيل المهمة'),
        actions: [
          if (widget.me.isAdmin) IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline), tooltip: 'حذف'),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(t.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text('بواسطة: ${dir.pos(t.createdBy)}', style: const TextStyle(color: AppColors.grey)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Tag(event == null ? t.category : '${t.category}: $event'),
          if (t.isUrgent) const Tag('مهم جداً', color: AppColors.red, background: AppColors.redSoft),
          Tag('المسؤول عنها: ${dir.pos(t.assignedTo)}', color: AppColors.grey, background: AppColors.greySoft),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.schedule, size: 18, color: t.isOverdue ? AppColors.red : AppColors.grey),
          const SizedBox(width: 6),
          Text(formatDue(t.dueDate), style: TextStyle(color: t.isOverdue ? AppColors.red : AppColors.grey)),
        ]),
        if (t.description.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(t.description, style: const TextStyle(height: 1.6)),
        ],
        const SizedBox(height: 12),

        // ---- status ----
        _Section(
          title: 'الحالة الحالية',
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final s in TaskStatus.values)
              ChoiceChip(
                label: Text(s.label),
                selected: _status == s,
                selectedColor: s.background,
                labelStyle: TextStyle(color: _status == s ? s.color : null, fontWeight: FontWeight.w600),
                onSelected: _canEdit ? (_) => setState(() => _status = s) : null,
              ),
          ]),
        ),

        // ---- checklist ----
        if (_checklist.isNotEmpty)
          _Section(
            title: 'قائمة التحقق',
            child: Column(children: [
              for (final item in _checklist)
                CheckboxListTile(
                  value: item.done,
                  title: Text(item.text),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: _canEdit ? (v) => setState(() => item.done = v ?? false) : null,
                ),
            ]),
          ),

        // ---- notes ----
        _Section(
          title: 'ملاحظات',
          child: TextField(
            controller: _notes,
            enabled: _canEdit,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'أضف ملاحظة...'),
          ),
        ),
        const SizedBox(height: 80),
      ]),
      bottomNavigationBar: _canEdit
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                      : Text(widget.task.assignedTo == widget.me.uid
                          ? 'تحديث حالة المهمة وإشعار المسؤول'
                          : 'حفظ التغييرات'),
                ),
              ),
            )
          : null,
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            child,
          ]),
        ),
      );
}
