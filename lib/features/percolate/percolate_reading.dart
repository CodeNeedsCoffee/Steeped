import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import 'percolate_api.dart';
import 'percolate_outbox.dart';
import 'percolate_stats.dart';

/// Counts the time a reader is open and in use as time spent reading.
///
/// It stops counting when the app is in the background, when nothing has been
/// touched for [idle], and while [elsewhere] says the time is being counted
/// already (the audiobook is playing).
class PercolateReadingTimer extends StatefulWidget {
  const PercolateReadingTimer({
    required this.api,
    required this.outbox,
    required this.book,
    required this.elsewhere,
    required this.child,
    this.now = DateTime.now,
    super.key,
  });

  static const idle = Duration(minutes: 5);
  static const every = Duration(seconds: 30);

  final PercolateApi api;
  final PercolateOutbox outbox;
  final String book;
  final bool Function() elsewhere;
  final Widget child;
  final DateTime Function() now;

  @override
  State<PercolateReadingTimer> createState() => _PercolateReadingTimerState();
}

class _PercolateReadingTimerState extends State<PercolateReadingTimer>
    with WidgetsBindingObserver {
  final _clock = ListeningClock();
  late final Timer _timer;
  late DateTime _touched = widget.now();
  bool _front = true;
  bool _counting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tick();
    _timer = Timer.periodic(PercolateReadingTimer.every, (_) => _tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = state == AppLifecycleState.resumed;
    if (_front) _touched = widget.now();
    _tick();
  }

  void _touch() {
    final rested =
        widget.now().difference(_touched) > PercolateReadingTimer.idle;
    _touched = widget.now();
    if (rested) _tick();
  }

  void _tick() {
    final now = widget.now();
    final reading =
        _front &&
        !widget.elsewhere() &&
        now.difference(_touched) <= PercolateReadingTimer.idle;
    if (reading) {
      _clock.start(widget.book, now);
      _counting = true;
      unawaited(_save());
    } else if (_counting) {
      // said once: nothing changes while nobody is reading
      _counting = false;
      unawaited(_save(stop: true));
    }
  }

  Future<void> _save({bool stop = false}) async {
    final sitting = _clock.read(widget.now(), stop: stop);
    if (sitting == null || widget.api.session == null) return;
    if (sitting.listened < const Duration(seconds: 10)) return;
    try {
      await widget.api.saveSitting(
        sitting.id,
        sitting.book,
        sitting.started,
        sitting.listened,
      );
      await widget.outbox.sittingSent(sitting.id, sitting.listened);
    } on PercolateException catch (e) {
      if (!percolateWorthRetrying(e)) return;
      await widget.outbox.keepSitting(
        sitting.id,
        sitting.book,
        sitting.started,
        sitting.listened,
      );
    }
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (_counting) unawaited(_save(stop: true));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (_) => _touch(),
    onPointerSignal: (_) => _touch(),
    child: widget.child,
  );
}

/// About how many characters fill a printed page.
const _charactersPerPage = 1800;

/// How many pages an EPUB or a comic archive holds; null when it can't say.
int? percolateArchivePages(List<int> bytes, String format) {
  try {
    final files = ZipDecoder().decodeBytes(bytes).files.where((f) => f.isFile);
    if (format == 'cbz') {
      final images = RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false);
      final count = files.where((f) => images.hasMatch(f.name)).length;
      return count == 0 ? null : count;
    }
    final text = RegExp(r'\.(x?html?)$', caseSensitive: false);
    var characters = 0;
    for (final f in files) {
      if (!text.hasMatch(f.name)) continue;
      characters += utf8
          .decode(f.content as List<int>, allowMalformed: true)
          .replaceAll(
            RegExp(r'<(head|style|script)\b.*?</\1>', dotAll: true),
            '',
          )
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .length;
    }
    return characters == 0 ? null : (characters / _charactersPerPage).ceil();
  } catch (_) {
    return null;
  }
}

int? _pagesOf((String, String) job) =>
    percolateArchivePages(File(job.$1).readAsBytesSync(), job.$2);

/// Tells the server how long an opened ebook is, for counting pages read.
/// The server keeps the first answer it gets.
Future<void> percolateReportPages(
  PercolateApi api,
  String book,
  String path,
  String format,
) async {
  try {
    int? pages;
    if (format == 'pdf') {
      final document = await PdfDocument.openFile(path);
      pages = document.pagesCount;
      await document.close();
    } else if (format == 'epub' || format == 'cbz') {
      pages = await compute(_pagesOf, (path, format));
    }
    if (pages != null) await api.setPageEstimate(book, pages);
  } catch (_) {
    // a page count is only a nicety
  }
}
