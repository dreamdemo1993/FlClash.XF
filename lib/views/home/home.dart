import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:fl_clash/views/dashboard/widgets/current_outbound_toggle.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_setting.dart';
import 'home_sheet.dart';
import 'home_spec.dart';

const _defaultCoverAsset = 'assets/images/home_default.jpg';
const _cardAspectRatio = HomeCardSpec.aspectRatio;
const _cardRadius = HomeCardSpec.radius;
const _cardMargin = 16.0;
const _maxCardWidth = HomeCardSpec.width;
const _cardTopGap = 8.0;
const _cardBottomGap = 12.0;

/// The dashboard's start button, at the size the home card gives it.
const _powerSize = 56.0;
const _powerSlot = 64.0;
const _powerInset = 14.0;

const _quoteInset = 20.0;
const _quoteBottom = 28.0;
const _quoteGap = 12.0;

class HomeView extends ConsumerStatefulWidget {
  const HomeView({super.key});

  @override
  ConsumerState<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends ConsumerState<HomeView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        recoverLostHomeCover(context, ref.read(homeSettingProvider.notifier)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final coverName = ref.watch(
      homeSettingProvider.select((setting) => setting.coverName),
    );
    return ColoredBox(
      color: colors.page,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final media = MediaQuery.of(context);
          final top = media.padding.top + _cardTopGap;
          final bottom = context.bottomInset + _cardBottomGap;
          final horizontal = math.max(
            _cardMargin,
            math.max(media.padding.left, media.padding.right),
          );
          final maxWidth = math.min(
            constraints.maxWidth - horizontal * 2,
            _maxCardWidth,
          );
          final maxHeight = constraints.maxHeight - top - bottom;
          if (maxWidth <= 0 || maxHeight <= 0) {
            return const SizedBox.shrink();
          }
          var width = maxWidth;
          var height = width / _cardAspectRatio;
          if (height > maxHeight) {
            height = maxHeight;
            width = height * _cardAspectRatio;
          }
          return Padding(
            padding: EdgeInsetsDirectional.only(top: top),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                height: height,
                child: _HomeCard(
                  width: width,
                  coverName: coverName,
                  onOpenSettings: () => showHomeSettingSheet(context),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.width,
    required this.coverName,
    required this.onOpenSettings,
  });

  final double width;
  final String coverName;
  final VoidCallback onOpenSettings;

  void _openSettings() {
    HapticFeedback.lightImpact();
    onOpenSettings();
  }

  @override
  Widget build(BuildContext context) {
    final colors = DashboardColors.of(context);
    final shape = AppShape.all(_cardRadius);
    final quoteWidth = math.max(
      0.0,
      width - _quoteInset - _powerSlot - _powerInset - _quoteGap,
    );
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.card,
        shape: shape,
        shadows: DashboardShadows.e1(context),
      ),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label: context.appLocalizations.homeCover,
              onLongPress: _openSettings,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onLongPress: _openSettings,
                onSecondaryTap: onOpenSettings,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _HomeCover(name: coverName),
                    IgnorePointer(child: _CardFade(color: colors.card)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: _quoteInset,
              bottom: _quoteBottom,
              width: quoteWidth,
              child: const IgnorePointer(child: _HomeWords()),
            ),
            Positioned(
              right: _powerInset,
              bottom: _powerInset,
              child: SizedBox.square(
                dimension: _powerSlot,
                child: const Center(child: _HomePower()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeWords extends ConsumerWidget {
  const _HomeWords();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (quote, author) = ref.watch(
      homeSettingProvider.select(
        (setting) => (setting.quote.trim(), setting.author.trim()),
      ),
    );
    if (quote.isEmpty && author.isEmpty) return const SizedBox.shrink();
    return _QuoteBlock(quote: quote, author: author);
  }
}

class _HomePower extends ConsumerWidget {
  const _HomePower();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final running = ref.watch(isStartProvider);
    final suspended = running && ref.watch(servicePausedProvider);
    final animate =
        ref.watch(
          androidServiceViewProvider.select((state) => state.animation),
        ) ??
        running;
    return BloomStartToggle(
      size: _powerSize,
      running: animate,
      suspended: suspended,
    );
  }
}

class _HomeCover extends ConsumerWidget {
  const _HomeCover({required this.name});

  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (name.isNotEmpty) {
      final dir = ref.watch(homeDataDirectoryProvider).asData?.value;
      if (dir != null) {
        return Image.file(
          File(homeCoverPath(dir, name)),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, _, _) => const _DefaultCover(),
        );
      }
    }
    return const _DefaultCover();
  }
}

class _DefaultCover extends StatelessWidget {
  const _DefaultCover();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      _defaultCoverAsset,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// Fades the foot of the cover into the card, so the words and the button
/// read on any image.
class _CardFade extends StatelessWidget {
  const _CardFade({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.55, 0.72, 0.89, 1.0],
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.26),
            color.withValues(alpha: 0.84),
            color,
          ],
        ),
      ),
    );
  }
}

class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.quote, required this.author});

  final String quote;
  final String author;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (quote.isNotEmpty)
          Text(
            quote,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              height: 1.4,
              letterSpacing: 0.065,
              color: colorScheme.onSurface,
            ),
          ),
        if (author.isNotEmpty) ...[
          if (quote.isNotEmpty) const SizedBox(height: 5),
          Text(
            '— $author',
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              height: 1.3,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
