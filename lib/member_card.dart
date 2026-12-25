import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'catalog_view.dart';
import 'domain.dart';
import 'account.dart';

class MemberCard extends StatefulWidget {
  final User user;
  final Map<String, dynamic> data;
  final List<Booking> items;
  final VoidCallback openCatalog;
  final ValueChanged<bool> openBookings;
  const MemberCard(this.user, this.data, this.items,
      {required this.openCatalog, required this.openBookings, super.key});
  @override
  State<MemberCard> createState() => _MemberCardState();
}

class _MemberCardState extends State<MemberCard> {
  bool editing = false;
  @override
  Widget build(BuildContext context) {
    if (editing)
      return Profile(widget.user, widget.data,
          close: () => setState(() => editing = false));
    final now = DateTime.now();
    final active = widget.items
        .where((b) => !b.cancelled && b.end.isAfter(now))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final past =
        widget.items.where((b) => !b.cancelled && !b.end.isAfter(now)).length;
    final next = active.firstOrNull;
    final name = widget.data['name'].toString().trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s.characters.first)
        .join()
        .toUpperCase();
    final number = widget.data['phone'].toString();
    final p = number.length >= 10 ? number.substring(number.length - 10) : '';
    final phone = p.isEmpty
        ? number
        : [
            '+7',
            p.substring(0, 3),
            p.substring(3, 6),
            p.substring(6, 8),
            p.substring(8)
          ].join(' ');
    Widget stat(String label, int value, bool history) => Expanded(
        child: InkWell(
            onTap: () => widget.openBookings(history),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('$value',
                  style: const TextStyle(
                      fontSize: 25, fontWeight: FontWeight.bold, color: lime)),
              Text(label,
                  style: const TextStyle(color: Colors.white, fontSize: 13))
            ])));
    Widget tile(
            IconData icon, String title, String subtitle, VoidCallback tap) =>
        Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            child: ListTile(
                onTap: tap,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                leading: CircleAvatar(
                    backgroundColor: lime,
                    foregroundColor: pine,
                    child: Icon(icon, size: 21)),
                title: Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16)),
                subtitle: Text(subtitle,
                    style: const TextStyle(fontSize: 13, color: muted)),
                trailing: const Icon(Icons.chevron_right_rounded)));
    return ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
        children: [
          Row(children: [
            Expanded(
                child: Text('Мой профиль',
                    style: Theme.of(context).textTheme.headlineSmall)),
            IconButton.filledTonal(
                tooltip: 'Редактировать',
                onPressed: () => setState(() => editing = true),
                icon: const Icon(Icons.edit_outlined, size: 20))
          ]),
          const SizedBox(height: 10),
          Container(
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: pine,
                  image: const DecorationImage(
                      image: AssetImage('assets/studio.jpg'),
                      fit: BoxFit.cover,
                      alignment: Alignment.centerRight)),
              clipBehavior: Clip.antiAlias,
              child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                      gradient: LinearGradient(
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                          colors: [
                        Color(0xff112d24),
                        Color(0xf215382b),
                        Color(0x550d261d)
                      ])),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('SLOTLY   /   АЛМАТЫ',
                            style: TextStyle(
                                color: lime,
                                fontWeight: FontWeight.w800,
                                fontSize: 11,
                                letterSpacing: 1.7)),
                        const SizedBox(height: 16),
                        Row(children: [
                          CircleAvatar(
                              backgroundColor: lime,
                              radius: 27,
                              child: Text(initials,
                                  style: const TextStyle(
                                      color: pine,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800))),
                          const SizedBox(width: 13),
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 23)),
                                Text(phone,
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 14))
                              ]))
                        ]),
                        const Divider(height: 30, color: Colors.white30),
                        Row(children: [
                          stat('Активные', active.length, false),
                          stat('Завершены', past, true),
                          stat(
                              'Отменены',
                              widget.items.where((b) => b.cancelled).length,
                              true)
                        ])
                      ]))),
          const SizedBox(height: 20),
          const Text('Ближайшая запись',
              style: TextStyle(
                  color: pine, fontWeight: FontWeight.w800, fontSize: 19)),
          const SizedBox(height: 10),
          if (next != null)
            tile(serviceIcon(next.service.category), next.service.title,
                period(next), () => widget.openBookings(false))
          else
            tile(Icons.add_rounded, 'Выбрать занятие', 'Открыть каталог',
                widget.openCatalog),
          const SizedBox(height: 18),
          tile(Icons.person_outline, 'Изменить профиль',
              widget.user.email ?? '', () => setState(() => editing = true)),
          const SizedBox(height: 8),
          tile(Icons.history, 'История бронирований',
              'Завершённые и отменённые', () => widget.openBookings(true)),
          const SizedBox(height: 10),
          TextButton.icon(
              onPressed: () => FirebaseAuth.instance.signOut(),
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Выйти из аккаунта'))
        ]);
  }
}
