import 'package:flutter/material.dart';

/// Placeholder widget kept for layout compatibility; mock-mode banner is hidden
/// to keep the top bar clean.
class MockModeBanner extends StatelessWidget {
  const MockModeBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
