import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../theme.dart';
import '../widgets.dart';

/// "حسابي": change password + sign out.
Future<void> showAccountSheet(BuildContext context, Me me) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _AccountSheet(me: me),
    );

class _AccountSheet extends StatefulWidget {
  const _AccountSheet({required this.me});
  final Me me;

  @override
  State<_AccountSheet> createState() => _AccountSheetState();
}

class _AccountSheetState extends State<_AccountSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  bool _busy = false;
  String? _error;
  String? _topic;
  bool _topicBusy = false;

  Future<void> _enablePush() async {
    setState(() => _topicBusy = true);
    try {
      final t = await Session.myPushTopic();
      if (mounted) setState(() => _topic = t);
    } catch (e) {
      if (mounted) showSnack(context, errorText(e));
    } finally {
      if (mounted) setState(() => _topicBusy = false);
    }
  }

  Widget _pushSection() {
    final t = _topic;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.greySoft, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('🔔 إشعارات على شاشة القفل', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        const Text('تصلك حتى والتطبيق مغلق، عبر تطبيق ntfy المجاني.',
            style: TextStyle(color: AppColors.grey, fontSize: 12)),
        const SizedBox(height: 10),
        if (t == null)
          OutlinedButton(
            onPressed: _topicBusy ? null : _enablePush,
            child: Text(_topicBusy ? '...' : 'تفعيل'),
          )
        else ...[
          const Text(
            '1. ثبّت تطبيق ntfy من المتجر\n'
            '2. اضغط + (Subscribe to topic)\n'
            '3. الصق هذا الاسم واضغط Subscribe',
            style: TextStyle(fontSize: 13, height: 1.7),
          ),
          const SizedBox(height: 8),
          SelectableText(t, textDirection: TextDirection.ltr, textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: t));
                  if (mounted) showSnack(context, 'تم النسخ ✓');
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('نسخ الاسم'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  await Session.push(t, 'تجربة ✓', 'الإشعارات تعمل، ${widget.me.title}');
                  if (mounted) showSnack(context, 'أُرسل إشعار تجربة');
                },
                child: const Text('إشعار تجربة'),
              ),
            ),
          ]),
          const SizedBox(height: 6),
          const Text('لا تشارك هذا الاسم مع أحد.', textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey, fontSize: 11)),
        ],
      ]),
    );
  }

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    super.dispose();
  }

  Future<void> _change() async {
    if (_next.text.length < 8) {
      setState(() => _error = 'كلمة المرور الجديدة 8 أحرف على الأقل');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.changePassword(_current.text, _next.text);
      if (!mounted) return;
      Navigator.pop(context);
      showSnack(context, 'تم تغيير كلمة المرور ✓');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.me.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text(roleLabel(widget.me.role), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey)),
        const SizedBox(height: 14),
        _pushSection(),
        const SizedBox(height: 14),
        if (!widget.me.isOwner)
          const Text('كلمة المرور يغيّرها مالك النادي من لوحة الإدارة.',
              textAlign: TextAlign.center, style: TextStyle(color: AppColors.grey, fontSize: 12))
        else ...[
          const Text('تغيير كلمة مرور المالك', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          TextField(controller: _current, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الحالية')),
          const SizedBox(height: 10),
          TextField(controller: _next, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة')),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.red)),
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _change,
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : const Text('حفظ كلمة المرور'),
          ),
        ],
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: () {
            Navigator.pop(context);
            Session.signOut();
          },
          icon: const Icon(Icons.logout, color: AppColors.red),
          label: const Text('تسجيل الخروج', style: TextStyle(color: AppColors.red)),
        ),
      ]),
      ),
    );
  }
}
