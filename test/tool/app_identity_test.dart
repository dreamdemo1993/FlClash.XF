import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

String _read(String path) => File(path).readAsStringSync();

void main() {
  test('the app keeps its compatibility identifier and fork display name', () {
    expect(appName, 'FlClash');
    expect(appDisplayName, 'FlClash.XF');
  });

  test('the Android core keeps its bundle id', () {
    final config = loadYaml(_read('build_config.yaml')) as YamlMap;
    expect(config['core_bundle_id'], '$packageName.core');
  });

  test('Android installs and labels the launcher as FlClash.XF', () {
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$appDisplayName</string>'),
    );
    expect(
      _read('android/app/build.gradle.kts'),
      contains('applicationId = "$packageName"'),
    );
  });
}
