import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../services/auth_state.dart';
import '../theme/app_theme.dart';
import 'ads.dart';
import 'common.dart';

class _NavItem {
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  const _NavItem(this.path, this.label, this.icon, this.selectedIcon);
}

/// Estructura principal: barra lateral en escritorio,
/// barra inferior o menú lateral en móvil.
class AppShell extends StatelessWidget {
  final Widget child;
  final String location;

  const AppShell({super.key, required this.child, required this.location});

  List<_NavItem> _items(AppAuth auth) {
    final p = auth.profile;
    if (p == null) return const [];
    if (!p.isStaff) {
      return const [
        _NavItem('/student', 'Inicio', Icons.home_outlined, Icons.home_rounded),
        _NavItem('/student/history', 'Calificaciones',
            Icons.assignment_outlined, Icons.assignment_rounded),
        _NavItem('/student/top10', 'Top 10', Icons.emoji_events_outlined,
            Icons.emoji_events_rounded),
        _NavItem('/profile', 'Perfil', Icons.person_outline_rounded,
            Icons.person_rounded),
      ];
    }
    return [
      const _NavItem('/admin', 'Panel', Icons.dashboard_outlined,
          Icons.dashboard_rounded),
      if (p.isAdmin) ...const [
        _NavItem('/admin/quizzes', 'Evaluaciones', Icons.quiz_outlined,
            Icons.quiz_rounded),
        _NavItem('/admin/questions', 'Banco de preguntas',
            Icons.library_books_outlined, Icons.library_books_rounded),
        _NavItem('/admin/categories', 'Categorías y grupos', Icons.category_outlined,
            Icons.category_rounded),
        _NavItem('/admin/ads', 'Anuncios', Icons.campaign_outlined,
            Icons.campaign_rounded),
      ],
      const _NavItem('/admin/results', 'Resultados', Icons.insights_outlined,
          Icons.insights_rounded),
      const _NavItem('/admin/students', 'Alumnos', Icons.groups_outlined,
          Icons.groups_rounded),
      const _NavItem('/profile', 'Perfil', Icons.person_outline_rounded,
          Icons.person_rounded),
    ];
  }

  int _selected(List<_NavItem> items) {
    var best = 0;
    var bestLen = -1;
    for (var i = 0; i < items.length; i++) {
      final p = items[i].path;
      if ((location == p || location.startsWith('$p/')) && p.length > bestLen) {
        best = i;
        bestLen = p.length;
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppAuth.instance;
    final items = _items(auth);
    final selected = _selected(items);
    final wide = context.width >= 900;
    final useBottomBar = !wide && items.length <= 4;

    void go(int i) => context.go(items[i].path);

    // Publicidad: solo para alumnos (anuncio grande al entrar + banner inferior)
    final isStudent = auth.profile != null && !auth.profile!.isStaff;
    final content = isStudent ? PopupAdLauncher(child: child) : child;

    final appBar = AppBar(
      automaticallyImplyLeading: !wide && !useBottomBar,
      title: const CCLogo(size: 34, light: true),
      actions: [_UserMenu(auth: auth), const SizedBox(width: 8)],
    );

    if (wide) {
      return Scaffold(
        appBar: appBar,
        body: Row(children: [
          NavigationRail(
            extended: context.width >= 1200,
            minExtendedWidth: 230,
            selectedIndex: selected,
            onDestinationSelected: go,
            labelType: context.width >= 1200
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            destinations: [
              for (final it in items)
                NavigationRailDestination(
                  icon: Icon(it.icon),
                  selectedIcon: Icon(it.selectedIcon),
                  label: Text(it.label),
                ),
            ],
          ),
          Expanded(child: content),
        ]),
        bottomNavigationBar: isStudent ? const AdBanner() : null,
      );
    }

    if (useBottomBar) {
      return Scaffold(
        appBar: appBar,
        body: content,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isStudent) const AdBanner(),
            NavigationBar(
              selectedIndex: selected,
              onDestinationSelected: go,
              destinations: [
                for (final it in items)
                  NavigationDestination(
                    icon: Icon(it.icon),
                    selectedIcon:
                        Icon(it.selectedIcon, color: CCColors.primary),
                    label: it.label,
                  ),
              ],
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: appBar,
      drawer: NavigationDrawer(
        selectedIndex: selected,
        onDestinationSelected: (i) {
          Navigator.pop(context);
          go(i);
        },
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: CCLogo(size: 36),
          ),
          for (final it in items)
            NavigationDrawerDestination(
              icon: Icon(it.icon),
              selectedIcon: Icon(it.selectedIcon),
              label: Text(it.label),
            ),
        ],
      ),
      body: content,
    );
  }
}

class _UserMenu extends StatelessWidget {
  final AppAuth auth;
  const _UserMenu({required this.auth});

  @override
  Widget build(BuildContext context) {
    final p = auth.profile;
    return PopupMenuButton<String>(
      tooltip: 'Mi cuenta',
      offset: const Offset(0, 48),
      onSelected: (v) async {
        if (v == 'profile') context.go('/profile');
        if (v == 'logout') await auth.signOut();
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(p?.name ?? '',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: CCColors.text)),
              Text(p?.email ?? '',
                  style: const TextStyle(fontSize: 12, color: CCColors.muted)),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'profile',
          child: ListTile(
              leading: Icon(Icons.person_rounded),
              title: Text('Mi perfil'),
              contentPadding: EdgeInsets.zero),
        ),
        const PopupMenuItem(
          value: 'logout',
          child: ListTile(
              leading: Icon(Icons.logout_rounded),
              title: Text('Cerrar sesión'),
              contentPadding: EdgeInsets.zero),
        ),
      ],
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (!context.isMobile)
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(p?.name ?? '',
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
                Text(
                  [p?.roleLabel, p?.category]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        CircleAvatar(
          backgroundColor: CCColors.accent,
          foregroundColor: CCColors.primaryDark,
          child: Text(p?.initials ?? '?',
              style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}
