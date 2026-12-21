import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/views/home/home_setting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/riverpod.dart';

import '../../helpers/app_paths.dart';
import '../../helpers/preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory home;

  setUp(() async {
    home = Directory.systemTemp.createTempSync('home-setting-view-test');
    await useAppPaths(home);
    await mockPreferences();
  });

  tearDown(() {
    if (home.existsSync()) home.deleteSync(recursive: true);
  });

  Future<ProviderContainer> open() async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.listen(homeSettingProvider, (_, _) {});
    container.listen(homeSettingReadyProvider, (_, _) {});
    for (var i = 0; i < 100; i++) {
      if (container.read(homeSettingReadyProvider)) break;
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(container.read(homeSettingReadyProvider), isTrue);
    return container;
  }

  Future<void> seedCover(String name, List<int> bytes) async {
    final dir = Directory(homeCoversDirPath(home.path));
    await dir.create(recursive: true);
    await File(homeCoverPath(home.path, name)).writeAsBytes(bytes);
  }

  test('loads text, flushes the debounce and survives another container', () async {
    final container = await open();
    final notifier = container.read(homeSettingProvider.notifier);
    notifier.setQuote('hello');
    notifier.setAuthor('me');
    await notifier.flush();
    expect(await readHomeSettingFile(home.path), isNotNull);
    expect(
      (await readHomeSettingFile(home.path))!.quote,
      'hello',
    );
    final reopened = await open();
    expect(reopened.read(homeSettingProvider).author, 'me');
  });

  test('a failed cover save keeps the previous setting and both files', () async {
    const oldName = 'home_cover_old.jpg';
    await writeHomeSettingFile(home.path, const HomeSetting(coverName: oldName));
    await seedCover(oldName, [1, 2, 3]);
    final container = await open();
    final notifier = container.read(homeSettingProvider.notifier);
    final blocker = Directory('${homeSettingFilePath(home.path)}.tmp');
    await blocker.create(recursive: true);

    final saved = await notifier.setCoverFromBytes(
      Uint8List.fromList([4, 5, 6]),
    );

    expect(saved, isFalse);
    expect(container.read(homeSettingProvider).coverName, oldName);
    expect((await readHomeSettingFile(home.path))!.coverName, oldName);
    expect(await File(homeCoverPath(home.path, oldName)).exists(), isTrue);
    final files = Directory(homeCoversDirPath(home.path))
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .toList();
    expect(files, [oldName]);
  });

  test('cleanup only touches stale files in the home cover directory', () async {
    const current = 'home_cover_current.jpg';
    await writeHomeSettingFile(
      home.path,
      const HomeSetting(coverName: current),
    );
    await seedCover(current, [1]);
    await seedCover('home_cover_stale.jpg', [2]);
    final unrelated = File('${home.path}/home_cover_root.jpg');
    await unrelated.writeAsBytes([3]);
    final container = await open();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await File(homeCoverPath(home.path, current)).exists(), isTrue);
    expect(
      await File(homeCoverPath(home.path, 'home_cover_stale.jpg')).exists(),
      isFalse,
    );
    expect(await unrelated.exists(), isTrue);
    expect(container.read(homeSettingProvider).coverName, current);
  });

  test('a damaged setting never starts cover cleanup', () async {
    await Directory('${home.path}/home').create(recursive: true);
    await File(homeSettingFilePath(home.path)).writeAsString('{broken');
    const stale = 'home_cover_stale.jpg';
    await seedCover(stale, [1]);
    await open();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await File(homeCoverPath(home.path, stale)).exists(), isTrue);
  });

  test('migrates the old absolute cover path into the portable layout', () async {
    const name = 'home_cover_legacy.jpg';
    final legacy = File('${home.path}/$name');
    await legacy.writeAsBytes([1, 2]);
    await mockPreferences({
      homeSettingKey: json.encode({
        'quote': 'legacy',
        'author': 'old',
        'coverPath': legacy.path,
      }),
    });
    final container = await open();
    expect(container.read(homeSettingProvider).coverName, name);
    expect(container.read(homeSettingProvider).quote, 'legacy');
    expect(await File(homeCoverPath(home.path, name)).exists(), isTrue);
    final saved = await readHomeSettingFile(home.path);
    expect(saved!.coverName, name);
    expect(saved.toJson().containsKey('coverPath'), isFalse);
  });

  test('input formatter refuses overflow but leaves IME composition alone', () {
    const formatter = DisplayWidthLimitingTextInputFormatter(4);
    const oldValue = TextEditingValue(
      text: 'abc',
      selection: TextSelection.collapsed(offset: 3),
    );
    final rejected = formatter.formatEditUpdate(
      oldValue,
      const TextEditingValue(
        text: 'abcd',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    expect(rejected.text, 'abc');

    const oldOver = TextEditingValue(
      text: 'abcde',
      selection: TextSelection.collapsed(offset: 5),
    );
    final over = formatter.formatEditUpdate(
      oldOver,
      const TextEditingValue(
        text: 'abcdef',
        selection: TextSelection.collapsed(offset: 6),
      ),
    );
    expect(over.text, 'abcd');

    const composing = TextEditingValue(
      text: 'pin yin',
      composing: TextRange(start: 0, end: 7),
      selection: TextSelection.collapsed(offset: 7),
    );
    expect(formatter.formatEditUpdate(oldValue, composing).text, 'pin yin');
  });
}
