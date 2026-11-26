import 'package:credit_system/features/customers/domain/models/credit_document_content.dart';
import 'package:credit_system/features/customers/presentation/credit_draft_agreement_view_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/customers_test_support.dart';

/// Regression coverage for the draft-agreement redesign: the renderer must
/// print exactly the resolved `CreditDocumentContent` strings — no re-wording,
/// no re-ordering, no dropped lines, no duplication beyond what the content
/// itself contains (the resolved draft already repeats `kDraftWatermark` and
/// the two due-date disclosures) — while adding only presentation (cards,
/// icons, spacing, watermark banner, emphasis).
void main() {
  // Mirrors `buildDraftDocumentContent` output shape exactly.
  const content = CreditDocumentContent(
    title: 'CREDIT AGREEMENT - DRAFT (PENDING DISBURSEMENT)',
    reference: 'DRAFT-ABCD1234',
    watermark: kDraftWatermark,
    headerLines: [
      'Test Shop',
      'Address: 1 Main St',
      'Phone: 000-000',
      'Tax/Registration No: TAX-1',
    ],
    bodyLines: [
      'Draft Reference: DRAFT-ABCD1234',
      'Credit Reference: LN-ABC (id)',
      'Customer Name: Jane Doe',
      'Customer ID: 1',
      'Customer NIC: ****',
      'Customer Phone: ****',
      'Origination Date: 2026-11-26',
      'Preliminary Due Date (Pending Disbursement): 2026-12-26',
      kPreliminaryDueDateDisclosure,
      kDraftCashNotDisbursedDisclosure,
      'Amount: Rs. 5,000.00',
      'Credit Type: Pledged Item',
      'Current Outstanding Balance: Rs. 5,000.00',
      'Agreed Term: 30 calendar days',
      'Item Receipt Summary:',
      'No item receipts recorded.',
      'Generating Staff ID: staff-1',
    ],
    footerLines: [
      kDraftWatermark,
      kPreliminaryDueDateDisclosure,
      kDraftCashNotDisbursedDisclosure,
      kDraftSignatureLabel,
      'Generated (UTC): 2026-11-26 00:00 UTC',
    ],
  );

  Future<void> pumpScreen(WidgetTester tester) async {
    useLargeSurface(tester);
    await tester.pumpWidget(
      MaterialApp(home: CreditDraftAgreementViewScreen(content: content)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('prints exactly the resolved strings, nothing extra',
      (tester) async {
    await pumpScreen(tester);

    // Expected occurrence count per string = occurrences in the content
    // + one extra screen-added banner for the watermark.
    final expected = <String, int>{};
    void add(String s) => expected[s] = (expected[s] ?? 0) + 1;

    add(content.title);
    content.headerLines.forEach(add);
    content.bodyLines.forEach(add);
    content.footerLines.forEach(add);
    final watermark = content.watermark;
    if (watermark != null) add(watermark);

    for (final entry in expected.entries) {
      expect(
        find.text(entry.key),
        findsNWidgets(entry.value),
        reason: 'missing/duplicated/re-worded: ${entry.key}',
      );
    }

    // No new printed text, nothing persisted or handed over.
    expect(find.textContaining('Saved'), findsNothing);
    expect(find.text('View Draft Agreement'), findsNothing);
  });

  testWidgets('mandatory watermark + disclosures preserved', (tester) async {
    await pumpScreen(tester);

    // kDraftWatermark: one screen banner + the resolved footer line.
    expect(find.text(kDraftWatermark), findsNWidgets(2));
    // Disclosures appear as in content (body + footer), unchanged.
    expect(find.text(kPreliminaryDueDateDisclosure), findsNWidgets(2));
    expect(find.text(kDraftCashNotDisbursedDisclosure), findsNWidgets(2));
    // Review-only signature label rendered exactly once.
    expect(find.text(kDraftSignatureLabel), findsOneWidget);
  });

  testWidgets('key amount/date facts are emphasised without re-wording',
      (tester) async {
    await pumpScreen(tester);

    FontWeight? weightOf(String text) {
      final selected = tester
          .widgetList<SelectableText>(find.byType(SelectableText))
          .firstWhere((s) => s.data == text);
      return selected.style?.fontWeight;
    }

    expect(weightOf('Amount: Rs. 5,000.00'), FontWeight.w700);
    expect(
      weightOf('Current Outstanding Balance: Rs. 5,000.00'),
      FontWeight.w700,
    );
    expect(weightOf('Origination Date: 2026-11-26'), FontWeight.w700);
    expect(weightOf('Agreed Term: 30 calendar days'), FontWeight.w700);
    expect(
      weightOf('Preliminary Due Date (Pending Disbursement): 2026-12-26'),
      FontWeight.w700,
    );
    // A merely similar / non-key line is not emphasised.
    expect(weightOf(kPreliminaryDueDateDisclosure) == FontWeight.w700, isFalse);
    expect(weightOf('Customer Name: Jane Doe') == FontWeight.w700, isFalse);
  });
}
