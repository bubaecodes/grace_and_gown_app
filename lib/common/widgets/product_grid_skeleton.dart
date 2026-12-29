import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:grace_and_gown_app/common/widgets/app_shimmer.dart';
import 'package:grace_and_gown_app/utils/constants/colors.dart';

/// Skeleton placeholder that mirrors [ProductGrid]/[ProductCard] layout so the
/// real content can swap in without a layout jump.
class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({super.key, this.itemCount = 4});

  /// Number of placeholder cards to render (kept small to avoid long scroll).
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    final rows = <List<int>>[];
    for (var i = 0; i < itemCount; i += 2) {
      rows.add([i, if (i + 1 < itemCount) i + 1]);
    }

    return AppShimmer(
      child: Column(
        children: [
          for (var r = 0; r < rows.length; r++) ...[
            if (r > 0) SizedBox(height: 12.h),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < rows[r].length; c++) ...[
                    if (c > 0) SizedBox(width: 12.w),
                    const Expanded(child: ProductCardSkeleton()),
                  ],
                  if (rows[r].length == 1) ...[
                    SizedBox(width: 12.w),
                    const Expanded(child: SizedBox()),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Single product-card skeleton matching [ProductCard]'s dimensions.
class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.elevatedSurface(context),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(
          color: AppColors.accent(context).withValues(alpha: 0.2),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image area — matches ProductCard's 155.h image box.
          ShimmerBox(
            width: double.infinity,
            height: 155.h,
            borderRadius: BorderRadius.zero,
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.all(10.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(
                    width: 120.w,
                    height: 12.h,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  ShimmerBox(
                    width: 72.w,
                    height: 10.h,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  ShimmerBox(
                    width: 88.w,
                    height: 11.h,
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
