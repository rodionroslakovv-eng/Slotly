import 'member_card.dart';
import 'catalog_view.dart';
import 'booking_store.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'account.dart';
import 'firebase_options.dart';
import 'domain.dart';
import 'editor.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(options: options);
  if (options.projectId == 'demo-slotly') {
    await FirebaseAuth.instance.useAuthEmulator('127.0.0.1', 9099);
    FirebaseFirestore.instance.useFirestoreEmulator('127.0.0.1', 8080);
  }
  runApp(const Slotly());
}

class Member extends StatefulWidget {
  final User user;
  const Member(this.user, {super.key});
  @override
  State<Member> createState() => _MemberState();
}

class _MemberState extends State<Member> {
  bool firstProfile = false;
  late final profile =
      account(widget.user.uid).snapshots(includeMetadataChanges: true);
  @override
  Widget build(BuildContext context) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: profile,
        builder: (context, snap) {
          if (snap.hasError)
            return Scaffold(
                body: Center(
                    child: TextButton(
                        onPressed: () => FirebaseAuth.instance.signOut(),
                        child: const Text(
                            'Профиль недоступен. Проверьте правила Firestore и войдите снова'))));
          if (!snap.hasData)
            return const Scaffold(
                body: Center(child: CircularProgressIndicator()));
          final data = snap.data!.data();
          if (data == null) firstProfile = true;
          if (data == null)
            return Scaffold(
                body: SafeArea(
                    child: Center(
                        child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 520),
                            child: Profile(widget.user, const {})))));
          return Home(
              user: widget.user, profile: data, firstProfile: firstProfile);
        },
      );
}

class Slotly extends StatelessWidget {
  final BookingStore? store;
  const Slotly({super.key, this.store});
  @override
  Widget build(BuildContext context) => store != null
      ? MaterialApp(home: Home(testStore: store))
      : StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, auth) => MaterialApp(
            key: ValueKey(auth.data?.uid),
            title: 'Slotly',
            debugShowCheckedModeBanner: false,
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(seedColor: pine).copyWith(
                primary: pine,
                secondaryContainer: lime,
                onSecondaryContainer: pine,
              ),
              scaffoldBackgroundColor: paper,
              textTheme: const TextTheme(
                headlineSmall:
                    TextStyle(fontWeight: FontWeight.w800, color: ink),
              ),
              inputDecorationTheme: const InputDecorationTheme(
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderSide: BorderSide(color: line),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: line),
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                ),
              ),
            ),
            home: auth.connectionState == ConnectionState.waiting
                ? const Scaffold(
                    body: Center(child: CircularProgressIndicator()))
                : auth.data == null
                    ? const SignIn()
                    : Member(auth.data!),
          ),
        );
}

class Home extends StatefulWidget {
  final User? user;
  final BookingStore? testStore;
  final Map<String, dynamic> profile;
  final bool firstProfile;
  const Home(
      {super.key,
      this.firstProfile = false,
      this.user,
      this.profile = const {},
      this.testStore});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Booking> items = [];
  int tab = 0, category = 0;
  String query = '';
  bool ready = false, error = false, busy = false, archive = false;
  bool todayOnly = false;
  final search = TextEditingController();
  late final Timer timer;
  String get prefKey => 'slotly.category.${widget.user?.uid}';
  late final records = account(widget.user!.uid).collection('bookings');
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;

  Future<void> restoreCategory() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getInt(prefKey) ?? 0;
    if (mounted && value >= 0 && value < categories.length)
      setState(() => category = value);
  }

  Future<void> choose(int value) async {
    setState(() => category = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(prefKey, value);
  }

  @override
  void initState() {
    super.initState();
    if (widget.firstProfile) tab = 2;
    restoreCategory();
    load();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    subscription?.cancel();
    timer.cancel();
    search.dispose();
    super.dispose();
  }

  void load() async {
    if (widget.testStore != null) {
      final data = await widget.testStore!.load();
      if (mounted)
        setState(() {
          items = data;
          ready = true;
        });
      return;
    }
    subscription?.cancel();
    subscription = records.snapshots().listen((snapshot) {
      if (!mounted) return;
      try {
        final data = snapshot.docs.map((doc) {
          final m = doc.data();
          m['start'] = (m['start'] as Timestamp).toDate().toIso8601String();
          return Booking.read(m);
        }).toList();
        setState(() {
          items = data;
          ready = true;
          error = false;
        });
      } catch (_) {
        setState(() => error = true);
      }
    }, onError: (Object e) {
      if (mounted) setState(() => error = true);
    });
  }

  Future<bool> save(Booking b) async {
    if (busy ||
        (!b.cancelled &&
            !free(items, b.service, b.start, DateTime.now(), ignore: b.id)))
      return false;
    setState(() => busy = true);
    try {
      if (widget.testStore != null) {
        final next = [...items.where((i) => i.id != b.id), b];
        await widget.testStore!.write(b, next);
        if (mounted) setState(() => items = next);
        return true;
      }
      final target = records.doc(b.id);
      if (b.cancelled) {
        await target.update({'cancelled': true});
      } else {
        await target.set({
          ...b.toJson(),
          'phone': digits(b.phone),
          'start': Timestamp.fromDate(b.start)
        });
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String v) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(v)));
  Future<void> edit(Service s, [Booking? old]) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => Editor(
            profile: widget.profile,
            service: s,
            items: items,
            old: old,
            save: save),
      ),
    );
    if (done == true && mounted) {
      setState(() {
        tab = 1;
        archive = false;
      });
      message(
        old == null ? 'Бронь сохранена в аккаунте' : 'Запись обновлена',
      );
    }
  }

  Future<void> confirm(Booking booking) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Отменить бронь?'),
        content: Text('${booking.service.title}\n${period(booking)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Оставить'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Да, отменить'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await save(booking.cancel());
    if (!mounted) return;
    if (ok) setState(() => archive = true);
    message(
      ok ? 'Бронь отменена. Время свободно' : 'Не удалось отменить бронь',
    );
  }

  void resetFilters() {
    search.clear();
    choose(0);
    setState(() {
      category = 0;
      query = '';
      todayOnly = false;
    });
  }

  Widget bookings() {
    final now = DateTime.now();
    final list = items
        .where(
          (booking) =>
              (booking.cancelled || !booking.end.isAfter(now)) == archive,
        )
        .toList()
      ..sort(
        (a, b) =>
            archive ? b.start.compareTo(a.start) : a.start.compareTo(b.start),
      );

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 740),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('Мои брони', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Активные')),
                  ButtonSegment(value: true, label: Text('История')),
                ],
                selected: {archive},
                onSelectionChanged: (value) =>
                    setState(() => archive = value.first),
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    const Icon(
                      Icons.event_available_outlined,
                      size: 48,
                      color: pine,
                    ),
                    const SizedBox(height: 12),
                    Text(archive ? 'История пуста' : 'Пока нет записей'),
                    if (!archive)
                      TextButton(
                        onPressed: () => setState(() => tab = 0),
                        child: const Text('В каталог'),
                      ),
                  ],
                ),
              ),
            for (final booking in list)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _BookingCard(
                  booking: booking,
                  now: now,
                  onEdit: busy ? null : () => edit(booking.service, booking),
                  onCancel: busy ? null : () => confirm(booking),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => layout(constraints.maxWidth >= 720),
      );

  Widget layout(bool wide) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: paper,
        titleSpacing: 0,
        title: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: wide ? 32 : 16),
              child: Row(
                children: [
                  const Brand(),
                  const Spacer(),
                  if (wide) ...[
                    TextButton.icon(
                      onPressed: () => setState(() => tab = 0),
                      icon: const Icon(Icons.grid_view_rounded),
                      label: const Text('Каталог'),
                      style: tab == 0
                          ? TextButton.styleFrom(backgroundColor: lime)
                          : null,
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        tab = 1;
                        archive = false;
                      }),
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: const Text('Брони'),
                      style: tab == 1
                          ? TextButton.styleFrom(backgroundColor: lime)
                          : null,
                    ),
                    TextButton.icon(
                        onPressed: () => setState(() => tab = 2),
                        icon: const Icon(Icons.person_outline),
                        label: const Text("Профиль"),
                        style: tab == 2
                            ? TextButton.styleFrom(backgroundColor: lime)
                            : null),
                  ] else
                    const Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 17,
                          color: muted,
                        ),
                        SizedBox(width: 3),
                        Text(
                          'Алматы',
                          style: TextStyle(fontSize: 14, color: muted),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: error
                ? TextButton(
                    onPressed: load,
                    child: const Text('Не удалось открыть записи. Повторить'),
                  )
                : !ready
                    ? const CircularProgressIndicator()
                    : tab == 2 && widget.user != null
                        ? Center(
                            child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(maxWidth: 520),
                                child: MemberCard(
                                    widget.user!, widget.profile, items,
                                    openCatalog: () => setState(() => tab = 0),
                                    openBookings: (history) => setState(() {
                                          tab = 1;
                                          archive = history;
                                        }))))
                        : tab == 1
                            ? bookings()
                            : CatalogView(
                                search: search,
                                query: query,
                                category: category,
                                todayOnly: todayOnly,
                                items: items,
                                onQuery: (value) =>
                                    setState(() => query = value),
                                onCategory: choose,
                                onToday: (value) =>
                                    setState(() => todayOnly = value),
                                onReset: resetFilters,
                                onService: edit,
                                onBookings: () => setState(() {
                                  tab = 1;
                                  archive = false;
                                }),
                              ),
          ),
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              height: 66,
              selectedIndex: tab,
              onDestinationSelected: (index) => setState(() {
                tab = index;
                if (index == 1) archive = false;
              }),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.grid_view_rounded),
                  label: 'Каталог',
                ),
                NavigationDestination(
                  icon: Icon(Icons.calendar_month_outlined),
                  label: 'Брони',
                ),
                NavigationDestination(
                    icon: Icon(Icons.person_outline), label: 'Профиль'),
              ],
            ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.now,
    required this.onEdit,
    required this.onCancel,
  });
  final Booking booking;
  final DateTime now;
  final VoidCallback? onEdit;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final upcoming = !booking.cancelled && booking.start.isAfter(now);
    final status = booking.cancelled
        ? 'Отменена'
        : upcoming
            ? 'Подтверждена'
            : booking.end.isAfter(now)
                ? 'Идёт сейчас'
                : 'Завершена';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: upcoming ? lime : paper,
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                status,
                style: const TextStyle(
                  color: pine,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              booking.service.title,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              period(booking),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${booking.service.place} · ${money(booking.service.price)}',
              style: const TextStyle(color: muted),
            ),
            Text(booking.name, style: const TextStyle(color: muted)),
            if (upcoming) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Перенести'),
                  ),
                  TextButton(
                    onPressed: onCancel,
                    child: const Text('Отменить'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
