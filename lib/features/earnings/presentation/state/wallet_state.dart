import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/bank_account_entity.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_analytics_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_summary_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/wallet_transaction_item_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/withdrawal_models.dart';
import 'package:sevanest_worker_app/features/earnings/data/models/worker_earnings_view_model.dart';
import 'package:sevanest_worker_app/features/earnings/data/repositories/earnings_repository_impl.dart';

@immutable
class WalletScreenState {
  final bool isLoading;
  final bool isBankLoading;
  final bool isAnalyticsLoading;
  final bool isTransactionsLoading;
  final bool isWithdrawalLoading;
  final bool isPayoutsLoading;

  final String? errorMessage;
  final String? bankErrorMessage;
  final String? withdrawalErrorMessage;

  final WalletSummaryModel summary;
  final WorkerEarningsViewModel earnings;
  final List<WorkerBankAccountModel> bankAccounts;
  final WalletAnalyticsResponse analytics;
  final String
  selectedPeriod; // THIS_WEEK, THIS_MONTH, LAST_MONTH, ALL_TIME, CUSTOM
  final String? customFrom;
  final String? customTo;
  final List<WalletLedgerTransactionModel> transactions;
  final String? transactionTypeFilter;
  final String? transactionStatusFilter;
  final EarningsPageMetaModel transactionMeta;
  final List<WithdrawalRecordModel> payouts;
  final EarningsPageMetaModel payoutMeta;

  const WalletScreenState({
    this.isLoading = false,
    this.isBankLoading = false,
    this.isAnalyticsLoading = false,
    this.isTransactionsLoading = false,
    this.isWithdrawalLoading = false,
    this.isPayoutsLoading = false,
    this.errorMessage,
    this.bankErrorMessage,
    this.withdrawalErrorMessage,
    this.summary = const WalletSummaryModel(),
    this.earnings = const WorkerEarningsViewModel(),
    this.bankAccounts = const [],
    this.analytics = const WalletAnalyticsResponse(),
    this.selectedPeriod = 'THIS_MONTH',
    this.customFrom,
    this.customTo,
    this.transactions = const [],
    this.transactionTypeFilter,
    this.transactionStatusFilter,
    this.transactionMeta = const EarningsPageMetaModel(),
    this.payouts = const [],
    this.payoutMeta = const EarningsPageMetaModel(),
  });

  double get availableBalance => summary.availableBalanceRupees;
  double get pendingBalance => summary.pendingEarningsRupees;
  double get totalEarnings => summary.totalEarningsRupees;
  double get totalPaid => summary.totalPaidRupees;

  WorkerBankAccountModel? get primaryBankAccount {
    if (bankAccounts.isEmpty) return null;
    return bankAccounts.firstWhere(
      (a) => a.isPrimary,
      orElse: () => bankAccounts.first,
    );
  }

  /// Legacy BankAccountModel compatibility for widgets
  BankAccountModel get legacyBankAccount {
    final primary = primaryBankAccount;
    if (primary == null) {
      return const BankAccountModel(
        isVerified: false,
        accountNumber: '',
        bankName: '',
        maskedAccountNumber: '',
        ifscCode: '',
        accountHolderName: '',
        branchName: '',
        accountType: '',
        verifiedAt: '',
      );
    }
    return BankAccountModel(
      accountHolderName: primary.accountHolderName,
      bankName: primary.bankName,
      accountNumber: primary.accountNumberMasked,
      maskedAccountNumber: primary.accountNumberMasked,
      ifscCode: primary.ifscCode,
      branchName: primary.bankName,
      accountType: 'Savings',
      isVerified: primary.isVerified,
      verifiedAt: primary.isVerified
          ? 'Verified'
          : (primary.isPending
                ? 'Verification in progress'
                : (primary.isVerificationUnknown
                      ? 'Status unknown'
                      : 'Unverified')),
    );
  }

  WalletScreenState copyWith({
    bool? isLoading,
    bool? isBankLoading,
    bool? isAnalyticsLoading,
    bool? isTransactionsLoading,
    bool? isWithdrawalLoading,
    bool? isPayoutsLoading,
    String? errorMessage,
    bool clearError = false,
    String? bankErrorMessage,
    bool clearBankError = false,
    String? withdrawalErrorMessage,
    bool clearWithdrawalError = false,
    WalletSummaryModel? summary,
    WorkerEarningsViewModel? earnings,
    List<WorkerBankAccountModel>? bankAccounts,
    WalletAnalyticsResponse? analytics,
    String? selectedPeriod,
    String? customFrom,
    String? customTo,
    bool clearCustomDates = false,
    List<WalletLedgerTransactionModel>? transactions,
    String? transactionTypeFilter,
    String? transactionStatusFilter,
    bool clearTransactionTypeFilter = false,
    bool clearTransactionStatusFilter = false,
    EarningsPageMetaModel? transactionMeta,
    List<WithdrawalRecordModel>? payouts,
    EarningsPageMetaModel? payoutMeta,
  }) {
    return WalletScreenState(
      isLoading: isLoading ?? this.isLoading,
      isBankLoading: isBankLoading ?? this.isBankLoading,
      isAnalyticsLoading: isAnalyticsLoading ?? this.isAnalyticsLoading,
      isTransactionsLoading:
          isTransactionsLoading ?? this.isTransactionsLoading,
      isWithdrawalLoading: isWithdrawalLoading ?? this.isWithdrawalLoading,
      isPayoutsLoading: isPayoutsLoading ?? this.isPayoutsLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      bankErrorMessage: clearBankError
          ? null
          : (bankErrorMessage ?? this.bankErrorMessage),
      withdrawalErrorMessage: clearWithdrawalError
          ? null
          : (withdrawalErrorMessage ?? this.withdrawalErrorMessage),
      summary: summary ?? this.summary,
      earnings: earnings ?? this.earnings,
      bankAccounts: bankAccounts ?? this.bankAccounts,
      analytics: analytics ?? this.analytics,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      customFrom: clearCustomDates ? null : (customFrom ?? this.customFrom),
      customTo: clearCustomDates ? null : (customTo ?? this.customTo),
      transactions: transactions ?? this.transactions,
      transactionTypeFilter: clearTransactionTypeFilter
          ? null
          : (transactionTypeFilter ?? this.transactionTypeFilter),
      transactionStatusFilter: clearTransactionStatusFilter
          ? null
          : (transactionStatusFilter ?? this.transactionStatusFilter),
      transactionMeta: transactionMeta ?? this.transactionMeta,
      payouts: payouts ?? this.payouts,
      payoutMeta: payoutMeta ?? this.payoutMeta,
    );
  }
}

final walletStateProvider = NotifierProvider<WalletNotifier, WalletScreenState>(
  WalletNotifier.new,
);

class WalletNotifier extends Notifier<WalletScreenState> {
  bool _hasLoadedBankAccounts = false;

  @override
  WalletScreenState build() {
    Future.microtask(() => refreshAll());
    return const WalletScreenState();
  }

  Future<void> refreshAll() async {
    state = state.copyWith(isLoading: true, clearError: true);
    await Future.wait([
      fetchSummary(),
      fetchEarnings(),
      fetchBankAccounts(),
      fetchAnalytics(period: state.selectedPeriod),
      fetchTransactions(),
      fetchPayouts(),
    ]);
    state = state.copyWith(isLoading: false);
  }

  Future<void> fetchSummary() async {
    try {
      final repo = ref.read(earningsRepositoryProvider);
      var summary = await repo.getWalletSummary();
      if (summary.totalEarningsMinor == 0 &&
          state.earnings.totals.amountMinor > 0) {
        summary = summary.copyWith(
          totalEarningsMinor: state.earnings.totals.amountMinor,
        );
      }
      state = state.copyWith(summary: summary, clearError: true);
    } catch (e) {
      state = state.copyWith(errorMessage: 'Unable to load wallet summary.');
    }
  }

  Future<void> fetchEarnings() async {
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final earnings = await repo.getEarnings();
      var summary = state.summary;
      if (summary.totalEarningsMinor == 0 && earnings.totals.amountMinor > 0) {
        summary = summary.copyWith(
          totalEarningsMinor: earnings.totals.amountMinor,
        );
      }
      state = state.copyWith(earnings: earnings, summary: summary);
    } catch (_) {}
  }

  Future<void> fetchBankAccounts() async {
    state = state.copyWith(isBankLoading: true, clearBankError: true);
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final accounts = await repo.listBankAccounts();
      _hasLoadedBankAccounts = true;
      state = state.copyWith(
        isBankLoading: false,
        bankAccounts: accounts,
        clearBankError: true,
      );
    } catch (e) {
      state = state.copyWith(
        isBankLoading: false,
        bankErrorMessage: 'Unable to load bank accounts.',
      );
    }
  }

  Future<bool> addBankAccount(CreateWorkerBankAccountDto dto) async {
    state = state.copyWith(isBankLoading: true, clearBankError: true);
    try {
      final repo = ref.read(earningsRepositoryProvider);
      await repo.createBankAccount(dto);
      await fetchBankAccounts();
      return true;
    } catch (e) {
      state = state.copyWith(
        isBankLoading: false,
        bankErrorMessage: _mapBankError(e),
      );
      return false;
    }
  }

  Future<bool> updateBankAccount({
    required String accountId,
    required UpdateWorkerBankAccountDto dto,
  }) async {
    state = state.copyWith(isBankLoading: true, clearBankError: true);
    try {
      final repo = ref.read(earningsRepositoryProvider);
      await repo.updateBankAccount(accountId, dto);
      await fetchBankAccounts();
      return true;
    } catch (e) {
      state = state.copyWith(
        isBankLoading: false,
        bankErrorMessage: _mapBankError(e),
      );
      return false;
    }
  }

  Future<bool> deleteBankAccount(String accountId) async {
    state = state.copyWith(isBankLoading: true, clearBankError: true);
    try {
      final repo = ref.read(earningsRepositoryProvider);
      await repo.deleteBankAccount(accountId);
      await fetchBankAccounts();
      return true;
    } catch (e) {
      state = state.copyWith(
        isBankLoading: false,
        bankErrorMessage: _mapBankError(e),
      );
      return false;
    }
  }

  Future<void> fetchAnalytics({
    String? period,
    String? from,
    String? to,
  }) async {
    final activePeriod = period ?? state.selectedPeriod;
    final switchingAwayFromCustom =
        period != null && period != 'CUSTOM' && from == null && to == null;
    final resolvedFrom = switchingAwayFromCustom
        ? null
        : (from ?? state.customFrom);
    final resolvedTo = switchingAwayFromCustom ? null : (to ?? state.customTo);

    state = state.copyWith(
      isAnalyticsLoading: true,
      selectedPeriod: activePeriod,
      customFrom: resolvedFrom,
      customTo: resolvedTo,
      clearCustomDates: switchingAwayFromCustom,
    );
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final analytics = await repo.getWalletAnalytics(
        period: activePeriod,
        from: resolvedFrom,
        to: resolvedTo,
      );
      state = state.copyWith(isAnalyticsLoading: false, analytics: analytics);
    } catch (e) {
      state = state.copyWith(isAnalyticsLoading: false);
    }
  }

  Future<void> fetchTransactions({
    int page = 1,
    String? type,
    String? status,
    bool loadMore = false,
  }) async {
    final resolvedType = type == 'ALL'
        ? null
        : (type ?? state.transactionTypeFilter);
    final resolvedStatus = status == 'ALL'
        ? null
        : (status ?? state.transactionStatusFilter);
    state = state.copyWith(
      isTransactionsLoading: true,
      transactionTypeFilter: resolvedType,
      transactionStatusFilter: resolvedStatus,
      clearTransactionTypeFilter: type == 'ALL',
      clearTransactionStatusFilter: status == 'ALL',
    );
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final resp = await repo.getWalletTransactions(
        page: page,
        type: resolvedType,
        status: resolvedStatus,
      );
      final updatedList = loadMore
          ? [...state.transactions, ...resp.data]
          : resp.data;
      state = state.copyWith(
        isTransactionsLoading: false,
        transactions: updatedList,
        transactionMeta: resp.meta,
      );
    } catch (e) {
      state = state.copyWith(isTransactionsLoading: false);
    }
  }

  Future<void> fetchPayouts({
    int page = 1,
    String? status,
    bool loadMore = false,
  }) async {
    state = state.copyWith(isPayoutsLoading: true);
    try {
      final repo = ref.read(earningsRepositoryProvider);
      final resp = await repo.listPayouts(page: page, status: status);
      final updatedList = loadMore
          ? [...state.payouts, ...resp.data]
          : resp.data;
      state = state.copyWith(
        isPayoutsLoading: false,
        payouts: updatedList,
        payoutMeta: resp.meta,
      );
    } catch (e) {
      state = state.copyWith(isPayoutsLoading: false);
    }
  }

  Future<WithdrawalRecordModel?> requestWithdrawal({
    required int amountMinor,
    required String bankAccountId,
    required String idempotencyKey,
  }) async {
    if (state.isWithdrawalLoading) return null;
    if (bankAccountId.trim().isEmpty ||
        (_hasLoadedBankAccounts && state.bankAccounts.isEmpty)) {
      state = state.copyWith(
        withdrawalErrorMessage:
            'Please link and verify a bank account before withdrawing.',
      );
      return null;
    }
    if (amountMinor < 10000) {
      state = state.copyWith(
        withdrawalErrorMessage:
            'Minimum withdrawal amount is ₹100 (10,000 paise)',
      );
      return null;
    }
    if (amountMinor > state.summary.availableBalanceMinor) {
      state = state.copyWith(
        withdrawalErrorMessage: 'Insufficient balance available for withdrawal',
      );
      return null;
    }

    state = state.copyWith(
      isWithdrawalLoading: true,
      clearWithdrawalError: true,
    );

    try {
      final repo = ref.read(earningsRepositoryProvider);
      final dto = CreateWithdrawalDto(
        amountMinor: amountMinor,
        bankAccountId: bankAccountId,
        idempotencyKey: idempotencyKey,
      );
      final result = await repo.requestWithdrawal(dto);

      // Refresh balances, transactions, and payouts atomically
      await Future.wait([fetchSummary(), fetchTransactions(), fetchPayouts()]);

      state = state.copyWith(isWithdrawalLoading: false);
      return result;
    } catch (e) {
      state = state.copyWith(
        isWithdrawalLoading: false,
        withdrawalErrorMessage: _mapWithdrawalError(e),
      );
      return null;
    }
  }

  Future<WithdrawalRecordModel?> getPayoutDetail(String id) async {
    try {
      final repo = ref.read(earningsRepositoryProvider);
      return await repo.getPayout(id);
    } catch (_) {
      return null;
    }
  }

  String _mapBankError(dynamic e) {
    final str = e.toString().toUpperCase();
    if (str.contains('ACTIVE_WITHDRAWAL_EXISTS')) {
      return 'Cannot modify or delete bank account while an active withdrawal is in progress.';
    }
    if (str.contains('BANK_ACCOUNT_IN_USE')) {
      return 'This bank account is currently associated with an active transaction.';
    }
    if (str.contains('CANNOT_DELETE_PRIMARY_ACCOUNT')) {
      return 'Cannot delete primary bank account. Please set another account as primary first.';
    }
    if (str.contains('IFSC')) {
      return 'Invalid IFSC code format. Must follow standard Indian IFSC pattern.';
    }
    return 'Bank account operation failed. Please check details and retry.';
  }

  String _mapWithdrawalError(dynamic e) {
    final str = e.toString().toUpperCase();
    if (str.contains('INSUFFICIENT_BALANCE')) {
      return 'Insufficient balance available for withdrawal.';
    }
    if (str.contains('ACTIVE_WITHDRAWAL_EXISTS')) {
      return 'An active withdrawal request is already pending. Please wait for it to complete.';
    }
    if (str.contains('MINIMUM') || str.contains('10000')) {
      return 'Minimum withdrawal amount is ₹100.';
    }
    return 'Withdrawal request failed. Please verify bank account and retry.';
  }
}
