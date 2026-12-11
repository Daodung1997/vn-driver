/// Shared Smart Trip Priority & Local-Time Formatter for Driver App and Customer App.
/// Ensures:
/// 1. All UTC timestamps (`scheduled_start`, `scheduled_end`, `created_at`) convert accurately to `.toLocal()`.
/// 2. Active Schedule prioritizes:
///    - Rank 0: Currently running trips (`IN_PROGRESS`, `ARRIVED_PICKUP`, `DEPARTED`)
///    - Rank 1: Today's newly created trips (`isToday && isNewlyCreated`, newest first)
///    - Rank 2: Today's remaining scheduled trips (`isToday`, earliest upcoming first)
///    - Rank 3: Newly created upcoming trips (`isNewlyCreated` within 24h, newest first)
///    - Rank 4: Other upcoming future trips (`scheduled_start ASC`)
/// 3. Past / Completed / Cancelled trips separate cleanly into History (`scheduled_start DESC`).
class TripScheduleSorter {
  static DateTime parseLocal(dynamic rawIso) {
    if (rawIso == null) return DateTime.now();
    final parsed = DateTime.tryParse(rawIso.toString());
    return (parsed ?? DateTime.now()).toLocal();
  }

  static String _pad2(int n) => n.toString().padLeft(2, '0');

  static String fmtLocalDate(dynamic rawIso) {
    final d = parseLocal(rawIso);
    return '${d.year}-${_pad2(d.month)}-${_pad2(d.day)}';
  }

  static String fmtLocalTime(dynamic rawIso) {
    final d = parseLocal(rawIso);
    return '${_pad2(d.hour)}:${_pad2(d.minute)}';
  }

  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool isTripToday(Map<String, dynamic> trip, {DateTime? now}) {
    final ref = (now ?? DateTime.now()).toLocal();
    final todayStart = DateTime(ref.year, ref.month, ref.day);
    final tomorrowStart = todayStart.add(const Duration(days: 1));
    final s = parseLocal(trip['scheduled_start']);
    final e = parseLocal(trip['scheduled_end']);
    return s.isBefore(tomorrowStart) && e.isAfter(todayStart);
  }

  static bool isNewlyCreated(Map<String, dynamic> trip, {DateTime? now}) {
    final status = (trip['status'] ?? '').toString();
    if (status == 'COMPLETED' || status == 'CANCELLED' || status == 'NOT_EXECUTED') return false;
    final rawCreated = trip['created_at'];
    if (rawCreated == null) return false;
    final created = DateTime.tryParse(rawCreated.toString())?.toLocal();
    if (created == null) return false;
    final ref = (now ?? DateTime.now()).toLocal();
    final age = ref.difference(created);
    return !age.isNegative && age.inHours < 24;
  }

  static bool isInProgressStatus(String status) =>
      status == 'IN_PROGRESS' ||
      status == 'ARRIVED_PICKUP' ||
      status == 'DEPARTED';

  static bool isHistoryTrip(Map<String, dynamic> trip, {DateTime? now}) {
    final status = (trip['status'] ?? '').toString();
    if (status == 'COMPLETED' || status == 'CANCELLED' || status == 'NOT_EXECUTED') return true;
    if (isInProgressStatus(status)) return false;
    final ref = (now ?? DateTime.now()).toLocal();
    final todayStart = DateTime(ref.year, ref.month, ref.day);
    final e = parseLocal(trip['scheduled_end']);
    return e.isBefore(todayStart);
  }

  static int _priorityBucket(Map<String, dynamic> t, DateTime ref) {
    final status = (t['status'] ?? '').toString();
    if (isInProgressStatus(status)) return 0;
    final today = isTripToday(t, now: ref);
    final fresh = isNewlyCreated(t, now: ref);
    if (today && fresh) return 1;
    if (today) return 2;
    if (fresh) return 3;
    return 4;
  }

  static List<Map<String, dynamic>> sortActivePriority(
    List<dynamic> rawTrips, {
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    final active = rawTrips
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((t) => !isHistoryTrip(t, now: ref))
        .toList();

    active.sort((a, b) {
      final ba = _priorityBucket(a, ref);
      final bb = _priorityBucket(b, ref);
      if (ba != bb) return ba.compareTo(bb);

      // Inside Newly Created buckets (1 or 3), put the most recently created trip first!
      if (ba == 1 || ba == 3) {
        final ca = parseLocal(a['created_at']);
        final cb = parseLocal(b['created_at']);
        final cmpCreated = cb.compareTo(ca);
        if (cmpCreated != 0) return cmpCreated;
      }

      final sa = parseLocal(a['scheduled_start']);
      final sb = parseLocal(b['scheduled_start']);
      return sa.compareTo(sb);
    });

    return active;
  }

  static List<Map<String, dynamic>> filterTodayPriority(
    List<dynamic> rawTrips, {
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    return sortActivePriority(rawTrips, now: ref)
        .where((t) =>
            isTripToday(t, now: ref) ||
            isInProgressStatus((t['status'] ?? '').toString()))
        .toList();
  }

  static List<Map<String, dynamic>> sortHistory(
    List<dynamic> rawTrips, {
    DateTime? now,
  }) {
    final ref = (now ?? DateTime.now()).toLocal();
    final hist = rawTrips
        .map((e) => Map<String, dynamic>.from(e as Map))
        .where((t) => isHistoryTrip(t, now: ref))
        .toList();

    hist.sort((a, b) {
      final sa = parseLocal(a['scheduled_start']);
      final sb = parseLocal(b['scheduled_start']);
      return sb.compareTo(sa);
    });
    return hist;
  }
}
