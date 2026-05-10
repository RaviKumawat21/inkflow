import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../editor/presentation/screens/editor_screen.dart';
import '../notebook/presentation/screens/home_screen.dart';

/// Application router using GoRouter.
///
/// Routes:
/// - / — Home screen (notebook grid)
/// - /editor/:notebookId — Editor screen for a specific notebook
final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      name: 'home',
      pageBuilder: (context, state) => CustomTransitionPage(
        key: state.pageKey,
        child: const HomeScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    ),
    GoRoute(
      path: '/editor/:notebookId',
      name: 'editor',
      pageBuilder: (context, state) {
        final notebookId = state.pathParameters['notebookId'] ?? '';
        return CustomTransitionPage(
          key: state.pageKey,
          child: EditorScreen(notebookId: notebookId),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(1, 0),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              )),
              child: child,
            );
          },
        );
      },
    ),
  ],
);
