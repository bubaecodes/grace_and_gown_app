import 'package:flutter/material.dart';
import 'package:grace_and_gown_app/utils/constants/colors.dart';

/// Animated shimmer used by loading skeletons.
///
/// Wrap skeleton shapes (opaque [ColoredBox]/[Container]s) with this widget to
/// sweep a subtle highlight across them. Colors follow the app theme so the
/// effect reads naturally in both light and dark mode.
///
/// When the system "remove animations" setting is on, the child renders as-is
/// (static placeholder) with no motion.
class AppShimmer extends StatefulWidget {
  const AppShimmer({
    super.key,
    required this.child,
    this.period = const Duration(milliseconds: 1400),
  });

  final Widget child;
  final Duration period;

  @override
  State<AppShimmer> createState() => _AppShimmerState();
}

class _AppShimmerState extends State<AppShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.period);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant AppShimmer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller.duration = widget.period;
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return childStatic(context);
    }

    final base = _baseColor(context);
    final highlight = _highlightColor(context);

    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        // Sweep left -> right. Range goes beyond [0,1] so the highlight fully
        // enters and exits the bounds.
        final dx = -1.5 + (_controller.value * 3.0);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(dx - 1, 0),
              end: Alignment(dx + 1, 0),
              colors: [base, highlight, base],
              stops: const [0.25, 0.5, 0.75],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }

  /// Static (reduced-motion) rendering: tint the skeleton with the base color.
  Widget childStatic(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        colors: [_baseColor(context), _baseColor(context)],
      ).createShader(bounds),
      child: widget.child,
    );
  }

  static Color _baseColor(BuildContext context) {
    final dark = AppColors.isDark(context);
    return dark
        ? AppColors.sageGreen.withValues(alpha: 0.16)
        : AppColors.sageGreen.withValues(alpha: 0.28);
  }

  static Color _highlightColor(BuildContext context) {
    final dark = AppColors.isDark(context);
    return dark
        ? AppColors.softBeige.withValues(alpha: 0.22)
        : AppColors.white.withValues(alpha: 0.85);
  }
}

/// A simple rounded rectangle placeholder used inside [AppShimmer].
class ShimmerBox extends StatelessWidget {
  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius,
    this.shape = BoxShape.rectangle,
  });

  final double? width;
  final double? height;
  final BorderRadiusGeometry? borderRadius;
  final BoxShape shape;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        // Opaque color required so the shimmer ShaderMask has pixels to tint.
        color: AppColors.fieldFill(context),
        shape: shape,
        borderRadius: shape == BoxShape.rectangle
            ? (borderRadius ?? BorderRadius.circular(6))
            : null,
      ),
    );
  }
}
