import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'home_crop.dart';
import 'home_setting.dart';

const _sheetInset = 16.0;

/// Android can discard this process while the system gallery is in front.
/// Pick that result up on the next launch instead of dropping the selection.
Future<void> recoverLostHomeCover(
  BuildContext context,
  HomeSettingNotifier notifier,
) async {
  if (!Platform.isAndroid) return;
  try {
    final response = await ImagePicker().retrieveLostData();
    final files = response.files;
    if (files == null || files.isEmpty) return;
    if (!context.mounted) return;
    await _cropAndSaveCover(context, notifier, files.first);
  } catch (_) {
    // A missing or unreadable lost result is equivalent to cancelling a pick.
  }
}

Future<void> _cropAndSaveCover(
  BuildContext context,
  HomeSettingNotifier notifier,
  XFile picked,
) async {
  final appLocalizations = currentAppLocalizations;
  try {
    final cropped = await Navigator.of(context).push<Uint8List>(
      PageRouteBuilder<Uint8List>(
        fullscreenDialog: true,
        pageBuilder: (_, _, _) => HomeCropPage(path: picked.path),
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
    if (cropped == null || !context.mounted) return;
    final saved = await notifier.setCoverFromBytes(cropped);
    if (!saved) {
      dialogs.showAlert(message: TextSpan(text: appLocalizations.homeImageFailed));
    }
  } catch (_) {
    dialogs.showAlert(message: TextSpan(text: appLocalizations.homeImageFailed));
  }
}

/// Opens the home tab's settings: the cover, the quote and its author.
Future<void> showHomeSettingSheet(BuildContext context) {
  return showSheet<void>(
    context: context,
    props: SheetProps(
      backgroundColor: DashboardColors.of(context).page,
      sideMaxWidth: system.isDesktop ? 400 : null,
    ),
    builder: (_) => const HomeSettingSheet(),
  );
}

class HomeSettingSheet extends ConsumerStatefulWidget {
  const HomeSettingSheet({super.key});

  @override
  ConsumerState<HomeSettingSheet> createState() => _HomeSettingSheetState();
}

class _HomeSettingSheetState extends ConsumerState<HomeSettingSheet> {
  late final HomeSettingNotifier _notifier;
  late final TextEditingController _quoteController;
  late final TextEditingController _authorController;
  final _quoteFocus = FocusNode();
  final _authorFocus = FocusNode();
  var _picking = false;

  @override
  void initState() {
    super.initState();
    _notifier = ref.read(homeSettingProvider.notifier);
    final setting = ref.read(homeSettingProvider);
    _quoteController = TextEditingController(text: setting.quote);
    _authorController = TextEditingController(text: setting.author);
    _quoteFocus.addListener(_handleFocusChanged);
    _authorFocus.addListener(_handleFocusChanged);
    ref.listenManual(homeSettingProvider, (_, next) {
      _syncController(_quoteController, next.quote);
      _syncController(_authorController, next.author);
    });
  }

  void _syncController(TextEditingController controller, String text) {
    if (!mounted ||
        controller.text == text ||
        controller.value.composing.isValid) {
      return;
    }
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _handleFocusChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    unawaited(_notifier.flush());
    _quoteController.dispose();
    _authorController.dispose();
    _quoteFocus.dispose();
    _authorFocus.dispose();
    super.dispose();
  }

  Future<void> _pickCover() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null || !mounted) return;
      await _cropAndSaveCover(context, _notifier, picked);
    } catch (_) {
      if (mounted) _showPickFailed(currentAppLocalizations);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _showPickFailed(AppLocalizations appLocalizations) {
    dialogs.showAlert(message: TextSpan(text: appLocalizations.homeImageFailed));
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final colors = DashboardColors.of(context);
    final colorScheme = context.colorScheme;
    ref.listen<int>(homeSettingSaveFailureProvider, (previous, next) {
      if (previous == next) return;
      final appLocalizations = currentAppLocalizations;
      unawaited(
        dialogs.showAlert(
          message: TextSpan(text: appLocalizations.homeSaveFailed),
        ),
      );
    });
    final ready = ref.watch(homeSettingReadyProvider);
    if (!ready) {
      return Scaffold(
        backgroundColor: colors.page,
        title: appLocalizations.homeSettings,
        body: const Center(child: ActivityIndicator(size: 24)),
      );
    }
    final setting = ref.watch(homeSettingProvider);
    final hasCustomCover = setting.coverName.isNotEmpty;
    return Scaffold(
      backgroundColor: colors.page,
      title: appLocalizations.homeSettings,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          _sheetInset,
          context.contentTopPadding,
          _sheetInset,
          _sheetInset + context.bottomInset,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              appLocalizations.homeSettingsSubtitle,
              style: AppTextStyle.footnote
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 20),
            _SectionLabel(appLocalizations.homeCover),
            const SizedBox(height: 8),
            _SheetRow(
              glyph: AppGlyphs.photo,
              title: appLocalizations.homePickImage,
              subtitle: appLocalizations.homePickImageDesc,
              onPressed: _picking ? null : _pickCover,
            ),
            const SizedBox(height: 8),
            _SheetRow(
              glyph: AppGlyphs.reset,
              title: appLocalizations.homeRestoreDefault,
              subtitle: hasCustomCover
                  ? appLocalizations.homeUsingCustomImage
                  : appLocalizations.homeRestoreDefaultDesc,
              onPressed: hasCustomCover
                  ? () => unawaited(_notifier.restoreDefaultCover())
                  : null,
            ),
            const SizedBox(height: 22),
            _SectionLabel(
              appLocalizations.homeQuote,
              trailing: appLocalizations.homeQuoteHint,
            ),
            const SizedBox(height: 8),
            _InputField(
              controller: _quoteController,
              focusNode: _quoteFocus,
              hintText: appLocalizations.homeQuotePlaceholder,
              maxWidth: homeQuoteMaxWidth,
              onChanged: (value) {
                _notifier.setQuote(value);
              },
            ),
            const SizedBox(height: 18),
            _SectionLabel(
              appLocalizations.homeAuthor,
              trailing: appLocalizations.homeAuthorHint,
            ),
            const SizedBox(height: 8),
            _InputField(
              controller: _authorController,
              focusNode: _authorFocus,
              hintText: appLocalizations.homeAuthorPlaceholder,
              maxWidth: homeAuthorMaxWidth,
              onChanged: (value) {
                _notifier.setAuthor(value);
              },
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: GlyphIcon(
                    AppGlyphs.info,
                    size: 14,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    appLocalizations.homeTextNote,
                    style: AppTextStyle.caption2
                        .of(context)
                        .copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.6,
                        ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label, {this.trailing});

  final String label;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final trailing = this.trailing;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          label,
          style: AppTextStyle.subheadline
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.onSurface),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ],
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({
    required this.glyph,
    required this.title,
    required this.subtitle,
    this.onPressed,
  });

  final Glyph glyph;
  final String title;
  final String subtitle;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final colorScheme = context.colorScheme;
    final enabled = onPressed != null;
    return PressSurface(
      fill: colors.card,
      shape: AppShape.all(DashboardCorner.block),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      onPressed: onPressed,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: ShapeDecoration(
              color: colors.tone,
              shape: AppShape.all(DashboardCorner.badge),
            ),
            child: Center(
              child: GlyphIcon(
                glyph,
                size: 20,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(
                        color: enabled
                            ? colorScheme.onSurface
                            : colorScheme.onSurface.withValues(alpha: 0.45),
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: DashboardText.label(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 16,
            color: colorScheme.onSurfaceVariant.withValues(
              alpha: enabled ? 1 : 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.maxWidth,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final int maxWidth;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final colorScheme = context.colorScheme;
    final focused = focusNode.hasFocus;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: focusNode.requestFocus,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: ShapeDecoration(
          color: colors.card,
          shape: AppShape.all(DashboardCorner.tab).copyWith(
            side: focused
                ? BorderSide(color: colorScheme.primary, width: 1.5)
                : BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                maxLines: 1,
                style: AppTextStyle.callout
                    .of(context)
                    .copyWith(color: colorScheme.onSurface),
                cursorColor: colorScheme.primary,
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'[\r\n]')),
                  DisplayWidthLimitingTextInputFormatter(maxWidth),
                ],
                decoration: InputDecoration.collapsed(hintText: hintText),
                onChanged: onChanged,
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) => Text(
                '${displayWidthOf(value.text)}/$maxWidth',
                style: AppTextStyle.caption1
                    .of(context)
                    .toTabular
                    .copyWith(
                      color: focused
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
