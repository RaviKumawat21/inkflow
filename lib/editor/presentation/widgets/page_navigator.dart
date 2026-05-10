import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../notebook/presentation/providers/page_provider.dart';

/// Bottom page navigator bar showing page number and navigation.
class PageNavigator extends ConsumerWidget {
  const PageNavigator({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageState = ref.watch(pageProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (pageState.pages.isEmpty) return const SizedBox.shrink();

    return Positioned(
      bottom: 90,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF1E1E2E).withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.04),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 12,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Previous page
              _navButton(
                icon: Icons.chevron_left_rounded,
                enabled: pageState.currentPageIndex > 0,
                onTap: () => ref.read(pageProvider.notifier).previousPage(),
                isDark: isDark,
              ),

              // Page indicator
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  '${pageState.currentPageIndex + 1} / ${pageState.pages.length}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFamily: 'Inter',
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.7)
                        : Colors.black.withValues(alpha: 0.6),
                  ),
                ),
              ),

              // Next page
              _navButton(
                icon: Icons.chevron_right_rounded,
                enabled: pageState.currentPageIndex < pageState.pages.length - 1,
                onTap: () => ref.read(pageProvider.notifier).nextPage(),
                isDark: isDark,
              ),

              // Add page
              const SizedBox(width: 4),
              _navButton(
                icon: Icons.add_rounded,
                enabled: true,
                onTap: () => ref.read(pageProvider.notifier).addPage(),
                isDark: isDark,
                color: const Color(0xFF6C63FF),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onTap,
    required bool isDark,
    Color? color,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Icon(
            icon,
            size: 22,
            color: enabled
                ? (color ?? (isDark ? Colors.white.withValues(alpha: 0.6) : Colors.black.withValues(alpha: 0.5)))
                : (isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.12)),
          ),
        ),
      ),
    );
  }
}
