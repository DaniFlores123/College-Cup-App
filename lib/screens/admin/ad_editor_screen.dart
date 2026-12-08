import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/ads.dart';
import '../../widgets/common.dart';

class AdEditorScreen extends StatefulWidget {
  final String? adId;
  const AdEditorScreen({super.key, this.adId});

  @override
  State<AdEditorScreen> createState() => _AdEditorScreenState();
}

class _AdEditorScreenState extends State<AdEditorScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _url = TextEditingController();
  final _link = TextEditingController();
  late Ad _ad;

  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  String? _error;

  bool get _isNew => widget.adId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      if (_isNew) {
        final now = DateTime.now();
        final start = DateTime(now.year, now.month, now.day);
        _ad = Ad(
          startsAt: start,
          endsAt: start.add(const Duration(days: 30, hours: 23, minutes: 59)),
        );
      } else {
        final a = await Api.ad(widget.adId!);
        if (a == null) throw Exception('El anuncio no existe');
        _ad = a;
      }
      _title.text = _ad.title;
      _url.text = _ad.mediaUrl;
      _link.text = _ad.linkUrl ?? '';
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(DateTime(2020)) ? initial : DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return null;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (t == null) return null;
    return DateTime(d.year, d.month, d.day, t.hour, t.minute);
  }

  Future<void> _upload() async {
    final video = _ad.isVideo;
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions:
          video ? ['mp4', 'webm'] : ['jpg', 'jpeg', 'png', 'gif', 'webp'],
      withData: true,
    );
    final file = res?.files.single;
    if (file == null || file.bytes == null) return;
    if (file.size > 50 * 1024 * 1024) {
      if (mounted) {
        showSnack(context, 'El archivo supera 50 MB. Usa uno más liviano.',
            error: true);
      }
      return;
    }
    setState(() => _uploading = true);
    try {
      final url =
          await Api.uploadMedia(file.bytes!, file.name, folder: 'ads');
      if (mounted) setState(() => _url.text = url);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (!_ad.endsAt.isAfter(_ad.startsAt)) {
      showSnack(context, 'La fecha de cierre debe ser posterior a la de apertura',
          error: true);
      return;
    }
    _ad.title = _title.text;
    _ad.mediaUrl = _url.text.trim();
    _ad.linkUrl = _link.text.trim();

    setState(() => _saving = true);
    try {
      await Api.saveAd(_ad);
      if (!mounted) return;
      showSnack(context, 'Anuncio guardado ✅');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/admin/ads');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // Vista previa de cómo lo verá el alumno
  Widget _preview() {
    final url = _url.text.trim();
    if (url.isEmpty) {
      return Container(
        height: 120,
        decoration: BoxDecoration(
          color: CCColors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        alignment: Alignment.center,
        child: const Text('Sube un archivo o pega una URL para ver la vista previa',
            textAlign: TextAlign.center,
            style: TextStyle(color: CCColors.muted)),
      );
    }
    final previewAd = Ad(
      id: url, // la key cambia si cambia el archivo
      adType: _ad.adType,
      mediaType: _ad.mediaType,
      mediaUrl: url,
      startsAt: _ad.startsAt,
      endsAt: _ad.endsAt,
    );

    if (_ad.isPopup) {
      return AspectRatio(
        aspectRatio: 16 / 10,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Stack(children: [
            Positioned.fill(
              child: Container(
                color: Colors.black,
                child: AdMedia(key: ValueKey('p$url'), ad: previewAd),
              ),
            ),
            const Positioned(
              right: 8,
              top: 8,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.black54,
                child: Icon(Icons.close_rounded, color: Colors.white, size: 18),
              ),
            ),
          ]),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Escritorio', style: TextStyle(color: CCColors.muted, fontSize: 12)),
        const SizedBox(height: 4),
        Container(
          height: 72,
          color: CCColors.primaryDark,
          child: AdMedia(key: ValueKey('d$url'), ad: previewAd),
        ),
        const SizedBox(height: 12),
        const Text('Celular', style: TextStyle(color: CCColors.muted, fontSize: 12)),
        const SizedBox(height: 4),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 360,
            height: 56,
            color: CCColors.primaryDark,
            child: AdMedia(key: ValueKey('m$url'), ad: previewAd),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return EmptyState(
          icon: Icons.error_outline_rounded, title: 'Error', message: _error);
    }

    final sizeHint = _ad.isPopup
        ? 'Recomendado: 1920×1080 px (horizontal). En celular se ajusta sin recortarse.'
        : 'Recomendado: 1200×150 px (proporción 8:1). Se muestra completo, sin recortes, sobre fondo azul.';

    Widget dateTile(String label, DateTime value, ValueChanged<DateTime> set) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () async {
          final v = await _pickDateTime(value);
          if (v != null) setState(() => set(v));
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: const Icon(Icons.event_rounded),
          ),
          child: Text(fmtDateTime(value)),
        ),
      );
    }

    return ResponsiveBody(
      maxWidth: 860,
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/admin/ads'),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Anuncios'),
              ),
            ),
            PageHeader(
              title: _isNew ? 'Nuevo anuncio' : 'Editar anuncio',
              subtitle: 'Los anuncios se muestran a todos los alumnos.',
            ),

            _Section(
              title: '1. Tipo de anuncio',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _title,
                    decoration: const InputDecoration(
                      labelText: 'Nombre interno (ej. Campamento diciembre)',
                    ),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Escribe un nombre' : null,
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: 'popup',
                          label: Text('Grande (al entrar)'),
                          icon: Icon(Icons.fullscreen_rounded)),
                      ButtonSegment(
                          value: 'banner',
                          label: Text('Banner inferior'),
                          icon: Icon(Icons.view_day_rounded)),
                    ],
                    selected: {_ad.adType},
                    onSelectionChanged: (s) =>
                        setState(() => _ad.adType = s.first),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _ad.isPopup
                        ? 'Ocupa casi toda la pantalla cuando el alumno entra (una vez por sesión) y tiene una "X" para cerrarlo.'
                        : 'Franja fija de poca altura en la parte inferior, siempre visible. Si hay varios activos, rotan cada 10 segundos.',
                    style: const TextStyle(color: CCColors.muted, fontSize: 13),
                  ),
                ],
              ),
            ),

            _Section(
              title: '2. Imagen o video',
              subtitle: 'Los videos se reproducen solos, en bucle y sin audio.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                          value: 'image',
                          label: Text('Imagen'),
                          icon: Icon(Icons.image_rounded)),
                      ButtonSegment(
                          value: 'video',
                          label: Text('Video'),
                          icon: Icon(Icons.videocam_rounded)),
                    ],
                    selected: {_ad.mediaType},
                    onSelectionChanged: (s) => setState(() {
                      if (_ad.mediaType != s.first) _url.clear();
                      _ad.mediaType = s.first;
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: _url,
                        decoration: InputDecoration(
                          labelText: _ad.isVideo
                              ? 'URL del video (.mp4)'
                              : 'URL de la imagen',
                          isDense: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Sube un archivo o pega una URL'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonalIcon(
                      onPressed: _uploading ? null : _upload,
                      icon: _uploading
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.upload_rounded),
                      label: Text(context.isMobile ? 'Subir' : 'Subir archivo'),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  Text(sizeHint,
                      style:
                          const TextStyle(color: CCColors.muted, fontSize: 12)),
                  const SizedBox(height: 16),
                  const Text('Vista previa',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  _preview(),
                ],
              ),
            ),

            _Section(
              title: '3. Enlace (opcional)',
              subtitle: 'Si lo llenas, al tocar el anuncio se abre esta página.',
              child: TextFormField(
                controller: _link,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'https://www.collegecup-ca.com/...',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
              ),
            ),

            _Section(
              title: '4. Periodo de publicación',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  dateTile('Se muestra desde', _ad.startsAt,
                      (v) => _ad.startsAt = v),
                  const SizedBox(height: 14),
                  dateTile('Se muestra hasta', _ad.endsAt,
                      (v) => _ad.endsAt = v),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _ad.isActive,
                    onChanged: (v) => setState(() => _ad.isActive = v),
                    title: const Text('Activo',
                        style: TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(_ad.isActive
                        ? 'Se mostrará dentro del periodo'
                        : 'Pausado: no se muestra aunque esté en el periodo'),
                  ),
                ],
              ),
            ),

            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/admin/ads'),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed: _saving || _uploading ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_rounded),
                  label: const Text('Guardar anuncio'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const _Section({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Card(
        child: Padding(
          padding: EdgeInsets.all(context.isMobile ? 16 : 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: CCColors.primary)),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(subtitle!,
                      style:
                          const TextStyle(color: CCColors.muted, fontSize: 13)),
                ),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
