import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

final homeSettingProvider =
    NotifierProvider<HomeSettingNotifier, HomeSetting>(
      HomeSettingNotifier.new,
    );

final homeDataDirectoryProvider = FutureProvider<String>(
  (ref) => appPath.homeDirPath,
);

final homeSettingReadyProvider =
    NotifierProvider<HomeSettingReadyNotifier, bool>(
      HomeSettingReadyNotifier.new,
    );

class HomeSettingReadyNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void markReady() {
    if (!state) state = true;
  }
}

/// Increments whenever a save fails so an open settings sheet can tell the
/// user without making the home tab rebuild for a transient error.
final homeSettingSaveFailureProvider =
    NotifierProvider<HomeSettingSaveFailureNotifier, int>(
      HomeSettingSaveFailureNotifier.new,
    );

class HomeSettingSaveFailureNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void report() => state++;
}

class HomeSettingNotifier extends Notifier<HomeSetting> {
  static const _saveDelay = Duration(milliseconds: 300);

  Timer? _saveTimer;
  var _edited = false;
  var _loaded = false;
  var _cleanupAllowed = false;
  var _cleanupLegacyRoot = false;
  HomeSetting _persisted = const HomeSetting();
  Future<void> _tail = Future.value();
  Future<void> _loadTask = Future.value();
  Future<void> _cleanupTask = Future.value();

  @override
  HomeSetting build() {
    ref.onDispose(() {
      _saveTimer?.cancel();
      _saveTimer = null;
    });
    _loadTask = _load();
    unawaited(_loadTask);
    return const HomeSetting();
  }

  Future<void> _load() async {
    var loaded = false;
    try {
      final homeDir = await appPath.homeDirPath;
      HomeSetting? setting;
      var migratedFromPreferences = false;
      try {
        setting = await readHomeSettingFile(homeDir);
      } on FormatException {
        // Keep a damaged file and all covers untouched. Editing later is an
        // explicit choice to replace it, not a reason to delete its image.
        throw const FormatException('Unreadable home setting');
      }
      if (setting == null) {
        final raw = await preferences.getHomeSetting();
        if (raw != null && raw.isNotEmpty) {
          final decoded = json.decode(raw);
          if (decoded is! Map) {
            throw const FormatException('Unreadable legacy home setting');
          }
          setting = HomeSetting.fromJson(
            Map<String, Object?>.from(decoded),
          );
          migratedFromPreferences = true;
        }
      }
      if (setting == null) setting = const HomeSetting();
      final coversDir = Directory(homeCoversDirPath(homeDir));
      final currentCover = setting.coverName.isEmpty
          ? null
          : File(homeCoverPath(homeDir, setting.coverName));
      if (currentCover != null && !await currentCover.exists()) {
        final legacy = File(p.join(homeDir, setting.coverName));
        if (await legacy.exists()) {
          await coversDir.create(recursive: true);
          await legacy.copy(currentCover.path);
        }
      }
      if (!ref.mounted) return;
      _persisted = setting;
      if (!_edited) state = setting;
      _loaded = true;
      loaded = true;
      _cleanupLegacyRoot = migratedFromPreferences;
      if (migratedFromPreferences) {
        final saved = await _writeSetting(setting, report: false);
        if (!saved) {
          // Leave legacy preferences and root covers in place for a retry.
          _cleanupLegacyRoot = false;
          loaded = false;
        }
      }
    } catch (_) {
      // Unknown state is not proof that covers are stale: skip cleanup.
      loaded = false;
    } finally {
      _cleanupAllowed = loaded;
      if (ref.mounted) {
        _loaded = true;
        ref.read(homeSettingReadyProvider.notifier).markReady();
        if (_cleanupAllowed && !_edited) {
          _cleanupTask = _cleanupStaleCovers();
          unawaited(_cleanupTask);
        }
      }
    }
  }

  Future<void> _cleanupStaleCovers() async {
    if (!_cleanupAllowed || _edited) return;
    try {
      final homeDir = await appPath.homeDirPath;
      final keep = state.coverName;
      final directory = Directory(homeCoversDirPath(homeDir));
      if (await directory.exists()) {
        await for (final entity in directory.list(followLinks: false)) {
          if (_edited) return;
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (isHomeCoverName(name) && name != keep) {
            await _deleteCover(homeDir, name);
          }
        }
      }
      if (!_cleanupLegacyRoot || _edited) return;
      final root = Directory(homeDir);
      if (await root.exists()) {
        await for (final entity in root.list(followLinks: false)) {
          if (_edited) return;
          if (entity is! File) continue;
          final name = p.basename(entity.path);
          if (name.startsWith('home_cover_') && isHomeCoverName(name)) {
            await _deleteCoverFile(entity);
          }
        }
      }
    } catch (_) {
      // A cover already gone is the state this wanted.
    }
  }

  void _updateText(HomeSetting next) {
    if (!_loaded || next == state) return;
    _edited = true;
    state = next;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, () {
      _saveTimer = null;
      unawaited(_persistText());
    });
  }

  void setQuote(String value) {
    _updateText(
      state.copyWith(quote: clipToDisplayWidth(value, homeQuoteMaxWidth)),
    );
  }

  void setAuthor(String value) {
    _updateText(
      state.copyWith(author: clipToDisplayWidth(value, homeAuthorMaxWidth)),
    );
  }

  /// Serializes writes so an older debounced snapshot can never land after a
  /// newer cover or restore operation.
  Future<bool> _serialize(Future<bool> Function() work) {
    final result = Completer<bool>();
    _tail = _tail.then((_) async {
      try {
        result.complete(await work());
      } catch (_) {
        if (ref.mounted && state == _persisted) _edited = false;
        result.complete(false);
      }
    });
    return result.future;
  }

  Future<bool> _writeSetting(
    HomeSetting snapshot, {
    bool report = true,
  }) async {
    try {
      final homeDir = await appPath.homeDirPath;
      await writeHomeSettingFile(homeDir, snapshot);
      _persisted = snapshot;
      return true;
    } catch (_) {
      if (report && ref.mounted) {
        ref.read(homeSettingSaveFailureProvider.notifier).report();
      }
      return false;
    }
  }

  Future<bool> _persistText() async {
    final snapshot = state;
    _saveTimer?.cancel();
    _saveTimer = null;
    return _serialize(() async {
      if (snapshot == _persisted) return true;
      final saved = await _writeSetting(snapshot);
      if (!saved) {
        if (ref.mounted && state == snapshot) state = _persisted;
        return false;
      }
      if (ref.mounted && state == snapshot) _edited = false;
      return true;
    });
  }

  /// Writes the cropped image, commits its file name to the settings, and
  /// only then removes the previous cover. Any failure keeps the old cover.
  Future<bool> setCoverFromBytes(Uint8List bytes) async {
    if (bytes.isEmpty) return false;
    _saveTimer?.cancel();
    _saveTimer = null;
    _edited = true;
    await _cleanupTask;
    return _serialize(() async {
      final homeDir = await appPath.homeDirPath;
      if (state != _persisted) {
        if (!await _writeSetting(state)) return false;
      }
      final coversDir = Directory(homeCoversDirPath(homeDir));
      File? target;
      try {
        await coversDir.create(recursive: true);
        var stamp = DateTime.now().microsecondsSinceEpoch;
        var name = 'home_cover_$stamp.jpg';
        while (await File(homeCoverPath(homeDir, name)).exists()) {
          stamp++;
          name = 'home_cover_$stamp.jpg';
        }
        final newTarget = File(homeCoverPath(homeDir, name));
        target = newTarget;
        await newTarget.writeAsBytes(bytes, flush: true);
        final previous = state.coverName;
        final next = state.copyWith(coverName: name);
        if (!await _writeSetting(next)) {
          await _deleteCoverFile(newTarget);
          if (state == _persisted) _edited = false;
          return false;
        }
        if (!ref.mounted) return true;
        state = next;
        _edited = false;
        if (previous.isNotEmpty && previous != name) {
          await _deleteCover(homeDir, previous);
        }
        return true;
      } catch (_) {
        if (target != null) await _deleteCoverFile(target);
        if (state == _persisted) _edited = false;
        if (ref.mounted) {
          ref.read(homeSettingSaveFailureProvider.notifier).report();
        }
        return false;
      }
    });
  }

  Future<bool> restoreDefaultCover() async {
    if (state.coverName.isEmpty) return true;
    _saveTimer?.cancel();
    _saveTimer = null;
    _edited = true;
    await _cleanupTask;
    return _serialize(() async {
      final homeDir = await appPath.homeDirPath;
      if (state != _persisted) {
        if (!await _writeSetting(state)) {
          if (state == _persisted) _edited = false;
          return false;
        }
      }
      final previous = state.coverName;
      final next = state.copyWith(coverName: '');
      if (!await _writeSetting(next)) {
        if (state == _persisted) _edited = false;
        return false;
      }
      if (!ref.mounted) return true;
      state = next;
      _edited = false;
      await _deleteCover(homeDir, previous);
      return true;
    });
  }

  /// Writes a pending change at once, for a sheet that is closing.
  Future<void> flush() async {
    if (_saveTimer != null) {
      await _persistText();
    } else {
      await _tail;
    }
  }

  /// Called after a full backup copy so the live tab reads the restored files
  /// instead of keeping an older in-memory setting.
  Future<void> reloadFromDisk() async {
    _saveTimer?.cancel();
    _saveTimer = null;
    _edited = true;
    _cleanupAllowed = false;
    await _cleanupTask;
    await _tail;
    _edited = false;
    _loaded = false;
    _cleanupAllowed = false;
    _cleanupLegacyRoot = false;
    await _loadTask;
    try {
      final homeDir = await appPath.homeDirPath;
      final setting = await readHomeSettingFile(homeDir) ??
          const HomeSetting();
      _persisted = setting;
      if (ref.mounted) {
        state = setting;
        _loaded = true;
        _cleanupAllowed = true;
        _cleanupTask = _cleanupStaleCovers();
        unawaited(_cleanupTask);
      }
    } catch (_) {
      if (ref.mounted) state = const HomeSetting();
    } finally {
      if (ref.mounted) _loaded = true;
    }
  }

  Future<void> _deleteCover(String homeDir, String name) async {
    if (!isHomeCoverName(name)) return;
    await _deleteCoverFile(File(homeCoverPath(homeDir, name)));
  }

  Future<void> _deleteCoverFile(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } catch (_) {
      // An orphan is retried at the next successful load.
    }
  }
}

/// Stops a field at [maxWidth] half-width columns. Composition from an IME is
/// accepted untouched until committed; adding past a full field is refused
/// instead of silently deleting the previous end of the text.
class DisplayWidthLimitingTextInputFormatter extends TextInputFormatter {
  const DisplayWidthLimitingTextInputFormatter(this.maxWidth);

  final int maxWidth;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.composing.isValid) return newValue;
    final text = newValue.text;
    if (displayWidthOf(text) <= maxWidth) return newValue;
    final oldFits = displayWidthOf(oldValue.text) <= maxWidth;
    if (oldFits && text.contains(oldValue.text)) return oldValue;
    final clipped = clipToDisplayWidth(text, maxWidth);
    final selection = newValue.selection;
    final offset = selection.isValid
        ? selection.end.clamp(0, clipped.length)
        : clipped.length;
    return TextEditingValue(
      text: clipped,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
