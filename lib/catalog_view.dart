import 'package:flutter/material.dart';

import 'domain.dart';

const pine = Color(0xff17372e);
const ink = Color(0xff1b2c25);
const muted = Color(0xff51665b);
const paper = Color(0xfff2f5ef);
const line = Color(0xffdce6dc);
const lime = Color(0xffd8f29f);

IconData serviceIcon(int category) => switch (category) {
      1 => Icons.meeting_room_outlined,
      2 => Icons.fitness_center_outlined,
      _ => Icons.chat_bubble_outline_rounded,
    };

String money(int amount) {
  final thousands = amount ~/ 1000;
  return thousands == 0
      ? '$amount ₸'
      : '$thousands ${(amount % 1000).toString().padLeft(3, '0')} ₸';
}

class Brand extends StatelessWidget {
  const Brand({super.key});

  @override
  Widget build(BuildContext context) => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: pine,
              borderRadius: BorderRadius.all(Radius.circular(12)),
            ),
            child: Padding(
              padding: EdgeInsets.all(8),
              child: Icon(Icons.calendar_today_rounded, color: lime, size: 21),
            ),
          ),
          SizedBox(width: 10),
          Text(
            'Slotly',
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800),
          ),
        ],
      );
}

class CatalogView extends StatelessWidget {
  const CatalogView({
    super.key,
    required this.search,
    required this.query,
    required this.category,
    required this.todayOnly,
    required this.items,
    required this.onQuery,
    required this.onCategory,
    required this.onToday,
    required this.onReset,
    required this.onService,
    required this.onBookings,
  });

  final TextEditingController search;
  final String query;
  final int category;
  final bool todayOnly;
  final List<Booking> items;
  final ValueChanged<String> onQuery;
  final ValueChanged<int> onCategory;
  final ValueChanged<bool> onToday;
  final VoidCallback onReset;
  final ValueChanged<Service> onService;
  final VoidCallback onBookings;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final normalized = query.trim().toLowerCase();
    final openings = {
      for (final service in catalog) service: nextOpening(items, service, now),
    };
    final list = catalog.where((service) {
      final opening = openings[service];
      return (category == 0 || category == service.category) &&
          ('${service.title} ${service.details} ${service.place}')
              .toLowerCase()
              .contains(normalized) &&
          (!todayOnly ||
              (opening != null && dayAt(opening, 0) == dayAt(now, 0)));
    }).toList();
    final upcoming = items
        .where(
          (booking) => !booking.cancelled && booking.start.isAfter(now),
        )
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 850;
        final columns = wide
            ? 3
            : constraints.maxWidth >= 560
                ? 2
                : 1;
        final padding = wide ? 32.0 : 16.0;
        final cardWidth =
            (constraints.maxWidth - padding * 2 - (columns - 1) * 16) / columns;
        return ListView(
          padding: EdgeInsets.fromLTRB(padding, 16, padding, 28),
          children: [
            _HeroBanner(wide: wide),
            if (upcoming.isNotEmpty) ...[
              const SizedBox(height: 16),
              Material(
                color: lime,
                borderRadius: BorderRadius.circular(16),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  leading: const Icon(
                    Icons.event_available_outlined,
                    color: pine,
                  ),
                  title: Text(
                    'Следующая бронь · ${upcoming.first.service.title}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(period(upcoming.first)),
                  trailing: const Icon(Icons.arrow_forward_rounded),
                  onTap: onBookings,
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Каталог', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
            TextField(
              controller: search,
              onChanged: onQuery,
              decoration: InputDecoration(
                hintText: 'Поиск по каталогу',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Очистить поиск',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          search.clear();
                          onQuery('');
                        },
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (int i = 0; i < categories.length; i++)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text(categories[i]),
                    selected: i == category,
                    onSelected: (_) => onCategory(i),
                  ),
                FilterChip(
                  avatar: todayOnly
                      ? null
                      : const Icon(Icons.today_outlined, size: 17),
                  label: const Text('Свободно сегодня'),
                  selected: todayOnly,
                  onSelected: onToday,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 30),
                child: Column(
                  children: [
                    const Icon(
                      Icons.search_off_rounded,
                      size: 36,
                      color: muted,
                    ),
                    const SizedBox(height: 8),
                    const Text('Нет услуг по выбранным фильтрам'),
                    TextButton(
                      onPressed: onReset,
                      child: const Text('Сбросить фильтры'),
                    ),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  for (final service in list)
                    SizedBox(
                      width: cardWidth,
                      child: _ServiceCard(
                        service: service,
                        opening: openings[service],
                        now: now,
                        onTap: () => onService(service),
                      ),
                    ),
                ],
              ),
            const SizedBox(height: 24),
            const Text(
              'Учебная версия · брони сохраняются в вашем аккаунте',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        );
      },
    );
  }
}

class _HeroBanner extends StatelessWidget {
  const _HeroBanner({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: pine,
                child: Image.asset(
                  'assets/studio.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xff102a23),
                      Color(0xde102a23),
                      Color(0x20102a23),
                    ],
                    stops: [0, 0.52, 1],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: wide ? 36 : 22,
                vertical: wide ? 40 : 30,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ФИТНЕС-КЛУБ  /  АЛМАТЫ',
                    style: TextStyle(
                      color: lime,
                      letterSpacing: 1.8,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Залы и тренировки\nпо вашему расписанию',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: wide ? 40 : 28,
                      height: 1.08,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.schedule_outlined, color: lime, size: 16),
                      SizedBox(width: 7),
                      Flexible(
                        child: Text(
                          'Ежедневно с 09:00 до 21:00',
                          style: TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ServiceCard extends StatelessWidget {
  const _ServiceCard({
    required this.service,
    required this.opening,
    required this.now,
    required this.onTap,
  });

  final Service service;
  final DateTime? opening;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tint = switch (service.category) {
      1 => const Color(0xffe2efca),
      2 => const Color(0xfff4e3cf),
      _ => const Color(0xffe2e8f3),
    };
    final next = opening;
    final dayLabel = next == null
        ? ''
        : switch (dayAt(next, 0)) {
            final day when day == dayAt(now, 0) => 'Сегодня',
            final day when day == dayAt(now, 1) => 'Завтра',
            _ => '${two(next.day)}.${two(next.month)}',
          };
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: line),
    );
    return Material(
      color: Colors.white,
      shape: shape,
      child: InkWell(
        customBorder: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        serviceIcon(service.category),
                        size: 22,
                        color: pine,
                      ),
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    size: 20,
                    color: pine,
                  ),
                ],
              ),
              const SizedBox(height: 13),
              Text(
                service.title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                service.place,
                style: const TextStyle(color: muted, fontSize: 13),
              ),
              const SizedBox(height: 14),
              const Divider(color: line, height: 1),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 5,
                children: [
                  Text(
                    money(service.price),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  Text(
                    '${service.minutes} мин',
                    style: const TextStyle(color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                next == null
                    ? 'Свободных слотов пока нет'
                    : '$dayLabel · ${clock(next)}',
                style: const TextStyle(
                  color: pine,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
