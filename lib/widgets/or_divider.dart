/// Reusable "OR" divider row for the auth screens: horizontal rule —
/// small muted label — horizontal rule (e.g. between the Google button
/// and the e-mail form). Lives in the shared widgets layer so any auth
/// screen can use it without reaching into the shell screen.
library;

import 'package:flutter/material.dart';

import '../core/theme/app_typography.dart';

class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'or continue with email'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: DcType.xs()),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
