/// 全新設計的 iOS 風格液態玻璃底部導覽列。
///
/// 與舊版不同之處：
/// - 選取指示不是固定藥丸，而是一顆由彈簧物理驅動、會在分頁間流動的
///   亮面玻璃「光球」；點擊與長按拖曳都共用同一顆光球。
/// - 長按後光球可直接拖到任一分頁，圖示即時放大預覽，放開才切換頁面。
/// - 玻璃材質以極低染色＋深模糊＋上緣曲線高光呈現，內容可透視。
/// - 圖示按下有 iOS 式的縮放回饋（不用 Material 水波紋）。
library;

import 'dart:ui' show ImageFilter;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// 導覽列的一個項目。
class GlassNavBarItem {
  const GlassNavBarItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class GlassNavBar extends StatefulWidget {
  const GlassNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  /// 膠囊高度（不含外層間距與系統安全區）。
  static const double height = 68;

  final List<GlassNavBarItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with SingleTickerProviderStateMixin {
  static const double _radius = 34;
  static const double _blobHeight = 54;

  /// 光球靜止位置（像素），由彈簧模擬驅動。
  late final AnimationController _blob;

  /// 拖曳中的即時位置：直接跟著手指，不經過彈簧，避免任何延遲感。
  final ValueNotifier<double?> _drag = ValueNotifier<double?>(null);
  late final Listenable _ballAnimation = Listenable.merge([_blob, _drag]);

  double _barWidth = 0;
  double _itemWidth = 0;
  bool _laidOut = false;
  bool _reduceMotion = false;

  int? _hoverIndex;

  bool get _dragging => _drag.value != null;

  int get _highlightIndex => _hoverIndex ?? widget.selectedIndex;

  double get _blobWidth => _itemWidth - 8;

  @override
  void initState() {
    super.initState();
    _blob = AnimationController.unbounded(vsync: this);
  }

  @override
  void didUpdateWidget(covariant GlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex != widget.selectedIndex &&
        !_dragging &&
        _laidOut) {
      _springTo(_centerOf(widget.selectedIndex), stiffness: 480, damping: 34);
    }
  }

  @override
  void dispose() {
    _drag.dispose();
    _blob.dispose();
    super.dispose();
  }

  double _centerOf(int index) => _itemWidth * (index + 0.5);

  double _clampX(double x) =>
      x.clamp(_blobWidth / 2, _barWidth - _blobWidth / 2).toDouble();

  int _indexFor(double x) {
    final index = (x / _itemWidth).floor();
    if (index < 0) return 0;
    if (index >= widget.items.length) return widget.items.length - 1;
    return index;
  }

  /// 以彈簧追目標：每個觸控事件都從「目前位置＋目前速度」重新起算，
  /// 所以拖曳不會因取樣頻率而一格一格跳。
  void _springTo(double target, {double stiffness = 700, double damping = 42}) {
    if (_reduceMotion) {
      _blob.value = target;
      return;
    }
    final simulation = SpringSimulation(
      SpringDescription(mass: 1, stiffness: stiffness, damping: damping),
      _blob.value,
      target,
      _blob.velocity,
    );
    _blob.animateWith(simulation);
  }

  void _syncLayout(double width) {
    if (width <= 0 || width == _barWidth) return;
    final wasLaidOut = _laidOut;
    _barWidth = width;
    _itemWidth = width / widget.items.length;
    _laidOut = true;
    if (!wasLaidOut) {
      // 第一次排版：直接把光球放在目前分頁，避免從左邊滑進來。
      _blob.value = _centerOf(widget.selectedIndex);
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dragging) {
        _springTo(_centerOf(widget.selectedIndex), stiffness: 300, damping: 30);
      }
    });
  }

  void _beginAt(double dx) {
    // 位置 1:1 跟手指；只有高亮分頁變了才重建圖示列。
    _drag.value = _clampX(dx);
    final hover = _indexFor(dx);
    if (hover != _hoverIndex) setState(() => _hoverIndex = hover);
  }

  void _moveTo(double dx) {
    if (!_dragging) return;
    _drag.value = _clampX(dx);
    final hover = _indexFor(dx);
    if (hover != _hoverIndex) setState(() => _hoverIndex = hover);
  }

  void _startDrag(LongPressStartDetails details) =>
      _beginAt(details.localPosition.dx);

  void _moveDrag(LongPressMoveUpdateDetails details) =>
      _moveTo(details.localPosition.dx);

  void _startSwipe(DragStartDetails details) =>
      _beginAt(details.localPosition.dx);

  void _moveSwipe(DragUpdateDetails details) =>
      _moveTo(details.localPosition.dx);

  void _endDrag() {
    final target = _hoverIndex ?? widget.selectedIndex;
    final from = _drag.value ?? _blob.value;
    _drag.value = null;
    _hoverIndex = null;
    // 從手指放開的位置接著彈到定點，不會先跳一下再滑。
    _blob.value = from;
    _springTo(_centerOf(target), stiffness: 480, damping: 34);
    if (target != widget.selectedIndex) widget.onSelected(target);
    setState(() {});
  }

  void _cancelDrag() {
    final from = _drag.value ?? _blob.value;
    _drag.value = null;
    _hoverIndex = null;
    _blob.value = from;
    _springTo(_centerOf(widget.selectedIndex), stiffness: 480, damping: 34);
    setState(() {});
  }

  void _select(int index) {
    if (index == widget.selectedIndex) {
      // 已在此分頁：光球回彈一下，給出觸感回饋。
      _springTo(_centerOf(index), stiffness: 900, damping: 30);
      return;
    }
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    _reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return RepaintBoundary(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(_radius),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.42 : 0.12),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.18 : 0.04),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(_radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(_radius),
                // 清透、幾乎不染色的液態玻璃。
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? [
                          Colors.white.withValues(alpha: 0.09),
                          Colors.white.withValues(alpha: 0.03),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.18),
                          Colors.white.withValues(alpha: 0.07),
                        ],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: dark ? 0.22 : 0.60),
                ),
              ),
              child: SizedBox(
                height: GlassNavBar.height,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _syncLayout(constraints.maxWidth);
                    // 兩種方式都能拖曳玻璃球：
                    // 1. 長按 300ms 後拖曳（iOS 式）。
                    // 2. 直接在列上水平拖曳（比較不會「長按了卻沒反應」）。
                    return RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        LongPressGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              LongPressGestureRecognizer
                            >(
                              () => LongPressGestureRecognizer(
                                duration: const Duration(milliseconds: 300),
                              ),
                              (instance) => instance
                                ..onLongPressStart = _startDrag
                                ..onLongPressMoveUpdate = _moveDrag
                                ..onLongPressEnd = (_) {
                                  _endDrag();
                                }
                                ..onLongPressCancel = _cancelDrag,
                            ),
                        HorizontalDragGestureRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              HorizontalDragGestureRecognizer
                            >(
                              HorizontalDragGestureRecognizer.new,
                              (instance) => instance
                                ..onStart = _startSwipe
                                ..onUpdate = _moveSwipe
                                ..onEnd = (_) {
                                  _endDrag();
                                }
                                ..onCancel = _cancelDrag,
                            ),
                      },
                      child: Stack(
                        children: [
                          // 液態玻璃光球：位置由彈簧動畫驅動。
                          AnimatedBuilder(
                            animation: _ballAnimation,
                            builder: (context, _) {
                              final width = _blobWidth;
                              final x = _drag.value ?? _blob.value;
                              return Positioned(
                                left: x - width / 2,
                                top: (GlassNavBar.height - _blobHeight) / 2,
                                width: width,
                                height: _blobHeight,
                                child: _LiquidBlob(dragging: _dragging),
                              );
                            },
                          ),
                          Row(
                            children: [
                              for (
                                var index = 0;
                                index < widget.items.length;
                                index++
                              )
                                Expanded(
                                  child: _NavDestination(
                                    item: widget.items[index],
                                    selected: index == widget.selectedIndex,
                                    highlighted: index == _highlightIndex,
                                    onTap: () => _select(index),
                                  ),
                                ),
                            ],
                          ),
                          // 沿曲線的上緣鏡面高光。
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _RimPainter(light: !dark),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 亮面液態玻璃光球：中心偏上的鏡面光斑＋底部折射暗邊。
class _LiquidBlob extends StatelessWidget {
  const _LiquidBlob({required this.dragging});

  final bool dragging;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedScale(
      scale: dragging ? 1.04 : 1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(27),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: dark
                ? [
                    Colors.white.withValues(alpha: 0.24),
                    Colors.white.withValues(alpha: 0.07),
                  ]
                : [
                    Colors.white.withValues(alpha: 0.92),
                    Colors.white.withValues(alpha: 0.44),
                  ],
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: dark ? 0.45 : 0.98),
            width: 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.primary.withValues(alpha: dark ? 0.18 : 0.10),
              blurRadius: 18,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: dark ? 0.22 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        // 不用直線裝飾：亮面只靠漸層與邊光，避免出現「上下兩條橫線」。
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// 單一分頁：iOS 式按下縮放，選取／拖曳經過時圖示放大、文字變色。
class _NavDestination extends StatefulWidget {
  const _NavDestination({
    required this.item,
    required this.selected,
    required this.highlighted,
    required this.onTap,
  });

  final GlassNavBarItem item;
  final bool selected;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  State<_NavDestination> createState() => _NavDestinationState();
}

class _NavDestinationState extends State<_NavDestination> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = widget.highlighted ? scheme.primary : scheme.onSurface;

    return Semantics(
      button: true,
      selected: widget.selected,
      label: widget.item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) {
          setState(() => _pressed = false);
          widget.onTap();
        },
        onTapCancel: () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                height: 34,
                child: Center(
                  child: AnimatedScale(
                    scale: widget.highlighted ? 1.16 : 1,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: Icon(
                      widget.selected
                          ? widget.item.selectedIcon
                          : widget.item.icon,
                      size: 25,
                      color: color,
                      // MaterialIcons 若支援可變字重就加粗；再用同色陰影
                      // 補一層厚度，確保各機型都看得出「加粗」。
                      weight: 700,
                      shadows: [
                        Shadow(
                          color: color.withValues(alpha: 0.65),
                          blurRadius: 1,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 0.5),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                style: (theme.textTheme.labelSmall ?? const TextStyle())
                    .copyWith(
                      fontSize: 11,
                      height: 1.1,
                      color: color,
                      fontWeight: widget.highlighted
                          ? FontWeight.w800
                          : FontWeight.w700,
                    ),
                child: Text(
                  widget.item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 沿膠囊圓角的上緣白色鏡面高光（純繪製，不用 shader）。
class _RimPainter extends CustomPainter {
  const _RimPainter({required this.light});

  final bool light;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(0.6, 0.6, size.width - 1.2, size.height - 1.2);
    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    final shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Colors.white.withValues(alpha: 0),
        Colors.white.withValues(alpha: light ? 0.92 : 0.50),
        Colors.white.withValues(alpha: light ? 0.92 : 0.50),
        Colors.white.withValues(alpha: 0),
      ],
      stops: const [0, 0.18, 0.82, 1],
    ).createShader(rect);

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height * 0.5));
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = shader,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RimPainter oldDelegate) =>
      oldDelegate.light != light;
}
