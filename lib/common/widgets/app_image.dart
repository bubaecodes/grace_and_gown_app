import 'package:flutter/material.dart';
import 'package:grace_and_gown_app/common/widgets/app_shimmer.dart';
import 'package:grace_and_gown_app/utils/constants/colors.dart';

/// One image widget for both live and bundled photos.
///
/// The API returns absolute URLs (`https://.../images/gown_1.jpg`), while
/// fixture/test data uses bundled assets. Absolute paths go through
/// [NetworkImage]; everything else stays an [AssetImage]. A failed network
/// load degrades to a themed placeholder instead of throwing in a card.
class AppImage extends StatelessWidget {
  const AppImage({
    super.key,
    required this.path,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final String path;
  final BoxFit fit;
  final double? width;
  final double? height;

  bool get _isNetwork =>
      path.startsWith('http://') || path.startsWith('https://');

  @override
  Widget build(BuildContext context) {
    if (path.isEmpty) {
      return _placeholder(context);
    }

    return Image(
      image:
          _isNetwork ? NetworkImage(path) : AssetImage(path) as ImageProvider,
      fit: fit,
      width: width,
      height: height,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded || frame != null) return child;
        // Keep the image in the tree (invisible) so it can finish loading,
        // while showing a shimmer placeholder on top.
        return Stack(
          fit: StackFit.passthrough,
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: AppShimmer(
                child: Container(color: AppColors.fieldFill(context)),
              ),
            ),
            Opacity(opacity: 0, child: child),
          ],
        );
      },
      errorBuilder: (_, _, _) => _placeholder(context),
    );
  }

  Widget _placeholder(BuildContext context) => Container(
        width: width,
        height: height,
        color: AppColors.fieldFill(context),
        alignment: Alignment.center,
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 28,
          color: AppColors.secondary(context),
        ),
      );
}
