import 'package:flutter_test/flutter_test.dart';
import 'package:vndrivez_core/vndrivez_core.dart';

void main() {
  test('TripScheduleSorter prioritizes Running -> Today+New -> Today -> Future+New -> Future, and separates History', () {
    final now = DateTime(2026, 12, 7, 9, 0);

    final rawTrips = [
      // Old completed trip from 5 days ago -> must go to History, NOT top of Schedule!
      {
        'id': 'old-completed',
        'title': 'Old Completed Trip',
        'status': 'COMPLETED',
        'scheduled_start': DateTime(2026, 12, 2, 8, 0).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 2, 9, 0).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 1, 8, 0).toUtc().toIso8601String(),
      },
      // Future trip 5 days later, created 3 days ago -> Rank 4
      {
        'id': 'future-old-created',
        'title': 'Future Standard Trip',
        'status': 'SCHEDULED',
        'scheduled_start': DateTime(2026, 12, 12, 8, 0).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 12, 9, 0).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 4, 8, 0).toUtc().toIso8601String(),
      },
      // Future trip tomorrow, JUST CREATED 5 minutes ago -> Rank 3 (ahead of older future trips!)
      {
        'id': 'future-newly-created',
        'title': 'Newly Created Tomorrow Trip',
        'status': 'SCHEDULED',
        'scheduled_start': DateTime(2026, 12, 8, 14, 0).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 8, 16, 0).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 7, 8, 55).toUtc().toIso8601String(),
      },
      // Today trip at 13:00, created 4 days ago -> Rank 2
      {
        'id': 'today-standard',
        'title': 'Today Afternoon Trip',
        'status': 'SCHEDULED',
        'scheduled_start': DateTime(2026, 12, 7, 13, 0).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 7, 15, 0).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 3, 10, 0).toUtc().toIso8601String(),
      },
      // Today trip at 16:00, JUST CREATED 2 minutes ago -> Rank 1
      {
        'id': 'today-newly-created',
        'title': 'Today Newly Dispatched Trip',
        'status': 'SCHEDULED',
        'scheduled_start': DateTime(2026, 12, 7, 16, 0).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 7, 17, 30).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 7, 8, 58).toUtc().toIso8601String(),
      },
      // Currently IN_PROGRESS trip -> Rank 0 (#1 at top!)
      {
        'id': 'currently-running',
        'title': 'Active Running Trip',
        'status': 'IN_PROGRESS',
        'scheduled_start': DateTime(2026, 12, 7, 8, 30).toUtc().toIso8601String(),
        'scheduled_end': DateTime(2026, 12, 7, 10, 0).toUtc().toIso8601String(),
        'created_at': DateTime(2026, 12, 5, 10, 0).toUtc().toIso8601String(),
      },
    ];

    final active = TripScheduleSorter.sortActivePriority(rawTrips, now: now);
    expect(
      active.map((e) => e['id']).toList(),
      equals([
        'currently-running',
        'today-newly-created',
        'today-standard',
        'future-newly-created',
        'future-old-created',
      ]),
    );

    final history = TripScheduleSorter.sortHistory(rawTrips, now: now);
    expect(history.map((e) => e['id']).toList(), equals(['old-completed']));
  });
}
