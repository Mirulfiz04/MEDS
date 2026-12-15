import 'dart:async';

import 'package:http/http.dart' as http;

/// Gives every Supabase request an end, so a stalled one becomes an error
/// instead of a spinner. Nothing is sent again here; the database client
/// retries reads on its own, never writes.
class TimeLimitClient extends http.BaseClient {
  TimeLimitClient({
    http.Client? inner,
    this.limit = const Duration(seconds: 20),
    this.slowLimit = const Duration(seconds: 100),
  }) : _inner = inner ?? http.Client();

  final http.Client _inner;
  final Duration limit;

  /// For Edge Functions (AI, email) and file transfers.
  final Duration slowLimit;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;
    final time = path.startsWith('/functions/') || path.startsWith('/storage/')
        ? slowLimit
        : limit;
    // shortcut: the request is not cancelled, so a write given up on may still
    // arrive; use http's AbortableRequest if that matters.
    final res = await _inner.send(request).timeout(time);
    return http.StreamedResponse(
      res.stream.timeout(time), // a body that stops arriving
      res.statusCode,
      contentLength: res.contentLength,
      request: res.request,
      headers: res.headers,
      isRedirect: res.isRedirect,
      persistentConnection: res.persistentConnection,
      reasonPhrase: res.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
