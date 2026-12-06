import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/paged_fetch.dart';

/// Pretends to be Supabase: [total] rows, never more than [cap] per request.
class _Fake {
  _Fake(this.total);
  final int total;
  static const cap = 1000;
  final ranges = <(int, int)>[];

  Future<List<dynamic>> page(int from, int to) async {
    ranges.add((from, to));
    final end = (to + 1 < from + cap ? to + 1 : from + cap).clamp(0, total);
    return [for (var i = from; i < end; i++) {'id': i}];
  }
}

int _id(Map<String, dynamic> r) => r['id'] as int;

void main() {
  test('returns every row past the 1000-row cap, in order', () async {
    final fake = _Fake(2500);
    final rows = await fetchAllPages(fake.page, _id);
    expect(rows, List.generate(2500, (i) => i));
    expect(fake.ranges, [(0, 999), (1000, 1999), (2000, 2999)]);
  });

  test('an exact multiple of the page size ends on an empty page', () async {
    final fake = _Fake(2000);
    final rows = await fetchAllPages(fake.page, _id);
    expect(rows.length, 2000);
    expect(fake.ranges.last, (2000, 2999));
  });

  test('a limit above the cap is honoured, not cut to 1000', () async {
    final fake = _Fake(5000);
    final rows = await fetchAllPages(fake.page, _id, limit: 1500);
    expect(rows.length, 1500);
    expect(fake.ranges, [(0, 999), (1000, 1499)]);
  });

  test('a small limit asks for exactly that many rows', () async {
    final fake = _Fake(5000);
    final rows = await fetchAllPages(fake.page, _id, limit: 10);
    expect(rows.length, 10);
    expect(fake.ranges, [(0, 9)]);
  });

  test('fewer rows than the limit, and no rows at all', () async {
    expect((await fetchAllPages(_Fake(30).page, _id, limit: 100)).length, 30);
    expect(await fetchAllPages(_Fake(0).page, _id), isEmpty);
  });
}
