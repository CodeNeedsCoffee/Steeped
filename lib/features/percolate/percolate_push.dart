import 'dart:io' show Platform;
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'percolate_api.dart';

/// This phone's id as one person's device. Each account needs its own: a
/// server won't let a second person take over the first one's row.
String percolateDeviceKey(String? userId) =>
    userId == null ? 'percolate_device' : 'percolate_device:$userId';

/// The phone's push service. A build without Firebase settings has none, so
/// every call just says so. Replaced in tests.
class PercolatePush {
  Future<bool>? _ready;

  Future<bool> available() => _ready ??= _start();

  Future<bool> _start() async {
    try {
      await Firebase.initializeApp();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// This phone's address for notifications, asking permission first. Null
  /// when there is no push service or the person says no.
  Future<String?> token() async {
    if (!await available()) return null;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        return null;
      }
      // Apple's address can arrive a moment after the yes; Firebase needs it first
      if (Platform.isIOS) {
        for (var i = 0; i < 20 && await messaging.getAPNSToken() == null; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      return await messaging.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Notifications tapped, from now on: what each was about.
  Stream<Map<String, dynamic>> tapped() async* {
    if (!await available()) return;
    // the one that opened the app comes first
    if (await FirebaseMessaging.instance.getInitialMessage()
        case final first?) {
      yield first.data;
    }
    yield* FirebaseMessaging.onMessageOpenedApp.map((m) => m.data);
  }

  /// Drops the address, so the next person to sign in here gets a new one.
  Future<void> forget() async {
    if (!await available()) return;
    try {
      await FirebaseMessaging.instance.deleteToken();
    } catch (_) {
      // offline: the server drops the address when a send is refused
    }
  }
}

final percolatePushProvider = Provider<PercolatePush>((ref) => PercolatePush());

String _newId() {
  final random = Random.secure();
  final bytes = [for (var i = 0; i < 16; i++) random.nextInt(256)];
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

/// Tells the server where to send this account's notifications. Returns false
/// when this phone can't have any.
Future<bool> percolateRegisterPush(PercolateApi api, PercolatePush push) async {
  final token = await push.token();
  if (token == null) return false;
  const storage = FlutterSecureStorage();
  final key = percolateDeviceKey(api.session?.userId);
  var device = await storage.read(key: key);
  if (device == null) {
    device = _newId();
    await storage.write(key: key, value: device);
  }
  await api.registerPush(
    device: device,
    token: token,
    platform: Platform.isIOS ? 'ios' : 'android',
  );
  return true;
}

/// Registers this phone again for an account that chose to be told things. The
/// choices belong to the account and outlive the phone's address, which goes
/// with a reinstall or a sign-out, and Google and Apple change it now and then.
Future<void> percolateKeepPush(PercolateApi api, PercolatePush push) async {
  try {
    if (!await push.available() || (await api.notifyChoices()).isEmpty) return;
    await percolateRegisterPush(api, push);
  } on PercolateException {
    // tried again the next time the app opens
  }
}

/// Stops notifications to this phone, before signing out. [keepPhone] leaves
/// the phone's address alone, for the other accounts still using it.
Future<void> percolateForgetPush(
  PercolateApi api,
  PercolatePush push, {
  bool keepPhone = false,
}) async {
  const storage = FlutterSecureStorage();
  final key = percolateDeviceKey(api.session?.userId);
  final device = await storage.read(key: key);
  if (device == null) return;
  try {
    await api.removeDevice(device);
  } on PercolateException {
    // signing out must still work without a connection
  }
  if (!keepPhone) await push.forget();
  await storage.delete(key: key);
}
