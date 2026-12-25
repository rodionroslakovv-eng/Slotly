import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'domain.dart';

abstract interface class BookingStore {
  Future<List<Booking>> load();
  Future<void> write(Booking booking, List<Booking> updated);
}

BookingStore defaultBookingStore() =>
    kIsWeb ? PreferencesBookingStore() : SqliteBookingStore();

class PreferencesBookingStore implements BookingStore {
  static const key = 'slotly.v1';

  @override
  Future<List<Booking>> load() async {
    final preferences = await SharedPreferences.getInstance();
    return decode(preferences.getString(key) ?? '[]');
  }

  @override
  Future<void> write(Booking booking, List<Booking> updated) async {
    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setString(key, encode(updated))) {
      throw StateError('Could not save bookings');
    }
  }
}

class SqliteBookingStore implements BookingStore {
  Future<Database>? _database;

  Future<Database> _open() async {
    final directory = await getDatabasesPath();
    return openDatabase(
      '$directory/slotly.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE bookings (
            id TEXT PRIMARY KEY,
            service TEXT NOT NULL,
            start TEXT NOT NULL,
            name TEXT NOT NULL,
            phone TEXT NOT NULL,
            cancelled INTEGER NOT NULL CHECK (cancelled IN (0, 1))
          )
        ''');
        await db.execute('CREATE INDEX bookings_start_idx ON bookings(start)');
        final previous = await PreferencesBookingStore().load();
        final batch = db.batch();
        for (final booking in previous) {
          batch.insert('bookings', _row(booking));
        }
        await batch.commit(noResult: true);
      },
    );
  }

  Future<Database> _get() async {
    try {
      return await (_database ??= _open());
    } catch (_) {
      _database = null;
      rethrow;
    }
  }

  static Map<String, Object?> _row(Booking booking) => {
        ...booking.toJson(),
        'cancelled': booking.cancelled ? 1 : 0,
      };

  @override
  Future<List<Booking>> load() async {
    final database = await _get();
    final rows = await database.query('bookings', orderBy: 'start');
    return [
      for (final row in rows)
        Booking.read({...row, 'cancelled': row['cancelled'] == 1}),
    ];
  }

  @override
  Future<void> write(Booking booking, List<Booking> updated) async {
    final database = await _get();
    await database.transaction((transaction) async {
      final existing = await transaction.query(
        'bookings',
        columns: ['start', 'cancelled'],
        where: 'id = ?',
        whereArgs: [booking.id],
      );
      final now = DateTime.now();
      if (existing.isNotEmpty &&
          (existing.single['cancelled'] == 1 ||
              !DateTime.parse(existing.single['start']! as String)
                  .isAfter(now))) {
        throw StateError('Booking can no longer be changed');
      }

      if (!booking.cancelled) {
        final rows = await transaction.query(
          'bookings',
          where: 'service = ? AND cancelled = 0 AND start < ?',
          whereArgs: [booking.service.id, booking.end.toIso8601String()],
        );
        final active = [
          for (final row in rows) Booking.read({...row, 'cancelled': false}),
        ];
        if (!free(
          active,
          booking.service,
          booking.start,
          now,
          ignore: booking.id,
        )) {
          throw StateError('The selected time is no longer available');
        }
      } else if (existing.isEmpty) {
        throw StateError('Booking no longer exists');
      }

      await transaction.insert(
        'bookings',
        _row(booking),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }
}
