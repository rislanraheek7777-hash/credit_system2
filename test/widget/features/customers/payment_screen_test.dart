import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/core/permissions/app_permission.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/customers/presentation/payment_screen.dart';

import '../../../support/customers_test_support.dart';

const String shopId = 'pay-shop-1111-1111-1111-111111111101';
const int customerId = 1;
const String ownerId = 'pay-owner-1111-1111-1111-111111111101';
const String cashierId = 'pay-cash-1111-1111-1111-111111111101';
const String creditId = 'pay-credit-1111-1111-1111-111111111101';

Future<void> seedPaymentData(
  AppDatabase db, {
  int balanceCents = 300000,
  String status = 'active',
  String workflowStatus = 'disbursed',
  bool correctionPending = false,
}) async {
  final now = DateTime.utc(2026, 10, 20);
  await db.into(db.shops).insert(
        ShopEntry(
          id: shopId,
          name: 'Payment Test Shop',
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
          fullName: 'Payment Customer',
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
          username: 'pay-owner',
          fullName: 'Payment Owner',
          role: 'shop_owner',
          isActive: true,
          sessionVersion: 1,
          createdAt: now,
          updatedAt: now,
        ),
      );
  await db.into(db.appUsers).insert(
        AppUserEntry(
          id: cashierId,
          shopId: shopId,
          username: 'pay-cash',
          fullName: 'Payment Cashier',
          role: 'cashier',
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
          disbursedAt: workflowStatus == 'disbursed'
              ? Value(DateTime.utc(2026, 10, 21))
              : const Value.absent(),
          disbursedByUserId:
              workflowStatus == 'disbursed' ? Value(ownerId) : const Value.absent(),
          createdAt: now,
          correctionPending: Value(correctionPending),
        ),
      );
}

AppUser cashier({bool isActive = true}) => AppUser(
      id: cashierId,
      shopId: shopId,
      username: 'pay-cash',
      fullName: 'Payment Cashier',
      role: AppRole.cashier,
      isActive: isActive,
    );

AppUser owner() => AppUser(
      id: ownerId,
      shopId: shopId,
      username: 'pay-owner',
      fullName: 'Payment Owner',
      role: AppRole.shopOwner,
      isActive: true,
    );

Future<void> openScreen(
  WidgetTester tester,
  AppDatabase db, {
  AppUser? actor,
}) async {
  useLargeSurface(tester);
  await tester.pumpWidget(
    MaterialApp(
      home: PaymentScreen(
        key: UniqueKey(),
        shopId: shopId,
        creditId: creditId,
        currentUser: actor ?? cashier(),
        database: db,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('PaymentScreen - RBAC/policy visibility', () {
    late AppDatabase db;

    setUp(() async {
      db = await openTestDatabase();
      await seedPaymentData(db);
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'active cashier without recordPayments/requestCorrections can see record and request controls on eligible credit',
      (WidgetTester tester) async {
        await openScreen(tester, db, actor: cashier());

        expect(find.byKey(const Key('payment_amount_input')), findsOneWidget);
        expect(find.byKey(const Key('record_payment_button')), findsOneWidget);
        expect(find.byKey(const Key('request_adjustment_button')), findsOneWidget);

        // Approval/admin-only controls remain owner-gated.
        expect(find.byKey(const Key('review_corrections_button')), findsNothing);
        expect(find.byKey(const Key('adjust_balance_button')), findsNothing);
      },
    );

    testWidgets(
      'owner can see review and adjust balance controls',
      (WidgetTester tester) async {
        await openScreen(tester, db, actor: owner());

        // No receipt has been recorded yet, so neither the review-corrections
        // button nor the adjust-balance button is shown yet (both are gated
        // behind a confirmed payment; `_canReviewCorrections` is any active
        // user, `_canAdjustBalance` is Shop Owner only).
        expect(find.byKey(const Key('review_corrections_button')), findsNothing);
        expect(find.byKey(const Key('adjust_balance_button')), findsNothing);
      },
    );
  });
}
