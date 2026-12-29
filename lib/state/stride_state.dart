import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../algorithms/motion_metrics.dart';
import '../algorithms/training_plan_engine.dart';
import '../algorithms/workout_analytics.dart';
import '../algorithms/weekly_planner.dart';
import '../models/gps_sample.dart';
import '../models/stride_models.dart';
import '../models/training_recommendation.dart';
import '../services/auth_service.dart';
import '../services/preference_codec.dart';
import '../services/reminder_scheduler.dart';
import '../theme/app_theme.dart';
import '../utils/pace_calculator.dart';

/// Central state for StrideWise.
class StrideState extends ChangeNotifier {
  StrideState({
    bool demoMode = false,
    DateTime Function()? now,
    ReminderScheduler? reminderScheduler,
    AuthService? authService,
  }) : _demoMode = demoMode,
       _now = now ?? DateTime.now,
       _reminderScheduler = reminderScheduler,
       _authService =
           authService ??
           (Firebase.apps.isNotEmpty
               ? FirebaseGoogleAuthService()
               : NoopAuthService()) {
    if (demoMode) {
      _profile = _profile.copyWith(name: 'Alex Morgan');
      _seedInitialData();
    } else {
      _sessions = [];
    }
    _authUser = _authService.currentUser;
    _syncProfileFromAuth(_authUser);
    _authSubscription = _authService.authStateChanges.listen((user) {
      _authUser = user;
      _syncProfileFromAuth(user);
      notifyListeners();
    });
  }

  final AuthService _authService;
  StreamSubscription<AuthUser?>? _authSubscription;
  AuthUser? _authUser;
  bool _isAuthBusy = false;
  String? _authError;

  UserProfile _profile = const UserProfile(
    name: '',
    fitnessLevel: FitnessLevel.beginner,
    preferredActivity: ActivityType.jog,
    ageRange: '30–44',
    weightKg: 72,
    heightCm: 175,
    goal: TrainingGoal.endurance,
  );
  CoachSettings _settings = const CoachSettings();
  bool _onboardingCompleted = false;
  bool _disposed = false;
  bool get onboardingCompleted => _onboardingCompleted;
  final ReminderScheduler? _reminderScheduler;
  ReminderResult _reminderResult = const ReminderResult(
    ReminderStatus.unavailable,
  );
  int _reminderRevision = 0;
  ReminderResult get reminderResult => _reminderResult;
  String get reminderStatusLabel {
    if (!_settings.remindersEnabled) return 'Reminders off';
    return switch (_reminderResult.status) {
      ReminderStatus.unavailable => 'Notifications unavailable',
      ReminderStatus.off => 'Reminders off',
      ReminderStatus.permissionRequired => 'Tap to allow notifications',
      ReminderStatus.noUpcoming => 'No upcoming reminders this week',
      ReminderStatus.scheduled =>
        '${_reminderResult.count} scheduled this week (approximate time)',
      ReminderStatus.failed => 'Could not sync reminders. Tap to retry.',
    };
  }

  List<WorkoutReminder> get upcomingReminders => WorkoutReminder.fromPlan(
    rows: _weekSessionsFor(0),
    time: _settings.reminderTime,
    now: _now(),
    enabled: !_demoMode && _onboardingCompleted && _settings.remindersEnabled,
  );

  Future<void> refreshReminders({bool requestPermission = false}) async {
    final scheduler = _reminderScheduler;
    if (_disposed || _demoMode || scheduler == null) return;
    final revision = ++_reminderRevision;
    await flushSessionHistory();
    if (_disposed || (revision != _reminderRevision && !requestPermission)) {
      return;
    }
    final result = await scheduler.sync(
      enabled: _onboardingCompleted && _settings.remindersEnabled,
      desired: upcomingReminders,
      requestPermission: requestPermission,
    );
    if (_disposed || revision != _reminderRevision) return;
    if (result.status != _reminderResult.status ||
        result.count != _reminderResult.count) {
      _reminderResult = result;
      notifyListeners();
    }
  }

  static const _preferencesKey = 'stridewise_preferences_v1';

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }

  void completeOnboarding() {
    if (_onboardingCompleted) return;
    _onboardingCompleted = true;
    _persistPreferences();
    notifyListeners();
  }

  // Bind a saved plan to the real history it was accepted against.
  // If history and preferences were interrupted between disk writes,
  // a stale plan will not be restored.
  String _historySignature() => jsonEncode(
    (_sessions.where((session) => !session.isDemo).toList()
          ..sort((a, b) => a.id.compareTo(b.id)))
        .map(
          (session) => [
            session.id,
            session.feel?.name,
            session.feedbackSubmitted,
          ],
        )
        .toList(),
  );

  Future<void> restoreAppState() async {
    if (_demoMode || _disposed) return;
    try {
      await loadPersistedSessions();
      if (_disposed) return;
      final prefs = await SharedPreferences.getInstance();
      if (_disposed) return;
      final encoded = prefs.getString(_preferencesKey);
      if (encoded == null) return;
      final data = Map<String, dynamic>.from(jsonDecode(encoded) as Map);
      if (data['schemaVersion'] != 1) return;
      if (data['profile'] is Map) {
        _profile = PreferenceCodec.profileFromJson(
          Map<String, dynamic>.from(data['profile'] as Map),
          _profile,
        );
      }
      if (data['settings'] is Map) {
        _settings = PreferenceCodec.settingsFromJson(
          Map<String, dynamic>.from(data['settings'] as Map),
          _settings,
        );
      }
      _onboardingCompleted = data['onboardingCompleted'] == true;
      _mutedCalendarDays.clear();
      final muted = data['mutedCalendarDays'];
      if (muted is List) {
        final today = WorkoutAnalytics.dayKey(_now());
        for (final value in muted.whereType<String>()) {
          if (!value.startsWith('suggestion:')) continue;
          final date = DateTime.tryParse(value.substring('suggestion:'.length));
          if (date != null &&
              !date.isBefore(today) &&
              value == 'suggestion:${date.toUtc().toIso8601String()}') {
            _mutedCalendarDays.add(value);
          }
        }
      }
      _setupActivity = _profile.preferredActivity;
      _setupVoice = _settings.voiceEnabled;
      _setupVibration = _settings.vibrationEnabled;
      _setupAutoPause = _settings.autoPause;
      _acceptedRecommendation = null;
      _setupRecommendation = null;
      if (data['acceptedPlan'] is Map &&
          data['historySignature'] == _historySignature()) {
        try {
          final plan = PreferenceCodec.planFromJson(
            Map<String, dynamic>.from(data['acceptedPlan'] as Map),
          );
          if (_matchesLivePlan(plan)) {
            _acceptedRecommendation = plan;
            _applyRecommendation(plan);
          }
        } catch (error) {
          debugPrint('StrideWise ignored invalid accepted plan: $error');
        }
      }
      notifyListeners();
    } catch (error) {
      debugPrint('StrideWise could not restore preferences: $error');
    }
  }

  // Use the same serial queue as workout history writes.
  Future<void> _persistPreferences() {
    if (_demoMode) return Future<void>.value();
    final today = WorkoutAnalytics.dayKey(_now());
    _mutedCalendarDays.removeWhere((id) {
      final date = DateTime.tryParse(id.substring('suggestion:'.length));
      return date == null || date.isBefore(today);
    });
    final plan = _acceptedRecommendation;
    final encoded = jsonEncode({
      'schemaVersion': 1,
      'profile': PreferenceCodec.profileToJson(_profile),
      'settings': PreferenceCodec.settingsToJson(_settings),
      'onboardingCompleted': _onboardingCompleted,
      'acceptedPlan': plan == null ? null : PreferenceCodec.planToJson(plan),
      'historySignature': _historySignature(),
      'mutedCalendarDays': _mutedCalendarDays.toList()..sort(),
    });
    _pendingSessionWrite = _pendingSessionWrite.then<void>((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (!await prefs.setString(_preferencesKey, encoded)) {
          debugPrint('StrideWise preferences write failed.');
        }
      } catch (error) {
        debugPrint('StrideWise preferences write failed: $error');
      }
    });
    // Reconcile after the history/preferences queue has written the snapshot.
    if (_reminderScheduler != null) {
      unawaited(refreshReminders());
    }
    return _pendingSessionWrite;
  }

  // Navigation
  int _currentTab = 0;

  // Training recommendation
  final TrainingPlanEngine _trainingPlanEngine = const TrainingPlanEngine();

  TrainingRecommendation? _acceptedRecommendation;
  TrainingRecommendation? _setupRecommendation;

  TrainingRecommendation? get setupRecommendation => _setupRecommendation;

  bool _samePrescription(TrainingRecommendation a, TrainingRecommendation b) =>
      jsonEncode(PreferenceCodec.planToJson(a)) ==
      jsonEncode(PreferenceCodec.planToJson(b));

  bool _matchesLivePlan(TrainingRecommendation plan) =>
      !plan.isRestDay && _samePrescription(plan, adaptiveNextPlan);

  bool get setupPrescriptionIsCurrent =>
      _setupRecommendation == null || _matchesLivePlan(_setupRecommendation!);

  TrainingRecommendation get suggestedRecommendation {
    final live = adaptiveNextPlan;
    final accepted = _acceptedRecommendation;
    return accepted != null &&
            !live.isRestDay &&
            _samePrescription(accepted, live)
        ? accepted
        : live;
  }

  // Session setup
  ActivityType _setupActivity = ActivityType.jog;
  TargetType _setupTargetType = TargetType.time;

  double _setupTargetValue = 30;

  bool _setupVoice = true;
  bool _setupVibration = true;
  bool _setupAutoPause = true;
  RoutePreset? _selectedRoute;

  // Training and history
  final bool _demoMode;
  final DateTime Function() _now;

  final int _weeklyTargetSessions = 3;
  int _selectedWeekOffset = 0;
  int? _selectedDayIndex;

  ProgressRange _progressRange = ProgressRange.month;

  int _progressSubTab = 0;

  final List<RoutePreset> _routes = [];
  List<WorkoutSession> _sessions = [];
  final Set<String> _mutedCalendarDays = {};
  String? _selectedSummarySessionId;

  // Profile and settings getters
  UserProfile get profile => _profile;

  CoachSettings get settings => _settings;

  int get currentTab => _currentTab;
  AuthUser? get authUser => _authUser;
  bool get isSignedIn => _authUser != null;
  bool get isAuthBusy => _isAuthBusy;
  String? get authError => _authError;

  // Setup getters
  ActivityType get setupActivity => _setupActivity;

  TargetType get setupTargetType => _setupTargetType;

  double get setupTargetValue => _setupTargetValue;

  bool get setupVoice => _setupVoice;

  bool get setupVibration => _setupVibration;

  bool get setupAutoPause => _setupAutoPause;
  RoutePreset? get selectedRoute => _selectedRoute;

  // Progress getters
  WorkoutAnalytics get analytics => WorkoutAnalytics(
    sessions: _sessions,
    now: _now(),
    includeDemo: _demoMode,
  );

  int get streakDays => analytics.currentStreak;

  int get weeklyTargetSessions => _weeklyTargetSessions;

  int get selectedWeekOffset => _selectedWeekOffset;

  int get selectedDayIndex =>
      _selectedDayIndex ??
      (_selectedWeekOffset == 0 ? analytics.today.weekday - 1 : 0);

  DateTime get selectedWeekStart =>
      WeeklyPlanner.weekStart(_now(), offset: _selectedWeekOffset);
  String get selectedWeekLabel => WeeklyPlanner.rangeLabel(selectedWeekStart);

  ProgressRange get progressRange => _progressRange;

  int get progressSubTab => _progressSubTab;

  List<RoutePreset> get routes => List.unmodifiable(_routes);
  List<WorkoutSession> get sessions => List.unmodifiable(_sessions);

  List<PlannedSession> get weekSessions =>
      _weekSessionsFor(_selectedWeekOffset);

  List<PlannedSession> _weekSessionsFor(int offset) {
    final data = analytics;
    final start = WeeklyPlanner.weekStart(_now(), offset: offset);
    final records = WeeklyPlanner.recordsForWeek(data, start);
    final days = const WeeklyPlanner().suggestedDays(
      analytics: data,
      start: start,
      weeklyTarget: _weeklyTargetSessions,
    );
    final next = days.isEmpty ? null : suggestedRecommendation;
    final rows = <PlannedSession>[];
    const weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    for (var i = 0; i < 7; i++) {
      final date = start.add(Duration(days: i));
      final workouts = records.where(
        (session) => WorkoutAnalytics.dayKey(session.recordedAt) == date,
      );
      for (final workout in workouts) {
        rows.add(
          PlannedSession(
            id: 'record:${workout.id}',
            dayShort: weekdays[i],
            dateNumber: '${date.day}',
            date: date,
            title: workout.title,
            meta:
                '${formatDuration(WorkoutAnalytics.activeSeconds(workout))} min · ${formatDistanceWithUnit(workout.distanceKm)}',
            status: PlanSessionStatus.done,
            accentColor: AppColors.primary,
            activity: workout.activity,
            targetType: TargetType.time,
            targetValue: WorkoutAnalytics.activeSeconds(workout) / 60.0,
            reminderEnabled: false,
          ),
        );
      }
      if (workouts.isNotEmpty || date.isBefore(data.today) || offset != 0) {
        continue;
      }
      final id = 'suggestion:${date.toIso8601String()}';
      if (days.contains(date) && next != null && !next.isRestDay) {
        final first = date == days.first;
        final target = next.targetType == TargetType.time
            ? '${formatDuration((next.targetValue * 60).round())} min'
            : formatDistanceWithUnit(next.targetValue);
        rows.add(
          PlannedSession(
            id: id,
            dayShort: weekdays[i],
            dateNumber: '${date.day}',
            date: date,
            title: first ? next.title : 'Provisional workout',
            meta: first
                ? '$target · ${next.activity.label}'
                : 'Reassessed after your next workout',
            status: date == data.today
                ? PlanSessionStatus.today
                : PlanSessionStatus.upcoming,
            accentColor: next.isRecovery ? AppColors.orange : AppColors.primary,
            activity: next.activity,
            targetType: next.targetType,
            targetValue: next.targetValue,
            reminderEnabled:
                _settings.remindersEnabled && !_mutedCalendarDays.contains(id),
          ),
        );
      } else {
        rows.add(
          PlannedSession(
            id: 'rest:${date.toIso8601String()}',
            dayShort: weekdays[i],
            dateNumber: '${date.day}',
            date: date,
            title: 'Suggested rest day',
            meta: 'No workout scheduled',
            status: PlanSessionStatus.rest,
            accentColor: AppColors.slate400,
            activity: _profile.preferredActivity,
            targetType: TargetType.time,
            targetValue: 0,
            reminderEnabled: false,
          ),
        );
      }
    }
    return List.unmodifiable(rows);
  }

  WorkoutSession? get lastSession => _sessions.isEmpty ? null : _sessions.first;

  WorkoutSession? get selectedSummarySession {
    if (_sessions.isEmpty) return null;

    if (_selectedSummarySessionId == null) {
      return _sessions.first;
    }

    return _sessions.firstWhere(
      (s) => s.id == _selectedSummarySessionId,
      orElse: () => _sessions.first,
    );
  }

  // Adaptive training recommendation
  TrainingRecommendation get adaptiveNextPlan {
    return _trainingPlanEngine.recommend(
      goal: _profile.goal,
      preferredActivity: _profile.preferredActivity,
      recentSessions: _sessions,
      fitnessLevel: _profile.fitnessLevel,
      now: _now(),
    );
  }

  PlannedSession get nextPlannedSession {
    final plan = suggestedRecommendation;

    final targetLabel = plan.targetType == TargetType.time
        ? '${formatDuration((plan.targetValue * 60).round())} min'
        : formatDistanceWithUnit(plan.targetValue, decimals: 2);

    return PlannedSession(
      id: 'adaptive_next',
      dayShort: 'NEXT',
      dateNumber: '',
      title: plan.title,
      meta: plan.isRestDay
          ? 'Weekly budget reached'
          : '$targetLabel · ${plan.activity.label}',
      status: plan.isRestDay
          ? PlanSessionStatus.rest
          : PlanSessionStatus.upcoming,
      accentColor: plan.isRecovery ? AppColors.orange : AppColors.primary,
      activity: plan.activity,
      targetType: plan.targetType,
      targetValue: plan.targetValue,
    );
  }

  List<WorkoutSession> get weeklySessions =>
      analytics.forRange(ProgressRange.week);

  int get completedSessionsThisWeek =>
      WorkoutAnalytics.recordedCount(weeklySessions);

  double get weeklyGoalRatio =>
      (completedSessionsThisWeek / _weeklyTargetSessions)
          .clamp(0.0, 1.0)
          .toDouble();

  double get weeklyDistanceKm => WorkoutAnalytics.totalDistance(weeklySessions);

  int get weeklyMinutes =>
      (WorkoutAnalytics.totalSeconds(weeklySessions) / 60).round();

  int? get weeklyAvgPaceSecPerKm =>
      WorkoutAnalytics.averagePace(weeklySessions);

  double get totalDistanceKm =>
      WorkoutAnalytics.totalDistance(analytics.sessions);

  int get totalDurationSeconds =>
      WorkoutAnalytics.totalSeconds(analytics.sessions);

  // Achievements
  List<BadgeItem> get badges {
    final rows = analytics.sessions;
    final recorded = WorkoutAnalytics.recordedCount(rows);
    final longest = analytics.longestStreak;
    final hasRun = recorded > 0;

    final has5k = rows.any(
      (s) =>
          WorkoutAnalytics.activeSeconds(s) > 0 &&
          WorkoutAnalytics.distance(s) >= 5.0,
    );

    final total10k = totalDistanceKm >= 10.0;

    final streakDone = longest >= 7;

    final earlyBird = rows.any(
      (s) => WorkoutAnalytics.activeSeconds(s) > 0 && s.recordedAt.hour < 8,
    );

    final tenSessions = recorded >= 10;

    return [
      BadgeItem(
        id: 'first_run',
        title: 'First Run',
        subtitle: hasRun ? 'Unlocked' : 'Complete 1 session',
        unlocked: hasRun,
        color: AppColors.blue,
        softColor: AppColors.blueSoft,
        icon: Icons.directions_run_rounded,
      ),
      BadgeItem(
        id: 'first_5k',
        title: 'First 5K',
        subtitle: has5k ? 'Unlocked' : 'Run 5.0 km once',
        unlocked: has5k,
        color: AppColors.orange,
        softColor: AppColors.orangeSoft,
        icon: Icons.flag_rounded,
      ),
      BadgeItem(
        id: 'total_10k',
        title: '10K Milestone',
        subtitle: total10k
            ? 'Unlocked'
            : '${formatDistanceWithUnit(max(0.1, 10.0 - totalDistanceKm), decimals: 1)} to go',
        unlocked: total10k,
        color: AppColors.primary,
        softColor: AppColors.primarySoft,
        icon: Icons.route_rounded,
      ),
      BadgeItem(
        id: 'streak_7',
        title: '7-Day Streak',
        subtitle: streakDone ? 'Unlocked' : '${max(1, 7 - longest)} days to go',
        unlocked: streakDone,
        color: AppColors.orange,
        softColor: AppColors.orangeSoft,
        icon: Icons.local_fire_department_rounded,
      ),
      BadgeItem(
        id: 'early_bird',
        title: 'Early Bird',
        subtitle: earlyBird ? 'Unlocked' : 'Run before 8:00 AM',
        unlocked: earlyBird,
        color: AppColors.blue,
        softColor: AppColors.blueSoft,
        icon: Icons.wb_sunny_rounded,
      ),
      BadgeItem(
        id: 'ten_club',
        title: '10 Sessions',
        subtitle: tenSessions ? 'Unlocked' : '${max(1, 10 - recorded)} left',
        unlocked: tenSessions,
        color: AppColors.primary,
        softColor: AppColors.primarySoft,
        icon: Icons.workspace_premium_rounded,
      ),
    ];
  }

  // Demo history.
  // Only used when demoMode is enabled.
  void _seedInitialData() {
    _sessions = [
      WorkoutSession(
        id: 's1',
        title: 'Riverside easy run',
        shortDateLabel: '22 JUN',
        dayTimeLabel: 'Saturday',
        recordedAt: DateTime(2026, 6, 22, 7, 30),
        activity: ActivityType.jog,
        distanceKm: 3.82,
        durationSeconds: 25 * 60 + 41,
        avgPaceSecPerKm: 403,
        steps: 4206,
        cadenceSpm: 164,
        calories: 284,
        feel: SessionFeel.justRight,
        routeVariant: 0,
        isDemo: true,
        feedbackSubmitted: true,
        splits: const [
          SplitRecord(label: '1', paceSecPerKm: 418, relativeSpeed: 0.72),
          SplitRecord(label: '2', paceSecPerKm: 402, relativeSpeed: 0.79),
          SplitRecord(
            label: '3',
            paceSecPerKm: 384,
            relativeSpeed: 0.91,
            isFastest: true,
          ),
          SplitRecord(label: '.82', paceSecPerKm: 399, relativeSpeed: 0.81),
        ],
      ),
      WorkoutSession(
        id: 's2',
        title: 'Park interval session',
        shortDateLabel: '19 JUN',
        dayTimeLabel: 'Wednesday',
        recordedAt: DateTime(2026, 6, 19, 18, 10),
        activity: ActivityType.run,
        distanceKm: 4.20,
        durationSeconds: 29 * 60 + 10,
        avgPaceSecPerKm: 416,
        steps: 4680,
        cadenceSpm: 168,
        calories: 325,
        feel: SessionFeel.hard,
        routeVariant: 1,
        isDemo: true,
        feedbackSubmitted: true,
        splits: const [
          SplitRecord(label: '1', paceSecPerKm: 425, relativeSpeed: 0.74),
          SplitRecord(
            label: '2',
            paceSecPerKm: 396,
            relativeSpeed: 0.89,
            isFastest: true,
          ),
          SplitRecord(label: '3', paceSecPerKm: 414, relativeSpeed: 0.80),
          SplitRecord(label: '4', paceSecPerKm: 428, relativeSpeed: 0.71),
        ],
      ),
      WorkoutSession(
        id: 's3',
        title: 'Sunday long run',
        shortDateLabel: '16 JUN',
        dayTimeLabel: 'Sunday',
        recordedAt: DateTime(2026, 6, 16, 7, 15),
        activity: ActivityType.jog,
        distanceKm: 6.10,
        durationSeconds: 43 * 60 + 26,
        avgPaceSecPerKm: 427,
        steps: 6820,
        cadenceSpm: 158,
        calories: 448,
        feel: SessionFeel.easy,
        routeVariant: 2,
        isDemo: true,
        feedbackSubmitted: true,
        splits: const [
          SplitRecord(label: '1', paceSecPerKm: 435, relativeSpeed: 0.70),
          SplitRecord(label: '2', paceSecPerKm: 422, relativeSpeed: 0.75),
          SplitRecord(label: '3', paceSecPerKm: 428, relativeSpeed: 0.82),
          SplitRecord(
            label: '4',
            paceSecPerKm: 415,
            relativeSpeed: 0.88,
            isFastest: true,
          ),
          SplitRecord(label: '5', paceSecPerKm: 426, relativeSpeed: 0.78),
          SplitRecord(label: '6', paceSecPerKm: 434, relativeSpeed: 0.73),
        ],
      ),
      WorkoutSession(
        id: 's4',
        title: 'Morning brisk walk',
        shortDateLabel: '13 JUN',
        dayTimeLabel: 'Thursday',
        recordedAt: DateTime(2026, 6, 13, 6, 50),
        activity: ActivityType.briskWalk,
        distanceKm: 3.20,
        durationSeconds: 34 * 60 + 8,
        avgPaceSecPerKm: 640,
        steps: 4150,
        cadenceSpm: 122,
        calories: 192,
        feel: SessionFeel.easy,
        routeVariant: 1,
        isDemo: true,
        feedbackSubmitted: true,
        splits: const [
          SplitRecord(label: '1', paceSecPerKm: 648, relativeSpeed: 0.75),
          SplitRecord(
            label: '2',
            paceSecPerKm: 630,
            relativeSpeed: 0.86,
            isFastest: true,
          ),
          SplitRecord(label: '3', paceSecPerKm: 642, relativeSpeed: 0.78),
        ],
      ),
    ];

    _selectedSummarySessionId = _sessions.first.id;
  }

  // Navigation
  void setTab(int index) {
    if (_currentTab == index) return;

    _currentTab = index;

    notifyListeners();
  }

  // User profile
  void updateProfile({
    String? name,
    FitnessLevel? fitnessLevel,
    ActivityType? preferredActivity,
    String? ageRange,
    int? weightKg,
    int? heightCm,
  }) {
    final activityChanged =
        preferredActivity != null &&
        preferredActivity != _profile.preferredActivity;
    final fitnessChanged =
        fitnessLevel != null && fitnessLevel != _profile.fitnessLevel;
    _profile = _profile.copyWith(
      name: name,
      fitnessLevel: fitnessLevel,
      preferredActivity: preferredActivity,
      ageRange: ageRange,
      weightKg: weightKg,
      heightCm: heightCm,
    );

    if (activityChanged) {
      _setupActivity = _profile.preferredActivity;
    }

    if (activityChanged || fitnessChanged) {
      _acceptedRecommendation = null;
      _setupRecommendation = null;
    }

    _persistPreferences();
    notifyListeners();
  }

  void setGoal(TrainingGoal goal) {
    _profile = _profile.copyWith(goal: goal);

    _acceptedRecommendation = null;
    _setupRecommendation = null;

    _persistPreferences();
    notifyListeners();
  }

  // Workout setup
  void setSetupActivity(ActivityType activity) {
    if (_setupActivity == activity) return;

    _setupActivity = activity;

    _setupRecommendation = null;

    notifyListeners();
  }

  void setSetupTargetType(TargetType type) {
    if (_setupTargetType == type) return;

    _setupTargetType = type;
    _setupRecommendation = null;

    if (type == TargetType.time) {
      _setupTargetValue = 30;
    } else {
      _setupTargetValue = _settings.distanceUnit == DistanceUnit.kilometres
          ? 4.5
          : 4.5 / 1.609344;
    }
    notifyListeners();
  }

  void adjustSetupTarget(double delta) {
    if (!delta.isFinite || delta == 0) {
      return;
    }

    _setupRecommendation = null;

    if (_setupTargetType == TargetType.time) {
      _setupTargetValue = max(1.0, _setupTargetValue + delta).toDouble();
    } else {
      final updated = _setupTargetValue + delta;

      _setupTargetValue = max(
        0.05,
        (updated * 100).roundToDouble() / 100,
      ).toDouble();
    }

    notifyListeners();
  }

  // Apply adaptive recommendation to workout setup.
  void _applyRecommendation(TrainingRecommendation plan) {
    _setupRecommendation = plan;

    _setupActivity = plan.activity;
    _setupTargetType = plan.targetType;

    if (plan.targetType == TargetType.distance &&
        _settings.distanceUnit == DistanceUnit.miles) {
      _setupTargetValue = plan.targetValue / 1.609344;
    } else {
      _setupTargetValue = plan.targetValue;
    }
  }

  void loadSuggestedIntoSetup() {
    final plan = suggestedRecommendation;
    if (plan.isRestDay) return;
    _applyRecommendation(plan);
    _currentTab = 2;

    notifyListeners();
  }

  void loadAdaptivePlanIntoSetup() {
    final plan = suggestedRecommendation;
    if (plan.isRestDay) return;
    _applyRecommendation(plan);

    _currentTab = 2;

    notifyListeners();
  }

  bool loadPlannedIntoSetup(PlannedSession plan) {
    // Only today's live suggestion is actionable. Recheck its identity
    // in case history, profile or date changed after the screen was built.
    final canStart = weekSessions.any(
      (row) =>
          row.id == plan.id &&
          row.status == PlanSessionStatus.today &&
          row.date == analytics.today,
    );
    final recommendation = suggestedRecommendation;
    if (!canStart || recommendation.isRestDay) return false;
    _applyRecommendation(recommendation);
    _currentTab = 2;
    notifyListeners();
    return true;
  }

  void acceptNextPlan() {
    final plan = suggestedRecommendation;
    if (plan.isRestDay) return;

    _acceptedRecommendation = plan;

    _applyRecommendation(plan);

    _currentTab = 0;

    _persistPreferences();
    notifyListeners();
  }

  // Workout coaching options
  void toggleSetupVoice() {
    _setupVoice = !_setupVoice;

    notifyListeners();
  }

  void toggleSetupVibration() {
    _setupVibration = !_setupVibration;

    notifyListeners();
  }

  void toggleSetupAutoPause() {
    _setupAutoPause = !_setupAutoPause;

    notifyListeners();
  }

  // Calendar
  void setWeekOffset(int delta) {
    _selectedWeekOffset = (_selectedWeekOffset + delta).clamp(-4, 4);
    _selectedDayIndex = null;
    notifyListeners();
  }

  void selectDayIndex(int index) {
    _selectedDayIndex = index.clamp(0, 6);

    notifyListeners();
  }

  void toggleSessionReminder(String planId) {
    if (!_settings.remindersEnabled ||
        !weekSessions.any(
          (row) =>
              row.id == planId &&
              (row.status == PlanSessionStatus.today ||
                  row.status == PlanSessionStatus.upcoming),
        )) {
      return;
    }
    if (!_mutedCalendarDays.add(planId)) _mutedCalendarDays.remove(planId);
    _persistPreferences();
    notifyListeners();
  }

  // Progress and history
  void setProgressRange(ProgressRange range) {
    _progressRange = range;

    notifyListeners();
  }

  void setProgressSubTab(int tab) {
    _progressSubTab = tab;

    notifyListeners();
  }

  void selectSummarySession(String sessionId) {
    _selectedSummarySessionId = sessionId;

    notifyListeners();
  }

  void setSessionFeel(String sessionId, SessionFeel feel) {
    _sessions = _sessions.map((session) {
      if (session.id == sessionId) {
        return session.copyWith(feel: feel, feedbackSubmitted: true);
      }

      return session;
    }).toList();

    // Invalidate old recommendation so it can
    // be recalculated using the latest feedback.
    _acceptedRecommendation = null;
    _setupRecommendation = null;
    notifyListeners();

    _persistSessions();
    _persistPreferences();
  }

  // Save completed workout
  WorkoutSession finishActiveSession({
    required int elapsedSeconds,
    required double distanceKm,
    required ActivityType activity,
    int? activeDurationSeconds,
    int? totalElapsedSeconds,
    List<List<GpsSample>> routeSegments = const [],
    String trackingQuality = 'unknown',
    List<SplitRecord>? splits,
    TargetType? targetType,
    double? targetValue,
    DistanceUnit? targetDistanceUnit,
    int? plannedFastPaceSecPerKm,
    int? observedSteps,
  }) {
    final safeSeconds = max(0, elapsedSeconds);

    final safeDistance = distanceKm.isFinite && distanceKm > 0
        ? distanceKm
        : 0.0;

    final meters = safeDistance * 1000;

    final activeSeconds = max(0, activeDurationSeconds ?? safeSeconds);
    final totalSeconds = max(activeSeconds, totalElapsedSeconds ?? safeSeconds);

    final avgPace = PaceCalculator.average(
      activeSeconds: activeSeconds,
      distanceMeters: meters,
    );

    // Store new distance targets in kilometres, independent of display units.
    double? canonicalTarget;
    DistanceUnit? storedTargetUnit;
    double? completionRatio;

    if (targetValue != null && targetValue.isFinite && targetValue > 0) {
      if (targetType == TargetType.time) {
        canonicalTarget = targetValue;
        completionRatio = activeSeconds / (targetValue * 60);
      } else if (targetType == TargetType.distance) {
        final unit = targetDistanceUnit ?? _settings.distanceUnit;
        final km = unit == DistanceUnit.kilometres
            ? targetValue
            : targetValue * 1.609344;
        if (km.isFinite && km > 0) {
          canonicalTarget = km;
          storedTargetUnit = DistanceUnit.kilometres;
          completionRatio = safeDistance / km;
        }
      }
    }

    final validSteps = observedSteps != null && observedSteps >= 0
        ? observedSteps
        : null;
    final cadence = MotionMetrics.averageCadence(
      steps: validSteps,
      activeSeconds: activeSeconds,
    );
    final calories = MotionMetrics.estimateCalories(
      met: activity.met,
      weightKg: _profile.weightKg.toDouble(),
      activeSeconds: activeSeconds,
      distanceKm: safeDistance,
    );

    final actualSplits = splits ?? const <SplitRecord>[];

    final now = _now();

    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];

    final shortDate = '${now.day} ${months[now.month - 1]}';
    final appliedPlan = _setupRecommendation;

    final sessionTitle = appliedPlan != null && appliedPlan.activity == activity
        ? '${activity.label} · ${appliedPlan.title}'
        : '${activity.label} session';

    final session = WorkoutSession(
      id: 's_${now.microsecondsSinceEpoch}_${_sessions.length}',
      title: sessionTitle,
      shortDateLabel: shortDate,
      dayTimeLabel: 'Today',
      recordedAt: now,
      activity: activity,
      distanceKm: safeDistance,
      durationSeconds: safeSeconds,
      avgPaceSecPerKm: avgPace,
      steps: validSteps ?? 0,
      stepDataAvailable: validSteps != null,
      cadenceSpm: cadence ?? 0,
      calories: calories ?? 0,
      estimatedCalories: calories != null,
      splits: actualSplits,
      feel: null,
      routeVariant: 0,
      routeName: 'Recorded GPS route',
      activeDurationSeconds: activeSeconds,
      totalElapsedSeconds: totalSeconds,
      routeSegments: routeSegments,
      trackingQuality: trackingQuality,
      isDemo: false,
      feedbackSubmitted: false,
      targetType: targetType,
      targetValue: canonicalTarget,
      targetDistanceUnit: storedTargetUnit,
      completionRatio: completionRatio,
      trainingGoal: _profile.goal,
      plannedFastPaceSecPerKm: plannedFastPaceSecPerKm,
    );

    _sessions = [session, ..._sessions];

    _selectedSummarySessionId = session.id;

    // A newly recorded workout should not
    // automatically complete an unrelated plan.
    _acceptedRecommendation = null;
    _setupRecommendation = null;

    notifyListeners();

    _persistSessions();
    _persistPreferences();

    return session;
  }

  // Load persisted real workout history.
  Future<void> loadPersistedSessions() async {
    await flushSessionHistory();
    if (_disposed) return;

    final prefs = await SharedPreferences.getInstance();
    if (_disposed) return;

    final encoded = prefs.getString('stridewise_real_sessions');

    if (encoded == null || encoded.isEmpty) {
      return;
    }

    try {
      final rows = jsonDecode(encoded) as List;

      final loaded = <WorkoutSession>[];

      for (final item in rows) {
        try {
          final session = WorkoutSession.fromJson(
            Map<String, dynamic>.from(item as Map),
          );

          if (!session.isDemo) {
            loaded.add(session);
          }
        } catch (error) {
          // A damaged workout should not prevent
          // other valid workouts from loading.
          debugPrint('StrideWise skipped invalid workout: $error');
        }
      }

      loaded.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

      _sessions = loaded;

      _selectedSummarySessionId = loaded.isEmpty ? null : loaded.first.id;

      _acceptedRecommendation = null;
      _setupRecommendation = null;

      notifyListeners();
    } catch (error) {
      debugPrint('StrideWise could not read history: $error');
    }
  }

  Future<void> _pendingSessionWrite = Future<void>.value();

  /// Allows tests to wait for queued storage writes.
  Future<void> flushSessionHistory() => _pendingSessionWrite;

  // Serialise storage writes so a newer feedback
  // update cannot be overwritten by an older write.
  Future<void> _persistSessions() {
    final encoded = jsonEncode(
      _sessions
          .where((session) => !session.isDemo)
          .map((session) => session.toJson())
          .toList(),
    );

    _pendingSessionWrite = _pendingSessionWrite.then<void>((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();

        final saved = await prefs.setString(
          'stridewise_real_sessions',
          encoded,
        );

        if (!saved) {
          debugPrint('StrideWise history write failed.');
        }
      } catch (error) {
        debugPrint('StrideWise history write failed: $error');
      }
    });

    return _pendingSessionWrite;
  }

  // Settings
  void toggleSettingsVoice() {
    _settings = _settings.copyWith(voiceEnabled: !_settings.voiceEnabled);

    _setupVoice = _settings.voiceEnabled;

    _persistPreferences();
    notifyListeners();
  }

  void setVoiceVolume(double v) {
    if (!v.isFinite) return;
    _settings = _settings.copyWith(voiceVolume: v.clamp(0.0, 1.0));

    _persistPreferences();
    notifyListeners();
  }

  void toggleSettingsVibration() {
    _settings = _settings.copyWith(
      vibrationEnabled: !_settings.vibrationEnabled,
    );

    _setupVibration = _settings.vibrationEnabled;

    _persistPreferences();
    notifyListeners();
  }

  void setAlertFrequency(String freq) {
    _settings = _settings.copyWith(alertFrequency: freq);

    _persistPreferences();
    notifyListeners();
  }

  void setDistanceUnit(DistanceUnit unit) {
    final previousUnit = _settings.distanceUnit;

    if (previousUnit == unit) return;

    if (_setupTargetType == TargetType.distance) {
      if (previousUnit == DistanceUnit.kilometres &&
          unit == DistanceUnit.miles) {
        _setupTargetValue /= 1.609344;
      } else {
        _setupTargetValue *= 1.609344;
      }
    }

    _settings = _settings.copyWith(distanceUnit: unit);

    _persistPreferences();
    notifyListeners();
  }

  void toggleReminders() {
    _settings = _settings.copyWith(
      remindersEnabled: !_settings.remindersEnabled,
    );

    _persistPreferences();
    notifyListeners();
  }

  void setReminderTime(TimeOfDay time) {
    _settings = _settings.copyWith(reminderTime: time);

    _persistPreferences();
    notifyListeners();
  }

  void toggleDarkMode() {
    _settings = _settings.copyWith(darkMode: !_settings.darkMode);
    _persistPreferences();
    notifyListeners();
  }

  // Export and reset
  String exportDataJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'StrideWise',
      'exportedAt': _now().toIso8601String(),
      'profile': _profile.toJson(),
      'streakDays': streakDays,
      'sessions': _sessions.map((s) => s.toJson()).toList(),
    });
  }

  void resetAllData() {
    _acceptedRecommendation = null;
    _setupRecommendation = null;

    _sessions = [];
    _selectedSummarySessionId = null;

    _mutedCalendarDays.clear();

    notifyListeners();

    // Save an empty history so deleted workouts
    // are not restored after application restart.
    _persistSessions();
    _persistPreferences();
  }

  // Formatting helpers
  String formatDistanceValue(double km, {int decimals = 2}) {
    final val = _settings.distanceUnit == DistanceUnit.kilometres
        ? km
        : km / 1.609344;

    return val.toStringAsFixed(decimals);
  }

  String formatDistanceWithUnit(double km, {int decimals = 2}) {
    return '${formatDistanceValue(km, decimals: decimals)} ${_settings.distanceUnit.shortUnit}';
  }

  String formatPace(int? secPerKm, {bool colon = false}) {
    if (secPerKm == null || secPerKm <= 0 || !secPerKm.isFinite) {
      return '--:--';
    }

    final sec = _settings.distanceUnit == DistanceUnit.kilometres
        ? secPerKm
        : (secPerKm * 1.609344).round();

    final m = sec ~/ 60;

    final s = (sec % 60).toString().padLeft(2, '0');

    return colon ? '$m:$s' : "$m'$s\"";
  }

  static String formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');

    final s = (seconds % 60).toString().padLeft(2, '0');

    return '$m:$s';
  }

  void _syncProfileFromAuth(AuthUser? user) {
    final displayName = user?.displayName?.trim();
    if (displayName != null &&
        displayName.isNotEmpty &&
        (_profile.name.isEmpty || _profile.name == 'Alex Morgan')) {
      _profile = _profile.copyWith(name: displayName);
    }
  }

  void clearAuthError() {
    if (_authError == null) return;
    _authError = null;
    notifyListeners();
  }

  Future<bool> signInWithGoogle() async {
    if (_isAuthBusy) return false;
    _isAuthBusy = true;
    _authError = null;
    notifyListeners();

    try {
      final user = await _authService.signInWithGoogle();
      if (user != null) {
        _authUser = user;
        _syncProfileFromAuth(user);
        _persistPreferences();
        return true;
      }
      return false;
    } on AuthFailure catch (e) {
      _authError = e.message;
      return false;
    } catch (_) {
      _authError = 'Could not sign in with Google. Please try again.';
      return false;
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (_isAuthBusy) return;
    _isAuthBusy = true;
    _authError = null;
    notifyListeners();

    try {
      await _authService.signOut();
      _authUser = null;
    } on AuthFailure catch (e) {
      _authError = e.message;
    } catch (_) {
      _authError = 'Could not sign out. Please try again.';
    } finally {
      _isAuthBusy = false;
      notifyListeners();
    }
  }
}
