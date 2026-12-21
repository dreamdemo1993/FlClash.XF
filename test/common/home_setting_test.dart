import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  group('home text width', () {
    test('counts half-width units consistently for CJK and Latin', () {
      expect(displayWidthOf('abcd'), 4);
      expect(displayWidthOf('中文'), 4);
      expect(displayWidthOf('a中'), 3);
      expect(displayWidthOf('e\u0301'), 1);
    });

    test('keeps multi-code-point emoji together', () {
      const family = '👨‍👩‍👧‍👦';
      const flag = '🇨🇳';
      const heart = '❤️';
      expect(displayWidthOf('$family$flag$heart'), 6);
      expect(clipToDisplayWidth('a$family$flag', 4), 'a$family');
      expect(clipToDisplayWidth('$family$flag', 4), family);
    });
  });

  group('home setting storage', () {
    late Directory home;

    setUp(() {
      home = Directory.systemTemp.createTempSync('home-setting-test');
    });

    tearDown(() {
      if (home.existsSync()) home.deleteSync(recursive: true);
    });

    test('reads a legacy absolute cover path as a portable file name', () {
      final setting = HomeSetting.fromJson({
        'quote': 'hello',
        'author': 'me',
        'coverPath': '/private/home_cover_123.jpg',
      });
      expect(setting.coverName, 'home_cover_123.jpg');
      expect(setting.toJson().containsKey('coverPath'), isFalse);
    });

    test('rejects invalid or traversing cover names', () {
      expect(isHomeCoverName('../home_cover_1.jpg'), isFalse);
      expect(isHomeCoverName('home_cover_1.jpg/..'), isFalse);
      expect(isHomeCoverName('not_a_cover.jpg'), isFalse);
      expect(
        HomeSetting.fromJson({'coverName': '../../secret.jpg'}).coverName,
        isEmpty,
      );
    });

    test('round trips the setting file and includes its cover in backup', () async {
      const setting = HomeSetting(
        quote: 'hello',
        author: 'me',
        coverName: 'home_cover_1.jpg',
      );
      await writeHomeSettingFile(home.path, setting);
      expect(await readHomeSettingFile(home.path), setting);
      await Directory(homeCoversDirPath(home.path)).create(recursive: true);
      await File(homeCoverPath(home.path, setting.coverName))
          .writeAsBytes([1, 2, 3]);
      expect(await homeBackupEntries(home.path), [
        homeSettingEntry,
        homeCoverEntry(setting.coverName),
      ]);
    });

    test('a damaged setting is an error rather than an empty setting', () async {
      await Directory(p.join(home.path, 'home')).create(recursive: true);
      await File(homeSettingFilePath(home.path)).writeAsString('{broken');
      await expectLater(
        readHomeSettingFile(home.path),
        throwsA(isA<FormatException>()),
      );
    });

    test('backup entries do not include a missing or invalid cover', () async {
      await writeHomeSettingFile(
        home.path,
        const HomeSetting(coverName: 'home_cover_missing.jpg'),
      );
      expect(await homeBackupEntries(home.path), [homeSettingEntry]);
      await File(homeSettingFilePath(home.path)).writeAsString(
        json.encode({'version': 1, 'coverName': '../secret.jpg'}),
      );
      expect(await homeBackupEntries(home.path), [homeSettingEntry]);
    });
  });
}
