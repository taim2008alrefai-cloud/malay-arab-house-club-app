import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../session.dart';
import '../theme.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _password = TextEditingController();
  final _positions = db.collection('publicPositions').orderBy('order').snapshots();
  Map<String, String> _emails = {};
  String? _positionId;
  bool _hide = true, _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emails[_positionId];
    if (email == null || _password.text.isEmpty) {
      setState(() => _error = 'اختر منصبك واكتب كلمة المرور');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.signIn(email, _password.text);
      // AuthGate takes over from here (device check).
    } on FirebaseAuthException catch (e) {
      setState(() => _error = switch (e.code) {
            'too-many-requests' => 'محاولات كثيرة، حاول بعد قليل',
            'network-request-failed' => 'تحقق من اتصال الإنترنت',
            _ => 'كلمة المرور غير صحيحة',
          });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// No positions yet → this is the first launch: create the owner account.
  Future<void> _setup() async {
    if (_password.text.length < 8) {
      setState(() => _error = 'كلمة المرور 8 أحرف على الأقل');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Session.setupOwner(_password.text);
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _setupCard() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('أول تشغيل: إنشاء حساب المالك',
            textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        const Text(
          'هذا الحساب لك أنت فقط، وسيُربط بهذا الجهاز. بعدها تضيف المناصب من لوحة الإدارة.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.grey, fontSize: 13, height: 1.5),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _password,
          obscureText: _hide,
          decoration: InputDecoration(
            labelText: 'كلمة مرور المالك (8 أحرف على الأقل)',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              onPressed: () => setState(() => _hide = !_hide),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.red)),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : _setup,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : const Text('إنشاء حساب المالك'),
        ),
      ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(children: [
              const CircleAvatar(
                radius: 52,
                backgroundColor: AppColors.green,
                child: Icon(Icons.mosque, size: 56, color: AppColors.gold),
              ),
              const SizedBox(height: 18),
              const Text('نادي البيت العربي الماليزي', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text('تسجيل الدخول', style: TextStyle(color: AppColors.grey)),
              const SizedBox(height: 28),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: StreamBuilder(
                    stream: _positions,
                    builder: (context, snap) {
                      if (snap.hasError) return const Text('تعذّر تحميل المناصب، تحقق من الإنترنت');
                      if (!snap.hasData) return const LinearProgressIndicator();
                      final docs = snap.data!.docs;
                      if (docs.isEmpty) return _setupCard();
                      _emails = {for (final d in docs) d.id: d.data()['loginEmail'] as String};
                      return _loginForm(DropdownButtonFormField<String>(
                        initialValue: _positionId,
                        decoration: const InputDecoration(labelText: 'المنصب', prefixIcon: Icon(Icons.badge_outlined)),
                        items: [
                          for (final d in docs)
                            DropdownMenuItem(value: d.id, child: Text(d.data()['title'] as String)),
                        ],
                        onChanged: (v) => setState(() => _positionId = v),
                      ));
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text('🔒 كل منصب يعمل على جهاز واحد فقط', style: TextStyle(fontSize: 12, color: AppColors.grey)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _loginForm(Widget dropdown) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('اختر منصبك للبدء', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 16),
                    dropdown,
                    const SizedBox(height: 14),
                    TextField(
                      controller: _password,
                      obscureText: _hide,
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'كلمة المرور',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _hide = !_hide),
                        ),
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.red)),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _login,
                      child: _busy
                          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                          : const Text('دخول إلى مهامي'),
                    ),
                  ]);
}
