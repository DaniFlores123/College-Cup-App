import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/api.dart';
import '../theme/app_theme.dart';

// ------------------------------------------------------------ Breakpoints
extension Responsive on BuildContext {
  double get width => MediaQuery.sizeOf(this).width;
  bool get isMobile => width < 600;
  bool get isTablet => width >= 600 && width < 1000;
  bool get isDesktop => width >= 1000;
}

/// Centra el contenido con ancho máximo y márgenes adaptables.
class ResponsiveBody extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  final bool scroll;

  const ResponsiveBody({
    super.key,
    required this.child,
    this.maxWidth = 1100,
    this.scroll = true,
  });

  @override
  Widget build(BuildContext context) {
    final pad = context.isMobile ? 16.0 : 28.0;
    final content = Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: EdgeInsets.all(pad), child: child),
      ),
    );
    return scroll ? SingleChildScrollView(child: content) : content;
  }
}

// ------------------------------------------------------------------- Logo
class CCLogo extends StatelessWidget {
  final double size;
  final bool light;
  final bool showText;

  const CCLogo({super.key, this.size = 40, this.light = false, this.showText = true});

  @override
  Widget build(BuildContext context) {
    final color = light ? Colors.white : CCColors.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/logo.png',
          height: size,
          errorBuilder: (_, __, ___) => Container(
            width: size,
            height: size,
            decoration: const BoxDecoration(
              color: CCColors.accent,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.emoji_events_rounded,
                color: CCColors.primaryDark, size: size * 0.6),
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 10),
          Text(
            'College Cup',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: size * 0.5,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ],
    );
  }
}

// -------------------------------------------------------------- Headings
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;

  const PageHeader({super.key, required this.title, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title,
            style: (context.isMobile ? t.headlineSmall : t.headlineMedium)
                ?.copyWith(fontWeight: FontWeight.w700, color: CCColors.primary)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: t.bodyMedium?.copyWith(color: CCColors.muted)),
        ],
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: trailing == null
          ? texts
          : Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 12,
              children: [texts, trailing!],
            ),
    );
  }
}

// ----------------------------------------------------------- Action card
/// Tarjeta grande tipo "botón" para los menús principales.
class ActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color color;
  final String? badge;

  const ActionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.color = CCColors.primary,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final disabled = onTap == null;
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(title,
                              style: t.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          StatusChip(label: badge!, color: CCColors.success),
                        ],
                      ]),
                      const SizedBox(height: 4),
                      Text(subtitle,
                          style: t.bodySmall?.copyWith(color: CCColors.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: CCColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Grid responsivo: 1 columna en móvil, 2 en tablet, [desktop] en escritorio.
class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final int desktop;
  final double spacing;

  const ResponsiveGrid(
      {super.key, required this.children, this.desktop = 3, this.spacing = 16});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth < 600 ? 1 : (c.maxWidth < 950 ? 2 : desktop);
      final w = (c.maxWidth - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [for (final ch in children) SizedBox(width: w, child: ch)],
      );
    });
  }
}

// --------------------------------------------------------------- Chips
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;

  const StatusChip({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
        ],
        Text(label,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

Color levelColor(double pct) {
  if (pct >= 90) return CCColors.success;
  if (pct >= 75) return const Color(0xFF2E7DD7);
  if (pct >= 60) return CCColors.warning;
  return CCColors.danger;
}

// ----------------------------------------------------------- Score ring
class ScoreRing extends StatelessWidget {
  final double percentage;
  final double size;

  const ScoreRing({super.key, required this.percentage, this.size = 120});

  @override
  Widget build(BuildContext context) {
    final color = levelColor(percentage);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(fit: StackFit.expand, children: [
        CircularProgressIndicator(
          value: (percentage / 100).clamp(0.0, 1.0),
          strokeWidth: size * 0.09,
          backgroundColor: color.withValues(alpha: 0.15),
          valueColor: AlwaysStoppedAnimation(color),
          strokeCap: StrokeCap.round,
        ),
        Center(
          child: Text(
            '${percentage.toStringAsFixed(percentage % 1 == 0 ? 0 : 1)}%',
            style: TextStyle(
              fontSize: size * 0.22,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ]),
    );
  }
}

// ------------------------------------------------------ Empty / Error
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: CCColors.primary.withValues(alpha: 0.07),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 44, color: CCColors.primary),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(message!,
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(color: CCColors.muted)),
          ],
          if (action != null) ...[const SizedBox(height: 18), action!],
        ]),
      ),
    );
  }
}

/// Carga datos de forma asíncrona con estados de carga / error / reintento.
class FutureView<T> extends StatefulWidget {
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload)
      builder;

  const FutureView({super.key, required this.load, required this.builder});

  @override
  State<FutureView<T>> createState() => _FutureViewState<T>();
}

class _FutureViewState<T> extends State<FutureView<T>> {
  late Future<T> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.load();
  }

  void _reload() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(48),
              child: CircularProgressIndicator(),
            ),
          );
        }
        if (snap.hasError) {
          return EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Algo salió mal',
            message: friendlyError(snap.error),
            action: FilledButton.icon(
              onPressed: _reload,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          );
        }
        return widget.builder(context, snap.data as T, _reload);
      },
    );
  }
}

// -------------------------------------------------------------- Helpers
void showSnack(BuildContext context, String msg, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? CCColors.danger : CCColors.primaryDark,
    ));
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Confirmar',
  bool danger = false,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancelar')),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(backgroundColor: CCColors.danger)
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

// ---------------------------------------------------------------- Media
/// Muestra una imagen o un video (según [type]) de forma responsiva.
class MediaView extends StatelessWidget {
  final String? type;
  final String? url;
  final double maxHeight;

  const MediaView({super.key, this.type, this.url, this.maxHeight = 360});

  static bool isVideoUrl(String url) =>
      RegExp(r'\.(mp4|webm|mov|m4v)(\?|$)', caseSensitive: false).hasMatch(url);

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) return const SizedBox.shrink();
    final isVideo = type == 'video' || (type == null && isVideoUrl(url!));
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: isVideo
            ? _VideoBox(url: url!)
            : Image.network(
                url!,
                fit: BoxFit.contain,
                loadingBuilder: (c, child, p) => p == null
                    ? child
                    : const SizedBox(
                        height: 160,
                        child: Center(child: CircularProgressIndicator())),
                errorBuilder: (_, __, ___) => Container(
                  height: 120,
                  color: Colors.black12,
                  alignment: Alignment.center,
                  child: const Text('No se pudo cargar la imagen'),
                ),
              ),
      ),
    );
  }
}

class _VideoBox extends StatefulWidget {
  final String url;
  const _VideoBox({required this.url});

  @override
  State<_VideoBox> createState() => _VideoBoxState();
}

class _VideoBoxState extends State<_VideoBox> {
  late final VideoPlayerController _c;
  bool _ready = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _c.initialize().then((_) {
      if (mounted) setState(() => _ready = true);
    }).catchError((_) {
      if (mounted) setState(() => _error = true);
    });
    _c.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_error) {
      return Container(
        height: 120,
        color: Colors.black12,
        alignment: Alignment.center,
        child: const Text('No se pudo cargar el video'),
      );
    }
    if (!_ready) {
      return const SizedBox(
          height: 200, child: Center(child: CircularProgressIndicator()));
    }
    return AspectRatio(
      aspectRatio: _c.value.aspectRatio,
      child: Stack(alignment: Alignment.center, children: [
        VideoPlayer(_c),
        Positioned.fill(
          child: GestureDetector(
          onTap: () => _c.value.isPlaying ? _c.pause() : _c.play(),
          child: AnimatedOpacity(
            opacity: _c.value.isPlaying ? 0 : 1,
            duration: const Duration(milliseconds: 200),
            child: Container(
              color: Colors.black26,
              alignment: Alignment.center,
              child: const Icon(Icons.play_circle_fill_rounded,
                  size: 72, color: Colors.white),
            ),
          ),
        ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: VideoProgressIndicator(
            _c,
            allowScrubbing: true,
            colors: const VideoProgressColors(playedColor: CCColors.accent),
          ),
        ),
      ]),
    );
  }
}
