import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stridewise/models/stride_models.dart';
import 'package:stridewise/services/reminder_scheduler.dart';
import 'package:stridewise/state/stride_state.dart';

class FakeReminderBackend implements ReminderBackend {
  @override
  bool supported = true;
  bool granted = true;
  bool grantOnRequest = false;
  bool failSchedule = false;
  int initializationCount = 0;
  int requestCount = 0;
  int scheduleCount = 0;
  final notifications = <int, String?>{};
  final cancelled = <int>[];

  @override
  Future<void> initialize() async {
    initializationCount++;
  }

  @override
  Future<bool> permissionGranted() async => granted;
  @override
  Future<bool> requestPermission() async {
    requestCount++;
    return granted = grantOnRequest;
  }

  @override
  Future<Map<int, String?>> pending() async => Map.of(notifications);
  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    notifications.remove(id);
  }

  @override
  Future<void> schedule(WorkoutReminder reminder) async {
    if (failSchedule) throw StateError('Fake scheduling failure');
    scheduleCount++;
    notifications[reminder.id] = reminder.payload;
  }
}

PlannedSession row(
  int day, {
  PlanSessionStatus status = PlanSessionStatus.upcoming,
  bool reminder = true,
}) => PlannedSession(
  id: 'day-$day',
  dayShort: 'MON',
  dateNumber: '$day',
  date: DateTime.utc(2027, 1, day),
  title: 'Suggested workout',
  meta: '',
  status: status,
  accentColor: Colors.green,
  activity: ActivityType.jog,
  targetType: TargetType.time,
  targetValue: 10,
  reminderEnabled: reminder,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DateTime now;
  late FakeReminderBackend backend;
  late ReminderScheduler scheduler;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2027, 1, 4, 6);
    backend = FakeReminderBackend();
    scheduler = ReminderScheduler(backend, now: () => now);
  });

  List<WorkoutReminder> plan(
    List<PlannedSession> rows, {
    TimeOfDay time = const TimeOfDay(hour: 7, minute: 30),
    bool enabled = true,
  }) => WorkoutReminder.fromPlan(
    rows: rows,
    time: time,
    now: now,
    enabled: enabled,
  );

  test('UTC calendar key becomes local preferred wall clock', () {
    final reminder = plan([row(4)]).single;
    expect(reminder.when, DateTime(2027, 1, 4, 7, 30));
    expect(reminder.when.isUtc, isFalse);
    expect(reminder.payload, contains(reminder.when.toUtc().toIso8601String()));
  });

  test('past and exact-now reminders are skipped rather than fired late', () {
    now = DateTime(2027, 1, 4, 7, 30);
    expect(plan([row(3), row(4), row(6)]).map((r) => r.when.day), [6]);
  });

  test('muted, completed and rest rows are excluded', () {
    final result = plan([
      row(4, status: PlanSessionStatus.done),
      row(5, status: PlanSessionStatus.rest),
      row(6, reminder: false),
      row(7),
    ]);
    expect(result.single.when.day, 7);
    expect(plan([row(7)], enabled: false), isEmpty);
  });

  test('stable day IDs deduplicate and survive time changes', () {
    final first = plan([row(4), row(4)]).single;
    final changed = plan([
      row(4),
    ], time: const TimeOfDay(hour: 18, minute: 0)).single;
    expect(first.id, changed.id);
    expect(first.payload, isNot(changed.payload));
  });

  test('identical sync is idempotent', () async {
    final desired = plan([row(4), row(6)]);
    final result = await scheduler.sync(enabled: true, desired: desired);
    expect(result.status, ReminderStatus.scheduled);
    expect(result.count, 2);
    await scheduler.sync(enabled: true, desired: desired);
    expect(backend.scheduleCount, 2);
    expect(backend.initializationCount, 1);
    expect(backend.cancelled, isEmpty);
  });

  test('changed time replaces old alarm, removed day is cancelled', () async {
    final original = plan([row(4), row(6)]);
    await scheduler.sync(enabled: true, desired: original);
    final changed = plan([row(4)], time: const TimeOfDay(hour: 18, minute: 0));
    await scheduler.sync(enabled: true, desired: changed);
    expect(backend.cancelled, containsAll(original.map((r) => r.id)));
    expect(backend.notifications, {changed.single.id: changed.single.payload});
  });

  test('turning off reminders leaves unrelated notifications alone', () async {
    backend.notifications[1] = 'another-feature';
    await scheduler.sync(enabled: true, desired: plan([row(4)]));
    final result = await scheduler.sync(enabled: false, desired: []);
    expect(result.status, ReminderStatus.off);
    expect(backend.notifications, {1: 'another-feature'});
  });

  test('permission denied never prompts on automatic sync', () async {
    final desired = plan([row(4)]);
    await scheduler.sync(enabled: true, desired: desired);
    backend.granted = false;
    final result = await scheduler.sync(enabled: true, desired: desired);
    expect(result.status, ReminderStatus.permissionRequired);
    expect(backend.notifications, isEmpty);
    expect(backend.requestCount, 0);
  });

  test('explicit permission request schedules after grant', () async {
    backend.granted = false;
    backend.grantOnRequest = true;
    final result = await scheduler.sync(
      enabled: true,
      desired: plan([row(4)]),
      requestPermission: true,
    );
    expect(backend.requestCount, 1);
    expect(result.status, ReminderStatus.scheduled);
    expect(backend.notifications.length, 1);
  });

  test(
    'queued changes finish in order and cannot leave obsolete alarms',
    () async {
      final first = scheduler.sync(enabled: true, desired: plan([row(4)]));
      final last = scheduler.sync(enabled: false, desired: []);
      await first;
      expect((await last).status, ReminderStatus.off);
      expect(backend.notifications, isEmpty);
    },
  );

  test('scheduler handles plugin errors and can retry', () async {
    backend.failSchedule = true;
    final desired = plan([row(4)]);
    expect(
      (await scheduler.sync(enabled: true, desired: desired)).status,
      ReminderStatus.failed,
    );
    backend.failSchedule = false;
    expect(
      (await scheduler.sync(enabled: true, desired: desired)).status,
      ReminderStatus.scheduled,
    );
  });

  test('unsupported platform does not call native initialization', () async {
    backend.supported = false;
    expect(
      (await scheduler.sync(enabled: true, desired: plan([row(4)]))).status,
      ReminderStatus.unavailable,
    );
    expect(backend.initializationCount, 0);
  });

  test(
    'calendar navigation never changes current-week reminder requests',
    () async {
      final state = StrideState(now: () => now, reminderScheduler: scheduler);
      addTearDown(() async {
        await state.flushSessionHistory();
        state.dispose();
      });
      expect(state.upcomingReminders, isEmpty);
      state.completeOnboarding();
      await state.refreshReminders();
      final original = state.upcomingReminders.map((r) => r.id).toList();
      expect(original.length, 3);
      state.setWeekOffset(-1);
      expect(state.upcomingReminders.map((r) => r.id), original);
      await state.refreshReminders();
      expect(backend.notifications.keys, unorderedEquals(original));
    },
  );

  test('per-session mute persists after app state restoration', () async {
    final state = StrideState(now: () => now, reminderScheduler: scheduler);
    addTearDown(() async {
      await state.flushSessionHistory();
      state.dispose();
    });
    state.completeOnboarding();
    await state.refreshReminders();
    final suggestion = state.weekSessions.firstWhere(
      (s) => s.status == PlanSessionStatus.today,
    );
    final mutedId = state.upcomingReminders.first.id;
    state.toggleSessionReminder(suggestion.id);
    await state.flushSessionHistory();
    await state.refreshReminders();
    expect(backend.notifications.containsKey(mutedId), isFalse);
    final restored = StrideState(now: () => now, reminderScheduler: scheduler);
    addTearDown(restored.dispose);
    await restored.restoreAppState();
    await restored.refreshReminders();
    expect(
      restored.weekSessions
          .firstWhere((s) => s.id == suggestion.id)
          .reminderEnabled,
      isFalse,
    );
    expect(restored.upcomingReminders.length, 2);
    expect(backend.notifications.containsKey(mutedId), isFalse);
  });

  test('workout completion cancels same-day reminder and replans', () async {
    final state = StrideState(now: () => now, reminderScheduler: scheduler);
    addTearDown(() async {
      await state.flushSessionHistory();
      state.dispose();
    });
    state.completeOnboarding();
    await state.refreshReminders();
    final todayId = state.upcomingReminders.first.id;
    state.finishActiveSession(
      elapsedSeconds: 600,
      distanceKm: 1,
      activity: ActivityType.jog,
      trackingQuality: 'good',
      targetType: TargetType.time,
      targetValue: 10,
    );
    await state.refreshReminders();
    expect(backend.notifications.containsKey(todayId), isFalse);
    expect(state.upcomingReminders.every((r) => r.when.day > 4), isTrue);
  });

  test(
    'time preference and global toggle reconcile state with backend',
    () async {
      final state = StrideState(now: () => now, reminderScheduler: scheduler);
      addTearDown(() async {
        await state.flushSessionHistory();
        state.dispose();
      });
      state.completeOnboarding();
      await state.refreshReminders();
      state.setReminderTime(const TimeOfDay(hour: 18, minute: 0));
      await state.refreshReminders();
      expect(state.upcomingReminders.every((r) => r.when.hour == 18), isTrue);
      expect(
        backend.notifications.values,
        unorderedEquals(state.upcomingReminders.map((r) => r.payload)),
      );
      state.toggleReminders();
      await state.refreshReminders();
      expect(backend.notifications, isEmpty);
      expect(state.reminderResult.status, ReminderStatus.off);
    },
  );
}
