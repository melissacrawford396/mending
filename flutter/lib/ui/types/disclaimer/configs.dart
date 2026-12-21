/// First-open waiver, or Legal after the person has agreed.
class DisclaimerConfig {
  const DisclaimerConfig({
    required this.waiver,
    this.title,
    this.footnote,
    this.pageKey,
  });

  /// I agree and I decline. No back bar.
  final bool waiver;

  final String? title;
  final String? footnote;
  final String? pageKey;
}

/// The first screen until I agree.
const waiverDisclaimerConfig = DisclaimerConfig(waiver: true);

/// Legal from the menu. Nothing here clears the agreement.
const legalDisclaimerConfig = DisclaimerConfig(
  waiver: false,
  title: 'Disclaimer',
  footnote: 'You have agreed to this.',
  pageKey: 'disclaimer-page',
);
