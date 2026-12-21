import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'src/package/android.dart';
import 'src/package/context.dart';
import 'src/package/manifest.dart';
import 'src/package/steps.dart';
import 'src/package/version.dart';

ArgParser createPackageArgParser() {
  return ArgParser()
    ..addOption(
      'env',
      defaultsTo: 'pre',
      allowed: ['dev', 'pre', 'stable'],
      help: 'Application environment, written to env.json as APP_ENV.',
    )
    ..addMultiOption(
      'targets',
      valueHelp: 'apk',
      allowed: ['apk'],
      help: 'Package format (default: apk).',
    )
    ..addMultiOption(
      'arch',
      valueHelp: 'arm64',
      allowed: ['arm64'],
      help: 'Android ABI (default: arm64).',
    )
    ..addOption(
      'tag',
      help:
          'Release tag the build is named after; defaults to the xf.* tag on '
          'HEAD, else a nightly name.',
    )
    ..addOption('out', defaultsTo: 'dist', help: 'Output directory.')
    ..addFlag(
      'dry-run',
      negatable: false,
      help: 'Print every artifact name and step, build nothing.',
    )
    ..addFlag('verbose', abbr: 'v', negatable: false)
    ..addFlag('help', abbr: 'h', negatable: false);
}

void _usage(ArgParser parser) {
  stderr
    ..writeln('Usage: dart tool/package.dart [android] [options]')
    ..writeln()
    ..writeln('Builds the Android arm64-v8a APK.')
    ..writeln(parser.usage);
}

List<String> packagesNotBuildingAssets(String pubspec) {
  final document = loadYaml(pubspec);
  if (document is! Map) return const [];
  final defines = (document['hooks'] as Map?)?['user_defines'];
  if (defines is! Map) return const [];
  return [
    for (final MapEntry(:key, :value) in defines.entries)
      if (value is Map && value['build_assets'] == false) key.toString(),
  ]..sort();
}

List<String> flutterBuildArguments(
  PackageContext context, {
  required bool verbose,
}) {
  return [
    'build',
    'apk',
    '--dart-define-from-file=env.json',
    '--split-per-abi',
    '--target-platform',
    androidFlutterTarget,
    '--build-name',
    context.buildName,
    '--build-number',
    context.buildNumber,
    if (verbose) '--verbose',
  ];
}

/// The app compares a prerelease by its tag, since its version name is only
/// `X.Y.Z`; see installedReleaseVersion in lib/common/app_update.dart.
Map<String, String> buildDefines({required String env, String? tag}) {
  return {'APP_ENV': env, 'RELEASE_TAG': ?tag};
}

List<Step> planBuild(
  PackageContext context, {
  required String env,
  String? tag,
  required bool verbose,
}) {
  final defines = buildDefines(env: env, tag: tag);
  return [
    Task('write env.json with ${jsonEncode(defines)}', () async {
      File(context.path('env.json')).writeAsStringSync(jsonEncode(defines));
    }),
    Task('create ${context.outputDirectory}', () async {
      Directory(context.outputDirectory).createSync(recursive: true);
    }),
    Command(
      'flutter',
      flutterBuildArguments(context, verbose: verbose),
      workingDirectory: context.root,
    ),
  ];
}

Future<int> _package(ArgResults results) async {
  if (results.rest.isNotEmpty && results.rest.first != 'android') {
    throw PackageError(
      'only android is supported, not "${results.rest.first}"',
    );
  }
  final dryRun = results['dry-run'] as bool;
  final root = Directory.current.path;
  final skipped = packagesNotBuildingAssets(
    File(p.join(root, 'pubspec.yaml')).readAsStringSync(),
  );
  if (skipped.isNotEmpty && !dryRun) {
    throw PackageError(
      'pubspec.yaml sets hooks.user_defines.<package>.build_assets: false for '
      '${skipped.join(', ')}; a package built this way would ship whatever is '
      'left in libclash/ and no Rust library. Restore "build_assets: true".',
    );
  }
  final env = results['env'] as String;
  final resolved = await resolveVersion(root, tag: results['tag'] as String?);
  final context = PackageContext(
    root: root,
    os: ReleaseOs.android,
    arch: ReleaseArch.universal,
    version: resolved.version,
    channel: env,
    commit: resolved.commit,
    pubspecVersion: pubspecVersionOf(root),
    description: pubspecDescriptionOf(root),
    outputDirectory: p.absolute(results['out'] as String),
  );
  final verbose = results['verbose'] as bool;
  final plan = planApk(context);
  final steps = [
    ...planBuild(context, env: env, tag: resolved.tag, verbose: verbose),
    ...plan.steps,
  ];
  final checksums = releaseChecksumsName(context.version);
  if (dryRun) {
    stdout
      ..writeln(
        'version ${context.version}, '
        'channel $env, commit ${context.commit}'
        '${resolved.tag == null ? '' : ', tag ${resolved.tag}'}',
      )
      ..writeln()
      ..writeln('Artifacts in ${context.outputDirectory}:');
    for (final artifact in plan.artifacts) {
      stdout.writeln('  ${artifact.name}');
    }
    stdout
      ..writeln('  $checksums')
      ..writeln('  $manifestName')
      ..writeln()
      ..writeln('Steps:');
    for (final step in steps) {
      stdout.writeln('  ${step.describe()}');
    }
    return 0;
  }
  for (final step in steps) {
    await step.run(verbose: verbose);
  }
  final entries = [
    for (final artifact in plan.artifacts)
      await describeArtifact(context, artifact),
  ];
  writeManifest(context.outputDirectory, entries);
  final staging = Directory(context.stagingPath(''));
  if (staging.existsSync()) staging.deleteSync(recursive: true);
  for (final entry in entries) {
    stdout.writeln('${entry.sha256}  ${entry.name}');
  }
  return 0;
}

Future<void> main(List<String> arguments) async {
  final parser = createPackageArgParser();
  try {
    final results = parser.parse(arguments);
    if (results['help'] as bool) {
      _usage(parser);
      exit(0);
    }
    exit(await _package(results));
  } on PackageError catch (error) {
    stderr.writeln('package: $error');
    exit(1);
  } on FormatException catch (error) {
    stderr.writeln('package: ${error.message}');
    _usage(parser);
    exit(64);
  }
}
