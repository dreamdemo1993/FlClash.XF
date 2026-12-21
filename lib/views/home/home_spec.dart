/// Shared home card geometry. The picker, preview, export and the rendered
/// card must all use the same ratio or a saved crop will be cut again.
abstract final class HomeCardSpec {
  static const width = 358.0;
  static const height = 656.0;
  static const aspectRatio = width / height;
  static const radius = 34.0;
  static const outputWidth = 1080;
  static const outputHeight = 1979;
  static const maxZoom = 4.0;
  static const previewMaxSide = 2048;

  /// Upper bound for the export decode. 12 MP RGBA is about 48 MB, instead of
  /// decoding a 48 MP camera original only to draw a 1080 px crop from it.
  static const exportMaxPixels = 12 * 1024 * 1024;
}
