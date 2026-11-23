import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:quick_med/blocs/cart_cubit/cart_cubit.dart';
import 'package:quick_med/models/medicine_model.dart';
import 'package:quick_med/services/app_colors.dart';
import 'package:quick_med/services/app_text_styles.dart';
import 'package:quick_med/utils/screen_size.dart';

/// "Add" button that turns into a − quantity + stepper once the medicine is
/// in the cart. Large enough to hit reliably (≥ 40 px tall).
class AddToCartControl extends StatelessWidget {
  final Medicine medicine;

  /// Fills the available width (card footer) instead of sizing to content.
  final bool expand;

  const AddToCartControl({
    super.key,
    required this.medicine,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final height = context.fs(40);
    final quantity = context.select<CartCubit, int>(
      (cubit) => cubit.quantityOf(medicine.id),
    );

    final Widget child;
    if (medicine.isOutOfStock) {
      child = _OutOfStock(height: height);
    } else if (quantity == 0) {
      child = _AddButton(medicine: medicine, height: height);
    } else {
      child = _Stepper(medicine: medicine, quantity: quantity, height: height);
    }

    return SizedBox(
      width: expand ? double.infinity : context.fs(112),
      height: height,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: KeyedSubtree(
          key: ValueKey(quantity == 0 ? 'add' : 'stepper'),
          child: child,
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final Medicine medicine;
  final double height;

  const _AddButton({required this.medicine, required this.height});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [AppColors.brandGradientStart, AppColors.brandGradientEnd],
          ),
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: [
            BoxShadow(
              color: AppColors.brandTeal.withValues(alpha: 0.25),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(height / 2),
          onTap: () => context.read<CartCubit>().add(medicine),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.add_shopping_cart_rounded,
                size: context.fs(20),
                color: AppColors.white,
              ),
              SizedBox(width: context.fs(6)),
              Text(
                'Add',
                style: AppTextStyles.body(context).copyWith(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: context.fs(14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final Medicine medicine;
  final int quantity;
  final double height;

  const _Stepper({
    required this.medicine,
    required this.quantity,
    required this.height,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CartCubit>();
    final atLimit = quantity >= medicine.stockQty;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.brandTeal.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(height / 2),
        border: Border.all(color: AppColors.brandTeal, width: 1.4),
      ),
      child: Row(
        children: [
          _StepButton(
            icon: quantity == 1
                ? Icons.delete_outline_rounded
                : Icons.remove_rounded,
            tooltip: quantity == 1 ? 'Remove from cart' : 'Decrease',
            onTap: () => cubit.setQuantity(medicine.id, quantity - 1),
          ),
          Expanded(
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: AppTextStyles.body(context).copyWith(
                color: AppColors.brandGreenDeep,
                fontWeight: FontWeight.w800,
                fontSize: context.fs(15),
              ),
            ),
          ),
          _StepButton(
            icon: Icons.add_rounded,
            tooltip: atLimit ? 'No more in stock' : 'Increase',
            onTap: atLimit
                ? null
                : () => cubit.setQuantity(medicine.id, quantity + 1),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _StepButton({required this.icon, required this.tooltip, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: context.fs(20),
        child: SizedBox(
          width: context.fs(36),
          height: double.infinity,
          child: Icon(
            icon,
            size: context.fs(20),
            color: onTap == null
                ? AppColors.onDisabled
                : AppColors.brandGreenDeep,
          ),
        ),
      ),
    );
  }
}

class _OutOfStock extends StatelessWidget {
  final double height;

  const _OutOfStock({required this.height});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.disabled,
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: Text(
        'Out of stock',
        style: AppTextStyles.body(context).copyWith(
          color: AppColors.onDisabled,
          fontWeight: FontWeight.w600,
          fontSize: context.fs(12),
        ),
      ),
    );
  }
}
