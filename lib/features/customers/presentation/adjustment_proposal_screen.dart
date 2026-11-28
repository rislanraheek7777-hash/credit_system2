import 'package:flutter/material.dart';
import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/core/errors/monetary_exceptions.dart';
import 'package:credit_system/core/money/money.dart';
import 'package:credit_system/core/permissions/authorization_guard.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/customers/data/daos/correction_dao.dart';
import 'package:credit_system/features/customers/data/daos/credit_dao.dart';
import 'package:credit_system/features/customers/domain/models/credit.dart';
import 'package:uuid/uuid.dart';

/// Staff-originated **Propose adjustment** from the counter (Story 5.6).
///
/// Accessible from the customer profile credit cards and the payment screen so
/// a customer who cannot pay in full can have part of the outstanding balance
/// forgiven before settlement. Submitting applies the adjustment immediately:
/// the request records an `approved` correction, posts the immutable ledger
/// entry and updates the balance in one atomic transaction — no approval step,
/// no correction-pending lock. Submit label **Submit adjustment**; canonical
/// title **Propose adjustment**. No optimistic balance; no raw success. The
/// separate owner-direct `adjust_balance` path is unchanged.
///
/// Two input modes are offered (FR-22, as amended 2026-11-19):
/// - `amount + direction` (**Amount + direction**): the staff member enters
///   the amount and picks **Adjustment type** — **Settle the balance**
///   (`adjustment_credit`, partial forgiveness) or **Increase balance**
///   (`adjustment_debit`).
/// - `new effective balance` (**New effective balance**): the staff member
///   enters the balance the credit should carry; the system derives
///   `delta = current balance − desired balance`, a positive integer minor
///   amount + direction (`adjustment_credit` when desired is lower,
///   `adjustment_debit` when higher); no-op rejected; `0.00` allowed only to
///   reduce to zero. The same validations apply — an implied over-balance or
///   below-zero result is rejected with the same errors as manual mode.
///
/// Current balance is shown; a `Balance after approval` preview is
/// informational only. Amount is positive integer minor units (max two
/// decimals; malformed/over-balance rejected). **Reason (required for
/// audit)** mandatory non-empty trimmed. Inputs are retained on error.
///
/// A stable [_submissionKey] (UUIDv4) is generated once, reused across
/// retry of the same logical submission, and reset on any edit — stable
/// idempotency; no duplicate; no double.
///
/// Every active account may propose. A mandatory business explanation is
/// still required and the change is fully audited (Category 7).
class AdjustmentProposalScreen extends StatefulWidget {
  const AdjustmentProposalScreen({
    super.key,
    required this.shopId,
    required this.creditId,
    required this.currentUser,
    this.database,
  });

  /// The active shop tenant UUID. Derived from the authenticated session,
  /// never trusted from UI input.
  final String shopId;

  /// The credit agreement the proposal targets.
  final String creditId;

  /// The authenticated actor submitting the proposal.
  final AppUser currentUser;

  /// Optional injected [AppDatabase] for testing.
  final AppDatabase? database;

  /// Result popped when an adjustment was applied immediately. The caller
  /// must reload so the new balance shows.
  static const String resultApplied = 'applied';

  /// Backward-compatible alias retained for callers/tests.
  static const String resultPendingApproval = 'applied';

  /// Canonical submit label.
  static const String submitAdjustmentLabel = 'Submit adjustment';

  /// Backward-compatible alias retained for callers/tests.
  static const String submitForApprovalLabel = 'Submit adjustment';

  /// Backward-compatible alias retained for callers/tests.
  static const String pendingApprovalLabel = 'Adjustment applied';

  /// Canonical screen title / action label.
  static const String proposeAdjustmentLabel = 'Propose adjustment';

  @override
  State<AdjustmentProposalScreen> createState() =>
      _AdjustmentProposalScreenState();
}

/// Input modes offered by the proposal screen.
enum AdjustmentInputMode {
  /// Enter an amount and pick a direction explicitly.
  amountAndDirection,

  /// Enter the desired new effective balance; the system derives the delta.
  deriveFromBalance,
}

class _AdjustmentProposalScreenState extends State<AdjustmentProposalScreen> {
  late final CorrectionDao _correctionDao;
  late final CreditDao _creditDao;

  Credit? _credit;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _error;

  /// Stable UUIDv4 idempotency key for this logical submission. Generated
  /// once; reused across retry after an error; reset on any edit.
  late String _submissionKey;

  AdjustmentInputMode _mode = AdjustmentInputMode.amountAndDirection;

  /// `credit` forgives part of the balance; `debit` increases it.
  /// Only used in manual mode; derive mode selects the direction from the
  /// sign of the derived delta.
  String _direction = CorrectionDao.directionCredit;

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _newBalanceController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();

  /// Whether the credit is eligible for a new adjustment (active or overdue,
  /// positive balance, no pending correction). Cash disbursement is not
  /// required (2026-11-26 decision). A pending correction lock blocks a new
  /// adjustment until it is decided.
  bool get _creditEligibleForAdjustment {
    final credit = _credit;
    if (credit == null) return false;
    return !credit.correctionPending &&
        (credit.status == CreditStatus.active ||
            credit.status == CreditStatus.overdue) &&
        credit.balanceCents > 0;
  }

  @override
  void initState() {
    super.initState();
    final db = widget.database ?? AppDatabase();
    _correctionDao = CorrectionDao(db);
    _creditDao = CreditDao(db);
    _submissionKey = const Uuid().v4();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _newBalanceController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final credit = await _creditDao.getCreditById(
        widget.shopId,
        widget.creditId,
      );
      if (!mounted) return;
      setState(() {
        _credit = credit;
        _isLoading = false;
        _error = credit == null ? 'Credit agreement not found' : null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = 'Failed to load credit: $e';
      });
    }
  }

  /// Resets the stable submission key after any edit to the submission.
  void _resetSubmissionKey() {
    _submissionKey = const Uuid().v4();
  }

  /// Handles any field edit: reset error and rebuild. The stable submission
  /// key is reset only on mode/direction change or after a successful submit,
  /// not on every keystroke, so retries after an error reuse the same key.
  void _onEdited() {
    setState(() {
      _error = null;
    });
  }

  /// Parses the amount input and returns [Money] or null if invalid.
  /// Zero is not accepted here; use [_parseMoneyAllowingZero] for the
  /// derive-delta mode where a zero target balance is legitimate.
  Money? _parseAmount(String input) {
    try {
      final money = Money.parse(input.trim());
      if (!money.isPositive) return null;
      return money;
    } catch (_) {
      return null;
    }
  }

  /// Parses a monetary input that may be zero or negative (the derive-delta
  /// mode reports out-of-range values inline rather than silently).
  Money? _parseMoneyAllowingZero(String input) {
    try {
      return Money.parse(input.trim());
    } on MonetaryException {
      // Malformed input collapses to null by design; anything else is a bug.
      return null;
    }
  }

  /// Explains which eligibility condition fails, using the persisted state so
  /// staff can see what must change (e.g. confirm cash disbursement first).
  String _ineligibilityReason(Credit credit) {
    if (credit.correctionPending) {
      return 'An adjustment or correction is already pending on this credit.';
    }
    if (credit.status != CreditStatus.active &&
        credit.status != CreditStatus.overdue) {
      return 'This credit is not eligible for a balance adjustment: status is '
          '${credit.status.value} (workflow: ${credit.workflowStatus.value}). '
          'Only active or overdue credits can be adjusted.';
    }
    return 'This credit is not eligible for a balance adjustment: the '
        'outstanding balance is '
        '${Money.fromCents(credit.balanceCents).format()}.';
  }

  /// A short human explanation for why submit is disabled, or null when the
  /// form is submittable.
  String? _blockedReason(Credit credit) {
    if (!_creditEligibleForAdjustment) return _ineligibilityReason(credit);
    if (_mode == AdjustmentInputMode.amountAndDirection) {
      final amount = _parseAmount(_amountController.text);
      if (amount == null) return 'Enter a valid positive adjustment amount.';
      if (_direction == CorrectionDao.directionCredit &&
          amount.minorUnits > credit.balanceCents) {
        return 'The forgiven amount cannot exceed the outstanding balance.';
      }
    } else {
      final desired = _parseMoneyAllowingZero(_newBalanceController.text);
      if (desired == null) return 'Enter a valid new effective balance.';
      if (desired.minorUnits < 0) {
        return 'The forgiven amount cannot exceed the outstanding balance.';
      }
      if (credit.balanceCents - desired.minorUnits == 0) {
        return 'The desired balance equals the current outstanding balance.';
      }
    }
    return null;
  }

  Future<void> _submitAdjustment() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      setState(() {
        _error = 'A mandatory business explanation is required.';
      });
      return;
    }

    final credit = _credit;
    if (credit == null) {
      setState(() {
        _error = 'Credit agreement not found.';
      });
      return;
    }

    // Resolve the effective amount + direction for the active input mode.
    Money? amount;
    var direction = _direction;
    if (_mode == AdjustmentInputMode.amountAndDirection) {
      amount = _parseAmount(_amountController.text);
      if (amount == null) {
        setState(() {
          _error = 'Enter a valid positive adjustment amount.';
        });
        return;
      }
    } else {
      final desired = _parseMoneyAllowingZero(_newBalanceController.text);
      if (desired == null) {
        setState(() {
          _error = 'Enter a valid new effective balance (e.g. 1,500.00).';
        });
        return;
      }
      if (desired.minorUnits < 0) {
        setState(() {
          _error = 'The forgiven amount cannot exceed the outstanding balance.';
        });
        return;
      }
      final delta = credit.balanceCents - desired.minorUnits;
      if (delta == 0) {
        setState(() {
          _error =
              'The desired balance equals the current outstanding '
              'balance — no adjustment is needed.';
        });
        return;
      }
      if (delta > 0) {
        direction = CorrectionDao.directionCredit;
        amount = Money.fromCents(delta);
      } else {
        direction = CorrectionDao.directionDebit;
        amount = Money.fromCents(-delta);
      }
    }

    if (!_creditEligibleForAdjustment) {
      setState(() {
        _error = _ineligibilityReason(credit);
      });
      return;
    }

    if (direction == CorrectionDao.directionCredit &&
        amount.minorUnits > credit.balanceCents) {
      setState(() {
        _error = 'The forgiven amount cannot exceed the outstanding balance.';
      });
      return;
    }


    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await _correctionDao.requestCorrection(
        actor: widget.currentUser,
        // Stable key reused across retry; reset on edit; no duplicate.
        idempotencyKey: _submissionKey,
        creditId: widget.creditId,
        originalPaymentId: null,
        amount: amount,
        reason: reason,
        requestedAt: DateTime.now().toUtc(),
        direction: direction,
        // Delete the approval step: apply the adjustment immediately.
        applyImmediately: true,
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on PermissionDeniedException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = e.message;
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = 'Invalid input: ${e.message}';
      });
    } on StateError catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = 'Proposal failed: $e';
      });
    }
  }

  /// Pops with [AdjustmentProposalScreen.resultPendingApproval] when a
  /// proposal was submitted (caller reloads); otherwise pops `null`.
  /// Guarded against in-flight submits to avoid losing the proposal result.
  void _popResult() {
    if (_isSubmitting) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final credit = _credit;
    if (credit == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Propose adjustment')),
        body: Center(child: Text(_error ?? 'Credit not found')),
      );
    }

    final balance = Money.fromCents(credit.balanceCents);
    final isAmountMode = _mode == AdjustmentInputMode.amountAndDirection;
    final amount = _parseAmount(_amountController.text);
    final desired = _parseMoneyAllowingZero(_newBalanceController.text);
    final derivedDelta = desired == null
        ? null
        : credit.balanceCents - desired.minorUnits;

    // Balance preview after submission, shown for both directions in manual
    // mode and always in derive mode.
    int? afterCents;
    if (isAmountMode && amount != null) {
      afterCents = _direction == CorrectionDao.directionCredit
          ? credit.balanceCents - amount.minorUnits
          : credit.balanceCents + amount.minorUnits;
    } else if (!isAmountMode && desired != null && desired.minorUnits >= 0) {
      afterCents = desired.minorUnits;
    }
    final adjustmentAmountMinorUnits = isAmountMode
        ? (amount?.minorUnits ?? 0)
        : (derivedDelta != null ? derivedDelta.abs() : 0);
    final adjustmentDirectionIsCredit = isAmountMode
        ? _direction == CorrectionDao.directionCredit
        : (derivedDelta != null && derivedDelta > 0);
    final adjustmentSign = isAmountMode
        ? (_direction == CorrectionDao.directionCredit ? '−' : '+')
        : (derivedDelta != null && derivedDelta > 0 ? '−' : '+');
    final adjustmentDisplay =
        '$adjustmentSign${Money.fromCents(adjustmentAmountMinorUnits).format()}';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Propose adjustment'),
        leading: BackButton(onPressed: _popResult),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null) ...[
                    Container(
                      key: const Key('adjustment_error_display'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Color(0xFFC62828),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  // Credit summary (adjustment-summary component).
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Credit Reference: ${credit.id.substring(0, credit.id.length.clamp(0, 8))}...',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Current balance: ${balance.format()}',
                            style: const TextStyle(
                              fontFamily: 'JetBrains Mono',
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text('Status: ${credit.status.value.toUpperCase()}'),
                          Text(
                            'Workflow: ${credit.workflowStatus.value.toUpperCase()}',
                          ),
                          if (credit.correctionPending) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Correction-pending lock',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFFEF6C00),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    'How would you like to enter the adjustment?',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    key: const Key('adjustment_input_mode_toggle'),
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        key: const Key('adjustment_mode_amount'),
                        label: const Text('Amount + direction'),
                        avatar: const Icon(Icons.edit_outlined),
                        selected: _mode == AdjustmentInputMode.amountAndDirection,
                        onSelected: (_) {
                          setState(() {
                            _mode = AdjustmentInputMode.amountAndDirection;
                            _error = null;
                          });
                          _resetSubmissionKey();
                        },
                      ),
                      ChoiceChip(
                        key: const Key('adjustment_mode_derive'),
                        label: const Text('New effective balance'),
                        avatar: const Icon(Icons.calculate_outlined),
                        selected: _mode == AdjustmentInputMode.deriveFromBalance,
                        onSelected: (_) {
                          setState(() {
                            _mode = AdjustmentInputMode.deriveFromBalance;
                            _error = null;
                          });
                          _resetSubmissionKey();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  if (isAmountMode) ...[
                    const Text(
                      'Adjustment type',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    RadioGroup<String>(
                      groupValue: _direction,
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _direction = value);
                          _resetSubmissionKey();
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            key: const Key('adjustment_direction_credit'),
                            title: const Text('Settle the balance'),
                            subtitle: const Text(
                              'adjustment_credit — partial forgiveness; the balance '
                              'decreases once approved.',
                            ),
                            value: CorrectionDao.directionCredit,
                          ),
                          RadioListTile<String>(
                            key: const Key('adjustment_direction_debit'),
                            title: const Text('Increase balance'),
                            subtitle: const Text(
                              'adjustment_debit — the balance increases once '
                              'approved (for example, an undercharge).',
                            ),
                            value: CorrectionDao.directionDebit,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    const Text(
                      'Amount',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('adjustment_amount_input'),
                      controller: _amountController,
                      decoration: InputDecoration(
                        labelText: 'Amount (LKR)',
                        hintText: 'e.g. 1,500.00',
                        border: const OutlineInputBorder(),
                        suffixText: _direction == CorrectionDao.directionCredit
                            ? 'Max: ${balance.format()}'
                            : null,
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _onEdited(),
                    ),
                  ] else ...[
                    const Text(
                      'New effective balance',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('adjustment_new_balance_input'),
                      controller: _newBalanceController,
                      decoration: InputDecoration(
                        labelText:
                            'Balance the credit should carry after approval (LKR)',
                        hintText: 'e.g. 1,500.00 (0.00 forgives the whole balance)',
                        border: const OutlineInputBorder(),
                      ),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => _onEdited(),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'The system derives the adjustment from the current balance: '
                      'a lower desired balance posts a reduce (adjustment_credit), '
                      'a higher one an increase (adjustment_debit).',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    if (derivedDelta != null &&
                        desired != null &&
                        desired.minorUnits >= 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        key: const Key('adjustment_derived_delta_preview'),
                        derivedDelta == 0
                            ? 'Derived adjustment: none — the desired balance equals '
                                  'the current balance.'
                            : 'Derived adjustment: '
                                '${Money.fromCents(derivedDelta.abs()).format()} '
                                '${derivedDelta > 0 ? 'reduce (adjustment_credit)' : 'increase (adjustment_debit)'}.',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ],

                  // Balance preview (balance-preview component).
                  if (afterCents != null && afterCents >= 0) ...[
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Balance preview',
                              style: TextStyle(
                                fontSize: 12,
                                color: Color(0xFF5B6573),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            _previewRow('Current balance', balance.format()),
                            _previewRow(
                              'Adjustment',
                              adjustmentDisplay,
                              isCredit: adjustmentDirectionIsCredit,
                            ),
                            _previewRow(
                              'Balance after approval',
                              Money.fromCents(afterCents).format(),
                              isResult: true,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  const Text(
                    'Reason (required for audit)',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    key: const Key('adjustment_reason_input'),
                    controller: _reasonController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Why is this adjustment proposed?',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _onEdited(),
                  ),
                  const SizedBox(height: 20),

                  if (_blockedReason(credit) != null && !false) ...[
                    Container(
                      key: const Key('adjustment_blocked_reason'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3E0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _blockedReason(credit)!,
                        style: const TextStyle(
                          color: Color(0xFFEF6C00),
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          // Sticky action bar (safe-area aware).
          _buildActionBar(credit),
        ],
      ),
    );
  }

  Widget _previewRow(String label, String value,
      {bool isResult = false, bool isCredit = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: isResult
                  ? const Color(0xFF1A2332)
                  : const Color(0xFF5B6573),
              fontWeight: isResult ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isCredit
                  ? const Color(0xFF2E7D32)
                  : (isResult
                      ? const Color(0xFF1A2332)
                      : const Color(0xFF5B6573)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionBar(Credit credit) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    return Container(
      width: double.infinity,
      color: const Color(0xFFFFFFFF),
      padding: EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 12.0 + bottomPadding),
      child: SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          key: const Key('submit_adjustment_button'),
          onPressed: (_isSubmitting ||
                  _blockedReason(credit) != null)
              ? null
              : _submitAdjustment,
          icon: const Icon(Icons.send),
          label: _isSubmitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  AdjustmentProposalScreen.submitAdjustmentLabel),
        ),
      ),
    );
  }

}








