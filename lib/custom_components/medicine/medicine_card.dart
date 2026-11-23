import 'package:flutter/material.dart';
import 'package:quick_med/custom_components/medicine/add_to_cart_control.dart';
import 'package:quick_med/custom_components/medicine/medicine_image.dart';
import 'package:quick_med/models/medicine_model.dart';
import 'package:quick_med/services/app_colors.dart';
import 'package:quick_med/services/app_theme.dart';
import 'package:quick_med/services/strings.dart';
import 'package:quick_med/utils/screen_size.dart';

/// Height a horizontal row of [MedicineCard]s needs, including the row's
/// vertical padding ([medicineRowPadding]).
///
/// Computed rather than fixed: the cart control scales with screen width
/// (`context.fs`) and the text with the system font size, so a constant either
/// overflows on large phones / large fonts or wastes space on small ones.
double medicineCardHeight(BuildContext context) {
  final scale = MediaQuery.textScalerOf(context).scale(1);
  const image = 112.0;
  const chrome =
      2 + AppSpacing.sm + AppSpacing.md + AppSpacing.sm; // border, padding, gap
  // Name (2 lines) + manufacturer + price, with a little slack.
  final textBlock = 96.0 * scale;
  final control = context.fs(40);
  return image + chrome + textBlock + control + medicineRowPadding.vertical;
}

/// Padding for the horizontal list that holds [MedicineCard]s; leaves room for
/// the card shadow so it is not clipped.
const EdgeInsets medicineRowPadding = EdgeInsets.fromLTRB(
  AppSpacing.xl,
  2,
  AppSpacing.xl,
  AppSpacing.sm,
);

/// Vertical product card for the home screen's horizontal category rows.
class MedicineCard extends StatelessWidget {
  final Medicine medicine;

  const MedicineCard({super.key, required this.medicine});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Container(
      width: 164,
      decoration: _cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 112,
            child: Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: medicine.isOutOfStock ? 0.5 : 1,
                    child: MedicineImage(
                      medicine: medicine,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(AppRadius.lg),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: AppSpacing.sm,
                  left: AppSpacing.sm,
                  child: _DiscountBadge(medicine: medicine),
                ),
                if (medicine.rxRequired)
                  const Positioned(
                    top: AppSpacing.sm,
                    right: AppSpacing.sm,
                    child: _RxBadge(),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    medicine.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall?.copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    medicine.manufacturer,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall,
                  ),
                  const Spacer(),
                  _PriceRow(medicine: medicine),
                  const SizedBox(height: AppSpacing.sm),
                  AddToCartControl(medicine: medicine, expand: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Wide product row for search results.
class MedicineListTile extends StatelessWidget {
  final Medicine medicine;

  const MedicineListTile({super.key, required this.medicine});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: _cardDecoration,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            height: 88,
            child: Opacity(
              opacity: medicine.isOutOfStock ? 0.5 : 1,
              child: MedicineImage(medicine: medicine),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleSmall?.copyWith(height: 1.25),
                ),
                const SizedBox(height: 2),
                Text(
                  medicine.manufacturer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodySmall,
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _DiscountBadge(medicine: medicine),
                    if (medicine.rxRequired) const _RxBadge(),
                    const _DeliveryBadge(),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(child: _PriceRow(medicine: medicine)),
                    AddToCartControl(medicine: medicine),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final BoxDecoration _cardDecoration = BoxDecoration(
  color: AppColors.white,
  borderRadius: AppRadius.lgAll,
  border: Border.all(color: AppColors.inputBorder),
  boxShadow: [
    BoxShadow(
      color: AppColors.secondaryNavy.withValues(alpha: 0.06),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ],
);

class _PriceRow extends StatelessWidget {
  final Medicine medicine;

  const _PriceRow({required this.medicine});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rupee = Strings.rupeeSymbol;
    final hasDiscount = medicine.mrp > medicine.price && medicine.price > 0;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          '$rupee${medicine.price.toStringAsFixed(0)}',
          style: text.titleMedium?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (hasDiscount) ...[
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              '$rupee${medicine.mrp.toStringAsFixed(0)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.bodySmall?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: AppColors.neutral,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const _Badge({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pillAll,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: foreground),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: text.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscountBadge extends StatelessWidget {
  final Medicine medicine;

  const _DiscountBadge({required this.medicine});

  @override
  Widget build(BuildContext context) {
    if (!(medicine.mrp > medicine.price && medicine.price > 0)) {
      return const SizedBox.shrink();
    }
    return _Badge(
      label: medicine.discount,
      background: AppColors.brandGreenDeep,
      foreground: AppColors.white,
    );
  }
}

class _RxBadge extends StatelessWidget {
  const _RxBadge();

  @override
  Widget build(BuildContext context) {
    return const _Badge(
      label: 'Rx',
      icon: Icons.assignment_outlined,
      background: AppColors.accentLight,
      foreground: AppColors.secondaryNavy,
    );
  }
}

class _DeliveryBadge extends StatelessWidget {
  const _DeliveryBadge();

  @override
  Widget build(BuildContext context) {
    return _Badge(
      label: '30 min',
      icon: Icons.bolt_rounded,
      background: AppColors.brandTeal.withValues(alpha: 0.12),
      foreground: AppColors.brandGreenDeep,
    );
  }
}
