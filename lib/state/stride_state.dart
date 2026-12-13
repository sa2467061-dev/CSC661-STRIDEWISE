import 'dart:convert';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import '../models/stride_models.dart';
import '../theme/app_theme.dart';

/// Central reactive state for StrideWise across onboarding, planning,
/// live session tracking, history/progress analytics, and settings.
class StrideState extends ChangeNotifier {
  StrideState() {
    _seedInitialData();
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

  // Bottom navigation tab index (0: Home, 1: Plan, 2: Record/Setup, 3: Progress, 4: Settings)
  int _currentTab = 0;

  // Session setup state
  ActivityType _setupActivity = ActivityType.jog;
  TargetType _setupTargetType = TargetType.time;
  double _setupTargetValue = 30;
  bool _setupVoice = true;
  bool _setupVibration = true;
  bool _setupAutoPause = true;

  // Training & history state
  int _streakDays = 5;
  final int _weeklyTargetSessions = 3;
  int _selectedWeekOffset = 0;
  int _selectedDayIndex = 1; // Tuesday
  ProgressRange _progressRange = ProgressRange.month;
  int _progressSubTab = 0; // 0: Progress, 1: History

  List<WorkoutSession> _sessions = [];
  List<PlannedSession> _weekSessions = [];
  String? _selectedSummarySessionId;

  UserProfile get profile => _profile;
  CoachSettings get settings => _settings;
  int get currentTab => _currentTab;

  ActivityType get setupActivity => _setupActivity;
  TargetType get setupTargetType => _setupTargetType;
  double get setupTargetValue => _setupTargetValue;
  bool get setupVoice => _setupVoice;
  bool get setupVibration => _setupVibration;
  bool get setupAutoPause => _setupAutoPause;

  int get streakDays => _streakDays;
  int get weeklyTargetSessions => _weeklyTargetSessions;
  int get selectedWeekOffset => _selectedWeekOffset;
  int get selectedDayIndex => _selectedDayIndex;
  ProgressRange get progressRange => _progressRange;
  int get progressSubTab => _progressSubTab;

  List<WorkoutSession> get sessions => List.unmodifiable(_sessions);
  List<PlannedSession> get weekSessions => List.unmodifiable(_weekSessions);

  WorkoutSession? get lastSession =>
      _sessions.isEmpty ? null : _sessions.first;

  WorkoutSession? get selectedSummarySession {
    if (_sessions.isEmpty) return null;
    if (_selectedSummarySessionId == null) return _sessions.first;
    return _sessions.firstWhere(
      (s) => s.id == _selectedSummarySessionId,
      orElse: () => _sessions.first,
    );
  }

  PlannedSession get nextPlannedSession {
    return _weekSessions.firstWhere(
      (s) => s.status == PlanSessionStatus.today,
      orElse: () => _weekSessions.firstWhere(
        (s) => s.status == PlanSessionStatus.upcoming,
        orElse: () => _weekSessions.first,
      ),
    );
  }

  int get completedSessionsThisWeek {
    final base = _weekSessions
        .where((s) => s.status == PlanSessionStatus.done)
        .length;
    final extra = max(0, _sessions.length - 4);
    return min(_weeklyTargetSessions, base + 1 + extra);
  }

  double get weeklyGoalRatio =>
      (_weeklyTargetSessions == 0)
          ? 0
          : (completedSessionsThisWeek / _weeklyTargetSessions).clamp(0.0, 1.0);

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
    if (recent.isEmpty) return _profile.preferredActivity.defaultPaceSecPerKm;
    final totalDist = recent.fold<double>(0, (sum, s) => sum + s.distanceKm);
    final totalSec = recent.fold<int>(0, (sum, s) => sum + s.durationSeconds);
    if (totalDist <= 0.01) return 402;
    return (totalSec / totalDist).round();
  }

  double get totalDistanceKm =>
      _sessions.fold<double>(0, (sum, s) => sum + s.distanceKm);

  int get totalDurationSeconds =>
      _sessions.fold<int>(0, (sum, s) => sum + s.durationSeconds);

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

  /// Dynamic next-session recommendation adapted from the latest session feel & goal.
  ({
    String title,
    String subtitle,
    int durationMin,
    double distanceKm,
    String whyText,
    String recoveryNote,
    List<({String label, double fraction, Color color})> segments,
  }) get adaptiveNextPlan {
    final latest = lastSession;
    final feel = latest?.feel ?? SessionFeel.justRight;
    final baseMin = latest != null
        ? (latest.durationSeconds / 60).round().clamp(20, 60)
        : 33;

    int nextMin;
    String whyText;
    String recoveryNote;
    String title;
    String subtitle;

    switch (feel) {
      case SessionFeel.easy:
        nextMin = (baseMin * 1.12).round().clamp(25, 65);
        title = _profile.goal == TrainingGoal.paceSpeed
            ? 'Tempo intervals'
            : 'Progressive jog';
        subtitle = 'Steady build with a strong finish';
        whyText =
            'You rated the last session Easy, so we increased your duration by 12% to keep building fitness.';
        recoveryNote = 'Energy reserves are high — ready for a gentle push.';
      case SessionFeel.justRight:
        nextMin = (baseMin * 1.08).round().clamp(25, 60);
        title = _profile.goal == TrainingGoal.stamina
            ? 'Steady endurance loop'
            : 'Progressive jog';
        subtitle = 'Easy effort with a confident finish';
        whyText =
            'You completed 100% of your target comfortably, so we increased your time by 10%.';
        recoveryNote = 'Keep tomorrow light and stay hydrated.';
      case SessionFeel.hard:
        nextMin = (baseMin * 0.85).round().clamp(18, 45);
        title = 'Recovery easy jog';
        subtitle = 'Low-impact pace to help legs bounce back';
        whyText =
            'Since the last effort felt Hard, we trimmed duration by 15% to protect recovery.';
        recoveryNote = 'Focus on relaxed breathing and gentle cadence.';
    }

    final estKm = double.parse(
      (nextMin / 60.0 * _profile.preferredActivity.defaultSpeedKmh * 0.95)
          .toStringAsFixed(1),
    );

    final segments = _profile.goal == TrainingGoal.paceSpeed
        ? [
            (label: 'Warm up', fraction: 0.16, color: AppColors.blueLight),
            (label: 'Fast', fraction: 0.34, color: AppColors.orange),
            (label: 'Easy jog', fraction: 0.36, color: AppColors.primary),
            (label: 'Cool', fraction: 0.14, color: AppColors.blueLight),
          ]
        : [
            (label: 'Warm up', fraction: 0.14, color: AppColors.blueLight),
            (label: 'Easy jog', fraction: 0.55, color: AppColors.primary),
            (label: 'Fast', fraction: 0.20, color: AppColors.orange),
            (label: 'Cool', fraction: 0.11, color: AppColors.blueLight),
          ];

    return (
      title: title,
      subtitle: subtitle,
      durationMin: nextMin,
      distanceKm: max(2.0, estKm),
      whyText: whyText,
      recoveryNote: recoveryNote,
      segments: segments,
    );
  }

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
        splits: const [
          SplitRecord(label: '1', paceSecPerKm: 435, relativeSpeed: 0.70),
          SplitRecord(label: '2', paceSecPerKm: 428, relativeSpeed: 0.75),
          SplitRecord(label: '3', paceSecPerKm: 422, relativeSpeed: 0.82),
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

  void setTab(int index) {
    if (_currentTab == index) return;
    _currentTab = index;
    notifyListeners();
  }

  void updateProfile({
    String? name,
    FitnessLevel? fitnessLevel,
    ActivityType? preferredActivity,
    String? ageRange,
    int? weightKg,
    int? heightCm,
  }) {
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
    notifyListeners();
  }

  void setGoal(TrainingGoal goal) {
    _profile = _profile.copyWith(goal: goal);
    _weekSessions = _buildPlanForGoal(goal);
    notifyListeners();
  }

  void setSetupActivity(ActivityType activity) {
    _setupActivity = activity;
    notifyListeners();
  }

  void setSetupTargetType(TargetType type) {
    if (_setupTargetType == type) return;
    _setupTargetType = type;
    _setupTargetValue = type == TargetType.time ? 30 : 4.5;
    notifyListeners();
  }

  void adjustSetupTarget(double delta) {
    if (_setupTargetType == TargetType.time) {
      _setupTargetValue = (_setupTargetValue + delta).clamp(5, 180);
    } else {
      _setupTargetValue =
          ((_setupTargetValue + delta) * 10).roundToDouble() / 10;
      _setupTargetValue = _setupTargetValue.clamp(1.0, 42.0);
    }
    notifyListeners();
  }

  void loadSuggestedIntoSetup() {
    final next = nextPlannedSession;
    _setupActivity = next.activity;
    _setupTargetType = next.targetType;
    _setupTargetValue = next.targetValue;
    _currentTab = 2;
    notifyListeners();
  }

  void loadAdaptivePlanIntoSetup() {
    final plan = adaptiveNextPlan;
    _setupActivity = _profile.preferredActivity;
    _setupTargetType = TargetType.time;
    _setupTargetValue = plan.durationMin.toDouble();
    _currentTab = 2;
    notifyListeners();
  }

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
    _sessions = _sessions
        .map((s) => s.id == sessionId ? s.copyWith(feel: feel) : s)
        .toList();
    notifyListeners();
  }

  void acceptNextPlan() {
    final plan = adaptiveNextPlan;
    final idx = _weekSessions.indexWhere(
      (s) => s.status == PlanSessionStatus.today ||
          s.status == PlanSessionStatus.upcoming,
    );
    if (idx != -1) {
      final updated = _weekSessions[idx].copyWith(
        title: plan.title,
        meta: '${plan.durationMin} min · ~${plan.distanceKm.toStringAsFixed(1)} km',
        targetType: TargetType.time,
        targetValue: plan.durationMin.toDouble(),
      );
      final copy = [..._weekSessions];
      copy[idx] = updated;
      _weekSessions = copy;
    }
    _currentTab = 0;
    notifyListeners();
  }

  /// Persists a newly finished workout session and recalculates stats & plan.
  WorkoutSession finishActiveSession({
    required int elapsedSeconds,
    required double distanceKm,
    required ActivityType activity,
  }) {
    final safeSeconds = max(1, elapsedSeconds);
    final safeDistance = max(0.15, distanceKm);
    final avgPace = (safeSeconds / safeDistance).round().clamp(210, 900);
    final cadence = switch (activity) {
      ActivityType.briskWalk => 124,
      ActivityType.jog => 164,
      ActivityType.run => 176,
    };
    final steps = max(80, (cadence * (safeSeconds / 60)).round());
    final calories = max(
      12,
      (activity.met * _profile.weightKg * (safeSeconds / 3600)).round(),
    );

    final splits = _generateSplits(safeDistance, avgPace);
    final now = DateTime.now();
    const months = [
      'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
      'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC',
    ];
    final shortDate = '${now.day} ${months[now.month - 1]}';
    final sessionTitle = '${activity.label} · ${nextPlannedSession.title}';

    final session = WorkoutSession(
      id: 's_${now.millisecondsSinceEpoch}',
      title: sessionTitle,
      shortDateLabel: shortDate,
      dayTimeLabel: 'Today',
      recordedAt: now,
      activity: activity,
      distanceKm: double.parse(safeDistance.toStringAsFixed(2)),
      durationSeconds: safeSeconds,
      avgPaceSecPerKm: avgPace,
      steps: steps,
      cadenceSpm: cadence,
      calories: calories,
      splits: splits,
      feel: SessionFeel.justRight,
      routeVariant: _sessions.length % 3,
    );

    _sessions = [session, ..._sessions];
    _selectedSummarySessionId = session.id;
    _streakDays += 1;

    // Mark today's session as done if one is marked Today
    final todayIdx =
        _weekSessions.indexWhere((s) => s.status == PlanSessionStatus.today);
    if (todayIdx != -1) {
      final updated = [..._weekSessions];
      updated[todayIdx] = updated[todayIdx].copyWith(
        status: PlanSessionStatus.done,
      );
      _weekSessions = updated;
    }

    notifyListeners();
    return session;
  }

  List<SplitRecord> _generateSplits(double distanceKm, int avgPaceSec) {
    final fullKms = distanceKm.floor();
    final remainder = distanceKm - fullKms;
    final raw = <({String label, int pace})>[];

    final count = max(1, fullKms);
    for (var i = 1; i <= count; i++) {
      final offset = i == count && count > 1 ? -14 : (i.isEven ? -4 : 8);
      raw.add((label: '$i', pace: max(220, avgPaceSec + offset)));
    }
    if (fullKms >= 1 && remainder >= 0.15) {
      raw.add((
        label: remainder.toStringAsFixed(2).replaceFirst('0.', '.'),
        pace: max(220, avgPaceSec - 3),
      ));
    }

    final fastestPace = raw.map((e) => e.pace).reduce(min);
    final slowestPace = raw.map((e) => e.pace).reduce(max);
    final span = max(1, slowestPace - fastestPace);

    var markedFastest = false;
    return raw.map((entry) {
      final isFastest = !markedFastest && entry.pace == fastestPace;
      if (isFastest) markedFastest = true;
      final normalized =
          0.92 - ((entry.pace - fastestPace) / span) * 0.22;
      return SplitRecord(
        label: entry.label,
        paceSecPerKm: entry.pace,
        relativeSpeed: normalized.clamp(0.65, 0.95),
        isFastest: isFastest,
      );
    }).toList();
  }

  // Settings mutations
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
  }

  // Formatting helpers respecting current distance unit
  String formatDistanceValue(double km, {int decimals = 2}) {
    final val = _settings.distanceUnit == DistanceUnit.kilometres
        ? km
        : km * 0.621371;
    return val.toStringAsFixed(decimals);
  }

  String formatDistanceWithUnit(double km, {int decimals = 2}) {
    return '${formatDistanceValue(km, decimals: decimals)} ${_settings.distanceUnit.shortUnit}';
  }

  String formatPace(int secPerKm, {bool colon = false}) {
    final sec = _settings.distanceUnit == DistanceUnit.kilometres
        ? secPerKm
        : (secPerKm / 0.621371).round();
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

/// InheritedNotifier scope to provide [StrideState] down the widget tree.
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
    final element =
        context.getElementForInheritedWidgetOfExactType<StrideScope>();
    final widget = element?.widget as StrideScope?;
    assert(widget != null, 'No StrideScope found in context');
    return widget!.notifier!;
  }
}
