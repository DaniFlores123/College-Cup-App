import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../services/api.dart';
import '../../services/auth_state.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/common.dart';

class AdminHomeScreen extends StatelessWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppAuth.instance.profile!;
    return ResponsiveBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Hola, ${firstName(p.name)} 👋',
            subtitle: 'Panel de ${p.roleLabel.toLowerCase()} · College Cup',
          ),
          FutureView<Map<String, int>>(
            load: () => Api.dashboardStats(isAdmin: p.isAdmin),
            builder: (context, s, _) => ResponsiveGrid(
              desktop: 4,
              children: [
                _StatCard(
                    icon: Icons.groups_rounded,
                    label: 'Alumnos',
                    value: s['students']!,
                    color: CCColors.primary),
                if (p.isAdmin)
                  _StatCard(
                      icon: Icons.library_books_rounded,
                      label: 'Preguntas activas',
                      value: s['questions']!,
                      color: const Color(0xFF6C4AB6)),
                if (p.isAdmin)
                  _StatCard(
                      icon: Icons.play_circle_rounded,
                      label: 'Evaluaciones abiertas',
                      value: s['openQuizzes']!,
                      color: CCColors.success),
                _StatCard(
                    icon: Icons.assignment_turned_in_rounded,
                    label: 'Evaluaciones realizadas',
                    value: s['results']!,
                    color: CCColors.warning),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text('¿Qué quieres hacer?',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          ResponsiveGrid(children: [
            if (p.isAdmin) ...[
              ActionCard(
                icon: Icons.quiz_rounded,
                title: 'Editar evaluaciones',
                subtitle: 'Crea y programa el cuestionario de cada categoría',
                onTap: () => context.go('/admin/quizzes'),
              ),
              ActionCard(
                icon: Icons.library_books_rounded,
                title: 'Banco de preguntas',
                subtitle: 'Agrega o edita preguntas con imágenes y videos',
                color: const Color(0xFF6C4AB6),
                onTap: () => context.go('/admin/questions'),
              ),
            ],
            ActionCard(
              icon: Icons.insights_rounded,
              title: 'Resultados por categoría',
              subtitle: 'Promedios, ranking y exportación a Excel',
              color: CCColors.success,
              onTap: () => context.go('/admin/results'),
            ),
            ActionCard(
              icon: Icons.person_search_rounded,
              title: 'Resultados por alumno',
              subtitle: 'Busca un alumno y revisa su historial',
              color: CCColors.warning,
              onTap: () => context.go('/admin/students'),
            ),
            if (p.isAdmin)
              ActionCard(
                icon: Icons.category_rounded,
                title: 'Categorías',
                subtitle: 'Administra las categorías de la academia',
                color: const Color(0xFF2E7DD7),
                onTap: () => context.go('/admin/categories'),
              ),
            if (p.isAdmin)
              ActionCard(
                icon: Icons.campaign_rounded,
                title: 'Anuncios',
                subtitle: 'Publicidad para alumnos: anuncio grande y banner inferior',
                color: const Color(0xFFD9480F),
                onTap: () => context.go('/admin/ads'),
              ),
          ]),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withValues(alpha: 0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$value',
                    style: const TextStyle(
                        fontSize: 26, fontWeight: FontWeight.w800)),
                Text(label,
                    style:
                        const TextStyle(color: CCColors.muted, fontSize: 13)),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}
