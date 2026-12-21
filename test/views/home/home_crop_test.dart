import 'package:fl_clash/views/home/home_crop.dart';
import 'package:fl_clash/views/home/home_spec.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

const _viewWidth = 358.0;
const _viewHeight = 656.0;
const _srcWidth = 4000.0;
const _srcHeight = 3000.0;

HomeCropTransform _zoomAbout(Offset focal, double scale) {
  return zoomHomeCrop(
    start: const HomeCropTransform(zoom: 1, offset: Offset.zero),
    startFocal: focal,
    focal: focal,
    scale: scale,
    viewWidth: _viewWidth,
    viewHeight: _viewHeight,
    srcWidth: _srcWidth,
    srcHeight: _srcHeight,
  );
}

Offset _sourceAt(HomeCropTransform transform, Offset viewPoint) {
  final base = homeCropBaseScale(
    viewWidth: _viewWidth,
    viewHeight: _viewHeight,
    srcWidth: _srcWidth,
    srcHeight: _srcHeight,
  );
  final scale = base * transform.zoom;
  return Offset(
    _srcWidth / 2 + (viewPoint.dx - transform.offset.dx) / scale,
    _srcHeight / 2 + (viewPoint.dy - transform.offset.dy) / scale,
  );
}

void main() {
  test('source rect covers the frame at rest', () {
    final rect = homeCropSourceRect(
      offset: Offset.zero,
      zoom: 1,
      viewWidth: _viewWidth,
      viewHeight: _viewHeight,
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    expect(rect.center.dx, closeTo(_srcWidth / 2, 1e-6));
    expect(rect.center.dy, closeTo(_srcHeight / 2, 1e-6));
    expect(rect.height, closeTo(_srcHeight, 1e-6));
    expect(rect.width, closeTo(_srcHeight * homeCropAspectRatio, 1e-6));
  });

  test('offset clamps so the image never leaves a gap', () {
    final offset = clampHomeCropOffset(
      offset: const Offset(9999, -9999),
      zoom: 1,
      viewWidth: _viewWidth,
      viewHeight: _viewHeight,
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    final rect = homeCropSourceRect(
      offset: offset,
      zoom: 1,
      viewWidth: _viewWidth,
      viewHeight: _viewHeight,
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    expect(rect.left, closeTo(0, 1e-6));
    expect(rect.top, closeTo(0, 1e-6));
    expect(rect.right, lessThanOrEqualTo(_srcWidth));
    expect(rect.bottom, closeTo(_srcHeight, 1e-6));
  });

  test('zoom keeps the source point under the fingers', () {
    const focal = Offset(60, -40);
    final next = _zoomAbout(focal, 2);
    expect(next.zoom, 2);
    expect(next.offset, const Offset(-60, 40));
    final before = _sourceAt(
      const HomeCropTransform(zoom: 1, offset: Offset.zero),
      focal,
    );
    final after = _sourceAt(next, focal);
    expect(after.dx, closeTo(before.dx, 1e-6));
    expect(after.dy, closeTo(before.dy, 1e-6));
  });

  test('zoom stops at the maximum', () {
    expect(_zoomAbout(Offset.zero, 10).zoom, homeCropMaxZoom);
  });

  test('frame keeps the card aspect inside the available space', () {
    final rect = homeCropFrameRect(const Size(360, 600));
    expect(rect.width / rect.height, closeTo(homeCropAspectRatio, 1e-9));
    expect(rect.width, lessThanOrEqualTo(360));
    expect(rect.height, lessThanOrEqualTo(600));
    expect(rect.center, const Offset(180, 300));
  });

  test('rotating or resizing keeps the same source centre', () {
    const transform = HomeCropTransform(zoom: 2, offset: Offset(-30, 45));
    final before = homeCropSourceRect(
      offset: transform.offset,
      zoom: transform.zoom,
      viewWidth: _viewWidth,
      viewHeight: _viewHeight,
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    final fitted = fitHomeCropTransform(
      transform: transform,
      oldFrame: const Size(_viewWidth, _viewHeight),
      newFrame: const Size(540, 990),
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    final after = homeCropSourceRect(
      offset: fitted.offset,
      zoom: fitted.zoom,
      viewWidth: 540,
      viewHeight: 990,
      srcWidth: _srcWidth,
      srcHeight: _srcHeight,
    );
    expect(after.center.dx, closeTo(before.center.dx, 1e-6));
    expect(after.center.dy, closeTo(before.center.dy, 1e-6));
    expect(after.width, closeTo(before.width, 1e-6));
    expect(after.height, closeTo(before.height, 1e-6));
    expect(after.left, greaterThanOrEqualTo(-1e-6));
    expect(after.top, greaterThanOrEqualTo(-1e-6));
  });

  test('export decodes enough pixels for the visible region', () {
    final size = homeCropExportDecodeSize(
      srcWidth: 4000,
      srcHeight: 3000,
      normalizedSource: Rect.fromLTRB(0.2, 0.2, 0.7, 0.8),
    );
    expect(size.width / size.height, closeTo(4000 / 3000, 0.002));
    expect(size.width, greaterThanOrEqualTo(homeCropOutputWidth));
    expect(size.width * size.height, lessThanOrEqualTo(HomeCardSpec.exportMaxPixels));
  });

  test('export budget bounds a very large zoomed original', () {
    final size = homeCropExportDecodeSize(
      srcWidth: 12000,
      srcHeight: 9000,
      normalizedSource: const Rect.fromLTRB(0.4, 0.4, 0.6, 0.6),
    );
    expect(size.width * size.height, lessThanOrEqualTo(HomeCardSpec.exportMaxPixels));
    expect(size.width / size.height, closeTo(12000 / 9000, 0.002));
    expect(size.width, greaterThan(HomeCardSpec.previewMaxSide));
  });

  test('normalized source maps back to the decoded image', () {
    const normalized = Rect.fromLTRB(0.1, 0.2, 0.6, 0.7);
    final source = homeCropExportSource(normalized, const Size(1000, 800));
    expect(source.left, closeTo(100, 1e-9));
    expect(source.top, closeTo(160, 1e-9));
    expect(source.right, closeTo(600, 1e-9));
    expect(source.bottom, closeTo(560, 1e-9));
  });
}
