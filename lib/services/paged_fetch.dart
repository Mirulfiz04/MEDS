/// Supabase returns at most 1000 rows per request, whatever `.limit()` says, so
/// a longer result is cut off without any error. This asks page after page
/// until one comes back short.
///
/// [page] fetches rows `from..to` (both inclusive, like `.range(from, to)`) and
/// must use a stable, unique order (add the primary key as a last `.order`),
/// or rows can repeat or go missing between pages. With [limit] it stops after
/// that many rows; without it, it returns everything.
///
/// shortcut: [pageSize] assumes the project's default 1000-row cap. If the
/// project lowers `max-rows`, a full page looks short and paging stops early.
Future<List<T>> fetchAllPages<T>(
  Future<List<dynamic>> Function(int from, int to) page,
  T Function(Map<String, dynamic> row) parse, {
  int? limit,
  int pageSize = 1000,
}) async {
  final out = <T>[];
  while (limit == null || out.length < limit) {
    final want =
        limit == null ? pageSize : (limit - out.length).clamp(1, pageSize);
    final rows = await page(out.length, out.length + want - 1);
    for (final r in rows) {
      out.add(parse(r as Map<String, dynamic>));
    }
    if (rows.length < want) break;
  }
  return out;
}
