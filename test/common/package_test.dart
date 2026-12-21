import 'package:fl_clash/common/package.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  for (final name in ['clash', 'fl_clash']) {
    test('the User-Agent leads with FlClash on a build named $name', () {
      final info = PackageInfo(
        appName: name,
        packageName: 'test',
        version: '1.2.3',
        buildNumber: '1',
      );
      expect(info.ua, startsWith('FlClash/v1.2.3 clash-verge Platform/'));
    });
  }

  test('a fork version is not prefixed with a second v', () {
    final info = PackageInfo(
      appName: 'FlClash.XF',
      packageName: 'com.follow.clash.xf',
      version: 'xf.0.9.7.1',
      buildNumber: '2090000001',
    );
    expect(info.ua, startsWith('FlClash/xf.0.9.7.1 clash-verge Platform/'));
    expect(info.ua, isNot(contains('vxf.')));
  });
}
