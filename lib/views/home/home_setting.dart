import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

/// How wide a quote and an author may be, counted in half-width units: a
/// full-width character, which CJK, kana, hangul and emoji are, takes two.
const homeQuoteMaxWidth = 36;
const homeAuthorMaxWidth = 16;
const homeQuoteMaxChars = homeQuoteMaxWidth ~/ 2;
const homeAuthorMaxChars = homeAuthorMaxWidth ~/ 2;

/// What the home tab draws: the cover it shows and the words beside its
/// start button.
@immutable
class HomeSetting {
  const HomeSetting({
    this.quote = '',
    this.author = '',
    this.coverPath = '',
  });

  final String quote;
  final String author;
  final String coverPath;

  HomeSetting copyWith({String? quote, String? author, String? coverPath}) {
    return HomeSetting(
      quote: quote ?? this.quote,
      author: author ?? this.author,
      coverPath: coverPath ?? this.coverPath,
    );
  }

  Map<String, Object?> toJson() => {
    'quote': quote,
    'author': author,
    'coverPath': coverPath,
  };

  factory HomeSetting.fromJson(Map<String, Object?> json) {
    return HomeSetting(
      quote: json['quote'] as String? ?? '',
      author: json['author'] as String? ?? '',
      coverPath: json['coverPath'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeSetting &&
      other.quote == quote &&
      other.author == author &&
      other.coverPath == coverPath;

  @override
  int get hashCode => Object.hash(quote, author, coverPath);
}

final homeSettingProvider =
    NotifierProvider<HomeSettingNotifier, HomeSetting>(
      HomeSettingNotifier.new,
    );

class HomeSettingNotifier extends Notifier<HomeSetting> {
  static const _saveDelay = Duration(milliseconds: 300);

  Timer? _saveTimer;
  var _edited = false;
  Future<void> _saving = Future.value();

  @override
  HomeSetting build() {
    ref.onDispose(() => _saveTimer?.cancel());
    unawaited(_load());
    return const HomeSetting();
  }

  Future<void> _load() async {
    try {
      final raw = await preferences.getHomeSetting();
      if (_edited) {
        return;
      }
      if (raw != null && raw.isNotEmpty) {
        final decoded = json.decode(raw);
        if (decoded is Map) {
          state = HomeSetting.fromJson(Map<String, Object?>.from(decoded));
        }
      }
    } catch (_) {
      // A value this build cannot read leaves the home tab on its defaults.
    }
    if (!_edited) {
      await _cleanupStaleCovers();
    }
  }

  Future<void> _cleanupStaleCovers() async {
    try {
      final directory = Directory(await appPath.homeDirPath);
      if (!await directory.exists()) {
        return;
      }
      final keep = state.coverPath;
      await for (final entity in directory.list()) {
        if (entity is! File) {
          continue;
        }
        if (p.basename(entity.path).startsWith('home_cover_') &&
            entity.path != keep) {
          await _deleteQuietly(entity.path);
        }
      }
    } catch (_) {
      // A cover already gone is the state this wanted.
    }
  }

  void _update(HomeSetting next) {
    if (next == state) {
      return;
    }
    _edited = true;
    state = next;
    _saveTimer?.cancel();
    _saveTimer = Timer(_saveDelay, () {
      _saveTimer = null;
      unawaited(_save());
    });
  }

  void setQuote(String value) {
    _update(state.copyWith(quote: clipToDisplayWidth(value, homeQuoteMaxWidth)));
  }

  void setAuthor(String value) {
    _update(
      state.copyWith(author: clipToDisplayWidth(value, homeAuthorMaxWidth)),
    );
  }

  /// Writes the cropped image into the app's private directory and makes it
  /// the cover, returning whether that worked.
  Future<bool> setCoverFromBytes(Uint8List bytes) async {
    try {
      if (bytes.isEmpty) {
        return false;
      }
      final directory = await appPath.homeDirPath;
      final target = File(
        p.join(
          directory,
          'home_cover_${DateTime.now().millisecondsSinceEpoch}.jpg',
        ),
      );
      await target.writeAsBytes(bytes, flush: true);
      final previous = state.coverPath;
      _update(state.copyWith(coverPath: target.path));
      await _save();
      if (previous.isNotEmpty && previous != target.path) {
        await _deleteQuietly(previous);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> restoreDefaultCover() async {
    final previous = state.coverPath;
    if (previous.isEmpty) {
      return;
    }
    _update(state.copyWith(coverPath: ''));
    await _save();
    await _deleteQuietly(previous);
  }

  /// Writes a pending change at once, for a sheet that is closing.
  Future<void> flush() {
    final timer = _saveTimer;
    if (timer == null) {
      return _saving;
    }
    timer.cancel();
    _saveTimer = null;
    return _save();
  }

  Future<void> _save() {
    final snapshot = json.encode(state.toJson());
    _saving = _saving
        .then((_) => preferences.saveHomeSetting(snapshot))
        .catchError((_) {});
    return _saving;
  }

  Future<void> _deleteQuietly(String path) async {
    try {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // A cover already gone is the state this wanted.
    }
  }
}

bool _isWideRune(int rune) {
  return (rune >= 0x1100 && rune <= 0x115F) ||
      (rune >= 0x2E80 && rune <= 0x303E) ||
      (rune >= 0x3041 && rune <= 0x33FF) ||
      (rune >= 0x3400 && rune <= 0x4DBF) ||
      (rune >= 0x4E00 && rune <= 0x9FFF) ||
      (rune >= 0xA000 && rune <= 0xA4CF) ||
      (rune >= 0xAC00 && rune <= 0xD7A3) ||
      (rune >= 0xF900 && rune <= 0xFAFF) ||
      (rune >= 0xFE30 && rune <= 0xFE4F) ||
      (rune >= 0xFF00 && rune <= 0xFF60) ||
      (rune >= 0xFFE0 && rune <= 0xFFE6) ||
      (rune >= 0x1F300 && rune <= 0x1FAFF) ||
      (rune >= 0x20000 && rune <= 0x3FFFD);
}

/// How many half-width columns [text] takes on one line.
int displayWidthOf(String text) {
  var width = 0;
  for (final rune in text.runes) {
    width += _isWideRune(rune) ? 2 : 1;
  }
  return width;
}

/// The longest prefix of [text] that fits in [maxWidth] half-width columns.
String clipToDisplayWidth(String text, int maxWidth) {
  if (displayWidthOf(text) <= maxWidth) {
    return text;
  }
  final buffer = StringBuffer();
  var width = 0;
  for (final rune in text.runes) {
    final runeWidth = _isWideRune(rune) ? 2 : 1;
    if (width + runeWidth > maxWidth) {
      break;
    }
    buffer.writeCharCode(rune);
    width += runeWidth;
  }
  return buffer.toString();
}

/// Stops a field at [maxWidth] half-width columns, so a quote never grows
/// past the one line the card shows.
class DisplayWidthLimitingTextInputFormatter extends TextInputFormatter {
  const DisplayWidthLimitingTextInputFormatter(this.maxWidth);

  final int maxWidth;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (displayWidthOf(text) <= maxWidth) {
      return newValue;
    }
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
