import 'dart:convert';

class Service {
  final String id, title, details, place;
  final int category, minutes, price;
  const Service(
    this.id,
    this.title,
    this.details,
    this.place,
    this.category,
    this.minutes,
    this.price,
  );
}

const categories = ['Все', 'Залы', 'Тренировки', 'Консультации'];
const catalog = [
  Service(
    'loft',
    'Зал Loft',
    'Приватный зал для компании до четырёх человек. В стоимость входят стойка, свободные веса и кардиозона.',
    '1 этаж • зал 01',
    1,
    90,
    6000,
  ),
  Service(
    'pt',
    'Персональная тренировка',
    'Разминка, техника базовых движений и индивидуальная работа с тренером.',
    '2 этаж • зона A',
    2,
    60,
    8000,
  ),
  Service(
    'plan',
    'Консультация тренера',
    'Обсудим цель и график, составим план занятий на неделю.',
    'Кабинет 12',
    3,
    30,
    3500,
  ),
  Service(
    'flow',
    'Студия Flow',
    'Зеркала, коврики и колонка для йоги или танцев. До шести гостей.',
    '1 этаж • зал 02',
    1,
    60,
    4500,
  ),
  Service(
    'stretch',
    'Стретчинг',
    'Индивидуальное занятие на подвижность и гибкость.',
    '2 этаж • зона B',
    2,
    45,
    5000,
  ),
  Service(
    'run',
    'Разбор техники бега',
    'Тренер разберёт видеозапись пробежки. Принесите видео на телефоне.',
    'Кабинет 15',
    3,
    45,
    4000,
  ),
];

class Booking {
  final String id, name, phone;
  final Service service;
  final DateTime start;
  final bool cancelled;
  const Booking(
    this.id,
    this.service,
    this.start,
    this.name,
    this.phone, [
    this.cancelled = false,
  ]);
  DateTime get end => start.add(Duration(minutes: service.minutes));
  Booking cancel() => Booking(id, service, start, name, phone, true);
  Map<String, dynamic> toJson() => {
        'id': id,
        'service': service.id,
        'start': start.toIso8601String(),
        'name': name,
        'phone': phone,
        'cancelled': cancelled,
      };
  factory Booking.read(Map<String, dynamic> m) => Booking(
        m['id'],
        catalog.firstWhere((s) => s.id == m['service']),
        DateTime.parse(m['start']),
        m['name'],
        m['phone'],
        m['cancelled'],
      );
}

List<Booking> decode(String data) =>
    (jsonDecode(data) as List).map((e) => Booking.read(e)).toList();
String encode(List<Booking> items) => jsonEncode(items);
bool phoneOk(String raw) => RegExp(r'^(?:\+7|8)\d{10}$')
    .hasMatch(raw.replaceAll(RegExp(r'[ ()-]'), ''));
bool nameOk(String raw) =>
    RegExp(r'\p{L}.*\p{L}', unicode: true).hasMatch(raw.trim());
DateTime dayAt(DateTime d, int offset, [int hour = 0, int minute = 0]) =>
    DateTime(d.year, d.month, d.day + offset, hour, minute);
bool free(
  List<Booking> items,
  Service s,
  DateTime start,
  DateTime now, {
  String? ignore,
}) {
  final end = start.add(Duration(minutes: s.minutes));
  if (!start.isAfter(now) ||
      !start.isBefore(dayAt(now, 14)) ||
      start.hour < 9 ||
      end.isAfter(dayAt(start, 0, 21)) ||
      start.minute % 30 != 0) return false;
  return !items.any(
    (b) =>
        b.id != ignore &&
        !b.cancelled &&
        b.service.id == s.id &&
        start.isBefore(b.end) &&
        end.isAfter(b.start),
  );
}

String two(int n) => n.toString().padLeft(2, '0');
String clock(DateTime d) => '${two(d.hour)}:${two(d.minute)}';
String date(DateTime d) => '${two(d.day)}.${two(d.month)}.${d.year}';
String period(Booking b) =>
    '${date(b.start)}   ${clock(b.start)}–${clock(b.end)}';

Iterable<DateTime> dailySlots(DateTime day) sync* {
  for (var i = 0; i < 24; i++) {
    yield dayAt(day, 0, 9 + i ~/ 2, i % 2 * 30);
  }
}

DateTime? nextOpening(List<Booking> items, Service service, DateTime now) {
  for (var offset = 0; offset < 14; offset++) {
    for (final start in dailySlots(dayAt(now, offset))) {
      if (free(items, service, start, now)) return start;
    }
  }
  return null;
}
