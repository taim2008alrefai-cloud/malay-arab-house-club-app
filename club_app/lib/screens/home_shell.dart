import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../main.dart' show scaffoldMessengerKey;
import '../models.dart';
import '../session.dart';
import '../widgets.dart';
import 'admin_screen.dart';
import 'create_task_screen.dart';
import 'notifications_screen.dart';
import 'tasks_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.me});
  final Me me;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  late Future<Dir> _dir;
  late final Stream<int> _unread;
  Stream<int>? _pendingDevices;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _alerts;

  @override
  void initState() {
    super.initState();
    final me = widget.me;
    _dir = Dir.load();
    _unread = db
        .collection('notifications')
        .where('to', isEqualTo: me.uid)
        .where('read', isEqualTo: false)
        .snapshots()
        .map((s) => s.size);
    if (me.isAdmin) {
      _pendingDevices = db
          .collection('deviceRequests')
          .where('status', isEqualTo: 'pending')
          .snapshots()
          .map((s) => s.size);
    }

    // Free plan = no push server. While the app is open, pop up new bell items.
    var first = true;
    _alerts = db
        .collection('notifications')
        .where('to', isEqualTo: me.uid)
        .orderBy('createdAt', descending: true)
        .limit(1)
        .snapshots()
        .listen((s) {
      if (first) {
        first = false; // ignore what was already there when the app opened
        return;
      }
      for (final c in s.docChanges) {
        if (c.type != DocumentChangeType.added) continue;
        final d = c.doc.data();
        if (d == null) continue;
        scaffoldMessengerKey.currentState?.showSnackBar(
          SnackBar(content: Text('🔔 ${d['title'] ?? ''}\n${d['body'] ?? ''}')),
        );
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _alerts?.cancel();
    super.dispose();
  }

  Widget _badgeIcon(Stream<int>? stream, IconData icon) => StreamBuilder<int>(
        stream: stream,
        builder: (context, s) => Badge(
          isLabelVisible: (s.data ?? 0) > 0,
          label: Text('${s.data ?? 0}'),
          child: Icon(icon),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return FutureBuilder<Dir>(
      future: _dir,
      builder: (context, snap) {
        if (snap.hasError) {
          return MessageScreen(
            icon: Icons.wifi_off,
            title: 'تعذّر التحميل',
            body: errorText(snap.error!),
            primaryLabel: 'حاول مرة أخرى',
            onPrimary: () => setState(() => _dir = Dir.load()),
          );
        }
        if (!snap.hasData) return const Loading();
        final dir = snap.data!;

        final pages = <Widget>[
          TasksScreen(me: me, dir: dir, mine: true),
          TasksScreen(me: me, dir: dir, mine: false),
          NotificationsScreen(me: me, dir: dir),
          if (me.isAdmin) AdminScreen(me: me, onPositionsChanged: () => setState(() => _dir = Dir.load())),
        ];

        return Scaffold(
          body: IndexedStack(index: _index, children: pages),
          floatingActionButton: me.isAdmin && _index < 2
              ? FloatingActionButton.extended(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => CreateTaskScreen(me: me, dir: dir)),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('مهمة جديدة'),
                )
              : null,
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.assignment_ind_outlined),
                selectedIcon: Icon(Icons.assignment_ind),
                label: 'مهامي',
              ),
              const NavigationDestination(
                icon: Icon(Icons.checklist_outlined),
                selectedIcon: Icon(Icons.checklist),
                label: 'كل المهام',
              ),
              NavigationDestination(
                icon: _badgeIcon(_unread, Icons.notifications_outlined),
                label: 'الإشعارات',
              ),
              if (me.isAdmin)
                NavigationDestination(
                  icon: _badgeIcon(_pendingDevices, Icons.admin_panel_settings_outlined),
                  label: 'الإدارة',
                ),
            ],
          ),
        );
      },
    );
  }
}
