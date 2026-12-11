import 'package:flutter/material.dart';

import 'collapsing_title_bar.dart';
import 'theme.dart';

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

/// First open. [onAgree] is the only way off this screen.
class LiabilityWaiver extends StatefulWidget {
  const LiabilityWaiver({super.key, required this.onAgree});

  final Future<void> Function() onAgree;

  @override
  State<LiabilityWaiver> createState() => _LiabilityWaiverState();
}

class _LiabilityWaiverState extends State<LiabilityWaiver> {
  var _busy = false;

  Future<void> _agree() async {
    setState(() => _busy = true);
    await widget.onAgree();
  }

  @override
  Widget build(BuildContext context) {
    final label = MediaQuery.textScalerOf(context).scale(17);
    final height = label + 28;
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
                height: height < 52 ? 52 : height,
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
            ],
          ),
        ),
      ),
    );
  }
}

/// The waiver again, from Legal. Nothing here clears the agreement.
class DisclaimerPage extends StatelessWidget {
  const DisclaimerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const Key('disclaimer-page'),
      appBar: AppBar(title: const Text('Disclaimer')),
      body: const SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24),
          child: DisclaimerCopy(),
        ),
      ),
    );
  }
}
