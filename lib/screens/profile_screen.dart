import 'package:material_ui/material_ui.dart';
import '../models/stride_models.dart';
import '../state/stride_state.dart';
import '../theme/app_theme.dart';
import '../widgets/stride_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late FitnessLevel _level;
  late ActivityType _activity;
  late String _age;
  late final TextEditingController _weightController;
  late final TextEditingController _heightController;

  static const _ageOptions = ['Under 18', '18–29', '30–44', '45–59', '60+'];

  @override
  void initState() {
    super.initState();
    final state = StrideScope.read(context);
    _level = state.profile.fitnessLevel;
    _activity = state.profile.preferredActivity;
    _age = state.profile.ageRange;
    _weightController = TextEditingController(
      text: state.profile.weightKg.toString(),
    );
    _heightController = TextEditingController(
      text: state.profile.heightCm.toString(),
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _submit() {
    final state = StrideScope.read(context);
    final weight = int.tryParse(_weightController.text.trim()) ?? 72;
    final height = int.tryParse(_heightController.text.trim()) ?? 175;
    state.updateProfile(
      fitnessLevel: _level,
      preferredActivity: _activity,
      ageRange: _age,
      weightKg: weight.clamp(30, 220),
      heightCm: height.clamp(120, 230),
    );
    widget.onContinue();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  StrideLogo(compact: true),
                  Text(
                    'Step 1 of 2',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: const LinearProgressIndicator(
                  value: 0.5,
                  minHeight: 4,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
              const SizedBox(height: 26),
              const EyebrowText('PERSONALISE YOUR PLAN'),
              const SizedBox(height: 6),
              const Text(
                'Tell us about you',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 7),
              const Text(
                'This helps us set the right starting pace.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.slate500,
                ),
              ),
              const SizedBox(height: 26),
              const _FieldLabel('Fitness level'),
              StrideChipGroup<FitnessLevel>(
                options: FitnessLevel.values,
                value: _level,
                labelBuilder: (v) => v.label,
                onChanged: (v) => setState(() => _level = v),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('Preferred activity'),
              StrideChipGroup<ActivityType>(
                options: ActivityType.values,
                value: _activity,
                labelBuilder: (v) => v.label,
                onChanged: (v) => setState(() => _activity = v),
              ),
              const SizedBox(height: 22),
              const _FieldLabel('Age range'),
              StrideChipGroup<String>(
                options: _ageOptions,
                value: _age,
                labelBuilder: (v) => v,
                onChanged: (v) => setState(() => _age = v),
              ),
              const SizedBox(height: 22),
              RichText(
                text: const TextSpan(
                  text: 'Measurements ',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.navy,
                  ),
                  children: [
                    TextSpan(
                      text: 'Optional',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: AppColors.slate400,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _MeasurementField(
                      controller: _weightController,
                      hint: '72',
                      unit: 'kg',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MeasurementField(
                      controller: _heightController,
                      hint: '175',
                      unit: 'cm',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              StrideButton(
                onPressed: _submit,
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Continue'),
                    SizedBox(width: 6),
                    Icon(Icons.chevron_right_rounded, size: 22),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shield_outlined,
                    size: 14,
                    color: AppColors.slate400,
                  ),
                  SizedBox(width: 5),
                  Text(
                    'Consult a doctor if you have health conditions.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.slate400,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.navy,
        ),
      ),
    );
  }
}

class _MeasurementField extends StatelessWidget {
  const _MeasurementField({
    required this.controller,
    required this.hint,
    required this.unit,
  });

  final TextEditingController controller;
  final String hint;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: hint,
                isDense: true,
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: AppColors.navy,
              ),
            ),
          ),
          Text(
            unit,
            style: const TextStyle(
              fontSize: 12.5,
              color: AppColors.slate400,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
