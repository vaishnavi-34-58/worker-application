import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/constants/app_colors.dart';
import 'package:sevanest_worker_app/core/utils/display_formatters.dart';
import 'package:sevanest_worker_app/features/ratings/data/models/rating_model.dart';
import 'package:sevanest_worker_app/features/ratings/presentation/state/ratings_state.dart';
import 'package:sevanest_worker_app/shared/widgets/in_app_back_guard.dart';

class RatingsReceivedScreen extends ConsumerStatefulWidget {
  const RatingsReceivedScreen({super.key});

  @override
  ConsumerState<RatingsReceivedScreen> createState() =>
      _RatingsReceivedScreenState();
}

class _RatingsReceivedScreenState extends ConsumerState<RatingsReceivedScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(ratingsStateProvider.notifier).loadRatings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(ratingsStateProvider);
    final notifier = ref.read(ratingsStateProvider.notifier);

    return InAppBackGuard(
      fallbackHomeTabIndex: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_rounded,
              color: AppColors.textNavy,
            ),
            onPressed: () =>
                InAppBackGuard.handleBack(context, fallbackHomeTabIndex: 3),
          ),
          title: Row(
            children: [
              Image.asset(
                'assets/images/sevanest_icon.png',
                width: 26,
                height: 26,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Ratings & Reviews',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textNavy,
                      ),
                    ),
                    Text(
                      'Verified client feedback from completed bookings',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppColors.primary),
              tooltip: 'Refresh',
              onPressed: () => notifier.loadRatings(),
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: () => notifier.loadRatings(),
            color: AppColors.primary,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Error Banner with Retry
                  if (state.errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFDAD6),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFF93000A),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: const TextStyle(
                                color: Color(0xFF93000A),
                                fontSize: 12,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => notifier.loadRatings(),
                            child: const Text(
                              'Retry',
                              style: TextStyle(
                                color: Color(0xFF93000A),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Verified Customer Feedback Transparency Banner (SevaNest-Worker-App)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.infoTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFBFDBFE)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppColors.navy,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Verified Customer Feedback: Ratings are tied directly to completed household bookings and cannot be altered or falsified.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.navy,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Hero Rating Summary Card
                  _RatingSummaryCard(
                    summary: state.summary,
                    reviews: state.ratings,
                  ),

                  const SizedBox(height: 20),

                  // Section Title + Last updated indicator
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Expanded(
                        child: Text(
                          'Customer Reviews',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textNavy,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          state.summary.lastUpdated.trim().isNotEmpty
                              ? 'Last updated: ${DisplayFormatters.formatLocalTimestamp(state.summary.lastUpdated)}'
                              : (state.lastRefreshedAt != null
                                    ? 'Last updated: ${DisplayFormatters.formatLocalTimestamp(state.lastRefreshedAt!.toIso8601String())}'
                                    : ''),
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Loading State
                  if (state.isLoading && state.ratings.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    )
                  // Empty State
                  else if (state.ratings.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.rate_review_outlined,
                            size: 48,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'No ratings yet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: AppColors.textNavy,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Ratings appear here after customers evaluate your completed engagements.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  // Rating Cards List
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: state.ratings.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final item = state.ratings[index];
                        return _RatingCard(
                          rating: item,
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              RouteNames.reviewDetail,
                              arguments: {
                                'customerName': item.customerAlias,
                                'locality': 'Hyderabad',
                                'roleTitle': item.categoryName,
                                'bookingReference': item.bookingReference,
                                'rating': item.score?.toInt(),
                                'date': item.date,
                                'comment':
                                    item.remark ?? 'Great customer experience.',
                                'tags': ['Punctual', 'Verified Shift'],
                              },
                            );
                          },
                          onLongPress: () => _showRatingDetail(context, item),
                        );
                      },
                    ),

                  const SizedBox(height: 24),

                  // Support Dispute Card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.help_outline_rounded,
                              color: AppColors.primary,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Have a concern about feedback?',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textNavy,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Reach out to our coordinator desk if you notice any discrepancies.',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => Navigator.of(
                              context,
                            ).pushNamed(RouteNames.createSupport),
                            child: const Text('Contact Support'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showRatingDetail(BuildContext context, RatingItemModel item) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDCE9FF),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        item.categoryName,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      item.bookingReference,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  item.formattedScore,
                  style: TextStyle(
                    fontSize: item.hasScore ? 28 : 18,
                    fontWeight: FontWeight.bold,
                    color: item.hasScore
                        ? const Color(0xFFD97706)
                        : AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.customerAlias,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textNavy,
                      ),
                    ),
                    Text(
                      DisplayFormatters.formatLocalTimestamp(
                        item.date,
                        fallback: item.date,
                      ),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            const Text(
              'Detailed Attributes',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textNavy,
              ),
            ),
            const SizedBox(height: 8),
            _MetricRow(label: 'Punctuality', score: item.punctualityRating),
            _MetricRow(
              label: 'Hygiene & Cleanliness',
              score: item.hygieneRating,
            ),
            _MetricRow(label: 'Work Quality & Care', score: item.qualityRating),
            const Divider(height: 24),
            const Text(
              'Customer Comment',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textNavy,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                item.remark ?? 'No additional written feedback provided.',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RatingSummaryCard extends StatelessWidget {
  const _RatingSummaryCard({required this.summary, this.reviews = const []});

  final RatingSummaryModel summary;
  final List<RatingItemModel> reviews;

  @override
  Widget build(BuildContext context) {
    final hasSummaryDist =
        summary.fiveStarCount > 0 ||
        summary.fourStarCount > 0 ||
        summary.threeStarCount > 0 ||
        summary.twoStarCount > 0 ||
        summary.oneStarCount > 0;
    final canDeriveFromReviews =
        !hasSummaryDist &&
        summary.totalReviews > 0 &&
        reviews.length == summary.totalReviews;
    final int c5 = hasSummaryDist
        ? summary.fiveStarCount
        : (canDeriveFromReviews
              ? reviews.where((r) => r.score?.round() == 5).length
              : 0);
    final int c4 = hasSummaryDist
        ? summary.fourStarCount
        : (canDeriveFromReviews
              ? reviews.where((r) => r.score?.round() == 4).length
              : 0);
    final int c3 = hasSummaryDist
        ? summary.threeStarCount
        : (canDeriveFromReviews
              ? reviews.where((r) => r.score?.round() == 3).length
              : 0);
    final int c2 = hasSummaryDist
        ? summary.twoStarCount
        : (canDeriveFromReviews
              ? reviews.where((r) => r.score?.round() == 2).length
              : 0);
    final int c1 = hasSummaryDist
        ? summary.oneStarCount
        : (canDeriveFromReviews
              ? reviews.where((r) => r.score?.round() == 1).length
              : 0);
    final showBreakdownBars =
        hasSummaryDist || canDeriveFromReviews || summary.totalReviews == 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(6),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final scoreBlock = Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    summary.overallScore.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 44,
                      fontWeight: FontWeight.w900,
                      color: AppColors.textNavy,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    alignment: WrapAlignment.center,
                    children: List.generate(5, (index) {
                      final threshold = index + 1;
                      if (summary.overallScore >= threshold) {
                        return const Icon(
                          Icons.star_rounded,
                          color: Color(0xFFD97706),
                          size: 18,
                        );
                      } else if (summary.overallScore >= threshold - 0.5) {
                        return const Icon(
                          Icons.star_half_rounded,
                          color: Color(0xFFD97706),
                          size: 18,
                        );
                      }
                      return const Icon(
                        Icons.star_outline_rounded,
                        color: Color(0xFFD97706),
                        size: 18,
                      );
                    }),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${summary.totalReviews} Ratings',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );

              final barsBlock = showBreakdownBars
                  ? Column(
                      children: [
                        _StarBar(
                          stars: 5,
                          count: c5,
                          total: summary.totalReviews,
                        ),
                        _StarBar(
                          stars: 4,
                          count: c4,
                          total: summary.totalReviews,
                        ),
                        _StarBar(
                          stars: 3,
                          count: c3,
                          total: summary.totalReviews,
                        ),
                        _StarBar(
                          stars: 2,
                          count: c2,
                          total: summary.totalReviews,
                        ),
                        _StarBar(
                          stars: 1,
                          count: c1,
                          total: summary.totalReviews,
                        ),
                      ],
                    )
                  : const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'Star-level distribution is unavailable for older summary records.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          height: 1.35,
                        ),
                      ),
                    );

              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              if (constraints.maxWidth < 290 || textScale >= 1.4) {
                return Column(
                  children: [scoreBlock, const SizedBox(height: 14), barsBlock],
                );
              }
              return Row(
                children: [
                  scoreBlock,
                  const SizedBox(width: 20),
                  Expanded(child: barsBlock),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          const Divider(height: 1),
          const SizedBox(height: 12),
          // Sub-metrics badges
          Wrap(
            spacing: 16,
            runSpacing: 12,
            alignment: WrapAlignment.spaceAround,
            children: [
              _SubMetricPill(
                icon: Icons.timer_outlined,
                label: 'Punctuality',
                value: summary.punctualityPct > 0
                    ? '${summary.punctualityPct}%'
                    : 'N/A',
              ),
              _SubMetricPill(
                icon: Icons.clean_hands_outlined,
                label: 'Hygiene',
                value: summary.hygieneScore > 0
                    ? '${summary.hygieneScore} ★'
                    : 'N/A',
              ),
              _SubMetricPill(
                icon: Icons.verified_user_outlined,
                label: 'Reliability',
                value: summary.reliabilityScore > 0
                    ? '${summary.reliabilityScore} ★'
                    : 'N/A',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StarBar extends StatelessWidget {
  const _StarBar({
    required this.stars,
    required this.count,
    required this.total,
  });

  final int stars;
  final int count;
  final int total;

  @override
  Widget build(BuildContext context) {
    final pct = total > 0 ? (count / total).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.0),
      child: Row(
        children: [
          Text(
            '$stars',
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.star_rounded, size: 12, color: Color(0xFFD97706)),
          const SizedBox(width: 6),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct,
                backgroundColor: const Color(0xFFE2E8F0),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  Color(0xFFD97706),
                ),
                minHeight: 6,
              ),
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 18),
            child: Text(
              '$count',
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubMetricPill extends StatelessWidget {
  const _SubMetricPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: AppColors.primary),
            const SizedBox(width: 4),
            Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: AppColors.textNavy,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _RatingCard extends StatelessWidget {
  const _RatingCard({
    required this.rating,
    required this.onTap,
    this.onLongPress,
  });

  final RatingItemModel rating;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(4),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF4FF),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        rating.categoryName,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    if (rating.bookingReference.trim().isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        rating.bookingReference,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  DisplayFormatters.formatLocalTimestamp(
                    rating.date,
                    fallback: rating.date,
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                if (rating.score != null)
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < rating.score!.round()
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 16,
                        color: const Color(0xFFD97706),
                      ),
                    ),
                  )
                else
                  const Text(
                    'Not rated',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                  ),
                const SizedBox(width: 8),
                Text(
                  rating.customerAlias,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textNavy,
                  ),
                ),
              ],
            ),
            if (rating.remark != null && rating.remark!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                rating.remark!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                  height: 1.3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.score});

  final String label;
  final double? score;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          Row(
            children: [
              Text(
                score != null ? score!.toStringAsFixed(1) : '—',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: score != null ? Colors.black : AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 2),
              Icon(
                Icons.star_rounded,
                size: 14,
                color: score != null
                    ? const Color(0xFFD97706)
                    : AppColors.textMuted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
