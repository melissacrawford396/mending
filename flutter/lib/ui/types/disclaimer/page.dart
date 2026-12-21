import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../collapsing_title_bar.dart';
import '../../theme.dart';
import 'configs.dart';

const disclaimerTitle = 'I am not a Doctor.';

const disclaimerBody =
    'If you get hurt using this app, the developers of the app are not responsible for that.';

/// The two sentences shared by the first-open waiver and the menu page.
class DisclaimerCopy extends StatelessWidget {
  const DisclaimerCopy({super.key});

  @override
  Widget build(BuildContext context) {
    final ink = context.mending.ink;
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          disclaimerTitle,
          style: TextStyle(
            color: ink,
            fontSize: exerciseTitleSize(width),
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          disclaimerBody,
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: ink),
        ),
      ],
    );
  }
}

/// First open. [onAgree] enters the app. I decline asks, then exits.
class LiabilityWaiver extends StatelessWidget {
  const LiabilityWaiver({super.key, required this.onAgree});

  final Future<void> Function() onAgree;

  @override
  Widget build(BuildContext context) {
    return DisclaimerPage(config: waiverDisclaimerConfig, onAgree: onAgree);
  }
}

/// The shared disclaimer page. The waiver asks. Legal says you have agreed.
class DisclaimerPage extends StatefulWidget {
  const DisclaimerPage({
    super.key,
    this.config = legalDisclaimerConfig,
    this.onAgree,
  });

  final DisclaimerConfig config;
  final Future<void> Function()? onAgree;

  @override
  State<DisclaimerPage> createState() => _DisclaimerPageState();
}

class _DisclaimerPageState extends State<DisclaimerPage> {
  var _busy = false;

  Future<void> _agree() async {
    final onAgree = widget.onAgree;
    if (onAgree == null) return;
    setState(() => _busy = true);
    await onAgree();
  }

  Future<void> _decline() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: const Text('This will exit the app.'),
        actions: [
          TextButton(
            key: const Key('decline-stay'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            key: const Key('decline-exit'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Exit'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return widget.config.waiver ? _waiver(context) : _legal(context);
  }

  Widget _waiver(BuildContext context) {
    final ink = context.mending.ink;
    final label = MediaQuery.textScalerOf(context).scale(17);
    final height = label + 28;
    final buttonHeight = height < 52 ? 52.0 : height;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(
                child: SingleChildScrollView(child: DisclaimerCopy()),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: buttonHeight,
                width: double.infinity,
                child: FilledButton(
                  key: const Key('liability-agree'),
                  onPressed: _busy ? null : _agree,
                  style: FilledButton.styleFrom(
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('I agree'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: buttonHeight,
                width: double.infinity,
                child: OutlinedButton(
                  key: const Key('liability-decline'),
                  onPressed: _busy ? null : _decline,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: BorderSide(
                      color: ink.withValues(alpha: paletteAlpha45),
                    ),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('I decline'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _legal(BuildContext context) {
    return Scaffold(
      key: Key(widget.config.pageKey!),
      appBar: AppBar(title: Text(widget.config.title!)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const DisclaimerCopy(),
              const SizedBox(height: 16),
              Text(
                widget.config.footnote!,
                style: Theme.of(
                  context,
                ).textTheme.bodyLarge?.copyWith(color: context.mending.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
