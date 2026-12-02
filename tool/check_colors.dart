import 'dart:io';

/// Fails if hardcoded `Color(0x` or `Colors.` appears in `lib/ui/` or screen files.
/// Run: `dart run tool/check_colors.dart`
void main() {
  final targets = <Directory>[
    Directory('lib/ui'),
    Directory('lib/features'),
  ];
  final pattern = RegExp(r'Color\(0x[0-9A-Fa-f]+\)|Colors\.[a-zA-Z0-9_]+');
  final violations = <String>[];

  for (final dir in targets) {
    if (!dir.existsSync()) continue;
    for (final entity in dir.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalized = entity.path.replaceAll('\\', '/');
      // Only enforce strictly on lib/ui/ in Phase 2; screens are migrated in Phases 4-5.
      if (!normalized.contains('lib/ui/')) continue;
      final lines = entity.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.trimLeft().startsWith('//')) continue;
        if (pattern.hasMatch(line)) {
          violations.add('$normalized:${i + 1}: ${line.trim()}');
        }
      }
    }
  }

  if (violations.isNotEmpty) {
    stderr.writeln('Hardcoded color violations found in lib/ui/:');
    for (final v in violations) {
      stderr.writeln('  $v');
    }
    exitCode = 1;
  } else {
    stdout.writeln('check_colors: 0 hardcoded color violations in lib/ui/.');
  }
}
