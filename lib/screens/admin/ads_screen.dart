import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ads.dart';
import '../../widgets/common.dart';

({String label, Color color, IconData icon}) adStatus(Ad a) {
  if (!a.isActive) {
    return (label: 'Pausado', color: CCColors.muted, icon: Icons.pause_circle_rounded);
  }
  if (a.isUpcoming) {
    return (
      label: 'Programado',
      color: const Color(0xFF2E7DD7),
      icon: Icons.schedule_rounded
    );
  }
  if (a.isExpired) {
    return (label: 'Finalizado', color: CCColors.danger, icon: Icons.event_busy_rounded);
  }
  return (
    label: 'Mostrándose',
    color: CCColors.success,
    icon: Icons.play_circle_rounded
  );
}

class AdsScreen extends StatefulWidget {
  const AdsScreen({super.key});

  @override
  State<AdsScreen> createState() => _AdsScreenState();
}

class _AdsScreenState extends State<AdsScreen> {
  Key _key = UniqueKey();
  String? _type; // null = todos

  void _refresh() => setState(() => _key = UniqueKey());

  Future<void> _open(String path) async {
    await context.push(path);
    _refresh();
  }

  Future<void> _toggle(Ad a) async {
    try {
      await Api.setAdActive(a.id!, !a.isActive);
      if (!mounted) return;
      showSnack(context, a.isActive ? 'Anuncio pausado' : 'Anuncio activado ✅');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _delete(Ad a) async {
    final ok = await confirmDialog(context,
        title: 'Eliminar "${a.title}"',
        message: 'El anuncio dejará de mostrarse y no se podrá recuperar.',
        confirm: 'Eliminar',
        danger: true);
    if (!ok) return;
    try {
      await Api.deleteAd(a.id!);
      if (!mounted) return;
      showSnack(context, 'Anuncio eliminado');
      _refresh();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Anuncios',
            subtitle:
                'Publicidad que ven los alumnos: anuncio grande al entrar y banner inferior permanente.',
            trailing: FilledButton.icon(
              onPressed: () => _open('/admin/ads/new'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nuevo anuncio'),
            ),
          ),
          SegmentedButton<String?>(
            segments: const [
              ButtonSegment(value: null, label: Text('Todos')),
              ButtonSegment(
                  value: 'popup',
                  label: Text('Grandes'),
                  icon: Icon(Icons.fullscreen_rounded)),
              ButtonSegment(
                  value: 'banner',
                  label: Text('Banners'),
                  icon: Icon(Icons.view_day_rounded)),
            ],
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 16),
          FutureView<List<Ad>>(
            key: _key,
            load: Api.ads,
            builder: (context, all, _) {
              final ads =
                  all.where((a) => _type == null || a.adType == _type).toList();
              if (ads.isEmpty) {
                return EmptyState(
                  icon: Icons.campaign_outlined,
                  title: 'No hay anuncios',
                  message:
                      'Crea un anuncio con imagen o video y define cuándo se muestra.',
                  action: FilledButton(
                    onPressed: () => _open('/admin/ads/new'),
                    child: const Text('Crear anuncio'),
                  ),
                );
              }
              return ResponsiveGrid(
                desktop: 3,
                children: [
                  for (final a in ads)
                    _AdCard(
                      ad: a,
                      onEdit: () => _open('/admin/ads/${a.id}'),
                      onToggle: () => _toggle(a),
                      onDelete: () => _delete(a),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _AdCard extends StatelessWidget {
  final Ad ad;
  final VoidCallback onEdit, onToggle, onDelete;

  const _AdCard({
    required this.ad,
    required this.onEdit,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final st = adStatus(ad);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: ad.isPopup ? 16 / 9 : 6 / 1,
              child: Container(
                color: CCColors.primaryDark,
                child: ad.isVideo
                    // En la lista no se reproducen videos (para que cargue rápido)
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.play_circle_outline_rounded,
                                color: Colors.white70, size: 36),
                            Text('Video',
                                style: TextStyle(color: Colors.white70)),
                          ],
                        ),
                      )
                    : AdMedia(ad: ad),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(spacing: 6, runSpacing: 6, children: [
                          StatusChip(
                              label: st.label, color: st.color, icon: st.icon),
                          StatusChip(
                            label: ad.isPopup ? 'Grande' : 'Banner',
                            color: CCColors.primary,
                            icon: ad.isPopup
                                ? Icons.fullscreen_rounded
                                : Icons.view_day_rounded,
                          ),
                        ]),
                        const SizedBox(height: 8),
                        Text(ad.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          '${fmtDateTime(ad.startsAt)} → ${fmtDateTime(ad.endsAt)}',
                          style: const TextStyle(
                              color: CCColors.muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') onEdit();
                      if (v == 'toggle') onToggle();
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: 'edit', child: Text('Editar')),
                      PopupMenuItem(
                          value: 'toggle',
                          child: Text(ad.isActive ? 'Pausar' : 'Activar')),
                      const PopupMenuItem(
                          value: 'delete',
                          child: Text('Eliminar',
                              style: TextStyle(color: CCColors.danger))),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
