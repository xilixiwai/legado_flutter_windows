/// 翻页动画样式。
///
/// 实际绘制由 `lib/ui/reader/read_view.dart` 的 `_AnimationPainter` 完成，
/// 顺序与源项目一致：覆盖、滑动、仿真、滚动、无。
enum PageFlipStyle { none, slide, scroll, cover, simulation }
