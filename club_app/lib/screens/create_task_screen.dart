import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// Admins only. The assigned position gets a notification automatically.
class CreateTaskScreen extends StatefulWidget {
  const CreateTaskScreen({super.key, required this.me, required this.dir});
  final Me me;
  final Dir dir;

  @override
  State<CreateTaskScreen> createState() => _CreateTaskScreenState();
}

class _CreateTaskScreenState extends State<CreateTaskScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _category = TextEditingController(text: 'فعالية');
  final _newItem = TextEditingController();
  final List<String> _items = [];
  String? _assignee, _eventId;
  DateTime? _due;
  bool _urgent = false, _saving = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _category, _newItem]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDue() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _due ?? now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 16, minute: 0));
    if (time == null) return;
    setState(() => _due = DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  void _addItem() {
    final text = _newItem.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _items.add(text);
      _newItem.clear();
    });
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty || _assignee == null || _due == null) {
      showSnack(context, 'اكتب العنوان واختر المنصب والموعد');
      return;
    }
    setState(() => _saving = true);
    try {
      final ref = await db.collection('tasks').add({
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category': _category.text.trim().isEmpty ? 'مهمة' : _category.text.trim(),
        'assignedTo': _assignee,
        'createdBy': widget.me.uid,
        'eventId': _eventId,
        'priority': _urgent ? 'urgent' : 'normal',
        'dueDate': Timestamp.fromDate(_due!),
        'status': TaskStatus.notStarted.id,
        'checklist': [for (final i in _items) {'text': i, 'done': false}],
        'notes': '',
        'attachments': [],
        'createdAt': FieldValue.serverTimestamp(),
      });
      await Session.notify(
        to: _assignee!,
        type: 'task_assigned',
        title: 'مهمة جديدة عليك',
        body: '${_title.text.trim()} • ${formatDue(_due)}',
        taskId: ref.id,
      );
      if (!mounted) return;
      showSnack(context, 'تمت إضافة المهمة وإشعار ${widget.dir.pos(_assignee)} ✓');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnack(context, 'تعذّر الحفظ: ${errorText(e)}');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dir = widget.dir;
    const gap = SizedBox(height: 14);
    return Scaffold(
      appBar: AppBar(title: const Text('مهمة جديدة')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'عنوان المهمة *')),
        gap,
        TextField(controller: _desc, maxLines: 3, decoration: const InputDecoration(labelText: 'الوصف')),
        gap,
        DropdownButtonFormField<String>(
          initialValue: _assignee,
          decoration: const InputDecoration(labelText: 'إسناد إلى منصب *', prefixIcon: Icon(Icons.person_outline)),
          items: [
            for (final e in dir.positions.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _assignee = v),
        ),
        gap,
        DropdownButtonFormField<String?>(
          initialValue: _eventId,
          decoration: const InputDecoration(labelText: 'الفعالية', prefixIcon: Icon(Icons.event_outlined)),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('بدون فعالية')),
            for (final e in dir.events.entries) DropdownMenuItem<String?>(value: e.key, child: Text(e.value)),
          ],
          onChanged: (v) => setState(() => _eventId = v),
        ),
        gap,
        TextField(controller: _category, decoration: const InputDecoration(labelText: 'التصنيف (فعالية، مشتريات وضيافة...)')),
        gap,
        OutlinedButton.icon(
          onPressed: _pickDue,
          icon: const Icon(Icons.schedule),
          label: Text(_due == null ? 'اختر الموعد *' : formatDue(_due)),
        ),
        SwitchListTile(
          value: _urgent,
          onChanged: (v) => setState(() => _urgent = v),
          title: const Text('مهم جداً'),
          activeThumbColor: AppColors.red,
          contentPadding: EdgeInsets.zero,
        ),
        const Divider(),
        const Text('قائمة التحقق (اختياري)', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final (i, item) in _items.indexed)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.check_box_outline_blank),
            title: Text(item),
            trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => _items.removeAt(i))),
          ),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _newItem,
              onSubmitted: (_) => _addItem(),
              decoration: const InputDecoration(hintText: 'مثال: فحص سماعات القاعة'),
            ),
          ),
          IconButton.filled(onPressed: _addItem, icon: const Icon(Icons.add)),
        ]),
        const SizedBox(height: 90),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('إضافة المهمة وإشعار المسؤول عنها'),
          ),
        ),
      ),
    );
  }
}
