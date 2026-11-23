import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:quick_med/blocs/search_cubit/search_cubit.dart';
import 'package:quick_med/custom_components/custom_shimmer.dart';
import 'package:quick_med/custom_components/medicine/medicine_card.dart';
import 'package:quick_med/models/medicine_model.dart';
import 'package:quick_med/services/app_colors.dart';
import 'package:quick_med/services/app_text_styles.dart';
import 'package:quick_med/services/app_theme.dart';
import 'package:quick_med/utils/screen_size.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  late final SearchCubit _cubit = SearchCubit();

  @override
  void dispose() {
    _searchController.dispose();
    _cubit.close();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {}); // keep the clear-button visibility in sync
    _cubit.queryChanged(value);
  }

  void _clear() {
    _searchController.clear();
    _onSearchChanged('');
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        backgroundColor: AppColors.scaffoldBackground,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(child: _buildContent()),
            ],
          ),
        ),
      ),
    );
  }

  /// Same building blocks as the home screen: round icon button and the
  /// rounded search pill.
  Widget _buildHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.md,
      ),
      decoration: BoxDecoration(
        color: AppColors.scaffoldBackground,
        boxShadow: [
          BoxShadow(
            color: AppColors.secondaryNavy.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Material(
            color: AppColors.cardBackground,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.pop(),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(
                  Icons.arrow_back_rounded,
                  size: AppIconSize.lg,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(25),
                border: Border.all(color: AppColors.brandTeal, width: 1.5),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.search_rounded,
                    color: AppColors.brandTeal,
                    size: 22,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      onChanged: _onSearchChanged,
                      onSubmitted: (value) => _cubit.searchNow(value),
                      style: AppTextStyles.inputText(context),
                      cursorColor: AppColors.brandTeal,
                      decoration: InputDecoration(
                        hintText: 'Search medicines, salt or brand',
                        hintStyle: AppTextStyles.hintText(context).copyWith(
                          fontSize: context.fs(14),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.md + 2,
                        ),
                      ),
                    ),
                  ),
                  if (_searchController.text.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear',
                      visualDensity: VisualDensity.compact,
                      onPressed: _clear,
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return BlocBuilder<SearchCubit, SearchState>(
      builder: (context, state) {
        return switch (state) {
          SearchIdle() => const _Message(
              icon: Icons.manage_search_rounded,
              title: 'Find your medicines',
              body: 'Search by brand name, salt (e.g. paracetamol) or '
                  'manufacturer.',
            ),
          SearchLoading() => _buildShimmerLoader(),
          SearchNoResults(:final query) => _Message(
              icon: Icons.inventory_2_outlined,
              title: 'No results for "$query"',
              body: 'Check the spelling, or try the salt name instead of the '
                  'brand.',
            ),
          SearchFailure(:final query, :final message) => _Message(
              icon: Icons.cloud_off_rounded,
              title: 'Search failed',
              body: message,
              actionLabel: 'Retry',
              onAction: () => _cubit.searchNow(query),
            ),
          SearchResults(:final results) => _buildResults(results),
        };
      },
    );
  }

  Widget _buildResults(List<Medicine> results) {
    final text = Theme.of(context).textTheme;
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      itemCount: results.length + 1,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Text(
            '${results.length} result${results.length == 1 ? '' : 's'}',
            style: text.titleSmall?.copyWith(color: AppColors.textSecondary),
          );
        }
        return MedicineListTile(medicine: results[i - 1]);
      },
    );
  }

  /// Placeholder shaped like [MedicineListTile].
  Widget _buildShimmerLoader() {
    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (_, __) => Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: AppRadius.lgAll,
          border: Border.all(color: AppColors.inputBorder),
        ),
        child: const Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CustomShimmer(width: 88, height: 88, borderRadius: AppRadius.mdAll),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomShimmer(width: 160, height: 14),
                  SizedBox(height: AppSpacing.sm),
                  CustomShimmer(width: 100, height: 10),
                  SizedBox(height: AppSpacing.md),
                  CustomShimmer(width: 120, height: 16),
                  SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      CustomShimmer(width: 56, height: 18),
                      Spacer(),
                      CustomShimmer(
                        width: 104,
                        height: 38,
                        borderRadius: AppRadius.pillAll,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Centered empty / error state, styled like the rest of the app.
class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 112,
              width: 112,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.brandGradientStart.withValues(alpha: 0.18),
                    AppColors.brandGradientEnd.withValues(alpha: 0.28),
                  ],
                ),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 52, color: AppColors.brandGreenDeep),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: text.titleMedium, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.xs),
            Text(
              body,
              style: text.bodySmall,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                onPressed: onAction,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(140, 44),
                  side: const BorderSide(color: AppColors.brandTeal),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  actionLabel!,
                  style: const TextStyle(color: AppColors.brandGreenDeep),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
