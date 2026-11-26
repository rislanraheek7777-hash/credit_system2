import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:credit_system/core/data/local/app_database.dart';
import 'package:credit_system/core/data/local/connection/database_connection.dart';
import 'package:credit_system/core/permissions/app_permission.dart';
import 'package:credit_system/features/auth/data/daos/user_dao.dart';
import 'package:credit_system/features/auth/domain/models/app_user.dart';
import 'package:credit_system/features/auth/presentation/signup_screen.dart';
import 'package:credit_system/features/shop/data/daos/shop_dao.dart';
import 'package:credit_system/features/shop/domain/models/shop_profile.dart';

void main() {
  late AppDatabase db;
  late UserDao userDao;
  late ShopDao shopDao;

  setUp(() async {
    db = AppDatabase.forTesting(
      AppDatabaseConnection.openInMemoryConnection(),
    );
    userDao = UserDao(db);
    shopDao = ShopDao(db);

    await shopDao.createShop(
      ShopProfile(id: 'default-shop', name: 'Default Shop'),
    );
    await userDao.createUserWithPassword(
      AppUser(
        id: 'existing-owner-001',
        shopId: 'default-shop',
        username: 'owner@example.com',
        email: 'owner@example.com',
        fullName: 'Existing Owner',
        role: AppRole.shopOwner,
      ),
      'Password123',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<void> fillSignupForm(
    WidgetTester tester, {
    required String email,
    String name = 'New Owner',
  }) async {
    await tester.enterText(
      find.byKey(const Key('signup_name_field')),
      name,
    );
    await tester.enterText(
      find.byKey(const Key('signup_email_field')),
      email,
    );
    await tester.enterText(
      find.byKey(const Key('signup_password_field')),
      'Password123',
    );
    await tester.enterText(
      find.byKey(const Key('signup_confirm_password_field')),
      'Password123',
    );
  }

  testWidgets('duplicate signup shows a friendly message instead of a raw SQLite error', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SignupScreen(database: db)),
    );
    await tester.pumpAndSettle();

    await fillSignupForm(tester, email: 'owner@example.com');
    await tester.tap(find.byKey(const Key('signup_button')));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'An account with this email or phone number already exists. Please log in instead.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('SqliteException'), findsNothing);
    expect(find.textContaining('UNIQUE constraint failed'), findsNothing);
  });

  testWidgets('new signup still succeeds', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: SignupScreen(database: db)),
    );
    await tester.pumpAndSettle();

    await fillSignupForm(tester, email: 'new-owner@example.com');
    await tester.tap(find.byKey(const Key('signup_button')));
    await tester.pumpAndSettle();

    final created = await userDao.getUserByLoginIdentifier(
      'default-shop',
      'new-owner@example.com',
    );
    expect(created, isNotNull);
  });

  testWidgets('non-duplicate failures show a generic message without raw SQL details', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SignupScreen(database: db)),
    );
    await tester.pumpAndSettle();

    // A name longer than the domain limit passes form validation but throws a
    // non-duplicate AppUserValidationException during signup.
    await fillSignupForm(
      tester,
      email: 'fresh-owner@example.com',
      name: 'X' * 300,
    );
    await tester.tap(find.byKey(const Key('signup_button')));
    await tester.pumpAndSettle();

    expect(find.text('Signup failed. Please try again.'), findsOneWidget);
    expect(find.textContaining('SqliteException'), findsNothing);
    expect(find.textContaining('Causing statement'), findsNothing);
  });
}
