import 'dart:convert';
import 'dart:io';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Usage: verify_consumer_packages.dart <workspace-root>');
    exit(2);
  }

  final workspaceRoot = args.first;
  final configFile = File('.dart_tool/package_config.json');
  if (!configFile.existsSync()) {
    stderr.writeln('Missing ${configFile.path}');
    exit(1);
  }

  final config =
      jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
  final packages =
      (config['packages'] as List<dynamic>).cast<Map<String, dynamic>>();
  final configDirUri = configFile.absolute.uri;

  const expectedPackages = <String>[
    'image_editor',
    'image_editor_common',
    'image_editor_platform_interface',
  ];

  for (final name in expectedPackages) {
    final entry = packages.cast<Map<String, dynamic>?>().firstWhere(
          (pkg) => pkg?['name'] == name,
          orElse: () => null,
        );
    if (entry == null) {
      stderr.writeln('Package $name not found in ${configFile.path}');
      exit(1);
    }

    final rootUri = entry['rootUri'] as String;
    final resolvedUri = configDirUri.resolve(rootUri);
    final actual = Directory.fromUri(resolvedUri).resolveSymbolicLinksSync();
    final expected = Directory('$workspaceRoot${Platform.pathSeparator}$name')
        .resolveSymbolicLinksSync();

    stdout.writeln('$name rootUri: $rootUri -> $actual');

    final matches = Platform.isWindows
        ? actual.toLowerCase() == expected.toLowerCase()
        : actual == expected;
    if (!matches) {
      stderr.writeln(
        '::error::$name resolved to $actual, expected $expected',
      );
      exit(1);
    }
  }
}
