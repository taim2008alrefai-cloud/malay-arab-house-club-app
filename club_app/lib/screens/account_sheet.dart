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
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.me.title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        Text(roleLabel(widget.me.role), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.grey)),
        const SizedBox(height: 18),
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
    );
  }
}
