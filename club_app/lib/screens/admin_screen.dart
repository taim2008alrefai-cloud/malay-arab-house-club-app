import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// Admins: approve/reject new phones. Owner also: add positions.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.me, required this.onPositionsChanged});
  final Me me;
  final VoidCallback onPositionsChanged;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _requests =
      db.collection('deviceRequests').where('status', isEqualTo: 'pending').snapshots();
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _positions =
      db.collection('positions').orderBy('order').snapshots();

  Future<void> _run(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) showSnack(context, done);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e));
    }
  }

  Future<void> _createPosition() async {
    final key = TextEditingController(), title = TextEditingController(), pw = TextEditingController();
    var role = 'member';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setD) => AlertDialog(
          title: const Text('إضافة منصب جديد'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, decoration: const InputDecoration(labelText: 'اسم المنصب (مثال: رئيس النادي)')),
              const SizedBox(height: 10),
              TextField(
                controller: key,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'معرّف بالإنجليزي (مثال: president)'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: role,
                decoration: const InputDecoration(labelText: 'الصلاحية'),
                items: const [
                  DropdownMenuItem(value: 'member', child: Text('عضو')),
                  DropdownMenuItem(value: 'admin', child: Text('مسؤول')),
                ],
                onChanged: (v) => setD(() => role = v ?? 'member'),
              ),
              const SizedBox(height: 10),
              TextField(controller: pw, decoration: const InputDecoration(labelText: 'كلمة المرور (8 أحرف على الأقل)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('إضافة')),
          ],
        ),
      ),
    );
    final k = key.text.trim().toLowerCase(), t = title.text.trim(), p = pw.text;
    for (final c in [key, title, pw]) {
      c.dispose();
    }
    if (ok != true) return;
    if (!RegExp(r'^[a-z0-9_]{3,30}$').hasMatch(k) || t.isEmpty || p.length < 8) {
      if (mounted) showSnack(context, 'تحقق من الحقول: معرّف إنجليزي 3 أحرف+، اسم، كلمة مرور 8+');
      return;
    }
    await _run(() async {
      await Session.createPosition(key: k, title: t, role: role, password: p);
      widget.onPositionsChanged();
    }, 'تمت إضافة "$t" ✓ أعطِ صاحبه كلمة المرور');
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return Scaffold(
      appBar: AppBar(title: const Text('لوحة الإدارة')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const _Title('طلبات دخول من أجهزة جديدة'),
        StreamBuilder(
          stream: _requests,
          builder: (context, snap) {
            if (snap.hasError) return Text(errorText(snap.error!));
            if (!snap.hasData) return const LinearProgressIndicator();
            final docs = snap.data!.docs;
            if (docs.isEmpty) {
              return const Card(child: ListTile(leading: Icon(Icons.verified_user_outlined), title: Text('لا توجد طلبات')));
            }
            return Column(children: [
              for (final d in docs)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(d.data()['positionTitle'] as String? ?? '—',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text('يحاول الدخول من: ${d.data()['deviceName'] ?? '—'}',
                          style: const TextStyle(color: AppColors.grey)),
                      const SizedBox(height: 4),
                      const Text('عند الموافقة، يخرج الجهاز القديم تلقائياً.',
                          style: TextStyle(color: AppColors.grey, fontSize: 12)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _run(() => Session.approveDevice(d.id, d.data(), me.uid), 'تمت الموافقة ✓'),
                            child: const Text('موافقة'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _run(() => Session.rejectDevice(d.id, me.uid), 'تم الرفض'),
                            child: const Text('رفض'),
                          ),
                        ),
                      ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
        const SizedBox(height: 12),
        const _Title('المناصب'),
        const Text(
          'لتسليم منصب لشخص جديد: أعطه كلمة المرور، وعندما يدخل يظهر طلبه هنا، وافق عليه. بعدها يغيّر كلمة المرور من "حسابي".',
          style: TextStyle(color: AppColors.grey, fontSize: 12, height: 1.5),
        ),
        const SizedBox(height: 8),
        StreamBuilder(
          stream: _positions,
          builder: (context, snap) {
            if (snap.hasError) return Text(errorText(snap.error!));
            if (!snap.hasData) return const LinearProgressIndicator();
            return Card(
              child: Column(children: [
                for (final d in snap.data!.docs)
                  Builder(builder: (_) {
                    final p = d.data();
                    final role = p['role'] as String? ?? 'member';
                    final device = p['deviceName'] as String?;
                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor: role == 'member' ? AppColors.greySoft : AppColors.goldSoft,
                        child: Icon(role == 'member' ? Icons.person_outline : Icons.shield_outlined,
                            color: role == 'member' ? AppColors.grey : AppColors.gold),
                      ),
                      title: Text(p['title'] as String? ?? d.id),
                      subtitle: Text('${roleLabel(role)} • ${device ?? 'لم يدخل بعد'}'),
                    );
                  }),
              ]),
            );
          },
        ),
        if (me.isOwner) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _createPosition,
            icon: const Icon(Icons.add),
            label: const Text('إضافة منصب جديد'),
          ),
        ],
      ]),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8, top: 4),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );
}
