import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../algorithms/training_plan_engine.dart';
import '../models/gps_sample.dart';
import '../models/stride_models.dart';
import '../models/training_recommendation.dart';
import '../theme/app_theme.dart';
import '../utils/pace_calculator.dart';

/// Central state for StrideWise.
class StrideState extends ChangeNotifier {
  StrideState({bool demoMode = false}) {
    if (demoMode) {
      _seedInitialData();
    } else {
      _sessions = [];
      _weekSessions = _buildPlanForGoal(_profile.goal);
    }
  }

  UserProfile _profile = const UserProfile(
    name: 'Alex Morgan',
    fitnessLevel: FitnessLevel.beginner,
    preferredActivity: ActivityType.jog,
    ageRange: '30–44',
    weightKg: 72,
    heightCm: 175,
    goal: TrainingGoal.endurance,
  );

  CoachSettings _settings = const CoachSettings();

  // Navigation
  int _currentTab = 0;

  // Training recommendation
  final TrainingPlanEngine _trainingPlanEngine = const TrainingPlanEngine();

  TrainingRecommendation? _acceptedRecommendation;
  TrainingRecommendation? _setupRecommendation;

  TrainingRecommendation? get setupRecommendation => _setupRecommendation;

  TrainingRecommendation get suggestedRecommendation =>
      _acceptedRecommendation ?? adaptiveNextPlan;

  // Session setup
  ActivityType _setupActivity = ActivityType.jog;
  TargetType _setupTargetType = TargetType.time;

  double _setupTargetValue = 30;

  bool _setupVoice = true;
  bool _setupVibration = true;
  bool _setupAutoPause = true;

  // Training and history
  int _streakDays = 5;

  final int _weeklyTargetSessions = 3;

  int _selectedWeekOffset = 0;
  int _selectedDayIndex = 1;

  ProgressRange _progressRange = ProgressRange.month;

  int _progressSubTab = 0;

  List<WorkoutSession> _sessions = [];
  List<PlannedSession> _weekSessions = [];

  String? _selectedSummarySessionId;

  // Profile and settings getters
  UserProfile get profile => _profile;

  CoachSettings get settings => _settings;

  int get currentTab => _currentTab;

  // Setup getters
  ActivityType get setupActivity => _setupActivity;

  TargetType get setupTargetType => _setupTargetType;

  double get setupTargetValue => _setupTargetValue;

  bool get setupVoice => _setupVoice;

  bool get setupVibration => _setupVibration;

  bool get setupAutoPause => _setupAutoPause;

  // Progress getters
  int get streakDays => _streakDays;

  int get weeklyTargetSessions => _weeklyTargetSessions;

  int get selectedWeekOffset => _selectedWeekOffset;

  int get selectedDayIndex => _selectedDayIndex;

  ProgressRange get progressRange => _progressRange;

  int get progressSubTab => _progressSubTab;

  List<WorkoutSession> get sessions => List.unmodifiable(_sessions);

  List<PlannedSession> get weekSessions => List.unmodifiable(_weekSessions);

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
      meta: '$targetLabel · ${plan.activity.label}',
      status: PlanSessionStatus.upcoming,
      accentColor: plan.isRecovery ? AppColors.orange : AppColors.primary,
      activity: plan.activity,
      targetType: plan.targetType,
      targetValue: plan.targetValue,
    );
  }

  // Existing progress analytics.
  // These will be replaced in the analytics phase.
  int get completedSessionsThisWeek {
    final base = _weekSessions
        .where((s) => s.status == PlanSessionStatus.done)
        .length;

    final extra = max(0, _sessions.length - 4);

    return min(_weeklyTargetSessions, base + 1 + extra);
  }

  double get weeklyGoalRatio {
    if (_weeklyTargetSessions == 0) return 0;

    return (completedSessionsThisWeek / _weeklyTargetSessions)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  double get weeklyDistanceKm {
    final recent = _sessions.take(3);

    if (recent.isEmpty) return 0;

    return recent.fold<double>(0, (sum, s) => sum + s.distanceKm);
  }

  int get weeklyMinutes {
    final recent = _sessions.take(3);

    if (recent.isEmpty) return 0;

    return (recent.fold<int>(0, (sum, s) => sum + s.durationSeconds) / 60)
        .round();
  }

  int get weeklyAvgPaceSecPerKm {
    final recent = _sessions.take(3).toList();

    if (recent.isEmpty) {
      return _profile.preferredActivity.defaultPaceSecPerKm;
    }

    final totalDist = recent.fold<double>(0, (sum, s) => sum + s.distanceKm);

    final totalSec = recent.fold<int>(0, (sum, s) => sum + s.durationSeconds);

    if (totalDist <= 0.01) return 402;

    return (totalSec / totalDist).round();
  }

  double get totalDistanceKm {
    return _sessions.fold<double>(0, (sum, s) => sum + s.distanceKm);
  }

  int get totalDurationSeconds {
    return _sessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);
  }

  // Achievements
  List<BadgeItem> get badges {
    final hasRun = _sessions.isNotEmpty;

    final has5k = _sessions.any((s) => s.distanceKm >= 5.0);

    final streakDone = _streakDays >= 7;

    final tenSessions = _sessions.length >= 10;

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
        id: 'streak_7',
        title: '7-Day Streak',
        subtitle: streakDone
            ? 'Unlocked'
            : '${max(1, 7 - _streakDays)} days to go',
        unlocked: streakDone,
        color: AppColors.primary,
        softColor: AppColors.primarySoft,
        icon: Icons.local_fire_department_rounded,
      ),
      BadgeItem(
        id: 'ten_club',
        title: '10 Sessions',
        subtitle: tenSessions
            ? 'Unlocked'
            : '${max(1, 10 - _sessions.length)} left',
        unlocked: tenSessions,
        color: AppColors.blue,
        softColor: AppColors.blueSoft,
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

    _weekSessions = _buildPlanForGoal(_profile.goal);

    _selectedSummarySessionId = _sessions.first.id;
  }

  // Existing weekly plan template.
  // Dynamic calendar will be implemented later.
  List<PlannedSession> _buildPlanForGoal(TrainingGoal goal) {
    final firstTitle = switch (goal) {
      TrainingGoal.stamina => 'Steady stamina jog',
      TrainingGoal.endurance => 'Easy endurance jog',
      TrainingGoal.paceSpeed => 'Speed cadence jog',
    };

    final secondTitle = switch (goal) {
      TrainingGoal.stamina => 'Aerobic builder',
      TrainingGoal.endurance => 'Progressive jog',
      TrainingGoal.paceSpeed => 'Fartlek bursts',
    };

    return [
      PlannedSession(
        id: 'p1',
        dayShort: 'MON',
        dateNumber: '24',
        title: firstTitle,
        meta: '33 min · 4.5 km',
        status: PlanSessionStatus.done,
        accentColor: AppColors.primary,
        activity: ActivityType.jog,
        targetType: TargetType.time,
        targetValue: 33,
      ),
      PlannedSession(
        id: 'p2',
        dayShort: 'TUE',
        dateNumber: '25',
        title: secondTitle,
        meta: '36 min · ~5.0 km',
        status: PlanSessionStatus.today,
        accentColor: AppColors.orange,
        activity: ActivityType.jog,
        targetType: TargetType.time,
        targetValue: 36,
      ),
      const PlannedSession(
        id: 'p3',
        dayShort: 'WED',
        dateNumber: '26',
        title: 'Recovery day',
        meta: 'Rest & mobility',
        status: PlanSessionStatus.rest,
        accentColor: AppColors.slate400,
        activity: ActivityType.briskWalk,
        targetType: TargetType.time,
        targetValue: 15,
        reminderEnabled: false,
      ),
      const PlannedSession(
        id: 'p4',
        dayShort: 'THU',
        dateNumber: '27',
        title: 'Tempo intervals',
        meta: '28 min · 5 intervals',
        status: PlanSessionStatus.upcoming,
        accentColor: AppColors.blue,
        activity: ActivityType.run,
        targetType: TargetType.time,
        targetValue: 28,
      ),
      const PlannedSession(
        id: 'p5',
        dayShort: 'SAT',
        dateNumber: '29',
        title: 'Long easy run',
        meta: '45 min · ~6.2 km',
        status: PlanSessionStatus.upcoming,
        accentColor: AppColors.primary,
        activity: ActivityType.jog,
        targetType: TargetType.time,
        targetValue: 45,
      ),
    ];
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

    _profile = _profile.copyWith(
      name: name,
      fitnessLevel: fitnessLevel,
      preferredActivity: preferredActivity,
      ageRange: ageRange,
      weightKg: weightKg,
      heightCm: heightCm,
    );

    if (preferredActivity != null) {
      _setupActivity = preferredActivity;
    }

    if (activityChanged) {
      _acceptedRecommendation = null;
      _setupRecommendation = null;
    }

    notifyListeners();
  }

  void setGoal(TrainingGoal goal) {
    _profile = _profile.copyWith(goal: goal);

    _acceptedRecommendation = null;
    _setupRecommendation = null;

    _weekSessions = _buildPlanForGoal(goal);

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
    _applyRecommendation(suggestedRecommendation);

    _currentTab = 2;

    notifyListeners();
  }

  void loadAdaptivePlanIntoSetup() {
    _applyRecommendation(suggestedRecommendation);

    _currentTab = 2;

    notifyListeners();
  }

  void loadPlannedIntoSetup(PlannedSession plan) {
    _setupRecommendation = null;

    _setupActivity = plan.activity;
    _setupTargetType = plan.targetType;

    _setupTargetValue =
        plan.targetType == TargetType.distance &&
            _settings.distanceUnit == DistanceUnit.miles
        ? plan.targetValue / 1.609344
        : plan.targetValue;

    _currentTab = 2;

    notifyListeners();
  }

  void acceptNextPlan() {
    final plan = suggestedRecommendation;

    _acceptedRecommendation = plan;

    _applyRecommendation(plan);

    _currentTab = 0;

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

    notifyListeners();
  }

  void selectDayIndex(int index) {
    _selectedDayIndex = index.clamp(0, 6);

    notifyListeners();
  }

  void toggleSessionReminder(String planId) {
    _weekSessions = _weekSessions.map((s) {
      if (s.id == planId) {
        return s.copyWith(reminderEnabled: !s.reminderEnabled);
      }

      return s;
    }).toList();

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
  }

  // Save completed workout
  WorkoutSession finishActiveSession({
    required int elapsedSeconds,
    required double distanceKm,
    required ActivityType activity,
    int? activeDurationSeconds,
    List<List<GpsSample>> routeSegments = const [],
    String trackingQuality = 'unknown',
    List<SplitRecord>? splits,
    TargetType? targetType,
    double? targetValue,
    int? plannedFastPaceSecPerKm,
  }) {
    final safeSeconds = max(0, elapsedSeconds);

    final safeDistance = distanceKm.isFinite && distanceKm > 0
        ? distanceKm
        : 0.0;

    final meters = safeDistance * 1000;

    final activeSeconds = max(0, activeDurationSeconds ?? safeSeconds);

    final avgPace = PaceCalculator.average(
      activeSeconds: activeSeconds,
      distanceMeters: meters,
    );

    // Calculate actual target completion.
    double? completionRatio;

    if (targetValue != null && targetValue.isFinite && targetValue > 0) {
      if (targetType == TargetType.time) {
        final targetSeconds = targetValue * 60;

        completionRatio = activeSeconds / targetSeconds;
      } else if (targetType == TargetType.distance) {
        final targetMeters =
            targetValue *
            (_settings.distanceUnit == DistanceUnit.kilometres
                ? 1000
                : 1609.344);

        completionRatio = meters / targetMeters;
      }
    }

    final actualSplits = splits ?? const <SplitRecord>[];

    final now = DateTime.now();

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
      id: 's_${now.microsecondsSinceEpoch}',
      title: sessionTitle,
      shortDateLabel: shortDate,
      dayTimeLabel: 'Today',
      recordedAt: now,
      activity: activity,
      distanceKm: safeDistance,
      durationSeconds: safeSeconds,
      avgPaceSecPerKm: avgPace,
      steps: 0,
      cadenceSpm: 0,
      calories: 0,
      splits: actualSplits,
      feel: null,
      routeVariant: _sessions.length % 3,
      activeDurationSeconds: activeSeconds,
      totalElapsedSeconds: safeSeconds,
      routeSegments: routeSegments,
      trackingQuality: trackingQuality,
      isDemo: false,
      feedbackSubmitted: false,
      targetType: targetType,
      targetValue: targetValue,
      completionRatio: completionRatio,
      trainingGoal: _profile.goal,
      plannedFastPaceSecPerKm: plannedFastPaceSecPerKm,
    );

    _sessions = [session, ..._sessions];

    _selectedSummarySessionId = session.id;

    // Existing streak behaviour.
    // Will be replaced by date-based logic later.
    _streakDays += 1;

    // A newly recorded workout should not
    // automatically complete an unrelated plan.
    _acceptedRecommendation = null;
    _setupRecommendation = null;

    notifyListeners();

    _persistSessions();

    return session;
  }

  // Load persisted workout history
  Future<void> loadPersistedSessions() async {
    final prefs = await SharedPreferences.getInstance();

    final encoded = prefs.getString('stridewise_real_sessions');

    if (encoded == null || encoded.isEmpty) {
      return;
    }

    try {
      final list = jsonDecode(encoded) as List<dynamic>;

      final loaded = list.map((item) {
        final json = item as Map<String, dynamic>;

        final activity = ActivityType.values.firstWhere(
          (value) => value.label == json['activity'],
          orElse: () => ActivityType.jog,
        );

        final feelLabel = json['feel'] as String?;

        final feel = feelLabel == null
            ? null
            : SessionFeel.values.firstWhere(
                (value) => value.label == feelLabel,
                orElse: () => SessionFeel.justRight,
              );

        final targetTypeLabel = json['targetType'] as String?;

        final targetType = targetTypeLabel == null
            ? null
            : TargetType.values.firstWhere(
                (value) => value.label == targetTypeLabel,
                orElse: () => TargetType.time,
              );

        final splitsJson = json['splits'] as List<dynamic>? ?? const [];

        final splits = splitsJson.map((item) {
          final split = item as Map<String, dynamic>;

          return SplitRecord(
            label: split['label'] as String,
            paceSecPerKm: (split['pace'] as num?)?.toInt(),
            relativeSpeed: (split['relativeSpeed'] as num?)?.toDouble() ?? 0.75,
            isFastest: split['isFastest'] as bool? ?? false,
            distanceMeters:
                (split['distanceMeters'] as num?)?.toDouble() ?? 1000,
            durationSeconds: (split['durationSeconds'] as num?)?.toInt(),
            isComplete: split['isComplete'] as bool? ?? true,
          );
        }).toList();

        return WorkoutSession(
          id: json['id'] as String,
          title: json['title'] as String? ?? '${activity.label} session',
          shortDateLabel: json['date'] as String? ?? '',
          dayTimeLabel: 'Saved',
          recordedAt:
              DateTime.tryParse(json['date'] as String? ?? '') ??
              DateTime.now(),
          activity: activity,
          distanceKm: (json['distanceKm'] as num).toDouble(),
          durationSeconds: (json['durationSeconds'] as num).toInt(),
          avgPaceSecPerKm: (json['avgPaceSecPerKm'] as num?)?.toInt(),
          steps: (json['steps'] as num?)?.toInt() ?? 0,
          cadenceSpm: (json['cadenceSpm'] as num?)?.toInt() ?? 0,
          calories: (json['calories'] as num?)?.toInt() ?? 0,
          splits: splits,
          feel: feel,
          feedbackSubmitted: json['feedbackSubmitted'] as bool? ?? false,
          isDemo: false,
          activeDurationSeconds: (json['activeDurationSeconds'] as num?)
              ?.toInt(),
          trackingQuality: json['trackingQuality'] as String? ?? 'unknown',
          targetType: targetType,
          targetValue: (json['targetValue'] as num?)?.toDouble(),
          completionRatio: (json['completionRatio'] as num?)?.toDouble(),
          plannedFastPaceSecPerKm: (json['plannedFastPaceSecPerKm'] as num?)
              ?.toInt(),
        );
      }).toList();

      loaded.sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

      _sessions = loaded;

      _selectedSummarySessionId = loaded.isEmpty ? null : loaded.first.id;

      _acceptedRecommendation = null;

      notifyListeners();
    } catch (_) {
      // Keep the application usable if saved
      // workout data cannot be decoded.
    }
  }

  // Persist real workout history
  Future<void> _persistSessions() async {
    final prefs = await SharedPreferences.getInstance();

    final realSessions = _sessions.where((session) => !session.isDemo).toList();

    await prefs.setString(
      'stridewise_real_sessions',
      jsonEncode(realSessions.map((session) => session.toJson()).toList()),
    );
  }

  // Settings
  void toggleSettingsVoice() {
    _settings = _settings.copyWith(voiceEnabled: !_settings.voiceEnabled);

    _setupVoice = _settings.voiceEnabled;

    notifyListeners();
  }

  void setVoiceVolume(double v) {
    _settings = _settings.copyWith(voiceVolume: v.clamp(0.0, 1.0));

    notifyListeners();
  }

  void toggleSettingsVibration() {
    _settings = _settings.copyWith(
      vibrationEnabled: !_settings.vibrationEnabled,
    );

    _setupVibration = _settings.vibrationEnabled;

    notifyListeners();
  }

  void setAlertFrequency(String freq) {
    _settings = _settings.copyWith(alertFrequency: freq);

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

    notifyListeners();
  }

  void toggleReminders() {
    _settings = _settings.copyWith(
      remindersEnabled: !_settings.remindersEnabled,
    );

    notifyListeners();
  }

  void setReminderTime(TimeOfDay time) {
    _settings = _settings.copyWith(reminderTime: time);

    notifyListeners();
  }

  // Export and reset
  String exportDataJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'StrideWise',
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': _profile.toJson(),
      'streakDays': _streakDays,
      'sessions': _sessions.map((s) => s.toJson()).toList(),
    });
  }

  void resetAllData() {
    _acceptedRecommendation = null;
    _setupRecommendation = null;

    _sessions = [];
    _streakDays = 0;
    _selectedSummarySessionId = null;

    _weekSessions = _buildPlanForGoal(_profile.goal)
        .map(
          (s) => s.status == PlanSessionStatus.done
              ? s.copyWith(status: PlanSessionStatus.today)
              : s,
        )
        .toList();

    notifyListeners();

    // Save an empty history so deleted workouts
    // are not restored after application restart.
    _persistSessions();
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
}

/// Provides StrideState throughout the widget tree.
class StrideScope extends InheritedNotifier<StrideState> {
  const StrideScope({
    super.key,
    required StrideState state,
    required super.child,
  }) : super(notifier: state);

  static StrideState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<StrideScope>();

    assert(scope != null, 'No StrideScope found in context');

    return scope!.notifier!;
  }

  static StrideState read(BuildContext context) {
    final element = context
        .getElementForInheritedWidgetOfExactType<StrideScope>();

    final widget = element?.widget as StrideScope?;

    assert(widget != null, 'No StrideScope found in context');

    return widget!.notifier!;
  }
}
