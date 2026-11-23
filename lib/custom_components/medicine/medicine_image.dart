import 'package:flutter/material.dart';
import 'package:quick_med/models/medicine_model.dart';
import 'package:quick_med/services/app_colors.dart';

/// Dosage form guessed from the product name, used for the illustration
/// shown when a medicine has no photo.
enum _DosageForm { tablet, capsule, liquid, drops, topical, powder, injection }

_DosageForm _formOf(String name) {
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);

  // Order matters: "125ml cleanser" is topical, not a liquid.
  if (has([
    'cream',
    'gel',
    'lotion',
    'cleanser',
    'ointment',
    'moistur',
    'sunscreen',
    'face wash',
    'soap',
    'shampoo',
    'balm'
  ])) {
    return _DosageForm.topical;
  }
  if (has(['powder', 'dusting', 'granule', 'sachet'])) {
    return _DosageForm.powder;
  }
  if (has(['drop', 'eye ', 'ear '])) return _DosageForm.drops;
  if (has(['syrup', 'suspension', 'tonic', 'liquid', 'solution'])) {
    return _DosageForm.liquid;
  }
  if (has(['injection', 'vial', 'inj'])) return _DosageForm.injection;
  if (has(['capsule', ' cap'])) return _DosageForm.capsule;
  return _DosageForm.tablet;
}

// Material icons only: font_awesome_flutter 10.x does not compile on this
// Flutter version (it extends the now-final IconData class).
IconData _iconFor(_DosageForm form) => switch (form) {
      _DosageForm.tablet => Icons.medication_rounded,
      _DosageForm.capsule => Icons.medication_rounded,
      _DosageForm.liquid => Icons.medication_liquid_rounded,
      _DosageForm.drops => Icons.water_drop_rounded,
      _DosageForm.topical => Icons.sanitizer_rounded,
      _DosageForm.powder => Icons.grain_rounded,
      _DosageForm.injection => Icons.vaccines_rounded,
    };

Color _tintFor(_DosageForm form) => switch (form) {
      _DosageForm.tablet => AppColors.brandTeal,
      _DosageForm.capsule => AppColors.brandGreenDark,
      _DosageForm.liquid => AppColors.secondaryBlue,
      _DosageForm.drops => AppColors.primaryDark,
      _DosageForm.topical => AppColors.brandGreen,
      _DosageForm.powder => AppColors.accent,
      _DosageForm.injection => AppColors.secondaryTeal,
    };

/// Product photo for a medicine, or a tinted dosage-form illustration when no
/// photo exists (or it fails to load). Always fills its box.
class MedicineImage extends StatelessWidget {
  final Medicine medicine;
  final BorderRadius borderRadius;

  const MedicineImage({
    super.key,
    required this.medicine,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  Widget build(BuildContext context) {
    final url = medicine.imageUrl;
    return ClipRRect(
      borderRadius: borderRadius,
      child: url == null
          ? _Illustration(name: medicine.name)
          : ColoredBox(
              color: AppColors.white,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
                frameBuilder: (context, child, frame, wasSync) {
                  if (wasSync || frame != null) return child;
                  return _Illustration(name: medicine.name, loading: true);
                },
                errorBuilder: (_, __, ___) =>
                    _Illustration(name: medicine.name),
              ),
            ),
    );
  }
}

class _Illustration extends StatelessWidget {
  final String name;
  final bool loading;

  const _Illustration({required this.name, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final form = _formOf(name);
    final tint = _tintFor(form);

    return LayoutBuilder(
      builder: (context, box) {
        final side =
            box.biggest.shortestSide.isFinite ? box.biggest.shortestSide : 80.0;
        return Container(
          width: double.infinity,
          height: double.infinity,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                tint.withValues(alpha: 0.10),
                tint.withValues(alpha: 0.22),
              ],
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Soft disc behind the icon for depth.
              Container(
                width: side * 0.62,
                height: side * 0.62,
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
              ),
              if (loading)
                SizedBox(
                  width: side * 0.22,
                  height: side * 0.22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: tint),
                )
              else
                Icon(_iconFor(form), size: side * 0.36, color: tint),
            ],
          ),
        );
      },
    );
  }
}
