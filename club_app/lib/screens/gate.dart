import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../session.dart';
import '../widgets.dart';
import 'home_shell.dart';
import 'login_screen.dart';

/// Signed out → login. Signed in → device check.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) return const Loading();
        final user = snap.data;
        if (user == null) return const LoginScreen();
        return DeviceGate(key: ValueKey(user.uid), uid: user.uid);
      },
    );
  }
}

enum _GateState { checking, approved, pending, failed }

/// Makes sure this phone is the approved one for the position.
class DeviceGate extends StatefulWidget {
  const DeviceGate({super.key, required this.uid});
  final String uid;

  @override
  State<DeviceGate> createState() => _DeviceGateState();
}

class _DeviceGateState extends State<DeviceGate> {
  _GateState _state = _GateState.checking;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _claim();
  }

  Future<void> _claim() async {
    setState(() => _state = _GateState.checking);
    try {
      await Session.pendingSetup; // first-time setup still writing the owner position
      final r = await Session.claimDevice();
      if (!mounted) return;
      setState(() => _state = r == ClaimResult.approved ? _GateState.approved : _GateState.pending);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _state = _GateState.failed;
        _error = errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return switch (_state) {
      _GateState.checking => const Loading(text: 'جارِ التحقق من الجهاز...'),
      _GateState.pending => MessageScreen(
          icon: Icons.phonelink_lock,
          title: 'بانتظار موافقة المسؤول',
          body: 'هذا المنصب مسجّل على جهاز آخر.\nأرسلنا طلباً للمسؤول، وبعد موافقته اضغط "تحقق مرة أخرى".',
          primaryLabel: 'تحقق مرة أخرى',
          onPrimary: _claim,
          secondaryLabel: 'تسجيل الخروج',
          onSecondary: Session.signOut,
        ),
      _GateState.failed => MessageScreen(
          icon: Icons.error_outline,
          title: 'تعذّر الدخول',
          body: _error,
          primaryLabel: 'حاول مرة أخرى',
          onPrimary: _claim,
          secondaryLabel: 'تسجيل الخروج',
          onSecondary: Session.signOut,
        ),
      _GateState.approved => SessionWatcher(uid: widget.uid),
    };
  }
}

/// Watches the position. If another phone gets approved, the rules start
/// rejecting this one → "logged in from another device".
class SessionWatcher extends StatefulWidget {
  const SessionWatcher({super.key, required this.uid});
  final String uid;

  @override
  State<SessionWatcher> createState() => _SessionWatcherState();
}

class _SessionWatcherState extends State<SessionWatcher> {
  late Stream<DocumentSnapshot<Map<String, dynamic>>> _stream;
  int _generation = 0;
  bool _replaced = false;
  bool _rechecking = false;

  @override
  void initState() {
    super.initState();
    _stream = db.doc('positions/${widget.uid}').snapshots();
  }

  /// A denied read can also mean this phone just re-signed in (password change).
  /// Re-claim silently; only if that fails was the phone really replaced.
  Future<void> _recheck() async {
    if (_rechecking) return;
    _rechecking = true;
    try {
      // Same sign-in as when we claimed → the lock moved to another phone. Don't fight it.
      if (await Session.currentAuthTime() == Session.lastClaimedAuthTime) {
        throw StateError('replaced');
      }
      await Session.claimDevice(requestIfDenied: false);
      if (!mounted) return;
      setState(() {
        _generation++;
        _stream = db.doc('positions/${widget.uid}').snapshots();
      });
    } catch (_) {
      if (mounted) setState(() => _replaced = true);
    } finally {
      _rechecking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_replaced) {
      return const MessageScreen(
        icon: Icons.devices_other,
        title: 'تم تسجيل الدخول من جهاز آخر',
        body: 'تمت الموافقة على جهاز آخر لهذا المنصب، لذلك أُغلقت الجلسة هنا.\nإذا كان هذا خطأ، تواصل مع المسؤول.',
        primaryLabel: 'حسناً',
        onPrimary: Session.signOut,
      );
    }
    return StreamBuilder(
      key: ValueKey(_generation),
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          scheduleMicrotask(_recheck);
          return const Loading();
        }
        final data = snap.data?.data();
        if (data == null) return const Loading();
        final me = Me(uid: widget.uid, title: data['title'] as String, role: data['role'] as String);
        return HomeShell(key: ValueKey('${me.role}-$_generation'), me: me);
      },
    );
  }
}
