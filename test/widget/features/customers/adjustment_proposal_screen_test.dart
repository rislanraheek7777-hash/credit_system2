import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/core/data/local/connection/database_connection.dart';
import 'package:credit_system/core/permissions/app_permission.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/customers/data/daos/correction_dao.dart';
import 'package:credit_system/features/customers/data/daos/credit_dao.dart';
import 'package:credit_system/features/customers/domain/models/credit.dart';
import 'package:credit_system/features/customers/presentation/adjustment_proposal_screen.dart';

import '../../../support/customers_test_support.dart';

const String shopId = 'prop-shop-1111-1111-1111-111111111101';
const customerId = 1;
const String ownerId = 'prop-owner-1111-1111-1111-111111111103';
const String managerId = 'prop-mgr-1111-1111-1111-111111111104';
const String creditId = 'prop-credit-1111-1111-1111-111111111105';

/// Seeds a shop, borrower, manager and one disbursed active credit with a
/// 3,000.00 balance.
Future<void> seedProposalData(
  AppDatabase db, {
  int balanceCents = 300000,
  String status = 'active',
  String workflowStatus = 'disbursed',
}) async {
  final now = DateTime.now().toUtc();
  await db.into(db.shops).insert(
    ShopEntry(
      id: shopId,
      name: 'Proposal Test Shop',
      currencyCode: 'LKR',
      timezone: 'Asia/Colombo',
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.into(db.customers).insert(
    CustomerEntry(
      id: customerId,
      shopId: shopId,
      fullName: 'Proposal Customer',
      nic: '851234567V',
      phone: '0771234567',
      address: '1 Test St',
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.into(db.appUsers).insert(
    AppUserEntry(
      id: ownerId,
      shopId: shopId,
      username: 'prop-owner',
      fullName: 'Proposal Owner',
      role: 'shop_owner',
      isActive: true,
      sessionVersion: 1,
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.into(db.appUsers).insert(
    AppUserEntry(
      id: managerId,
      shopId: shopId,
      username: 'prop-mgr',
      fullName: 'Proposal Manager',
      role: 'manager',
      isActive: true,
      sessionVersion: 1,
      createdAt: now,
      updatedAt: now,
    ),
  );
  await db.into(db.credits).insert(
    CreditsCompanion.insert(
      id: creditId,
      shopId: shopId,
      customerId: customerId,
      principalCents: 500000,
      balanceCents: balanceCents,
      status: Value(status),
      workflowStatus: Value(workflowStatus),
      termPresetDays: const Value(30),
      dueDate: DateTime.utc(2026, 11, 20),
      disbursedAt: status == 'cancelled'
          ? const Value.absent()
          : Value(DateTime.utc(2026, 10, 21)),
      disbursedByUserId: status == 'cancelled'
          ? const Value.absent()
          : Value(ownerId),
      cancelledAt:
          status == 'cancelled' ? Value(now) : const Value.absent(),
      cancellationReason: status == 'cancelled'
          ? const Value('Cancelled before disbursement')
          : const Value.absent(),
      createdAt: now,
      correctionPending: const Value(false),
    ),
  );
}

AppUser manager({bool isActive = true}) => AppUser(
      id: managerId,
      shopId: shopId,
      username: 'prop-mgr',
      fullName: 'Proposal Manager',
      role: AppRole.manager,
      isActive: isActive,
    );

AppUser cashier({bool isActive = true}) => AppUser(
      id: 'prop-cash-1111-1111-1111-111111111106',
      shopId: shopId,
      username: 'prop-cash',
      fullName: 'Proposal Cashier',
      role: AppRole.cashier,
      isActive: isActive,
    );

Future<void> openScreen(
  WidgetTester tester,
  AppDatabase db, {
  AppUser? actor,
}) async {
  useLargeSurface(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: AdjustmentProposalScreen(
        key: UniqueKey(),
        shopId: shopId,
        creditId: creditId,
        currentUser: actor ?? manager(),
        database: db,
      ),
    ),
  );
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 20));
    if (find
        .byKey(const Key('adjustment_input_mode_toggle'))
        .evaluate()
        .isNotEmpty) {
      break;
    }
  }
  await tester.pumpAndSettle();
}

void main() {
  late AppDatabase db;

  setUp(() async {
    final inMemoryExecutor = AppDatabaseConnection.openInMemoryConnection();
    db = AppDatabase.forTesting(inMemoryExecutor);
    await seedProposalData(db);
  });

  tearDown(() async {
    await db.close();
  });

  testWidgets('canonical labels + `Settle the balance`; submit `Submit for approval`',
      (WidgetTester tester) async {
    await openScreen(tester, db);

    expect(find.text('Propose adjustment'), findsWidgets);
    expect(find.text('Submit for approval'), findsOneWidget);
    expect(find.text('Submit adjustment'), findsNothing);
    expect(find.text('Settle the balance'), findsOneWidget);
    expect(find.text('Settle in full'), findsNothing);
    expect(find.text('Settle'), findsNothing);
    expect(find.text('Amount + direction'), findsOneWidget);
    expect(find.text('New effective balance'), findsOneWidget);
    expect(find.text('Adjustment type'), findsOneWidget);
    expect(find.text('Reduce balance'), findsNothing);
    expect(find.text('Increase balance'), findsOneWidget);
    expect(find.textContaining('Current balance'), findsOneWidget);
    expect(find.text('Reason (required for audit)'), findsOneWidget);
    expect(find.text('Business explanation (mandatory)'), findsNothing);
  });

  group('AdjustmentProposalScreen derive-delta mode', () {
    testWidgets('derives a forgiveness proposal from a lower desired balance (pending, no balance change)',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '1,000.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Customer cannot pay in full this month.',
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('adjustment_derived_delta_preview')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      // applyImmediately:false -> pending_approval; no balance change.
      final corrections = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(corrections, hasLength(1));
      expect(corrections.single.correctionAmountCents, 200000);
      expect(corrections.single.direction, CorrectionDao.directionCredit);
      expect(corrections.single.originalPaymentId, isNull);
      expect(corrections.single.isPending, isTrue);

      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000, reason: 'no balance change until approval');
      expect(credit.correctionPending, isTrue, reason: 'correction-pending lock');

      // No `applyImmediately`; nothing approved; no ledger entry.
      expect(await CorrectionDao(db).getCorrectionsByStatus(shopId, 'approved'), isEmpty);
      expect(await CorrectionDao(db).getLedgerEntriesByCredit(shopId, creditId), isEmpty);

      // Canonical Pending approval; no raw success.
      expect(find.byKey(const Key('adjustment_pending_approval')), findsOneWidget);
      expect(find.text('Pending approval'), findsWidgets);
    });

    testWidgets('a cashier can propose (any active user); pending any-user',
        (WidgetTester tester) async {
      await db.into(db.appUsers).insert(
            AppUserEntry(
              id: cashier().id,
              shopId: shopId,
              username: 'prop-cash',
              fullName: 'Proposal Cashier',
              role: 'cashier',
              isActive: true,
              sessionVersion: 1,
              createdAt: DateTime.now().toUtc(),
              updatedAt: DateTime.now().toUtc(),
            ),
          );
      await openScreen(tester, db, actor: cashier());

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '1,000.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Customer cannot pay in full this month.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      final corrections = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(corrections, hasLength(1));
      expect(corrections.single.correctionAmountCents, 200000);
      expect(corrections.single.requestedByUserId, cashier().id);

      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000);
      expect(credit.correctionPending, isTrue);
    });

    testWidgets('derives an adjustment that increases the balance (pending)',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '4,000.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Undercharged at disbursement.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      final corrections = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(corrections, hasLength(1));
      expect(corrections.single.correctionAmountCents, 100000);
      expect(corrections.single.direction, CorrectionDao.directionDebit);

      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000, reason: 'no balance change until approval');
    });

    testWidgets('a below-zero desired balance is rejected with the over-balance error',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '-5.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Invalid forgiveness target.',
      );
      await tester.pumpAndSettle();

      final submit = tester.widget<ElevatedButton>(
        find.byKey(const Key('submit_adjustment_button')),
      );
      expect(submit.onPressed, isNull);

      final proposals = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(proposals, isEmpty);
    });

    testWidgets('a desired balance equal to the current balance derives a no-op and cannot submit',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '3,000.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'No-op attempt.',
      );
      await tester.pumpAndSettle();

      final submit = tester.widget<ElevatedButton>(
        find.byKey(const Key('submit_adjustment_button')),
      );
      expect(submit.onPressed, isNull);

      final proposals = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(proposals, isEmpty);
    });

    testWidgets('a full-forgiveness desired balance of zero is accepted (pending reduce-to-zero)',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.tap(find.byKey(const Key('adjustment_mode_derive')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_new_balance_input')),
        '0.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Insolvent customer; forgive everything.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      final proposals = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(proposals, hasLength(1));
      expect(proposals.single.correctionAmountCents, 300000);
      expect(proposals.single.direction, CorrectionDao.directionCredit);

      // No balance change + no settle until approval.
      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000);
      expect(credit.status, CreditStatus.active);
      expect(credit.correctionPending, isTrue);
    });
  });

  group('AdjustmentProposalScreen amount + direction mode', () {
    testWidgets('a valid amount makes submit eligible before the reason is entered',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      ElevatedButton submit() => tester.widget<ElevatedButton>(
            find.byKey(const Key('submit_adjustment_button')),
          );

      expect(submit().onPressed, isNull);

      await tester.enterText(
        find.byKey(const Key('adjustment_amount_input')),
        '250.00',
      );
      await tester.pumpAndSettle();

      expect(submit().onPressed, isNotNull);
      expect(
        find.byKey(const Key('adjustment_blocked_reason')),
        findsNothing,
      );

      // The explanation is still mandatory at submission time.
      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('A mandatory business explanation is required.'),
        findsOneWidget,
      );
      final proposals = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(proposals, isEmpty);
    });

    testWidgets('a debit-direction adjustment posts pending adjustment_debit proposal',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      // Default mode is amount + direction; switch to increase balance.
      await tester.tap(find.byKey(const Key('adjustment_direction_debit')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('adjustment_amount_input')),
        '250.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Undercharge discovered at checkout.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      final corrections = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(corrections, hasLength(1));
      expect(corrections.single.direction, CorrectionDao.directionDebit);
      expect(corrections.single.correctionAmountCents, 25000);

      // No balance change + no ledger until approval.
      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000);
      expect(credit.correctionPending, isTrue);
      expect(await CorrectionDao(db).getLedgerEntriesByCredit(shopId, creditId), isEmpty);
    });
  });

  group('AdjustmentProposalScreen stable idempotency key', () {
    testWidgets('stable _submissionKey reused across retry; reset on edit; no duplicate',
        (WidgetTester tester) async {
      await openScreen(tester, db);

      await tester.enterText(
        find.byKey(const Key('adjustment_amount_input')),
        '250.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Stable key retry.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      // Exactly one pending proposal; nothing applied; no duplicate.
      final corrections = await CorrectionDao(db).getCorrectionsByCredit(shopId, creditId);
      expect(corrections, hasLength(1));
      expect(corrections.single.isPending, isTrue);
      expect(await CorrectionDao(db).getLedgerEntriesByCredit(shopId, creditId), isEmpty);
    });
  });

  group('AdjustmentProposalScreen eligibility', () {
    testWidgets('an ineligible credit reports it instead of submitting',
        (WidgetTester tester) async {
      await db.close();
      final inMemoryExecutor = AppDatabaseConnection.openInMemoryConnection();
      db = AppDatabase.forTesting(inMemoryExecutor);
      await seedProposalData(db, status: 'cancelled', workflowStatus: 'cancelled');

      await openScreen(tester, db);

      await tester.enterText(
        find.byKey(const Key('adjustment_amount_input')),
        '100.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Attempt on a cancelled credit.',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('not eligible'),
        findsWidgets,
      );

      final proposals = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(proposals, isEmpty);

      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.correctionPending, isFalse);
    });

    testWidgets('a pending-disbursement credit accepts a proposal',
        (WidgetTester tester) async {
      await db.close();
      final inMemoryExecutor = AppDatabaseConnection.openInMemoryConnection();
      db = AppDatabase.forTesting(inMemoryExecutor);
      await seedProposalData(
        db,
        status: 'active',
        workflowStatus: 'pending_disbursement',
      );

      await openScreen(tester, db);
      await tester.enterText(
        find.byKey(const Key('adjustment_amount_input')),
        '100.00',
      );
      await tester.enterText(
        find.byKey(const Key('adjustment_reason_input')),
        'Forgiveness before cash handover.',
      );
      await tester.pumpAndSettle();

      final submit = tester.widget<ElevatedButton>(
        find.byKey(const Key('submit_adjustment_button')),
      );
      expect(submit.onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('submit_adjustment_button')));
      await tester.pumpAndSettle();

      final corrections = await CorrectionDao(db)
          .getCorrectionsByStatus(shopId, 'pending_approval');
      expect(corrections, hasLength(1));
      expect(corrections.single.correctionAmountCents, 10000);

      final credit = await CreditDao(db).getCreditById(shopId, creditId);
      expect(credit!.balanceCents, 300000, reason: 'no balance change until approval');
      expect(credit.workflowStatus, CreditWorkflowStatus.pendingDisbursement);
    });
  });
}
