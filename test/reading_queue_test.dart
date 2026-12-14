import 'package:flutter_test/flutter_test.dart';
import 'package:meds_flutter_no_python/services/reading_queue.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late List<List<Map<String, dynamic>>> sent;
  Object? failure;
  late ReadingQueue queue;

  setUp(() {
    sent = [];
    failure = null;
    queue = ReadingQueue((rows) async {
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
    expect(sent, [
      [
        {'emotion': 'Sad'}
      ],
      [
        {'emotion': 'Happy', 'created_at': '2026-01-01T12:00:00.000Z'}
      ],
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
