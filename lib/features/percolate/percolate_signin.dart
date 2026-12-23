import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'percolate_api.dart';

/// Where the provider sends the browser back to. The server has to allow it.
const percolateSignInReturn = 'steeped://app/percolate';

/// The server and code in an invite's web address, pasted where the server's
/// address goes. Unlike a `steeped://` link, which any app may answer to, this
/// way the code is only seen by this app.
({String server, String code})? percolateInviteLink(String text) {
  final uri = Uri.tryParse(text.trim());
  if (uri == null || !const {'https', 'http'}.contains(uri.scheme)) return null;
  final path = uri.path.replaceFirst(RegExp(r'/+$'), '');
  if (!path.endsWith('/invite') || uri.host.isEmpty || uri.fragment.isEmpty) {
    return null;
  }
  return (
    server: '${uri.origin}${path.substring(0, path.length - 7)}',
    code: Uri.decodeComponent(uri.fragment),
  );
}

/// A sign-in that is away in the browser. Kept on the phone, because the app
/// may be closed before it comes back.
typedef PercolatePending = ({
  PercolateServer server,
  String verifier,
  String invite,
  String username,
});

/// The providers to offer: those the server has set up, on a phone. Apple asks
/// that an iPhone app offering Google also offers Apple, so Google waits there
/// until Apple is set up too.
List<String> percolateProviders(Set<String> enabled, TargetPlatform platform) {
  if (platform != TargetPlatform.android && platform != TargetPlatform.iOS) {
    return const [];
  }
  final apple = enabled.contains('apple');
  return [
    if (apple) 'apple',
    if (enabled.contains('google') && (platform != TargetPlatform.iOS || apple))
      'google',
  ];
}

/// Signing in with Apple or Google in the phone's browser.
class PercolateBrowserSignIn {
  PercolateBrowserSignIn([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;
  static const _key = 'percolate_signin';
  static const _channel = MethodChannel('steeped/signin');

  /// Opens [provider]'s page. An iPhone hands the address it was sent back to
  /// straight back; elsewhere it arrives later as a link, and this is null.
  Future<String?> start(
    PercolateServer server,
    String provider, {
    String invite = '',
    String username = '',
  }) async {
    final random = Random.secure();
    final verifier = _base64([
      for (var i = 0; i < 48; i++) random.nextInt(256),
    ]);
    await _storage.write(
      key: _key,
      value: jsonEncode({
        'server': server.toJson(),
        'verifier': verifier,
        'invite': invite,
        'username': username,
        'at': DateTime.now().toIso8601String(),
      }),
    );
    final url = Uri.parse('${server.authUrl}/authorize').replace(
      queryParameters: {
        'provider': provider,
        'redirect_to': percolateSignInReturn,
        'code_challenge': _base64(sha256.convert(ascii.encode(verifier)).bytes),
        'code_challenge_method': 's256',
      },
    );
    return _channel.invokeMethod<String>('open', url.toString());
  }

  /// The sign-in waiting to be finished, if one was started just now. It can
  /// be taken once.
  Future<PercolatePending?> take() async {
    final text = await _storage.read(key: _key);
    if (text == null) return null;
    await _storage.delete(key: _key);
    final j = jsonDecode(text) as Map<String, dynamic>;
    final at = DateTime.parse(j['at'] as String);
    if (DateTime.now().difference(at) > const Duration(minutes: 15)) {
      return null;
    }
    return (
      server: PercolateServer.fromJson(j['server'] as Map<String, dynamic>),
      verifier: j['verifier'] as String,
      invite: j['invite'] as String,
      username: j['username'] as String,
    );
  }

  static String _base64(List<int> bytes) =>
      base64UrlEncode(bytes).replaceAll('=', '');
}

final percolateBrowserSignInProvider = Provider<PercolateBrowserSignIn>(
  (ref) => PercolateBrowserSignIn(),
);
