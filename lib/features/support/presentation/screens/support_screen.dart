import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/app/route_names.dart';
import 'package:sevanest_worker_app/core/config/support_contact_config.dart';
import 'package:sevanest_worker_app/core/constants/app_colors.dart';
import 'package:sevanest_worker_app/features/notifications/presentation/state/notifications_state.dart';
import 'package:sevanest_worker_app/features/support/data/models/support_ticket_model.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/create_support_request_screen.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_ticket_detail_screen.dart';
import 'package:sevanest_worker_app/features/support/presentation/state/support_state.dart';
import 'package:sevanest_worker_app/shared/widgets/in_app_back_guard.dart';

/// Screen 19: Support Hub Screen
/// Matches Figma Screen 19 (Screen19Support.tsx)
class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key, this.isEmbeddedTab = false});

  final bool isEmbeddedTab;

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  Future<void> _callSupportHelpline(String phone) async {
    try {
      final launcher = ref.read(phoneCallLauncherProvider);
      final launched = await launcher(Uri(scheme: 'tel', path: phone));
      if (!mounted) return;
      if (!launched) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Unable to open phone dialer. Please dial $phone manually.',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to open phone dialer. Please dial $phone manually.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildHelplineCard(BuildContext context) {
    final contactAsync = ref.watch(supportContactProvider);
    return contactAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, _) => _SupportHelplineCard(phone: null, onCall: null),
      data: (contact) {
        final phone = contact.sanitizedPhone;
        return _SupportHelplineCard(
          phone: phone,
          onCall: phone != null ? () => _callSupportHelpline(phone) : null,
        );
      },
    );
  }

  Future<void> _refreshSupport() async {
    final notifier = ref.read(supportStateProvider.notifier);
    await Future.wait<void>([
      notifier.loadTickets(),
      ref
          .read(notificationsStateProvider.notifier)
          .refreshUnreadCount()
          .catchError((_) {}),
    ]);
    if (!mounted) return;
    final errMsg = ref.read(supportStateProvider).errorMessage;
    if (errMsg == null) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('supportRefreshErrorSnackBar'),
        content: Text(errMsg),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(supportStateProvider.notifier).loadTickets();
      ref.read(notificationsStateProvider.notifier).refreshUnreadCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(supportStateProvider);
    final unreadCount = ref.watch(
      notificationsStateProvider.select((s) => s.unreadCount),
    );

    final showBackButton =
        !widget.isEmbeddedTab && (ModalRoute.of(context)?.canPop ?? false);

    return InAppBackGuard(
      enabled: !widget.isEmbeddedTab,
      fallbackHomeTabIndex: 3,
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          leading: showBackButton
              ? IconButton(
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 18,
                    color: AppColors.navy,
                  ),
                  tooltip: 'Back',
                  onPressed: () => InAppBackGuard.handleBack(
                    context,
                    fallbackHomeTabIndex: 3,
                  ),
                )
              : null,
          titleSpacing: showBackButton ? 0 : 16,
          title: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/images/sevanest_icon.png',
                  width: 28,
                  height: 28,
                  fit: BoxFit.contain,
                ),
              ),
              const SizedBox(width: 8),
              RichText(
                text: const TextSpan(
                  children: [
                    TextSpan(
                      text: 'Seva',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navy,
                      ),
                    ),
                    TextSpan(
                      text: 'Nest',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w400,
                        color: AppColors.teal,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: Badge(
                isLabelVisible: unreadCount > 0,
                label: Text(
                  unreadCount > 99 ? '99+' : unreadCount.toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                backgroundColor: AppColors.teal,
                child: const Icon(
                  Icons.notifications_none_rounded,
                  color: AppColors.navy,
                ),
              ),
              tooltip: 'Notifications',
              onPressed: () async {
                await Navigator.of(context).pushNamed(RouteNames.notifications);
                if (!mounted) return;
                ref
                    .read(notificationsStateProvider.notifier)
                    .refreshUnreadCount();
              },
            ),
            IconButton(
              key: const Key('supportRefreshButton'),
              icon: const Icon(Icons.refresh_rounded, color: AppColors.navy),
              tooltip: 'Refresh',
              onPressed: _refreshSupport,
            ),
          ],
        ),
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _refreshSupport,
            color: AppColors.teal,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Eyebrow & Title
                  const Text(
                    'SEVANEST CARE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.teal,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Help & Support',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // 2-Column Action Cards (Apple Inset Style)
                  Row(
                    children: [
                      // Card 1: Safety concern
                      Expanded(
                        child: InkWell(
                          key: const Key('safetyConcernActionCard'),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (ctx) =>
                                    const CreateSupportRequestScreen(
                                      isSafetyConcern: true,
                                    ),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.lineWarm),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x08000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.infoTint,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.health_and_safety_rounded,
                                    size: 24,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Safety concern',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Use Safety category',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Card 2: Create request
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (ctx) =>
                                    const CreateSupportRequestScreen(),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 18,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.lineWarm),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x08000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 1),
                                ),
                              ],
                            ),
                            child: Column(
                              children: [
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: AppColors.tealTint,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.add_rounded,
                                    size: 24,
                                    color: AppColors.tealInk,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                const Text(
                                  'Create request',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navy,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Contact support',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Support Helpline Card (from backend app-config)
                  _buildHelplineCard(context),
                  const SizedBox(height: 24),

                  // Active Support Requests Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'Your support requests',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy,
                          ),
                        ),
                      ),
                      if (state.tickets.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${state.tickets.length} total',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (state.errorMessage != null && !state.isLoading) ...[
                    Container(
                      key: const Key('supportErrorBanner'),
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.dangerTint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.error.withAlpha(60),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            size: 18,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.dangerStrong,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _refreshSupport,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  // Requests List or Empty State
                  if (state.isLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(color: AppColors.teal),
                      ),
                    )
                  else if (state.tickets.isEmpty && state.errorMessage == null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.lineWarm),
                      ),
                      child: const Column(
                        children: [
                          Text(
                            'No active support requests',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Create a request if you need assistance with your bookings or payouts.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.lineWarm),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: state.tickets.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 1, color: AppColors.lineWarm),
                        itemBuilder: (context, index) {
                          final ticket = state.tickets[index];
                          return _buildTicketTile(ticket);
                        },
                      ),
                    ),
                  const SizedBox(height: 20),

                  // Urgent Safety Callout Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.infoTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Need urgent help?',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'For immediate safety emergencies, call local emergency services (112) directly.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textBody,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTicketTile(SupportTicketModel ticket) {
    final bool isResolved = ticket.isResolved;

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (ctx) => SupportTicketDetailScreen(ticketId: ticket.id),
          ),
        );
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  ticket.category.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textMuted,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isResolved
                        ? AppColors.successLight
                        : AppColors.infoTint,
                    borderRadius: BorderRadius.circular(9999),
                  ),
                  child: Text(
                    ticket.displayStatus,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: isResolved
                          ? AppColors.successStrong
                          : AppColors.navy,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              ticket.displaySubject,
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.bold,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              ticket.description,
              style: const TextStyle(fontSize: 12.5, color: AppColors.textBody),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportHelplineCard extends StatelessWidget {
  const _SupportHelplineCard({required this.phone, required this.onCall});

  final String? phone;
  final VoidCallback? onCall;

  @override
  Widget build(BuildContext context) {
    final hasPhone = phone != null && phone!.isNotEmpty;
    return Container(
      key: const Key('supportHelplineCard'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.lineWarm),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 4,
            offset: Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: hasPhone ? AppColors.tealTint : AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              hasPhone ? Icons.call_rounded : Icons.phone_disabled_rounded,
              size: 20,
              color: hasPhone ? AppColors.tealInk : AppColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Support Helpline',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hasPhone
                      ? phone!
                      : 'Helpline number currently unavailable. Please create a support request above.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          if (hasPhone && onCall != null) ...[
            const SizedBox(width: 8),
            ElevatedButton.icon(
              key: const Key('supportHelplineCallButton'),
              onPressed: onCall,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.navy,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                minimumSize: const Size(0, 36),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.call_rounded, size: 15),
              label: const Text(
                'Call',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
