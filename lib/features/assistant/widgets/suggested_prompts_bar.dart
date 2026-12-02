import 'package:flutter/material.dart';

import '../../../app/theme/app_theme.dart';

/// Horizontal strip of example prompts with contextual icons.
class SuggestedPromptsBar extends StatelessWidget {
  const SuggestedPromptsBar({
    super.key,
    required this.prompts,
    required this.enabled,
    required this.onPromptTap,
  });

  final List<String> prompts;
  final bool enabled;
  final ValueChanged<String> onPromptTap;

  IconData _iconForPrompt(String prompt) {
    final lower = prompt.toLowerCase();
    if (lower.contains('directions') || lower.contains('last order')) {
      return Icons.near_me_rounded;
    }
    if (lower.contains('non-veg') || lower.contains('chicken')) {
      return Icons.local_fire_department_rounded;
    }
    return Icons.eco_rounded;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: SizedBox(
        height: 38,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          scrollDirection: Axis.horizontal,
          itemCount: prompts.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final prompt = prompts[index];
            return ActionChip(
              onPressed: enabled ? () => onPromptTap(prompt) : null,
              avatar: Icon(
                _iconForPrompt(prompt),
                size: 15,
                color: AppTheme.navyPrimary,
              ),
              label: Text(prompt, maxLines: 1, overflow: TextOverflow.ellipsis),
            );
          },
        ),
      ),
    );
  }
}
