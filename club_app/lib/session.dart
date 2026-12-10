import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

final db = FirebaseFirestore.instance;

const emailDomain = 'club.local';
const ownerEmail = 'owner@$emailDomain';

/// Lock-screen notifications go through ntfy.sh (free, no server of our own).
const ntfyServer = 'https://ntfy.sh';
const webAppUrl = 'https://taim2008alrefai-cloud.github.io/malay-arab-house-club-app/';

enum ClaimResult { approved, pending }

class Session {
  static const _deviceKey = 'device_id';

  /// Set while first-time setup runs, so the device check waits for it.
  static Future<void>? pendingSetup;

  /// A random id created once per phone install. Used for the one-phone lock.
  static Future<String> deviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceKey);
    if (id == null) {
      id = const Uuid().v4();
      await prefs.setString(_deviceKey, id);
    }
    return id;
  }

  /// Shown to admins in the approval request, e.g. "Samsung SM-S918B".
  static Future<String> deviceName() async {
    try {
      final info = DeviceInfoPlugin();
      if (kIsWeb) {
        final w = await info.webBrowserInfo;
        return 'متصفح ${w.browserName.name} (${w.platform ?? ''})';
      }
      if (defaultTargetPlatform == TargetPlatform.android) {
        final a = await info.androidInfo;
        return '${a.manufacturer} ${a.model}';
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final i = await info.iosInfo;
        return i.model;
      }
    } catch (_) {}
    return 'جهاز غير معروف';
  }

  /// auth_time this phone last claimed with. If the current sign-in still has
  /// this value and reads get denied, another phone was approved.
  static int? lastClaimedAuthTime;

  static Future<int> currentAuthTime() => _authTime(FirebaseAuth.instance.currentUser!);

  /// auth_time of the current sign-in (seconds). Same value the rules compare.
  static Future<int> _authTime(User user) async {
    final t = await user.getIdTokenResult();
    return (t.claims?['auth_time'] as num).toInt();
  }

  static Future<void> signIn(String email, String password) =>
      FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: password);

  static Future<void> signOut() => FirebaseAuth.instance.signOut();

  /// Try to make this phone the approved one.
  /// Works if the position is free or already locked to this phone.
  /// Otherwise (another phone holds it) files a request for an admin,
  /// unless [requestIfDenied] is false.
  static Future<ClaimResult> claimDevice({bool requestIfDenied = true}) async {
    final user = FirebaseAuth.instance.currentUser!;
    final uid = user.uid;
    final authTime = await _authTime(user);
    final id = await deviceId();
    final name = await deviceName();
    try {
      await db.doc('positions/$uid').update({
        'lockedDeviceId': id,
        'deviceName': name,
        'sessionAuthTime': authTime,
      });
      lastClaimedAuthTime = authTime;
      return ClaimResult.approved;
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied' || !requestIfDenied) rethrow;
    }
    final pub = await db.doc('publicPositions/$uid').get();
    await db.doc('deviceRequests/${uid}_$id').set({
      'positionId': uid,
      'positionTitle': pub.data()?['title'] ?? '',
      'deviceId': id,
      'deviceName': name,
      'authTime': authTime,
      'status': 'pending',
      'requestedAt': FieldValue.serverTimestamp(),
    });
    return ClaimResult.pending;
  }

  /// First-time setup: creates the owner account and locks it to this phone.
  static Future<void> setupOwner(String password) async {
    final done = Completer<void>();
    pendingSetup = done.future;
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: ownerEmail, password: password);
      final user = cred.user!;
      final batch = db.batch();
      batch.set(db.doc('positions/${user.uid}'), {
        'title': 'المالك',
        'role': 'owner',
        'order': 0,
        'active': true,
        'lockedDeviceId': await deviceId(),
        'deviceName': await deviceName(),
        'sessionAuthTime': lastClaimedAuthTime = await _authTime(user),
      });
      batch.set(db.doc('publicPositions/${user.uid}'), {
        'title': 'المالك',
        'loginEmail': ownerEmail,
        'order': 0,
      });
      await batch.commit();
    } finally {
      done.complete();
      pendingSetup = null;
    }
  }

  /// Owner adds a position. The account is created on a second Firebase
  /// instance so the owner stays signed in.
  static Future<void> createPosition({
    required String key,
    required String title,
    required String role,
    required String password,
    int order = 50,
  }) async {
    final email = '$key@$emailDomain';
    final helperAuth = await _helperAuth();
    final cred = await helperAuth.createUserWithEmailAndPassword(email: email, password: password);
    final uid = cred.user!.uid;
    await helperAuth.signOut();

    final batch = db.batch();
    batch.set(db.doc('positions/$uid'), {
      'title': title,
      'role': role,
      'order': order,
      'active': true,
      'lockedDeviceId': null,
      'deviceName': null,
      'sessionAuthTime': null,
      'minAuthTime': 0,
    });
    batch.set(db.doc('publicPositions/$uid'), {'title': title, 'loginEmail': email, 'order': order});
    batch.set(db.doc('positionSecrets/$uid'), {'password': password, 'updatedAt': FieldValue.serverTimestamp()});
    await batch.commit();
  }

  /// Second Firebase instance, so the owner can act on another account
  /// without being signed out.
  static Future<FirebaseAuth> _helperAuth() async {
    FirebaseApp helper;
    try {
      helper = Firebase.app('creator');
    } catch (_) {
      helper = await Firebase.initializeApp(name: 'creator', options: Firebase.app().options);
    }
    return FirebaseAuth.instanceFor(app: helper);
  }

  /// Owner only: the saved password of a position (null if created before the vault existed).
  static Future<String?> savedPassword(String uid) async =>
      (await db.doc('positionSecrets/$uid').get()).data()?['password'] as String?;

  /// Owner only: rename a position everywhere.
  static Future<void> renamePosition(String uid, String title) {
    final batch = db.batch();
    batch.update(db.doc('positions/$uid'), {'title': title});
    batch.update(db.doc('publicPositions/$uid'), {'title': title});
    return batch.commit();
  }

  /// Owner only: set a new password for a position (e.g. handing it to a new person).
  /// The phone currently using it is signed out right away, and the next
  /// phone that signs in with the new password takes the position.
  static Future<void> resetPositionPassword({
    required String uid,
    required String newPassword,
    String? currentPassword,
  }) async {
    final current = currentPassword ?? await savedPassword(uid);
    if (current == null) throw StateError('no-current-password');
    final email = (await db.doc('publicPositions/$uid').get()).data()?['loginEmail'] as String;
    final auth = await _helperAuth();
    try {
      final cred = await auth.signInWithEmailAndPassword(email: email, password: current);
      await cred.user!.updatePassword(newPassword);
      await auth.signOut();
      // Sign in once with the new password: only sign-ins from now on may claim the position.
      final fresh = await auth.signInWithEmailAndPassword(email: email, password: newPassword);
      final cutoff = await _authTime(fresh.user!);
      final batch = db.batch();
      batch.update(db.doc('positions/$uid'), {
        'lockedDeviceId': null,
        'deviceName': null,
        'sessionAuthTime': null,
        'minAuthTime': cutoff,
      });
      batch.set(db.doc('positionSecrets/$uid'), {'password': newPassword, 'updatedAt': FieldValue.serverTimestamp()});
      await batch.commit();
    } finally {
      await auth.signOut();
    }
  }

  /// Admin approves a phone: it becomes the approved one, the old phone is cut off.
  static Future<void> approveDevice(String requestId, Map<String, dynamic> req, String adminUid) async {
    final batch = db.batch();
    batch.update(db.doc('positions/${req['positionId']}'), {
      'lockedDeviceId': req['deviceId'],
      'deviceName': req['deviceName'],
      'sessionAuthTime': req['authTime'],
    });
    batch.update(db.doc('deviceRequests/$requestId'), {
      'status': 'approved',
      'decidedBy': adminUid,
      'decidedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  static Future<void> rejectDevice(String requestId, String adminUid) =>
      db.doc('deviceRequests/$requestId').update({
        'status': 'rejected',
        'decidedBy': adminUid,
        'decidedAt': FieldValue.serverTimestamp(),
      });

  /// Owner changes their own password. Re-authenticating starts a new sign-in session,
  /// so the phone re-claims its (own) lock right after.
  static Future<void> changePassword(String current, String next) async {
    final user = FirebaseAuth.instance.currentUser!;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: current),
    );
    await user.updatePassword(next);
    await claimDevice(requestIfDenied: false);
  }

  /// This position's secret ntfy channel, created the first time it's needed.
  static Future<String> myPushTopic() async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ref = db.doc('pushTopics/$uid');
    final existing = (await ref.get()).data()?['topic'] as String?;
    if (existing != null) return existing;
    final topic = 'baitarabi-${const Uuid().v4().replaceAll('-', '')}';
    await ref.set({'topic': topic});
    return topic;
  }

  /// Sends a lock-screen notification through ntfy. Never throws.
  static Future<void> push(String topic, String title, String message) async {
    try {
      await http
          .post(
            Uri.parse(ntfyServer),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'topic': topic, 'title': title, 'message': message, 'click': webAppUrl}),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {}
  }

  /// In-app notification (the 🔔 bell) + lock-screen push if the person set up ntfy.
  static Future<void> notify({
    required String to,
    required String type,
    required String title,
    required String body,
    String? taskId,
  }) async {
    final from = FirebaseAuth.instance.currentUser!.uid;
    if (to == from) return;
    try {
      final topic = (await db.doc('pushTopics/$to').get()).data()?['topic'] as String?;
      // Short text only: ntfy is a third-party server.
      if (topic != null) unawaited(push(topic, title, body.length > 80 ? '${body.substring(0, 80)}…' : body));
    } catch (_) {}
    await db.collection('notifications').add({
      'to': to,
      'from': from,
      'type': type,
      'title': title,
      'body': body,
      'taskId': taskId,
      'read': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

String errorText(Object e) {
  if (e is FirebaseAuthException) {
    return switch (e.code) {
      'wrong-password' || 'invalid-credential' => 'كلمة المرور غير صحيحة',
      'weak-password' => 'كلمة المرور ضعيفة، 8 أحرف على الأقل',
      'email-already-in-use' => 'هذا المعرّف مستخدم، اختر معرّفاً آخر',
      'too-many-requests' => 'محاولات كثيرة، حاول بعد قليل',
      'network-request-failed' => 'تحقق من اتصال الإنترنت',
      _ => e.message ?? e.code,
    };
  }
  if (e is FirebaseException) {
    if (e.code == 'permission-denied') return 'ليس لديك صلاحية لهذا الإجراء';
    return e.message ?? e.code;
  }
  if (e is StateError && e.message == 'no-current-password') {
    return 'اكتب كلمة المرور الحالية لهذا المنصب';
  }
  return e.toString();
}
