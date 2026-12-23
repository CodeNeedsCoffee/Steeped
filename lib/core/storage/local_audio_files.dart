import 'dart:io';

/// iOS picks the decoder for a local file from its extension and fails with
/// "Cannot Open" (-11828) when it doesn't know it. Android looks inside.
/// Downloads are written as `track_N.audio`, so on Apple platforms they are
/// renamed once complete.
final audioFilesNeedExtension = Platform.isIOS || Platform.isMacOS;

const _unknownExtension = '.audio';
const _extensions = ['m4a', 'mp3', 'aac', 'flac', 'wav', 'aiff', 'caf', 'ogg'];

/// The extension for an audio file starting with [head].
String audioExtensionFor(List<int> head) {
  bool has(int at, String text) =>
      head.length >= at + text.length &&
      String.fromCharCodes(head, at, at + text.length) == text;
  if (has(4, 'ftyp')) return 'm4a'; // Also m4b.
  if (has(0, 'fLaC')) return 'flac';
  if (has(0, 'OggS')) return 'ogg';
  if (has(0, 'caff')) return 'caf';
  if (has(0, 'RIFF') && has(8, 'WAVE')) return 'wav';
  if (has(0, 'FORM') && has(8, 'AIF')) return 'aiff';
  // ADTS: the MPEG sync word with layer 0, which MP3 never uses.
  if (head.length > 1 && head[0] == 0xff && head[1] & 0xf6 == 0xf0) {
    return 'aac';
  }
  // Usually an ID3 tag or a sync word, but padding may come first.
  return 'mp3';
}

/// Where the file stored as [path] is now. iOS can move an app's folder when
/// it updates, which leaves absolute paths saved before that pointing nowhere.
Future<String> currentFilePath(String path, String documentsDir) async {
  if (await _exists(path)) return path;
  final start = path.lastIndexOf('/steeped_');
  if (start < 0) return path;
  final moved = '$documentsDir${path.substring(start)}';
  return await _exists(moved) ? moved : path;
}

Future<bool> _exists(String path) async =>
    await File(path).exists() || await _renamed(path) != null;

/// The file [path] was renamed to, when that was not recorded (the app was
/// killed in between).
Future<String?> _renamed(String path) async {
  if (!path.endsWith(_unknownExtension)) return null;
  final base = path.substring(0, path.length - _unknownExtension.length);
  for (final extension in _extensions) {
    if (await File('$base.$extension').exists()) return '$base.$extension';
  }
  return null;
}

/// Gives a `.audio` file its real extension and returns its new path.
Future<String> withAudioExtension(String path) async {
  if (!path.endsWith(_unknownExtension)) return path;
  final file = File(path);
  if (!await file.exists()) return await _renamed(path) ?? path;
  final reader = await file.open();
  final List<int> head;
  try {
    head = await reader.read(16);
  } finally {
    await reader.close();
  }
  if (head.isEmpty) return path;
  final base = path.substring(0, path.length - _unknownExtension.length);
  return (await file.rename('$base.${audioExtensionFor(head)}')).path;
}
