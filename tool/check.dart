import '../lib/domain.dart';

void main() {
  final now = DateTime(2026, 12, 31, 10);
  final s = catalog.first;
  final b = Booking('1', s, dayAt(now, 1, 12), 'Амир', '+77000000000');
  int count = 0;
  void check(bool ok, String label) {
    if (!ok) throw StateError(label);
    print('OK  $label');
    count++;
  }

  bool test(int h, [int m = 0]) => free([b], s, dayAt(now, 1, h, m), now);
  check(!test(12), 'duplicate');
  check(!test(11, 30), 'overlap left');
  check(!test(13), 'overlap right');
  check(test(13, 30) && test(10, 30), 'touching intervals');
  check(!test(20) && test(19, 30), 'closing');
  check(!test(8) && !test(9, 15), 'opening and step');
  check(!free([], s, now, now), 'past or now');
  check(!free([], s, dayAt(now, 14, 12), now), 'horizon');
  check(free([b.cancel()], s, b.start, now), 'cancellation');
  check(free([b], s, b.start, now, ignore: b.id), 'reschedule');
  check(free([b], catalog.last, b.start, now), 'independent resources');
  check(encode(decode(encode([b]))) == encode([b]), 'JSON');
  check(
    phoneOk('+7 (700) 000-00-00') && phoneOk('87000000000') && !phoneOk('123'),
    'phone',
  );
  check(nameOk('Әлия') && !nameOk('12'), 'name');
  check(period(b) == '01.01.2027   12:00–13:30', 'year boundary');
  print('$count tests passed');
}
