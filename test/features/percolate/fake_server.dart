import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:steeped/features/percolate/percolate_api.dart';
import 'package:steeped/l10n/l10n.dart';

/// One request the app made.
typedef Sent = ({
  String method,
  String path,
  Map<String, String> query,
  Object? body,
});

/// Answers by path (or "METHOD path"); anything else gets an empty list.
class FakeServer implements HttpClientAdapter {
  FakeServer([Map<String, Object?>? answers]) : answers = {...?answers};

  final Map<String, Object?> answers;
  final sent = <Sent>[];

  /// The requests that change something.
  Iterable<Sent> get changes => sent.where((s) => s.method != 'GET');

  Sent last(String method, String path) =>
      sent.lastWhere((s) => s.method == method && s.path == path);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.uri.path;
    sent.add((
      method: options.method,
      path: path,
      query: options.uri.queryParameters,
      body: options.data,
    ));
    var body = answers.containsKey('${options.method} $path')
        ? answers['${options.method} $path']
        : answers[path] ?? <Object>[];
    if (body is Function) {
      body = (body as Object? Function(RequestOptions))(options);
    }
    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A token whose "aal" claim is [aal].
String fakeToken([String aal = 'aal1']) =>
    'x.${base64Url.encode(utf8.encode(jsonEncode({'aal': aal})))}.y';

/// A signed-in client talking to [server].
PercolateApi fakeApi(FakeServer server, {String aal = 'aal1'}) {
  final api = PercolateApi(dio: Dio()..httpClientAdapter = server);
  api.server = const PercolateServer(
    url: 'https://p.test',
    name: 'Home',
    supabaseUrl: 'https://s.test',
    anonKey: 'anon',
    authUrl: 'https://s.test/auth/v1',
  );
  api.session = PercolateSession(
    userId: 'me',
    accessToken: fakeToken(aal),
    refreshToken: 'r',
    expiresAt: DateTime.now().add(const Duration(hours: 1)),
  );
  return api;
}

Widget app(Widget home) => MaterialApp(
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);
