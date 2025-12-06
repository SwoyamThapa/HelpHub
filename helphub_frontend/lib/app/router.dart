import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Screens
import '../features/auth/login_page.dart';
import '../features/home/home_page.dart';
import '../features/requests/create_request_page.dart';
import '../features/messages/chat_page.dart';
import '../features/messages/messages_page.dart';
import '../features/auth/profile_page.dart';

final _rootKey = GlobalKey<NavigatorState>();
final _discoverKey = GlobalKey<NavigatorState>(debugLabel: 'discover');
final _postKey = GlobalKey<NavigatorState>(debugLabel: 'post');
final _messagesKey = GlobalKey<NavigatorState>(debugLabel: 'messages');
final _profileKey = GlobalKey<NavigatorState>(debugLabel: 'profile');

final router = GoRouter(
  navigatorKey: _rootKey,
  initialLocation: '/discover',

  redirect: (context, state) {
    final loggedIn = FirebaseAuth.instance.currentUser != null;
    final loggingIn = state.fullPath == '/login';

    if (!loggedIn) {
      return loggingIn ? null : '/login';
    }
    if (loggingIn) return '/discover';
    return null;
  },

  routes: [
    GoRoute(
      path: '/login',
      builder: (ctx, st) => const LoginPage(),
    ),

    StatefulShellRoute.indexedStack(
      builder: (context, state, navShell) =>
          _NavScaffold(navigationShell: navShell),
      branches: [
        // DISCOVER TAB
        StatefulShellBranch(
          navigatorKey: _discoverKey,
          routes: [
            GoRoute(
              path: '/discover',
              pageBuilder: (ctx, st) =>
                  const NoTransitionPage(child: HomePage()),
            ),
          ],
        ),

        // POST TAB
        StatefulShellBranch(
          navigatorKey: _postKey,
          routes: [
            GoRoute(
              path: '/post',
              pageBuilder: (ctx, st) =>
                  const NoTransitionPage(child: CreateRequestPage()),
            ),
          ],
        ),

        // ✅ MESSAGES TAB (REPLACED MY TAB)
        StatefulShellBranch(
          navigatorKey: _messagesKey,
          routes: [
            GoRoute(
              path: '/messages',
              pageBuilder: (ctx, st) =>
                  const NoTransitionPage(child: MessagesPage()),
            ),

            GoRoute(
              path: '/messages/chat/:id',
              builder: (ctx, st) {
                final id = st.pathParameters['id']!;
                final title = st.extra as String? ?? 'Chat';
                return ChatPage(requestId: id, requestTitle: title);
              },
            ),
          ],
        ),

        // PROFILE TAB
        StatefulShellBranch(
          navigatorKey: _profileKey,
          routes: [
            GoRoute(
              path: '/profile',
              pageBuilder: (ctx, st) =>
                  const NoTransitionPage(child: ProfilePage()),
            ),
          ],
        ),
      ],
    ),
  ],
);

class _NavScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;
  const _NavScaffold({required this.navigationShell});

  static const _destinations = [
    (
      icon: Icons.explore_outlined,
      active: Icons.explore,
      label: 'Discover',
      path: '/discover'
    ),
    (
      icon: Icons.add_circle_outline,
      active: Icons.add_circle,
      label: 'Post',
      path: '/post'
    ),
    (
      icon: Icons.chat_bubble_outline,
      active: Icons.chat_bubble,
      label: 'My',
      path: '/messages'
    ),
    (
      icon: Icons.person_outline,
      active: Icons.person,
      label: 'Profile',
      path: '/profile'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final idx = navigationShell.currentIndex;

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: idx,
        onDestinationSelected: (i) {
          navigationShell.goBranch(i, initialLocation: i != idx);
        },
        destinations: _destinations
            .map(
              (d) => NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.active),
                label: d.label,
              ),
            )
            .toList(),
      ),
    );
  }
}
