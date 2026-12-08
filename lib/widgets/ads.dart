import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../models/models.dart';
import '../services/api.dart';
import '../services/auth_state.dart';
import '../theme/app_theme.dart';
import '../utils/web_helpers.dart';
import 'common.dart';

void _openLink(Ad ad) {
  final url = ad.linkUrl;
  if (url != null && url.trim().isNotEmpty) openUrl(url.trim());
}

/// Muestra la imagen o el video de un anuncio.
/// Los videos se reproducen solos, en bucle y SIN audio.
class AdMedia extends StatefulWidget {
  final Ad ad;
  final BoxFit fit;
  const AdMedia({super.key, required this.ad, this.fit = BoxFit.contain});

  @override
  State<AdMedia> createState() => _AdMediaState();
}

class _AdMediaState extends State<AdMedia> {
  VideoPlayerController? _c;
  bool _ready = false;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    if (widget.ad.isVideo) {
      final c = VideoPlayerController.networkUrl(
        Uri.parse(widget.ad.mediaUrl),
        videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
      );
      _c = c;
      c.initialize().then((_) async {
        await c.setVolume(0); // sin audio (también permite autoplay en web)
        await c.setLooping(true);
        await c.play();
        if (mounted) setState(() => _ready = true);
      }).catchError((_) {
        if (mounted) setState(() => _error = true);
      });
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  Widget _placeholder(IconData icon) => Container(
        color: CCColors.primaryDark,
        alignment: Alignment.center,
        child: Icon(icon, color: Colors.white38),
      );

  @override
  Widget build(BuildContext context) {
    if (!widget.ad.isVideo) {
      return Image.network(
        widget.ad.mediaUrl,
        fit: widget.fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, __, ___) => _placeholder(Icons.broken_image_rounded),
      );
    }
    if (_error) return _placeholder(Icons.videocam_off_rounded);
    if (!_ready) {
      return Container(
        color: CCColors.primaryDark,
        alignment: Alignment.center,
        child: const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white54),
        ),
      );
    }
    final size = _c!.value.size;
    return SizedBox.expand(
      child: ClipRect(
        child: FittedBox(
          fit: widget.fit,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: VideoPlayer(_c!),
          ),
        ),
      ),
    );
  }
}

class _AdTag extends StatelessWidget {
  const _AdTag();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text('Anuncio',
            style: TextStyle(color: Colors.white, fontSize: 10)),
      );
}

// =====================================================================
//  BANNER INFERIOR (permanente, poca altura, todo el ancho)
// =====================================================================
class AdBanner extends StatefulWidget {
  const AdBanner({super.key});

  /// Alto del banner según el tamaño de pantalla.
  static double heightFor(BuildContext context) => context.isMobile ? 56 : 72;

  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  List<Ad> _ads = [];
  int _index = 0;
  Timer? _rotate;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    // Vuelve a consultar cada 5 min por si cambió la programación.
    _refresh = Timer.periodic(const Duration(minutes: 5), (_) => _load());
    // Si hay varios banners activos, rota cada 10 segundos.
    _rotate = Timer.periodic(const Duration(seconds: 10), (_) {
      if (mounted && _ads.length > 1) setState(() => _index++);
    });
  }

  Future<void> _load() async {
    try {
      final ads = await Api.activeAds(type: 'banner');
      if (mounted) setState(() => _ads = ads);
    } catch (_) {
      // Si falla, simplemente no se muestra el banner.
    }
  }

  @override
  void dispose() {
    _rotate?.cancel();
    _refresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = _ads.where((a) => a.isLive).toList();
    if (live.isEmpty) return const SizedBox.shrink();
    final ad = live[_index % live.length];
    final hasLink = (ad.linkUrl ?? '').trim().isNotEmpty;

    return Material(
      color: CCColors.primaryDark,
      child: InkWell(
        onTap: hasLink ? () => _openLink(ad) : null,
        child: SizedBox(
          width: double.infinity,
          height: AdBanner.heightFor(context),
          child: Stack(children: [
            Positioned.fill(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: AdMedia(key: ValueKey(ad.id), ad: ad),
              ),
            ),
            const Positioned(left: 6, top: 4, child: _AdTag()),
          ]),
        ),
      ),
    );
  }
}

// =====================================================================
//  ANUNCIO GRANDE (emergente al entrar, con "X" para cerrar)
// =====================================================================
Future<void> showPopupAd(BuildContext context, Ad ad) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => _PopupAdDialog(ad: ad),
  );
}

class _PopupAdDialog extends StatelessWidget {
  final Ad ad;
  const _PopupAdDialog({required this.ad});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final mobile = context.isMobile;
    final w = min(screen.width * (mobile ? 0.94 : 0.88), 1200.0);
    final h = screen.height * (mobile ? 0.82 : 0.86);
    final hasLink = (ad.linkUrl ?? '').trim().isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.zero,
      child: SizedBox(
        width: w,
        height: h,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(children: [
            Positioned.fill(
              child: Container(
                color: Colors.black,
                child: GestureDetector(
                  onTap: hasLink ? () => _openLink(ad) : null,
                  child: MouseRegion(
                    cursor: hasLink
                        ? SystemMouseCursors.click
                        : SystemMouseCursors.basic,
                    child: AdMedia(ad: ad),
                  ),
                ),
              ),
            ),
            const Positioned(left: 12, top: 12, child: _AdTag()),
            // Botón X para cerrar (arriba a la derecha)
            Positioned(
              right: 10,
              top: 10,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  tooltip: 'Cerrar',
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
            if (hasLink)
              Positioned(
                bottom: 16,
                left: 0,
                right: 0,
                child: Center(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: CCColors.accent,
                      foregroundColor: CCColors.primaryDark,
                    ),
                    onPressed: () => _openLink(ad),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Ver más'),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Muestra el anuncio grande una sola vez por sesión, cuando el alumno entra.
class PopupAdLauncher extends StatefulWidget {
  final Widget child;
  const PopupAdLauncher({super.key, required this.child});

  @override
  State<PopupAdLauncher> createState() => _PopupAdLauncherState();
}

class _PopupAdLauncherState extends State<PopupAdLauncher> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeShow());
  }

  Future<void> _maybeShow() async {
    final auth = AppAuth.instance;
    if (auth.adPopupShown) return;
    auth.adPopupShown = true;
    try {
      final ads =
          (await Api.activeAds(type: 'popup')).where((a) => a.isLive).toList();
      if (ads.isEmpty || !mounted) return;
      // Si hay varios activos, se muestra uno al azar.
      final ad = ads[Random().nextInt(ads.length)];
      await showPopupAd(context, ad);
    } catch (_) {
      // Si falla la carga, la app sigue normal sin anuncio.
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
