import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

void main() {
  final gradle = File('android/core/build.gradle.kts').readAsStringSync();

  String braced(String text, String opening) {
    final start = text.indexOf(opening);
    expect(start, isNot(-1), reason: opening);
    var depth = 0;
    for (var index = text.indexOf('{', start); index < text.length; index++) {
      if (text[index] == '{') depth++;
      if (text[index] == '}' && --depth == 0) {
        return text.substring(start, index + 1);
      }
    }
    fail('unbalanced $opening');
  }

  test('the Android Core build compiles C dependencies with NDEBUG, as the '
      'desktop builds do', () {
    final flags = braced(
      gradle.substring(gradle.indexOf('listOf("CFLAGS", "CXXFLAGS")')),
      '.forEach {',
    );

    expect(flags, contains('"-DNDEBUG"'));
  });

  test('both Cargo builds of the Android Core write where the copy reads', () {
    final environment = braced(gradle, 'val ndkEnvironment');

    expect(
      environment,
      contains('environment("CARGO_TARGET_DIR", target.path)'),
    );
    expect(gradle, contains('resolve(System.getenv("CARGO_TARGET_DIR")'));
    expect(
      gradle,
      contains('target.resolve("\$triple/release/libcore_jni.so")'),
    );
  });

  test('the Android Core remaps the Cargo target directory after the '
      'checkout, as path_remap.dart does', () {
    final prefixes = braced(gradle, 'private fun pathPrefixes(');

    expect(gradle, contains('pathPrefixes(rustc("-vV"), target)'));
    expect(
      prefixes,
      stringContainsInOrder([
        'checkoutDirectory.get().asFile to "."',
        'target to "/target"',
      ]),
    );
  });

  test('the JNI glue builds with the toolchain Concord pins', () {
    String channel(String path) => RegExp(
      r'channel\s*=\s*"([^"]+)"',
    ).firstMatch(File(path).readAsStringSync())!.group(1)!;

    expect(
      channel('android/core/jni/rust-toolchain.toml'),
      channel('concord/rust-toolchain.toml'),
    );
  });

  test('CI keeps the fork on its Android arm64 release contract', () {
    final workflow =
        loadYaml(File('.github/workflows/build.yaml').readAsStringSync())
            as YamlMap;
    final jobs = workflow['jobs'] as YamlMap;
    expect(jobs.keys, containsAll(['version', 'android-arm64', 'release']));
    expect(jobs.keys, isNot(contains('desktop')));
    final steps = (jobs['android-arm64'] as YamlMap)['steps'] as YamlList;
    final names = [
      for (final step in steps.cast<YamlMap>()) step['name'] as String?,
    ];
    expect(names, contains('Verify checksum matches the APK'));
    expect(names, contains('Verify installed package and signing'));
  });
}
