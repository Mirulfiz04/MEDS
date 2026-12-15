import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/reading_queue.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<List<Map<String, dynamic>>> sent;
  Object? failure;
  late ReadingQueue queue;

  late List<Object?> ids; // client_id of every row sent, failed or not

  setUp(() {
    sent = [];
    ids = [];
    failure = null;
    queue = ReadingQueue((rows) async {
      ids.addAll(rows.map((r) => r['client_id']));
      if (failure != null) throw failure!;
      sent.add(rows);
    }, clock: () => DateTime.utc(2026, 1, 1, 12));
  });

  test('a reading that could not be sent goes out later with its time', () async {
    failure = Exception('offline');
    await expectLater(queue.add({'emotion': 'Happy'}), throwsException);
    await queue.flush(); // still offline
    expect(queue.pending, 1);

    failure = null;
    await queue.add({'emotion': 'Sad'});

    expect(queue.pending, 0);
    // first try, failed flush, the new reading, then the resend: same id
    expect(ids, [ids[0], ids[0], ids[2], ids[0]]);
    expect(ids[2], isNot(ids[0]));
    expect(sent, [
      [
        {'emotion': 'Sad', 'client_id': ids[2]}
      ],
      [
        {
          'emotion': 'Happy',
          'client_id': ids[0],
          'created_at': '2026-01-01T12:00:00.000Z'
        }
      ],
    ]);
  });

  test('a database without client_id still gets the reading', () async {
    var upserts = 0;
    final inserted = <Map<String, dynamic>>[];
    final send = ignoringRepeats(
      upsert: (rows) async {
        upserts++;
        throw const PostgrestException(message: 'no column', code: 'PGRST204');
      },
      insert: (rows) async => inserted.addAll(rows),
    );
    await send([
      {'emotion': 'Happy', 'client_id': 'a'}
    ]);
    await send([
      {'emotion': 'Sad', 'client_id': 'b'}
    ]);
    expect(upserts, 1); // not asked again
    expect(inserted, [
      {'emotion': 'Happy'},
      {'emotion': 'Sad'}
    ]);
  });

  test('a reading the database refuses is not sent again', () async {
    failure = const PostgrestException(message: 'no', code: '23514');
    await expectLater(queue.add({'emotion': 'x'}),
        throwsA(isA<PostgrestException>()));
    expect(queue.pending, 0);
  });

  test('the waiting list is limited, dropping the oldest', () async {
    failure = Exception('offline');
    for (var i = 0; i <= ReadingQueue.cap; i++) {
      await expectLater(queue.add({'n': i}), throwsException);
    }
    expect(queue.pending, ReadingQueue.cap);
    failure = null;
    await queue.flush();
    expect(sent.single.first['n'], 1);
  });
}
