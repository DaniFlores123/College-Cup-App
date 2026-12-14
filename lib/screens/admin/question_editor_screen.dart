import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/question_scope.dart';

class QuestionEditorScreen extends StatefulWidget {
  final String? questionId;
  final String? categoryId;
  final String? groupId;
  const QuestionEditorScreen(
      {super.key, this.questionId, this.categoryId, this.groupId});

  @override
  State<QuestionEditorScreen> createState() => _QuestionEditorScreenState();
}

class _QuestionEditorScreenState extends State<QuestionEditorScreen> {
  final _form = GlobalKey<FormState>();
  List<CategoryItem> _cats = [];
  List<QuestionGroup> _groups = [];
  late Question _q;
  final List<String> _removedOptionIds = [];

  final _statement = TextEditingController();
  final _explanation = TextEditingController();
  final _mediaUrl = TextEditingController();
  final List<TextEditingController> _optCtrls = [];

  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;
  bool _generating = false;
  String? _error;

  bool get _isNew => widget.questionId == null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _statement.dispose();
    _explanation.dispose();
    _mediaUrl.dispose();
    for (final c in _optCtrls) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      _cats = await Api.categories();
      _groups = await Api.questionGroups();
      if (_isNew) {
        // Por defecto: compartida en el grupo de la categoría elegida
        // (o en el grupo indicado / el primero que exista).
        final cat = categoryById(_cats, widget.categoryId);
        String? groupId = widget.groupId ?? cat?.groupId;
        if (groupId == null && widget.categoryId == null && _groups.isNotEmpty) {
          groupId = _groups.first.id;
        }
        _q = Question(
          groupId: groupId,
          categoryId: cat?.id ??
              (groupId == null && _cats.isNotEmpty ? _cats.first.id : ''),
          options: [
            QuestionOption(isCorrect: true),
            QuestionOption(),
            QuestionOption(),
            QuestionOption(),
          ],
        );
      } else {
        final q = await Api.question(widget.questionId!);
        if (q == null) throw Exception('La pregunta no existe');
        _q = q;
      }
      _statement.text = _q.statement;
      _explanation.text = _q.explanation ?? '';
      _mediaUrl.text = _q.mediaUrl ?? '';
      for (final o in _q.options) {
        _optCtrls.add(TextEditingController(text: o.content));
      }
    } catch (e) {
      _error = friendlyError(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _addOption() {
    if (_q.options.length >= 6) return;
    setState(() {
      _q.options.add(QuestionOption());
      _optCtrls.add(TextEditingController());
    });
  }

  void _removeOption(int i) {
    if (_q.options.length <= 2) {
      showSnack(context, 'Una pregunta necesita al menos 2 opciones', error: true);
      return;
    }
    setState(() {
      final o = _q.options.removeAt(i);
      if (o.id != null) _removedOptionIds.add(o.id!);
      _optCtrls.removeAt(i).dispose();
      if (!_q.options.any((o) => o.isCorrect)) _q.options.first.isCorrect = true;
    });
  }

  void _setCorrect(int i) {
    setState(() {
      for (var j = 0; j < _q.options.length; j++) {
        _q.options[j].isCorrect = j == i;
      }
    });
  }

  /// Genera las opciones B, C y D con IA a partir de la pregunta,
  /// la imagen (si hay) y la respuesta correcta escrita en la opción A.
  Future<void> _autocomplete() async {
    final statement = _statement.text.trim();
    final correct = _optCtrls.isEmpty ? '' : _optCtrls[0].text.trim();
    if (statement.isEmpty) {
      showSnack(context, 'Primero escribe la pregunta', error: true);
      return;
    }
    if (correct.isEmpty) {
      showSnack(context, 'Escribe la respuesta correcta en la opción A',
          error: true);
      return;
    }
    // Cuántas opciones incorrectas generar: todas las casillas menos la A
    final count = _q.options.length - 1;
    if (count < 1) {
      showSnack(context, 'Agrega al menos una opción además de la A',
          error: true);
      return;
    }
    final lastLetter = String.fromCharCode(65 + count);
    final hasOthers = _optCtrls.skip(1).any((c) => c.text.trim().isNotEmpty);
    if (hasOthers) {
      final ok = await confirmDialog(
        context,
        title: 'Reemplazar opciones',
        message:
            count == 1
                ? 'La opción B se reemplazará por la que genere la IA. ¿Continuar?'
                : 'Las opciones B a $lastLetter se reemplazarán por las que genere la IA. ¿Continuar?',
        confirm: 'Reemplazar',
      );
      if (!ok) return;
    }

    setState(() => _generating = true);
    try {
      // Contexto de edad/nivel para la IA
      String? category;
      if (_q.isShared) {
        final g = groupById(_groups, _q.groupId);
        final names =
            categoriesOfGroup(_cats, _q.groupId!).map((c) => c.name).join(', ');
        category = g == null
            ? null
            : '${g.name}${names.isEmpty ? '' : ' (categorías: $names)'}';
      } else {
        category = categoryById(_cats, _q.categoryId)?.name;
      }
      final url = _mediaUrl.text.trim();
      final type = url.isEmpty
          ? null
          : (_q.mediaType ?? (MediaView.isVideoUrl(url) ? 'video' : 'image'));

      final generated = await Api.generateDistractors(
        statement: statement,
        correctAnswer: correct,
        count: count,
        mediaType: type,
        mediaUrl: url.isEmpty ? null : url,
        category: category,
      );
      if (!mounted) return;

      setState(() {
        // A = correcta; el resto de casillas se llena con lo que generó la IA
        for (var i = 0; i < _q.options.length; i++) {
          _q.options[i].isCorrect = i == 0;
        }
        for (var i = 0; i < count && i + 1 < _optCtrls.length; i++) {
          _optCtrls[i + 1].text = generated[i];
        }
      });
      showSnack(context, '✨ Opciones generadas. Revísalas antes de guardar.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<String?> _pickAndUpload({required bool video}) async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions:
          video ? ['mp4', 'webm', 'mov'] : ['jpg', 'jpeg', 'png', 'gif', 'webp'],
      withData: true,
    );
    final file = res?.files.single;
    if (file == null || file.bytes == null) return null;
    if (file.size > 50 * 1024 * 1024) {
      if (mounted) {
        showSnack(context, 'El archivo supera 50 MB. Usa un archivo más liviano.',
            error: true);
      }
      return null;
    }
    setState(() => _uploading = true);
    try {
      return await Api.uploadMedia(file.bytes!, file.name);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
      return null;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_q.isShared ? (_q.groupId ?? '').isEmpty : _q.categoryId.isEmpty) {
      showSnack(context, 'Elige un grupo o una categoría', error: true);
      return;
    }
    for (var i = 0; i < _q.options.length; i++) {
      _q.options[i].content = _optCtrls[i].text;
    }
    final valid = _q.options
        .where((o) => o.content.trim().isNotEmpty || (o.mediaUrl ?? '').isNotEmpty);
    if (valid.length != _q.options.length) {
      showSnack(context, 'Todas las opciones deben tener texto', error: true);
      return;
    }
    if (_q.options.where((o) => o.isCorrect).length != 1) {
      showSnack(context, 'Marca exactamente una respuesta correcta', error: true);
      return;
    }

    _q.statement = _statement.text;
    _q.explanation = _explanation.text;
    _q.mediaUrl = _mediaUrl.text.trim();
    if (_q.mediaUrl!.isNotEmpty && _q.mediaType == null) {
      _q.mediaType = MediaView.isVideoUrl(_q.mediaUrl!) ? 'video' : 'image';
    }

    setState(() => _saving = true);
    try {
      await Api.saveQuestion(_q, removedOptionIds: _removedOptionIds);
      if (!mounted) return;
      showSnack(context, 'Pregunta guardada ✅');
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/admin/questions');
      }
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// ¿Quién puede usar la pregunta? Un grupo completo o una sola categoría.
  Widget _scopeSelector() {
    final shared = _q.isShared;
    final groupCats =
        shared ? categoriesOfGroup(_cats, _q.groupId!) : <CategoryItem>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_groups.isNotEmpty) ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                  value: true,
                  label: Text('Compartida en un grupo'),
                  icon: Icon(Icons.groups_rounded)),
              ButtonSegment(
                  value: false,
                  label: Text('Solo una categoría'),
                  icon: Icon(Icons.person_pin_rounded)),
            ],
            selected: {shared},
            onSelectionChanged: (s) => setState(() {
              if (s.first) {
                final cat = categoryById(_cats, _q.categoryId);
                _q.groupId = cat?.groupId ?? _groups.first.id;
              } else {
                final prevGroup = _q.groupId;
                _q.groupId = null;
                if (_q.categoryId.isEmpty) {
                  final inGroup = prevGroup == null
                      ? <CategoryItem>[]
                      : categoriesOfGroup(_cats, prevGroup);
                  _q.categoryId = inGroup.isNotEmpty
                      ? inGroup.first.id
                      : (_cats.isEmpty ? '' : _cats.first.id);
                }
              }
            }),
          ),
          const SizedBox(height: 14),
        ],
        if (shared)
          DropdownButtonFormField<String>(
            key: const ValueKey('scope-group'),
            initialValue: _q.groupId,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: 'Grupo',
              prefixIcon: const Icon(Icons.groups_rounded),
              helperText: groupCats.isEmpty
                  ? 'Este grupo aún no tiene categorías'
                  : 'La podrán usar: ${groupCats.map((c) => c.name).join(', ')}',
              helperMaxLines: 2,
            ),
            items: [
              for (final g in _groups)
                DropdownMenuItem(value: g.id, child: Text(g.name)),
            ],
            onChanged: (v) => setState(() => _q.groupId = v),
            validator: (v) => v == null ? 'Selecciona un grupo' : null,
          )
        else
          DropdownButtonFormField<String>(
            key: const ValueKey('scope-cat'),
            initialValue: _q.categoryId.isEmpty ? null : _q.categoryId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Categoría',
              prefixIcon: Icon(Icons.category_outlined),
              helperText: 'Solo la podrá usar esta categoría',
            ),
            items: [
              for (final c in _cats)
                DropdownMenuItem(value: c.id, child: Text(c.name)),
            ],
            onChanged: (v) => setState(() => _q.categoryId = v ?? ''),
            validator: (v) => v == null ? 'Selecciona una categoría' : null,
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

    final t = Theme.of(context).textTheme;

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
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go('/admin/questions'),
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Banco de preguntas'),
              ),
            ),
            PageHeader(
                title: _isNew ? 'Nueva pregunta' : 'Editar pregunta',
                subtitle: 'Opción múltiple con una sola respuesta correcta.'),

            // -------------------------------------------------- Datos
            _Section(
              title: '1. Pregunta',
              child: Column(children: [
                _scopeSelector(),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _statement,
                  minLines: 2,
                  maxLines: 6,
                  decoration: const InputDecoration(
                    labelText: 'Enunciado de la pregunta',
                    alignLabelWithHint: true,
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe la pregunta' : null,
                ),
                const SizedBox(height: 14),
                Row(children: [
                  const Text('Puntos:'),
                  const SizedBox(width: 12),
                  IconButton.outlined(
                    onPressed: _q.points > 1
                        ? () => setState(() => _q.points--)
                        : null,
                    icon: const Icon(Icons.remove),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Text('${_q.points}',
                        style: t.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700)),
                  ),
                  IconButton.outlined(
                    onPressed: _q.points < 10
                        ? () => setState(() => _q.points++)
                        : null,
                    icon: const Icon(Icons.add),
                  ),
                  const Spacer(),
                  if (!context.isMobile) const Text('Activa'),
                  Switch(
                    value: _q.isActive,
                    onChanged: (v) => setState(() => _q.isActive = v),
                  ),
                ]),
              ]),
            ),

            // -------------------------------------------------- Multimedia
            _Section(
              title: '2. Imagen o video (opcional)',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String?>(
                    segments: const [
                      ButtonSegment(
                          value: null,
                          label: Text('Ninguno'),
                          icon: Icon(Icons.block)),
                      ButtonSegment(
                          value: 'image',
                          label: Text('Imagen'),
                          icon: Icon(Icons.image_rounded)),
                      ButtonSegment(
                          value: 'video',
                          label: Text('Video'),
                          icon: Icon(Icons.videocam_rounded)),
                    ],
                    selected: {_q.mediaType},
                    onSelectionChanged: (s) => setState(() {
                      _q.mediaType = s.first;
                      if (s.first == null) _mediaUrl.clear();
                    }),
                  ),
                  if (_q.mediaType != null) ...[
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(
                        child: TextFormField(
                          controller: _mediaUrl,
                          decoration: InputDecoration(
                            labelText: 'URL del ${_q.mediaType == 'video' ? 'video (.mp4)' : 'archivo'}',
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.tonalIcon(
                        onPressed: _uploading
                            ? null
                            : () async {
                                final url = await _pickAndUpload(
                                    video: _q.mediaType == 'video');
                                if (url != null) {
                                  setState(() => _mediaUrl.text = url);
                                }
                              },
                        icon: _uploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.upload_rounded),
                        label: Text(context.isMobile ? 'Subir' : 'Subir archivo'),
                      ),
                    ]),
                    if (_mediaUrl.text.trim().isNotEmpty) ...[
                      const SizedBox(height: 14),
                      MediaView(
                        key: ValueKey(_mediaUrl.text),
                        type: _q.mediaType,
                        url: _mediaUrl.text.trim(),
                        maxHeight: 260,
                      ),
                    ],
                  ],
                ],
              ),
            ),

            // -------------------------------------------------- Opciones
            _Section(
              title: '3. Opciones de respuesta',
              subtitle:
                  'La opción A es la respuesta correcta. Toca el círculo si quieres marcar otra.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ------------------------------ Autocompletar con IA
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF6C4AB6).withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                          color: const Color(0xFF6C4AB6)
                              .withValues(alpha: 0.25)),
                    ),
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 470),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.auto_awesome_rounded,
                                  color: Color(0xFF6C4AB6)),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Escribe la pregunta y SOLO la respuesta correcta en la opción A. '
                                  '${_q.options.length <= 2 ? 'La IA generará la opción B.' : 'La IA generará las opciones B a ${String.fromCharCode(64 + _q.options.length)}.'} '
                                  'Agrega o quita opciones antes para cambiar cuántas genera.',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF6C4AB6),
                          ),
                          onPressed: _generating || _uploading
                              ? null
                              : _autocomplete,
                          icon: _generating
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.auto_awesome_rounded),
                          label: Text(_generating
                              ? 'Generando…'
                              : 'Autocompletar con IA'),
                        ),
                      ],
                    ),
                  ),
                  for (var i = 0; i < _q.options.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(children: [
                        IconButton(
                          tooltip: 'Marcar como correcta',
                          onPressed: () => _setCorrect(i),
                          icon: Icon(
                            _q.options[i].isCorrect
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            color: _q.options[i].isCorrect
                                ? CCColors.success
                                : CCColors.muted,
                            size: 28,
                          ),
                        ),
                        Expanded(
                          child: TextFormField(
                            controller: _optCtrls[i],
                            decoration: InputDecoration(
                              labelText:
                                  'Opción ${String.fromCharCode(65 + i)}',
                              isDense: true,
                              filled: true,
                              fillColor: _q.options[i].isCorrect
                                  ? CCColors.success.withValues(alpha: 0.07)
                                  : Colors.white,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Quitar',
                          onPressed: () => _removeOption(i),
                          icon: const Icon(Icons.delete_outline_rounded),
                        ),
                      ]),
                    ),
                  if (_q.options.length < 6)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _addOption,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Agregar opción'),
                      ),
                    ),
                ],
              ),
            ),

            // -------------------------------------------------- Explicación
            _Section(
              title: '4. Explicación (opcional)',
              subtitle: 'El alumno la verá al revisar su resultado.',
              child: TextFormField(
                controller: _explanation,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  hintText: 'Ej. La respuesta correcta es B porque…',
                ),
              ),
            ),

            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton(
                  onPressed: () => context.canPop()
                      ? context.pop()
                      : context.go('/admin/questions'),
                  child: const Text('Cancelar'),
                ),
                FilledButton.icon(
                  onPressed:
                      _saving || _uploading || _generating ? null : _save,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.save_rounded),
                  label: const Text('Guardar pregunta'),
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
