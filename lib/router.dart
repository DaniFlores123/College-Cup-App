import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'screens/admin/ad_editor_screen.dart';
import 'screens/admin/admin_home_screen.dart';
import 'screens/admin/ads_screen.dart';
import 'screens/admin/categories_screen.dart';
import 'screens/admin/question_bank_screen.dart';
import 'screens/admin/question_editor_screen.dart';
import 'screens/admin/quiz_editor_screen.dart';
import 'screens/admin/quizzes_screen.dart';
import 'screens/admin/results_screen.dart';
import 'screens/admin/student_detail_screen.dart';
import 'screens/admin/students_screen.dart';
import 'screens/auth/forgot_password_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/update_password_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/review_screen.dart';
import 'screens/student/history_screen.dart';
import 'screens/student/leaderboard_screen.dart';
import 'screens/student/student_home_screen.dart';
import 'screens/student/take_quiz_screen.dart';
import 'services/auth_state.dart';
import 'widgets/app_shell.dart';
import 'widgets/common.dart';

const _publicRoutes = {'/login', '/register', '/forgot'};
const _adminOnly = [
  '/admin/quizzes',
  '/admin/questions',
  '/admin/categories',
  '/admin/ads',
];

final router = GoRouter(
  initialLocation: '/',
  refreshListenable: AppAuth.instance,
  redirect: (context, state) {
    final auth = AppAuth.instance;
    final loc = state.matchedLocation;

    if (auth.loading) return loc == '/splash' ? null : '/splash';

    if (auth.passwordRecovery && auth.isLoggedIn) {
      return loc == '/update-password' ? null : '/update-password';
    }

    if (!auth.isLoggedIn) {
      return _publicRoutes.contains(loc) ? null : '/login';
    }

    final p = auth.profile;
    if (p == null) return loc == '/no-profile' ? null : '/no-profile';

    final home = p.isStaff ? '/admin' : '/student';
    if (_publicRoutes.contains(loc) ||
        loc == '/' ||
        loc == '/splash' ||
        loc == '/no-profile' ||
        loc == '/update-password') {
      return home;
    }
    if (loc.startsWith('/admin') && !p.isStaff) return '/student';
    if (loc.startsWith('/student') && p.isStaff) return '/admin';
    if (!p.isAdmin && _adminOnly.any(loc.startsWith)) return '/admin';
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (_, __) => const _Splash()),
    GoRoute(path: '/splash', builder: (_, __) => const _Splash()),
    GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
    GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
    GoRoute(path: '/forgot', builder: (_, __) => const ForgotPasswordScreen()),
    GoRoute(
        path: '/update-password',
        builder: (_, __) => const UpdatePasswordScreen()),
    GoRoute(path: '/no-profile', builder: (_, __) => const _NoProfile()),

    // Pantalla de examen a pantalla completa (sin menú, para concentrarse)
    GoRoute(
      path: '/student/quiz/:id',
      builder: (_, s) => TakeQuizScreen(quizId: s.pathParameters['id']!),
    ),

    ShellRoute(
      builder: (context, state, child) =>
          AppShell(location: state.uri.path, child: child),
      routes: [
        // ---------------- Alumno
        GoRoute(
            path: '/student',
            builder: (_, __) => const StudentHomeScreen()),
        GoRoute(
            path: '/student/history',
            builder: (_, __) => const HistoryScreen()),
        GoRoute(
            path: '/student/top10',
            builder: (_, __) => const LeaderboardScreen()),
        GoRoute(
          path: '/student/result/:id',
          builder: (_, s) => ReviewScreen(resultId: s.pathParameters['id']!),
        ),
        GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),

        // ---------------- Administración
        GoRoute(path: '/admin', builder: (_, __) => const AdminHomeScreen()),
        GoRoute(
            path: '/admin/categories',
            builder: (_, __) => const CategoriesScreen()),
        GoRoute(
            path: '/admin/questions',
            builder: (_, s) => QuestionBankScreen(
                key: ValueKey(s.uri.query),
                initialCategoryId: s.uri.queryParameters['category'],
                initialGroupId: s.uri.queryParameters['group'])),
        GoRoute(
          path: '/admin/questions/new',
          builder: (_, s) => QuestionEditorScreen(
              categoryId: s.uri.queryParameters['category'],
              groupId: s.uri.queryParameters['group']),
        ),
        GoRoute(
          path: '/admin/questions/:id',
          builder: (_, s) =>
              QuestionEditorScreen(questionId: s.pathParameters['id']),
        ),
        GoRoute(
            path: '/admin/quizzes',
            builder: (_, __) => const QuizzesScreen()),
        GoRoute(
          path: '/admin/quizzes/new',
          builder: (_, __) => const QuizEditorScreen(),
        ),
        GoRoute(
          path: '/admin/quizzes/:id',
          builder: (_, s) => QuizEditorScreen(quizId: s.pathParameters['id']),
        ),
        GoRoute(
            path: '/admin/results',
            builder: (_, s) => ResultsScreen(
                key: ValueKey(s.uri.query),
                initialQuizId: s.uri.queryParameters['quiz'])),
        GoRoute(
          path: '/admin/results/:id',
          builder: (_, s) => ReviewScreen(resultId: s.pathParameters['id']!),
        ),
        GoRoute(
            path: '/admin/ads',
            builder: (_, __) => const AdsScreen()),
        GoRoute(
          path: '/admin/ads/new',
          builder: (_, __) => const AdEditorScreen(),
        ),
        GoRoute(
          path: '/admin/ads/:id',
          builder: (_, s) => AdEditorScreen(adId: s.pathParameters['id']),
        ),
        GoRoute(
            path: '/admin/students',
            builder: (_, __) => const StudentsScreen()),
        GoRoute(
          path: '/admin/students/:id',
          builder: (_, s) =>
              StudentDetailScreen(studentId: s.pathParameters['id']!),
        ),
      ],
    ),
  ],
);

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CCLogo(size: 56),
          SizedBox(height: 24),
          CircularProgressIndicator(),
        ]),
      ),
    );
  }
}

class _NoProfile extends StatelessWidget {
  const _NoProfile();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.person_off_rounded,
        title: 'No encontramos tu perfil',
        message:
            'Tu cuenta existe pero aún no tiene un perfil asignado. Contacta a un administrador de College Cup.',
        action: Wrap(spacing: 12, runSpacing: 12, children: [
          OutlinedButton(
            onPressed: () => AppAuth.instance.refreshProfile(),
            child: const Text('Reintentar'),
          ),
          FilledButton(
            onPressed: () => AppAuth.instance.signOut(),
            child: const Text('Cerrar sesión'),
          ),
        ]),
      ),
    );
  }
}
