import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:fl_clash/common/release_asset.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../tool/package.dart' as package;
import '../../tool/src/package/android.dart';
import '../../tool/src/package/context.dart';
import '../../tool/src/package/manifest.dart';
import '../../tool/src/package/steps.dart';
import '../../tool/src/package/version.dart';

PackageContext _context({
  String version = '0.9.4-pre.2',
  String output = 'dist',
}) {
  return PackageContext(
    root: Directory.current.path,
    os: ReleaseOs.android,
    arch: ReleaseArch.universal,
    version: version,
    channel: 'pre',
    commit: '394f5bb82a524db3838aa441a8a348d038666ad7',
    pubspecVersion: '0.9.4+2026111612',
    description: 'A proxy client.',
    outputDirectory: output,
  );
}

void main() {
  test('parses -v, --env and the Android ABI', () {
    final results = package.createPackageArgParser().parse([
      'android',
      '-v',
      '--env',
      'dev',
      '--arch',
      'arm64',
    ]);

    expect(results['verbose'], isTrue);
    expect(results['env'], 'dev');
    expect(results['arch'], ['arm64']);
    expect(results.rest, ['android']);
  });

  test('builds the arm64-v8a APK split per ABI', () {
    expect(
      package.flutterBuildArguments(_context(), verbose: false),
      [
        'build',
        'apk',
        '--dart-define-from-file=env.json',
        '--split-per-abi',
        '--target-platform',
        'android-arm64',
        '--build-name',
        '0.9.4',
        '--build-number',
        '2026111612',
      ],
    );
  });

  test('hands the build its tag only when it has one', () {
    expect(package.buildDefines(env: 'pre', tag: 'v0.9.4-pre.2+1'), {
      'APP_ENV': 'pre',
      'RELEASE_TAG': 'v0.9.4-pre.2+1',
    });
    expect(package.buildDefines(env: 'pre'), {'APP_ENV': 'pre'});
  });

  test('refuses to package while a native build hook is skipped', () {
    const pubspec = '''
hooks:
  user_defines:
    setup:
      build_assets: false
    native:
      build_assets: true
''';

    expect(package.packagesNotBuildingAssets(pubspec), ['setup']);
    expect(package.packagesNotBuildingAssets('name: x\n'), isEmpty);
  });

  test('plans only the arm64-v8a APK', () {
    final plan = planApk(_context());
    expect(plan.artifacts.map((artifact) => artifact.name), [
      'FlClash-0.9.4-pre.2-android-arm64.apk',
    ]);
    expect(flutterApkName, 'app-arm64-v8a-release.apk');
    expect(
      plan.steps.map((step) => step.describe()),
      contains('copy app-arm64-v8a-release.apk from $apkOutputPath into dist'),
    );
  });

  test('packages only a tag the release workflow publishes', () {
    for (final tag in [
      'v0.9.6',
      'v0.9.6-pre.1',
      'v0.9.6-pre.1+2',
      'xf.0.9.7.1',
      'xf.0.9.8.12',
    ]) {
      expect(checkReleaseTag(tag), tag);
    }
    for (final tag in [
      'v0.9.5-rs.1',
      'v0.9.5-rs.1+2',
      '0.9.6',
      'v0.9.6+1',
      'v0.9.6-beta',
      'xf.0.9.7',
      'xf.0.9.7.0',
      'xf.0.9.7.x',
      'xf0.9.7.1',
    ]) {
      expect(() => checkReleaseTag(tag), throwsA(isA<PackageError>()));
    }
  });

  group('manifest', () {
    late Directory temp;

    setUp(() => temp = Directory.systemTemp.createTempSync('package_test'));
    tearDown(() => temp.deleteSync(recursive: true));

    test('records the APK and writes the checksum file', () async {
      final dir = p.join(temp.path, 'android');
      Directory(dir).createSync(recursive: true);
      final context = _context(version: '0.9.4', output: dir);
      final name = context.assetName(ReleaseArch.arm64, 'apk');
      File(p.join(dir, name)).writeAsStringSync(name);
      final entry = await describeArtifact(
        context,
        PlannedArtifact(name: name, arch: ReleaseArch.arm64),
      );
      final checksums = writeManifest(dir, [entry]);

      expect(checksums, 'FlClash-0.9.4-SHA256SUMS');
      expect(
        File(p.join(dir, checksums)).readAsStringSync(),
        '${sha256.convert(utf8.encode(entry.name))}  ${entry.name}\n',
      );
      final json = jsonDecode(
        File(p.join(dir, manifestName)).readAsStringSync(),
      );
      expect(json['checksums'], checksums);
      expect(json['artifacts'], [
        {
          'name': 'FlClash-0.9.4-android-arm64.apk',
          'sha256': entry.sha256,
          'size': entry.name.length,
          'version': '0.9.4',
          'channel': 'pre',
          'os': 'android',
          'arch': 'arm64',
          'form': null,
          'commit': '394f5bb82a524db3838aa441a8a348d038666ad7',
        },
      ]);
    });
  });
}
