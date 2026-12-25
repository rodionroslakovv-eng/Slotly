import 'dart:async';

import 'package:flutter/material.dart';

import 'catalog_view.dart';
import 'domain.dart';

class Editor extends StatefulWidget {
  final Map<String, dynamic> profile;
  final Service service;
  final Booking? old;
  final List<Booking> items;
  final Future<bool> Function(Booking) save;

  const Editor({
    super.key,
    required this.service,
    required this.items,
    required this.save,
    this.old,
    this.profile = const {},
  });

  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  late final Timer refresh;
  late DateTime day;
  DateTime? selection;
  bool saving = false;
  String name = '', phone = '', error = '';
  Service get service => widget.service;

  bool available(DateTime time, DateTime now) =>
      free(widget.items, service, time, now, ignore: widget.old?.id);

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final start = widget.old?.start ?? nextOpening(widget.items, service, now);
    day = dayAt(start ?? now, 0);
    selection = widget.old?.start;
    refresh = Timer.periodic(const Duration(minutes: 1), (_) {
      final today = dayAt(DateTime.now(), 0);
      setState(() {
        if (day.isBefore(today)) {
          day = today;
          selection = null;
        }
      });
    });
  }

  @override
  void dispose() {
    refresh.cancel();
    super.dispose();
  }

  Future<void> submit() async {
    if (saving || !form.currentState!.validate()) return;
    final time = selection;
    final now = DateTime.now();
    if (time == null || !available(time, now)) {
      setState(() => error = 'Выберите свободное время');
      return;
    }
    if (widget.old != null && !widget.old!.start.isAfter(now)) {
      setState(() => error = 'Услуга уже началась');
      return;
    }
    form.currentState!.save();
    setState(() => saving = true);
    final booking = Booking(
      widget.old?.id ?? now.microsecondsSinceEpoch.toString(),
      service,
      time,
      name.trim(),
      phone.trim(),
    );
    final ok = await widget.save(booking);
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        saving = false;
        error =
            'Не удалось сохранить запись. Проверьте выбранное время и повторите.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const weekdays = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
    const label = TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: ink,
    );
    final now = DateTime.now();
    final dates = List.generate(14, (offset) => dayAt(now, offset));
    final slots = dailySlots(day).toList();
    final open = slots.where((time) => available(time, now)).toSet();
    final statuses = [
      for (final time in slots)
        if (open.contains(time))
          _SlotStatus.free
        else if (free(const [], service, time, now))
          _SlotStatus.reserved
        else
          _SlotStatus.unavailable,
    ];
    final selected = selection;
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: paper,
          title: Text(widget.old == null ? 'Новая бронь' : 'Перенос записи'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                child: Form(
                  key: form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: pine,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                serviceIcon(service.category),
                                color: lime,
                                size: 28,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                service.title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 25,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                service.details,
                                style: const TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${service.place} · ${service.minutes} мин · ${money(service.price)}',
                                style: const TextStyle(
                                  color: lime,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text('Дата · ${date(day)}', style: label),
                      const SizedBox(height: 7),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final date in dates)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  label: Text(
                                    '${weekdays[date.weekday - 1]} ${two(date.day)}',
                                  ),
                                  selected: date == day,
                                  onSelected: saving
                                      ? null
                                      : (_) => setState(() {
                                            day = date;
                                            selection = null;
                                            error = '';
                                          }),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('Время начала', style: label),
                      const SizedBox(height: 9),
                      _DayAvailability(statuses: statuses),
                      const SizedBox(height: 9),
                      const SizedBox(height: 4),
                      Text(
                        open.isEmpty
                            ? 'На эту дату свободных слотов нет. Выберите другой день.'
                            : 'Доступно ${open.length} из ${slots.length} вариантов',
                        style: const TextStyle(color: muted),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 7,
                        children: [
                          for (final time in slots)
                            ChoiceChip(
                              showCheckmark: false,
                              label: Text(clock(time)),
                              selected: time == selected && open.contains(time),
                              onSelected: !saving && open.contains(time)
                                  ? (_) => setState(() {
                                        selection = time;
                                        error = '';
                                      })
                                  : null,
                            ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text('Контакты', style: label),
                      const SizedBox(height: 9),
                      TextFormField(
                        enabled: !saving,
                        initialValue:
                            widget.old?.name ?? widget.profile['name'],
                        maxLength: 80,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.person_outline),
                          labelText: 'Имя',
                        ),
                        textCapitalization: TextCapitalization.words,
                        textInputAction: TextInputAction.next,
                        validator: (value) => nameOk(value ?? '')
                            ? null
                            : 'Введите минимум две буквы',
                        onSaved: (value) => name = value!,
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        enabled: !saving,
                        initialValue:
                            widget.old?.phone ?? widget.profile['phone'],
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.phone_outlined),
                          labelText: 'Телефон',
                          hintText: '+7 700 000 00 00',
                        ),
                        validator: (value) => phoneOk(value ?? '')
                            ? null
                            : 'Введите +7 или 8 и ещё 10 цифр',
                        onSaved: (value) => phone = value!,
                      ),
                      const SizedBox(height: 16),
                      if (selected != null && open.contains(selected))
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: lime,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            '${date(selected)} · ${clock(selected)}–${clock(selected.add(Duration(minutes: service.minutes)))}',
                            style: label,
                          ),
                        ),
                      if (error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: saving ? null : submit,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 52),
                        ),
                        child: Text(
                          saving
                              ? 'Сохранение…'
                              : widget.old == null
                                  ? 'Забронировать за ${money(service.price)}'
                                  : 'Сохранить изменения',
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Учебная запись без оплаты. Используйте вымышленные контакты.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum _SlotStatus {
  free('Свободно', Color(0xff8eb957)),
  reserved('Занято', Color(0xffb97431)),
  unavailable('Недоступно', Color(0xffb9c8c0));

  const _SlotStatus(this.label, this.color);
  final String label;
  final Color color;
}

class _DayAvailability extends StatelessWidget {
  const _DayAvailability({required this.statuses});

  final List<_SlotStatus> statuses;

  @override
  Widget build(BuildContext context) {
    final reservedCount =
        statuses.where((status) => status == _SlotStatus.reserved).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (final status in statuses)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      height: 11,
                      decoration: BoxDecoration(
                        color: status.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final time in const [
                '09:00',
                '12:00',
                '15:00',
                '18:00',
                '21:00'
              ])
                Text(time, style: const TextStyle(color: muted, fontSize: 11)),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 13,
          runSpacing: 5,
          children: [
            for (final status in _SlotStatus.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.circle, size: 9, color: status.color),
                  const SizedBox(width: 4),
                  Text(
                    status == _SlotStatus.reserved
                        ? '${status.label} ($reservedCount)'
                        : status.label,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}
