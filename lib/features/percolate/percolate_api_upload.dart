part of 'percolate_api.dart';

/// The file types the server takes.
const percolateUploadTypes = [
  'm4b',
  'm4a',
  'mp3',
  'flac',
  'epub',
  'pdf',
  'cbz',
  'cbr',
];

/// Sends a file in parts, so a dropped connection only repeats one part.
extension PercolateUploadApi on PercolateApi {
  /// (bytes used, bytes allowed).
  Future<(int, int)> storage() async {
    final rows = await _rpc('my_storage') as List;
    final r = rows.first as Map;
    return (
      (r['used_bytes'] as num).toInt(),
      (r['limit_bytes'] as num).toInt(),
    );
  }

  /// The id to send the parts to. [bookId] adds the file to that book.
  Future<String> startUpload(
    String name,
    int size, {
    String? title,
    String? bookId,
  }) async {
    final body = await _send(
      'POST',
      '${server!.url}/api/v1/uploads',
      data: {'name': name, 'size': size, 'title': ?title, 'book_id': ?bookId},
    );
    return (body as Map)['id'] as String;
  }

  /// How much of an upload the server already has.
  Future<int> uploadOffset(String id) async {
    await _freshen();
    try {
      final res = await _dio.head<void>(
        '${server!.url}/api/v1/uploads/$id',
        options: Options(headers: authHeaders),
      );
      return int.parse(res.headers.value('upload-offset') ?? '0');
    } on DioException catch (e) {
      throw PercolateException(
        percolateWords().percolateNotReached,
        e.response?.statusCode,
      );
    }
  }

  /// Sends the rest of [file] in parts of [part] bytes, from wherever the
  /// server got to. Returns the book's id, or null when [stopped] said so.
  Future<String?> sendUpload(
    String id,
    File file, {
    int part = 8 * 1024 * 1024,
    void Function(double)? onProgress,
    bool Function()? stopped,
  }) async {
    final size = await file.length();
    var offset = await uploadOffset(id);
    final reader = await file.open();
    try {
      while (offset < size) {
        if (stopped?.call() ?? false) return null;
        await reader.setPosition(offset);
        final bytes = await reader.read(math.min(part, size - offset));
        final body = await _send(
          'PATCH',
          '${server!.url}/api/v1/uploads/$id',
          data: Stream.value(bytes),
          headers: {
            'Upload-Offset': '$offset',
            Headers.contentLengthHeader: '${bytes.length}',
            Headers.contentTypeHeader: 'application/octet-stream',
          },
        );
        offset += bytes.length;
        onProgress?.call(offset / size);
        if (body is Map && body['book_id'] != null) {
          return body['book_id'] as String;
        }
      }
    } finally {
      await reader.close();
    }
    throw PercolateException(percolateWords().percolateUploadUnfinished);
  }
}
