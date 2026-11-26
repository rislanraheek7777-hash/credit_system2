import 'package:flutter/material.dart';

import 'package:credit_system/features/customers/domain/models/credit_document_content.dart';

/// Full-screen on-screen rendering of a draft credit agreement (Story 4.4).
///
/// This is the **review-only** presentation of the pre-disbursement draft:
/// every line is rendered from the same resolved [CreditDocumentContent] the
/// PDF renderer consumes, so the two can never drift apart. Nothing is
/// persisted, no file is written and no print or download action is
/// offered — the staff member reviews the agreement on screen and goes back.
///
/// The residential address and customer photo are never printed or shown;
/// NIC and phone follow the document masking rules resolved by the content
/// builder.
///
/// **Layout:** the exact resolved strings are grouped into clear, Material 3
/// styled sections — a title header, shop branding, agreement details, and
/// disclosures/footer — with an emphasized draft-watermark banner, icons and
/// consistent spacing. No line is re-worded, re-ordered or dropped, no extra
/// printed text is added, and nothing beyond what [CreditDocumentContent]
/// itself contains is duplicated; review-only behavior and the mandatory
/// watermark/disclosures are preserved. (The resolved content already repeats
/// `kDraftWatermark` in `watermark` + `footerLines` and the two due-date
/// disclosures in `bodyLines` + `footerLines`; those print exactly as given.)
class CreditDraftAgreementViewScreen extends StatelessWidget {
  const CreditDraftAgreementViewScreen({super.key, required this.content});

  /// The resolved lines to render, produced by the shared draft content
  /// builder. The renderer must print exactly these lines.
  final CreditDocumentContent content;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final watermark = content.watermark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Draft Agreement'),
        scrolledUnderElevation: 1,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (watermark != null) ...[
                    _WatermarkBanner(text: watermark, scheme: scheme),
                    const SizedBox(height: 16),
                  ],
                  _sectionCard(
                    scheme: scheme,
                    icon: Icons.description_outlined,
                    child: Text(
                      content.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  if (content.headerLines.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      scheme: scheme,
                      icon: Icons.storefront_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in content.headerLines)
                            _line(context, line),
                        ],
                      ),
                    ),
                  ],
                  if (content.bodyLines.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      scheme: scheme,
                      icon: Icons.receipt_long_outlined,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in content.bodyLines)
                            _line(context, line, emphasised: _emphasised(line)),
                        ],
                      ),
                    ),
                  ],
                  if (content.footerLines.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _sectionCard(
                      scheme: scheme,
                      icon: Icons.info_outline,
                      muted: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final line in content.footerLines)
                            _footerLine(context, line, scheme),
                        ],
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

  Widget _sectionCard({
    required ColorScheme scheme,
    required IconData icon,
    required Widget child,
    bool muted = false,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      color: muted ? scheme.surfaceContainerLow : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(height: 10),
            child,
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context, String line, {bool emphasised = false}) {
    final base = Theme.of(context).textTheme.bodyMedium ??
        const TextStyle(fontSize: 14);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SelectableText(
        line,
        style: base.copyWith(
          height: 1.4,
          fontWeight: emphasised ? FontWeight.w700 : base.fontWeight,
        ),
      ),
    );
  }

  /// Emphasises (without re-wording) key facts a reviewer checks first.
  ///
  /// Matches the exact `Key:` label of the resolved line, not a loose
  /// `startsWith`, so unrelated or merely similar lines are never bold; the
  /// printed string is never altered.
  bool _emphasised(String line) {
    final label = line.contains(': ')
        ? line.substring(0, line.indexOf(': '))
        : line;
    return label == 'Amount' ||
        label == 'Current Outstanding Balance' ||
        label == 'Origination Date' ||
        label == 'Agreed Term' ||
        label == 'Preliminary Due Date (Pending Disbursement)';
  }

  Widget _footerLine(BuildContext context, String line, ColorScheme scheme) {
    final base = Theme.of(context).textTheme.bodySmall ??
        const TextStyle(fontSize: 12);
    final signature = line == kDraftSignatureLabel;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SelectableText(
        line,
        style: base.copyWith(
          height: 1.4,
          color: signature ? scheme.onSurface : scheme.onSurfaceVariant,
          fontWeight: signature
              ? FontWeight.w700
              : (_emphasised(line) ? FontWeight.w700 : base.fontWeight),
        ),
      ),
    );
  }
}

/// Emphasized draft watermark banner; renders the exact mandatory text.
class _WatermarkBanner extends StatelessWidget {
  const _WatermarkBanner({required this.text, required this.scheme});

  final String text;
  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.labelLarge ??
        const TextStyle(fontSize: 14);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.error),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: scheme.error),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: base.copyWith(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
