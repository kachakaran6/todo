import 'dart:io';

/// Fails if hardcoded `Color(0x` or `Colors.` appears in `lib/ui/` or refactored screens.
/// Run: `dart run tool/check_colors.dart`
void main() {
  final refactoredScreens = {
    'lib/features/inbox/presentation/screens/inbox_screen.dart',
    'lib/features/tasks/presentation/widgets/task_quick_add.dart',
    'lib/features/tasks/presentation/screens/task_detail_screen.dart',
    'lib/features/matrix/presentation/screens/matrix_screen.dart',
    'lib/features/pomodoro/presentation/screens/pomodoro_screen.dart',
    'lib/features/projects/presentation/screens/projects_screen.dart',
    'lib/features/projects/presentation/screens/project_detail_screen.dart',
    'lib/features/settings/presentation/screens/settings_screen.dart',
    'lib/features/settings/presentation/screens/design_gallery_screen.dart',
  };

  final pattern = RegExp(r'Color\(0x[0-9A-Fa-f]+\)|Colors\.[a-zA-Z0-9_]+');
  final violations = <String>[];

  final filesToCheck = <File>[
    ...Directory('lib/ui')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart')),
    for (final path in refactoredScreens)
      if (File(path).existsSync()) File(path),
  ];

  for (final file in filesToCheck) {
    final normalized = file.path.replaceAll('\\', '/');
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      // Allow Colors.transparent on Material/InputDecoration where required by Flutter API
      final sanitized = line.replaceAll('Colors.transparent', '');
      if (pattern.hasMatch(sanitized)) {
        violations.add('$normalized:${i + 1}: ${line.trim()}');
      }
    }
  }

  if (violations.isNotEmpty) {
    stderr.writeln('Hardcoded color violations found:');
    for (final v in violations) {
      stderr.writeln('  $v');
    }
    exitCode = 1;
  } else {
    stdout.writeln(
      'check_colors: 0 hardcoded color violations across ${filesToCheck.length} files.',
    );
  }
}
