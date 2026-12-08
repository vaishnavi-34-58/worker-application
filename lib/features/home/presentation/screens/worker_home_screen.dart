import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/core/constants/app_colors.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/screens/my_work_screen.dart';
import 'package:sevanest_worker_app/features/active_work/presentation/state/work_booking_state.dart';
import 'package:sevanest_worker_app/features/home/presentation/screens/profile_tab_screen.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/screens/jobs_opportunity_list_screen.dart';
import 'package:sevanest_worker_app/features/jobs/presentation/state/jobs_state.dart';
import 'package:sevanest_worker_app/features/notifications/presentation/state/notifications_state.dart';
import 'package:sevanest_worker_app/features/onboarding/presentation/state/onboarding_state.dart';
import 'package:sevanest_worker_app/features/support/presentation/screens/support_screen.dart';
import 'package:sevanest_worker_app/features/work_profile/presentation/state/work_profile_state.dart';

class WorkerHomeScreen extends ConsumerStatefulWidget {
  final int initialTabIndex;

  const WorkerHomeScreen({super.key, this.initialTabIndex = 0});

  @override
  ConsumerState<WorkerHomeScreen> createState() => _WorkerHomeScreenState();
}

class _WorkerHomeScreenState extends ConsumerState<WorkerHomeScreen> {
  static const int _tabCount = 4;
  static const double _floatingBarClearance = 80.0;

  late int _currentIndex;
  late final List<int> _tabHistory;
  late final List<Widget> _screens;
  DateTime? _lastBackPressedAt;

  int _clampTabIndex(int index) => index.clamp(0, _tabCount - 1);

  @override
  void initState() {
    super.initState();
    _currentIndex = _clampTabIndex(widget.initialTabIndex);
    _tabHistory = <int>[_currentIndex];
    _screens = <Widget>[
      const JobsOpportunityListScreen(),
      MyWorkScreen(onNavigateToJobs: () => _onTabSelected(0)),
      const SupportScreen(isEmbeddedTab: true),
      const ProfileTabScreen(),
    ];
  }

  @override
  void didUpdateWidget(covariant WorkerHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      final clamped = _clampTabIndex(widget.initialTabIndex);
      if (clamped != _currentIndex) {
        setState(() {
          _currentIndex = clamped;
          if (_tabHistory.isEmpty || _tabHistory.last != clamped) {
            _tabHistory.add(clamped);
          }
        });
      }
    }
  }

  void _onTabSelected(int index) {
    final clamped = _clampTabIndex(index);
    if (_currentIndex != clamped) {
      setState(() {
        _currentIndex = clamped;
        _tabHistory.remove(clamped);
        _tabHistory.add(clamped);
      });
    }
  }

  void _handleRootBackNavigation() {
    if (_tabHistory.length > 1) {
      setState(() {
        _tabHistory.removeLast();
        _currentIndex = _tabHistory.last;
      });
      return;
    }
    if (_currentIndex != 0) {
      setState(() {
        _currentIndex = 0;
        _tabHistory
          ..clear()
          ..add(0);
      });
      return;
    }

    final now = DateTime.now();
    if (_lastBackPressedAt != null &&
        now.difference(_lastBackPressedAt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBackPressedAt = now;
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Press back again to exit SevaNest.'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _retryOfflineSync() async {
    await ref.read(onboardingStateProvider.notifier).loadInitialProgress();
    if (!mounted) return;
    final obState = ref.read(onboardingStateProvider);
    if (!obState.isOfflineMode) {
      await Future.wait([
        ref.read(jobsStateProvider.notifier).loadOpportunities(),
        ref.read(workBookingStateProvider.notifier).loadBookings(),
        ref.read(workProfileStateProvider.notifier).loadData(),
        ref.read(notificationsStateProvider.notifier).refreshUnreadCount(),
      ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final canPopRoute = Navigator.of(context).canPop();
    final isOfflineMode = ref.watch(onboardingStateProvider).isOfflineMode;

    return PopScope(
      canPop: canPopRoute,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleRootBackNavigation();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.canvas,
        body: Column(
          children: [
            if (isOfflineMode)
              Material(
                key: const Key('workerHomeOfflineBanner'),
                color: AppColors.warningLight,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.wifi_off_rounded,
                          size: 18,
                          color: AppColors.warning,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Offline mode — showing saved account status.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textNavy,
                            ),
                          ),
                        ),
                        TextButton(
                          key: const Key('workerHomeRetrySyncButton'),
                          onPressed: _retryOfflineSync,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  // Screen content with bottom inset for floating bar
                  Positioned.fill(
                    child: MediaQuery(
                      data: mediaQuery.copyWith(
                        padding: mediaQuery.padding.copyWith(
                          top: isOfflineMode ? 0 : mediaQuery.padding.top,
                          bottom:
                              mediaQuery.padding.bottom + _floatingBarClearance,
                        ),
                        viewPadding: mediaQuery.viewPadding.copyWith(
                          top: isOfflineMode ? 0 : mediaQuery.viewPadding.top,
                          bottom:
                              mediaQuery.viewPadding.bottom +
                              _floatingBarClearance,
                        ),
                      ),
                      child: IndexedStack(
                        index: _currentIndex,
                        children: _screens,
                      ),
                    ),
                  ),

                  // Apple-style Floating Segmented Dark Navy Pill Navigation Bar
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SafeArea(
                      top: false,
                      child: Container(
                        padding: const EdgeInsets.only(
                          left: 16,
                          right: 16,
                          bottom: 12,
                        ),
                        alignment: Alignment.center,
                        child: Container(
                          height: 60,
                          constraints: const BoxConstraints(maxWidth: 390),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(21, 42, 72, 0.94),
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: Colors.white.withAlpha(36),
                              width: 1,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color.fromRGBO(15, 35, 64, 0.35),
                                blurRadius: 32,
                                offset: Offset(0, 12),
                              ),
                              BoxShadow(
                                color: Color.fromRGBO(255, 255, 255, 0.08),
                                blurRadius: 1,
                                offset: Offset(0, 1),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildNavTab(
                                index: 0,
                                label: 'Jobs',
                                icon: Icons.work_outline_rounded,
                                activeIcon: Icons.work_rounded,
                              ),
                              _buildNavTab(
                                index: 1,
                                label: 'My Work',
                                icon: Icons.calendar_today_outlined,
                                activeIcon: Icons.calendar_today_rounded,
                              ),
                              _buildNavTab(
                                index: 2,
                                label: 'Support',
                                icon: Icons.support_agent_outlined,
                                activeIcon: Icons.support_agent_rounded,
                              ),
                              _buildNavTab(
                                index: 3,
                                label: 'Profile',
                                icon: Icons.person_outline_rounded,
                                activeIcon: Icons.person_rounded,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavTab({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
  }) {
    final isActive = _currentIndex == index;

    return Flexible(
      fit: FlexFit.loose,
      child: Semantics(
        button: true,
        selected: isActive,
        label: label,
        child: GestureDetector(
          onTap: () => _onTabSelected(index),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            constraints: const BoxConstraints(minHeight: 46),
            padding: EdgeInsets.symmetric(
              horizontal: isActive ? 14 : 10,
              vertical: 8,
            ),
            decoration: BoxDecoration(
              color: isActive ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(24),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: Colors.black.withAlpha(45),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isActive ? activeIcon : icon,
                    size: 20,
                    color: isActive ? AppColors.navy : const Color(0xFFBAE6FD),
                  ),
                  if (isActive) ...[
                    const SizedBox(width: 6),
                    Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navy,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
