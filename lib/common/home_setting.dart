import 'dart:convert';
import 'dart:io';

import 'package:characters/characters.dart';
import 'package:path/path.dart' as p;

const homeQuoteMaxWidth = 36;
const homeAuthorMaxWidth = 16;
const homeSettingEntry = 'home/setting.json';
const homeCoversEntry = 'home/covers';
const homeSettingVersion = 1;

String homeSettingFilePath(String homeDirPath) =>
    p.join(homeDirPath, 'home', 'setting.json');

String homeCoversDirPath(String homeDirPath) =>
    p.join(homeDirPath, 'home', 'covers');

String homeCoverPath(String homeDirPath, String name) =>
    p.join(homeCoversDirPath(homeDirPath), name);

String homeCoverEntry(String name) => p.posix.join(homeCoversEntry, name);

final _coverName = RegExp(
  r'^home_cover_[A-Za-z0-9_-]+\.(?:jpg|jpeg|png|webp)$',
  caseSensitive: false,
);

bool isHomeCoverName(String name) =>
    name.length <= 128 &&
    p.basename(name) == name &&
    !name.contains('..') &&
    _coverName.hasMatch(name);

String? homeCoverNameFromLegacyPath(String path) {
  if (path.isEmpty) return null;
  final name = p.basename(path);
  return isHomeCoverName(name) ? name : null;
}

/// What the home tab draws: the cover it shows and the words beside its
/// start button. [coverName] is a file name under [homeCoversDirPath], never
/// an absolute path, so a backup can be restored on another device.
class HomeSetting {
  const HomeSetting({
    this.quote = '',
    this.author = '',
    this.coverName = '',
  });

  final String quote;
  final String author;
  final String coverName;

  HomeSetting copyWith({String? quote, String? author, String? coverName}) {
    return HomeSetting(
      quote: quote ?? this.quote,
      author: author ?? this.author,
      coverName: coverName ?? this.coverName,
    );
  }

  Map<String, Object?> toJson() => {
    'version': homeSettingVersion,
    'quote': quote,
    'author': author,
    'coverName': coverName,
  };

  factory HomeSetting.fromJson(Map<String, Object?> json) {
    final quote = json['quote'];
    final author = json['author'];
    final coverName = json['coverName'];
    if ((quote != null && quote is! String) ||
        (author != null && author is! String) ||
        (coverName != null && coverName is! String)) {
      throw const FormatException('Invalid home setting');
    }
    var name = coverName is String && isHomeCoverName(coverName)
        ? coverName
        : '';
    if (name.isEmpty && json['coverPath'] is String) {
      name = homeCoverNameFromLegacyPath(json['coverPath'] as String) ?? '';
    }
    return HomeSetting(
      quote: quote as String? ?? '',
      author: author as String? ?? '',
      coverName: name,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HomeSetting &&
      other.quote == quote &&
      other.author == author &&
      other.coverName == coverName;

  @override
  int get hashCode => Object.hash(quote, author, coverName);
}

/// Null means that no custom setting was saved. A damaged file throws: its
/// owner must not mistake it for an empty setting and delete the cover.
Future<HomeSetting?> readHomeSettingFile(String homeDirPath) async {
  final file = File(homeSettingFilePath(homeDirPath));
  if (!await file.exists()) return null;
  final decoded = json.decode(await file.readAsString());
  if (decoded is! Map) {
    throw const FormatException('Invalid home setting');
  }
  final setting = HomeSetting.fromJson(Map<String, Object?>.from(decoded));
  final version = decoded['version'];
  if (version != null && version != homeSettingVersion) {
    throw const FormatException('Unsupported home setting version');
  }
  return setting;
}

Future<void> writeHomeSettingFile(
  String homeDirPath,
  HomeSetting setting,
) async {
  final target = File(homeSettingFilePath(homeDirPath));
  await target.parent.create(recursive: true);
  final temporary = File('${target.path}.tmp');
  try {
    await temporary.writeAsString(json.encode(setting.toJson()), flush: true);
    if (Platform.isWindows && await target.exists()) {
      final backup = File('${target.path}.old');
      if (await backup.exists()) await backup.delete();
      await target.rename(backup.path);
      try {
        await temporary.rename(target.path);
        await backup.delete();
      } catch (_) {
        if (await target.exists()) await target.delete();
        if (await backup.exists()) await backup.rename(target.path);
        rethrow;
      }
    } else {
      await temporary.rename(target.path);
    }
  } catch (_) {
    try {
      if (await temporary.exists()) await temporary.delete();
    } catch (_) {}
    rethrow;
  }
}

Future<List<String>> homeBackupEntries(String homeDirPath) async {
  try {
    final setting = await readHomeSettingFile(homeDirPath);
    if (setting == null) return const [];
    return [
      homeSettingEntry,
      if (setting.coverName.isNotEmpty)
        homeCoverEntry(setting.coverName),
    ];
  } catch (_) {
    return const [];
  }
}

bool _isZeroWidthRune(int rune) {
  return (rune >= 0x0300 && rune <= 0x036F) ||
      (rune >= 0x1AB0 && rune <= 0x1AFF) ||
      (rune >= 0x1DC0 && rune <= 0x1DFF) ||
      (rune >= 0x20D0 && rune <= 0x20FF) ||
      (rune >= 0xFE00 && rune <= 0xFE0F) ||
      (rune >= 0xFE20 && rune <= 0xFE2F) ||
      rune == 0x200D ||
      (rune >= 0x1F3FB && rune <= 0x1F3FF) ||
      (rune >= 0xE0020 && rune <= 0xE007F) ||
      (rune >= 0xE0100 && rune <= 0xE01EF);
}

bool _isWideRune(int rune) {
  return (rune >= 0x1100 && rune <= 0x115F) ||
      (rune >= 0x231A && rune <= 0x231B) ||
      (rune >= 0x23E9 && rune <= 0x23EC) ||
      rune == 0x23F0 ||
      rune == 0x23F3 ||
      (rune >= 0x25FD && rune <= 0x25FE) ||
      (rune >= 0x2614 && rune <= 0x2615) ||
      (rune >= 0x2648 && rune <= 0x2653) ||
      rune == 0x267F ||
      rune == 0x2693 ||
      rune == 0x26A1 ||
      (rune >= 0x26AA && rune <= 0x26AB) ||
      (rune >= 0x26BD && rune <= 0x26BE) ||
      (rune >= 0x26C4 && rune <= 0x26C5) ||
      rune == 0x26CE ||
      rune == 0x26D4 ||
      rune == 0x26EA ||
      (rune >= 0x26F2 && rune <= 0x26F3) ||
      rune == 0x26F5 ||
      rune == 0x26FA ||
      rune == 0x26FD ||
      rune == 0x2705 ||
      (rune >= 0x270A && rune <= 0x270B) ||
      rune == 0x2728 ||
      rune == 0x274C ||
      rune == 0x274E ||
      (rune >= 0x2753 && rune <= 0x2755) ||
      rune == 0x2757 ||
      (rune >= 0x2795 && rune <= 0x2797) ||
      rune == 0x27B0 ||
      rune == 0x27BF ||
      (rune >= 0x2B1B && rune <= 0x2B1C) ||
      rune == 0x2B50 ||
      rune == 0x2B55 ||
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
      (rune >= 0x1F1E6 && rune <= 0x1F1FF) ||
      (rune >= 0x1F300 && rune <= 0x1FAFF) ||
      (rune >= 0x20000 && rune <= 0x3FFFD);
}

int _characterWidth(String character) {
  var width = 0;
  for (final rune in character.runes) {
    if (_isZeroWidthRune(rune)) continue;
    width = _isWideRune(rune) ? 2 : 1;
    break;
  }
  if (character.contains('\uFE0F') || character.contains('\u20E3')) {
    width = 2;
  }
  return width;
}

/// How many half-width columns [text] takes on one line. Width is measured
/// per grapheme cluster, so an emoji made of several code points stays whole.
int displayWidthOf(String text) {
  var width = 0;
  for (final character in text.characters) {
    width += _characterWidth(character);
  }
  return width;
}

/// The longest prefix of [text] that fits in [maxWidth] half-width columns
/// without splitting a grapheme cluster.
String clipToDisplayWidth(String text, int maxWidth) {
  if (displayWidthOf(text) <= maxWidth) return text;
  final buffer = StringBuffer();
  var width = 0;
  for (final character in text.characters) {
    final next = _characterWidth(character);
    if (width + next > maxWidth) break;
    buffer.write(character);
    width += next;
  }
  return buffer.toString();
}
