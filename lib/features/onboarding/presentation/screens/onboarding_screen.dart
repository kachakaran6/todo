import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:orbit_todo/core/constants/app_constants.dart';
import 'package:orbit_todo/features/settings/application/preferences_provider.dart';
import 'package:orbit_todo/features/tasks/application/tasks_provider.dart';

/// Guided 3-step Onboarding screen: Capture -> Prioritize -> Focus.
/// Every step is skippable and includes a "Try it" sample task.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int _step = 0;
  final TextEditingController _taskController = TextEditingController();

  @override
  void dispose() {
    _taskController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding() async {
    final title = _taskController.text.trim();
    if (title.isNotEmpty) {
      await ref.read(taskActionsProvider.notifier).createTask(title: title);
    }
    await ref.read(preferencesNotifierProvider.notifier).completeFirstRun();
    if (mounted) {
      context.go('/inbox');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.space5),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: List.generate(
                        3,
                        (index) => Expanded(
                          child: AnimatedContainer(
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 250),
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: index <= _step
                                  ? colorScheme.primary
                                  : colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppConstants.space2),
                  TextButton(
                    onPressed: _completeOnboarding,
                    child: const Text('Skip'),
                  ),
                ],
              ),
              const SizedBox(height: AppConstants.space5),
              Expanded(
                child: AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  child: switch (_step) {
                    0 => _StepCapture(
                        controller: _taskController,
                        onNext: () => setState(() => _step = 1),
                      ),
                    1 => _StepInfo(
                        key: const ValueKey('prioritize'),
                        icon: Icons.grid_view_rounded,
                        title: 'Prioritize what matters',
                        subtitle:
                            'Sort tasks into Do first, Schedule, Delegate, or Someday using the Eisenhower Matrix.',
                        ctaLabel: 'Next',
                        onNext: () => setState(() => _step = 2),
                      ),
                    _ => _StepInfo(
                        key: const ValueKey('focus'),
                        icon: Icons.timer_rounded,
                        title: 'Focus without noise',
                        subtitle:
                            'Run calm Pomodoro sessions tied to your tasks, completely offline.',
                        ctaLabel: 'Get started',
                        onNext: _completeOnboarding,
                      ),
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepCapture extends StatelessWidget {
  const _StepCapture({required this.controller, required this.onNext});
  final TextEditingController controller;
  final VoidCallback onNext;

  static const _sampleTask = 'Plan tomorrow\'s top 3 priorities';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      key: const ValueKey('capture'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.inbox_rounded,
            size: 32,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: AppConstants.space4),
        Text(
          'Capture in seconds',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppConstants.space2),
        Text(
          'Drop tasks into your Inbox anytime. Add your first task or try a sample.',
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppConstants.space4),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: 'What needs to be done?',
            prefixIcon: const Icon(Icons.check_circle_outline_rounded),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onSubmitted: (_) => onNext(),
        ),
        const SizedBox(height: AppConstants.space3),
        ActionChip(
          avatar: Icon(Icons.auto_awesome_rounded,
              size: 16, color: colorScheme.primary),
          label: const Text('Try it: "$_sampleTask"'),
          onPressed: () {
            controller.text = _sampleTask;
          },
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: onNext,
            child: const Text('Next'),
          ),
        ),
      ],
    );
  }
}

class _StepInfo extends StatelessWidget {
  const _StepInfo({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.onNext,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 42, color: colorScheme.primary),
        ),
        const SizedBox(height: AppConstants.space5),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: AppConstants.space3),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: onNext,
            child: Text(ctaLabel),
          ),
        ),
      ],
    );
  }
}
