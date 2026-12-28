import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/views/dashboard/style.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;

import 'home_spec.dart';

const homeCropAspectRatio = HomeCardSpec.aspectRatio;
const homeCropFrameRadius = HomeCardSpec.radius;
const homeCropOutputWidth = HomeCardSpec.outputWidth;
const homeCropOutputHeight = HomeCardSpec.outputHeight;
const homeCropMaxZoom = HomeCardSpec.maxZoom;
const _cropFramePadding = 16.0;
const _cropJpegQuality = 88;
const _cropPageColor = Color(0xFF0B0B0D);
const _cropTextColor = Color(0xFFFFFFFF);
const _cropMutedColor = Color(0xB3FFFFFF);
const _cropDisabledColor = Color(0x66FFFFFF);
const _cropScrimColor = Color(0xB8000000);
const _cropBorderColor = Color(0xE6FFFFFF);

@immutable
class HomeCropTransform {
  const HomeCropTransform({required this.zoom, required this.offset});

  final double zoom;
  final Offset offset;

  @override
  bool operator ==(Object other) {
    return other is HomeCropTransform &&
        other.zoom == zoom &&
        other.offset == offset;
  }

  @override
  int get hashCode => Object.hash(zoom, offset);
}

double homeCropBaseScale({
  required double viewWidth,
  required double viewHeight,
  required double srcWidth,
  required double srcHeight,
}) {
  return math.max(viewWidth / srcWidth, viewHeight / srcHeight);
}

Offset clampHomeCropOffset({
  required Offset offset,
  required double zoom,
  required double viewWidth,
  required double viewHeight,
  required double srcWidth,
  required double srcHeight,
}) {
  final base = homeCropBaseScale(
    viewWidth: viewWidth,
    viewHeight: viewHeight,
    srcWidth: srcWidth,
    srcHeight: srcHeight,
  );
  final maxX = math.max(0.0, (srcWidth * base * zoom - viewWidth) / 2);
  final maxY = math.max(0.0, (srcHeight * base * zoom - viewHeight) / 2);
  return Offset(
    offset.dx.clamp(-maxX, maxX).toDouble(),
    offset.dy.clamp(-maxY, maxY).toDouble(),
  );
}

HomeCropTransform zoomHomeCrop({
  required HomeCropTransform start,
  required Offset startFocal,
  required Offset focal,
  required double scale,
  required double viewWidth,
  required double viewHeight,
  required double srcWidth,
  required double srcHeight,
}) {
  final zoom = (start.zoom * scale).clamp(1.0, homeCropMaxZoom).toDouble();
  final ratio = zoom / start.zoom;
  final offset = focal - (startFocal - start.offset) * ratio;
  return HomeCropTransform(
    zoom: zoom,
    offset: clampHomeCropOffset(
      offset: offset,
      zoom: zoom,
      viewWidth: viewWidth,
      viewHeight: viewHeight,
      srcWidth: srcWidth,
      srcHeight: srcHeight,
    ),
  );
}

/// Keeps the same part of the photo centred when rotation or split screen
/// changes the frame size.
HomeCropTransform fitHomeCropTransform({
  required HomeCropTransform transform,
  required Size oldFrame,
  required Size newFrame,
  required double srcWidth,
  required double srcHeight,
}) {
  if (oldFrame.isEmpty || newFrame.isEmpty || oldFrame == newFrame) {
    return transform;
  }
  final oldScale =
      homeCropBaseScale(
        viewWidth: oldFrame.width,
        viewHeight: oldFrame.height,
        srcWidth: srcWidth,
        srcHeight: srcHeight,
      ) *
      transform.zoom;
  final newScale =
      homeCropBaseScale(
        viewWidth: newFrame.width,
        viewHeight: newFrame.height,
        srcWidth: srcWidth,
        srcHeight: srcHeight,
      ) *
      transform.zoom;
  final sourceCenter = Offset(
    srcWidth / 2 - transform.offset.dx / oldScale,
    srcHeight / 2 - transform.offset.dy / oldScale,
  );
  final offset = Offset(
    (srcWidth / 2 - sourceCenter.dx) * newScale,
    (srcHeight / 2 - sourceCenter.dy) * newScale,
  );
  return HomeCropTransform(
    zoom: transform.zoom,
    offset: clampHomeCropOffset(
      offset: offset,
      zoom: transform.zoom,
      viewWidth: newFrame.width,
      viewHeight: newFrame.height,
      srcWidth: srcWidth,
      srcHeight: srcHeight,
    ),
  );
}

Rect homeCropSourceRect({
  required Offset offset,
  required double zoom,
  required double viewWidth,
  required double viewHeight,
  required double srcWidth,
  required double srcHeight,
}) {
  final base = homeCropBaseScale(
    viewWidth: viewWidth,
    viewHeight: viewHeight,
    srcWidth: srcWidth,
    srcHeight: srcHeight,
  );
  final scale = base * zoom;
  final width = viewWidth / scale;
  final height = viewHeight / scale;
  final centerX = srcWidth / 2 - offset.dx / scale;
  final centerY = srcHeight / 2 - offset.dy / scale;
  return Rect.fromLTWH(
    centerX - width / 2,
    centerY - height / 2,
    width,
    height,
  );
}

Rect homeCropFrameRect(Size available) {
  final maxWidth = math.max(0.0, available.width - _cropFramePadding * 2);
  final maxHeight = math.max(0.0, available.height - _cropFramePadding * 2);
  var width = maxWidth;
  var height = width / homeCropAspectRatio;
  if (height > maxHeight) {
    height = maxHeight;
    width = height * homeCropAspectRatio;
  }
  return Rect.fromCenter(
    center: Offset(available.width / 2, available.height / 2),
    width: width,
    height: height,
  );
}

Future<Size> readHomeCropImageSize(String path) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      return Size(descriptor.width.toDouble(), descriptor.height.toDouble());
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Future<ui.Image> decodeHomeCropFile(
  String path, {
  int? maxSide,
  int? targetWidth,
  int? targetHeight,
}) async {
  final buffer = await ui.ImmutableBuffer.fromFilePath(path);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      final ui.Codec codec;
      if (targetWidth != null || targetHeight != null) {
        codec = await descriptor.instantiateCodec(
          targetWidth: targetWidth,
          targetHeight: targetHeight,
        );
      } else if (maxSide != null &&
          math.max(descriptor.width, descriptor.height) > maxSide) {
        final longest = math.max(descriptor.width, descriptor.height);
        final scale = maxSide / longest;
        codec = await descriptor.instantiateCodec(
          targetWidth: descriptor.width >= descriptor.height
              ? math.max(1, (descriptor.width * scale).round())
              : null,
          targetHeight: descriptor.height > descriptor.width
              ? math.max(1, (descriptor.height * scale).round())
              : null,
        );
      } else {
        codec = await descriptor.instantiateCodec();
      }
      try {
        final frame = await codec.getNextFrame();
        return frame.image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

Rect homeCropNormalizedSource(Rect source, Size preview) {
  return Rect.fromLTRB(
    (source.left / preview.width).clamp(0.0, 1.0).toDouble(),
    (source.top / preview.height).clamp(0.0, 1.0).toDouble(),
    (source.right / preview.width).clamp(0.0, 1.0).toDouble(),
    (source.bottom / preview.height).clamp(0.0, 1.0).toDouble(),
  );
}

/// Chooses an export decode that is large enough to fill the output inside the
/// selected region, no larger than the original, and bounded by a pixel budget.
({int width, int height}) homeCropExportDecodeSize({
  required double srcWidth,
  required double srcHeight,
  required Rect normalizedSource,
  int outputWidth = HomeCardSpec.outputWidth,
  int outputHeight = HomeCardSpec.outputHeight,
  int maxPixels = HomeCardSpec.exportMaxPixels,
}) {
  final regionWidth = math.max(1.0, normalizedSource.width * srcWidth);
  final regionHeight = math.max(1.0, normalizedSource.height * srcHeight);
  final needed = math.max(
    outputWidth / regionWidth,
    outputHeight / regionHeight,
  );
  final previewScale = math.min(
    1.0,
    HomeCardSpec.previewMaxSide / math.max(srcWidth, srcHeight),
  );
  final budget = math.sqrt(maxPixels / (srcWidth * srcHeight));
  final scale = math.min(
    1.0,
    math.min(math.max(needed, previewScale), budget),
  );
  var width = math.max(
    1,
    math.min(srcWidth.round(), (srcWidth * scale).round()),
  );
  var height = math.max(
    1,
    math.min(srcHeight.round(), (srcHeight * scale).round()),
  );
  if (width * height > maxPixels) {
    final shrink = math.sqrt(maxPixels / (width * height));
    width = math.max(1, (width * shrink).floor());
    height = math.max(1, (height * shrink).floor());
  }
  return (width: width, height: height);
}

Rect homeCropExportSource(Rect normalizedSource, Size decoded) {
  return Rect.fromLTRB(
    (normalizedSource.left * decoded.width)
        .clamp(0.0, decoded.width)
        .toDouble(),
    (normalizedSource.top * decoded.height)
        .clamp(0.0, decoded.height)
        .toDouble(),
    (normalizedSource.right * decoded.width)
        .clamp(0.0, decoded.width)
        .toDouble(),
    (normalizedSource.bottom * decoded.height)
        .clamp(0.0, decoded.height)
        .toDouble(),
  );
}

Future<Uint8List> renderHomeCropRgba({
  required ui.Image image,
  required Rect source,
  required Color background,
  required int width,
  required int height,
}) async {
  final recorder = ui.PictureRecorder();
  final bounds = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  final canvas = Canvas(recorder, bounds);
  canvas.drawRect(bounds, Paint()..color = background);
  canvas.drawImageRect(
    image,
    source,
    bounds,
    Paint()
      ..filterQuality = FilterQuality.high
      ..isAntiAlias = true,
  );
  final picture = recorder.endRecording();
  final ui.Image rendered;
  try {
    rendered = await picture.toImage(width, height);
  } finally {
    picture.dispose();
  }
  try {
    final data = await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
    if (data == null) {
      throw StateError('Could not read the cropped image');
    }
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } finally {
    rendered.dispose();
  }
}

Future<Uint8List> encodeHomeCropJpeg(
  Uint8List rgba,
  int width,
  int height,
) {
  return Isolate.run(() {
    final image = img.Image.fromBytes(
      width: width,
      height: height,
      bytes: rgba.buffer,
      bytesOffset: rgba.offsetInBytes,
      numChannels: 4,
      order: img.ChannelOrder.rgba,
    );
    return img.encodeJpg(image, quality: _cropJpegQuality);
  });
}

class HomeCropPage extends StatefulWidget {
  const HomeCropPage({super.key, required this.path});

  final String path;

  @override
  State<HomeCropPage> createState() => _HomeCropPageState();
}

class _HomeCropPageState extends State<HomeCropPage> {
  ui.Image? _image;
  var _failed = false;
  var _busy = false;
  var _zoom = 1.0;
  var _offset = Offset.zero;
  var _startZoom = 1.0;
  var _startOffset = Offset.zero;
  var _startFocal = Offset.zero;
  var _frame = Rect.zero;
  Size? _originalSize;

  @override
  void initState() {
    super.initState();
    unawaited(_decode());
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _decode() async {
    try {
      final originalSize = await readHomeCropImageSize(widget.path);
      final image = await decodeHomeCropFile(
        widget.path,
        maxSide: HomeCardSpec.previewMaxSide,
      );
      if (!mounted) {
        image.dispose();
        return;
      }
      setState(() {
        _originalSize = originalSize;
        _image = image;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  void _onScaleStart(ScaleStartDetails details, Rect frame) {
    _startZoom = _zoom;
    _startOffset = _offset;
    _startFocal = details.localFocalPoint - frame.center;
  }

  void _onScaleUpdate(ScaleUpdateDetails details, Rect frame, ui.Image image) {
    final next = zoomHomeCrop(
      start: HomeCropTransform(zoom: _startZoom, offset: _startOffset),
      startFocal: _startFocal,
      focal: details.localFocalPoint - frame.center,
      scale: details.scale,
      viewWidth: frame.width,
      viewHeight: frame.height,
      srcWidth: image.width.toDouble(),
      srcHeight: image.height.toDouble(),
    );
    if (next.zoom == _zoom && next.offset == _offset) {
      return;
    }
    setState(() {
      _zoom = next.zoom;
      _offset = next.offset;
    });
  }

  void _reset() {
    if (_zoom == 1.0 && _offset == Offset.zero) {
      return;
    }
    setState(() {
      _zoom = 1.0;
      _offset = Offset.zero;
    });
  }

  Future<void> _done() async {
    final image = _image;
    final originalSize = _originalSize;
    final frame = _frame;
    if (image == null || originalSize == null || frame.isEmpty || _busy) {
      return;
    }
    final background = DashboardColors.of(context).card;
    setState(() => _busy = true);
    try {
      final source = homeCropSourceRect(
        offset: _offset,
        zoom: _zoom,
        viewWidth: frame.width,
        viewHeight: frame.height,
        srcWidth: image.width.toDouble(),
        srcHeight: image.height.toDouble(),
      );
      final normalized = homeCropNormalizedSource(
        source,
        Size(image.width.toDouble(), image.height.toDouble()),
      );
      final target = homeCropExportDecodeSize(
        srcWidth: originalSize.width,
        srcHeight: originalSize.height,
        normalizedSource: normalized,
      );
      final original = await decodeHomeCropFile(
        widget.path,
        targetWidth: target.width,
        targetHeight: target.height,
      );
      final Uint8List jpeg;
      try {
        final rgba = await renderHomeCropRgba(
          image: original,
          source: homeCropExportSource(
            normalized,
            Size(original.width.toDouble(), original.height.toDouble()),
          ),
          background: background,
          width: homeCropOutputWidth,
          height: homeCropOutputHeight,
        );
        jpeg = await encodeHomeCropJpeg(
          rgba,
          homeCropOutputWidth,
          homeCropOutputHeight,
        );
      } finally {
        original.dispose();
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop<Uint8List>(jpeg);
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() => _busy = false);
      dialogs.showAlert(
        message: TextSpan(text: currentAppLocalizations.homeImageFailed),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appLocalizations = context.appLocalizations;
    final image = _image;
    final atRest = _zoom == 1.0 && _offset == Offset.zero;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: PopScope(
        canPop: !_busy,
        child: ColoredBox(
          color: _cropPageColor,
          child: SafeArea(
            child: Column(
              children: [
                _CropTopBar(
                  title: appLocalizations.homeCropTitle,
                  cancelLabel: appLocalizations.cancel,
                  doneLabel: appLocalizations.done,
                  busy: _busy,
                  onCancel: _busy
                      ? null
                      : () => Navigator.of(context).maybePop(),
                  onDone: image == null || _failed || _busy ? null : _done,
                ),
                Expanded(
                  child: _buildStage(context, appLocalizations),
                ),
                _CropBottomBar(
                  hint: appLocalizations.homeCropHint,
                  resetLabel: appLocalizations.reset,
                  onReset: image == null || _failed || _busy || atRest
                      ? null
                      : _reset,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStage(
    BuildContext context,
    AppLocalizations appLocalizations,
  ) {
    final image = _image;
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            appLocalizations.homeImageFailed,
            textAlign: TextAlign.center,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: _cropTextColor),
          ),
        ),
      );
    }
    if (image == null) {
      return const Center(child: ActivityIndicator(size: 24));
    }
    final background = DashboardColors.of(context).card;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final frame = homeCropFrameRect(size);
        if (_frame != frame) {
          final oldFrame = _frame;
          _frame = frame;
          if (!oldFrame.isEmpty && !_busy) {
            final fitted = fitHomeCropTransform(
              transform: HomeCropTransform(zoom: _zoom, offset: _offset),
              oldFrame: oldFrame.size,
              newFrame: frame.size,
              srcWidth: image.width.toDouble(),
              srcHeight: image.height.toDouble(),
            );
            _zoom = fitted.zoom;
            _offset = fitted.offset;
          }
        }
        return SizedBox(
          width: size.width,
          height: size.height,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _busy
                ? null
                : (details) => _onScaleStart(details, frame),
            onScaleUpdate: _busy
                ? null
                : (details) => _onScaleUpdate(details, frame, image),
            child: CustomPaint(
              painter: _CropPainter(
                image: image,
                zoom: _zoom,
                offset: _offset,
                frame: frame,
                background: background,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CropPainter extends CustomPainter {
  const _CropPainter({
    required this.image,
    required this.zoom,
    required this.offset,
    required this.frame,
    required this.background,
  });

  final ui.Image image;
  final double zoom;
  final Offset offset;
  final Rect frame;
  final Color background;

  @override
  void paint(Canvas canvas, Size size) {
    // Zoomed images are larger than the stage. Clip to the stage so they
    // cannot paint over the top bar and bottom controls.
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final srcWidth = image.width.toDouble();
    final srcHeight = image.height.toDouble();
    final base = homeCropBaseScale(
      viewWidth: frame.width,
      viewHeight: frame.height,
      srcWidth: srcWidth,
      srcHeight: srcHeight,
    );
    final scale = base * zoom;
    final framePath = AppShape.all(homeCropFrameRadius).getOuterPath(frame);
    canvas.save();
    canvas.clipPath(framePath);
    canvas.drawRect(frame, Paint()..color = background);
    canvas.restore();
    final destination = Rect.fromCenter(
      center: frame.center + offset,
      width: srcWidth * scale,
      height: srcHeight * scale,
    );
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, srcWidth, srcHeight),
      destination,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..isAntiAlias = true,
    );
    final scrimPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addPath(framePath, Offset.zero);
    canvas.drawPath(scrimPath, Paint()..color = _cropScrimColor);
    canvas.drawPath(
      framePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _cropBorderColor
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CropPainter oldDelegate) {
    return oldDelegate.image != image ||
        oldDelegate.zoom != zoom ||
        oldDelegate.offset != offset ||
        oldDelegate.frame != frame ||
        oldDelegate.background != background;
  }
}

class _CropTopBar extends StatelessWidget {
  const _CropTopBar({
    required this.title,
    required this.cancelLabel,
    required this.doneLabel,
    required this.busy,
    required this.onCancel,
    required this.onDone,
  });

  final String title;
  final String cancelLabel;
  final String doneLabel;
  final bool busy;
  final VoidCallback? onCancel;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return SizedBox(
      height: 56,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 96),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyle.headline
                  .of(context, emphasized: true)
                  .copyWith(color: _cropTextColor),
            ),
          ),
          Positioned(
            left: 8,
            top: 0,
            bottom: 0,
            child: Center(
              child: PressSurface(
                fill: const Color(0x00000000),
                shape: AppShape.full,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                onPressed: onCancel,
                child: Text(
                  cancelLabel,
                  style: AppTextStyle.subheadline.of(context).copyWith(
                    color: onCancel == null
                        ? _cropDisabledColor
                        : _cropTextColor,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            top: 0,
            bottom: 0,
            child: Center(
              child: PressSurface(
                fill: onDone == null
                    ? colorScheme.primary.withValues(alpha: 0.4)
                    : colorScheme.primary,
                shape: AppShape.full,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                onPressed: onDone,
                child: busy
                    ? ActivityIndicator(size: 16, color: colorScheme.onPrimary)
                    : Text(
                        doneLabel,
                        style: AppTextStyle.subheadline
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onPrimary),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CropBottomBar extends StatelessWidget {
  const _CropBottomBar({
    required this.hint,
    required this.resetLabel,
    required this.onReset,
  });

  final String hint;
  final String resetLabel;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            hint,
            textAlign: TextAlign.center,
            style: AppTextStyle.caption1
                .of(context)
                .copyWith(color: _cropMutedColor),
          ),
          const SizedBox(height: 12),
          PressSurface(
            fill: const Color(0x1FFFFFFF),
            shape: AppShape.full,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
            onPressed: onReset,
            child: Text(
              resetLabel,
              style: AppTextStyle.subheadline.of(context).copyWith(
                color: onReset == null ? _cropDisabledColor : _cropTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
