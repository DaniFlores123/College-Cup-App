import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/models.dart';

/// Todas las llamadas a Supabase en un solo lugar.
class Api {
  static SupabaseClient get sb => Supabase.instance.client;
  static String? get uid => sb.auth.currentUser?.id;

  static String get _siteUrl => kIsWeb ? Uri.base.origin : '';

  // ------------------------------------------------------------------ AUTH
  static Future<void> signIn(String email, String password) =>
      sb.auth.signInWithPassword(email: email.trim(), password: password);

  static Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String categoryId,
  }) async {
    await sb.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'name': name.trim(), 'category_id': categoryId},
      emailRedirectTo: kIsWeb ? _siteUrl : null,
    );
  }

  static Future<void> sendPasswordReset(String email) =>
      sb.auth.resetPasswordForEmail(
        email.trim(),
        redirectTo: kIsWeb ? '$_siteUrl/?recovery=1' : null,
      );

  static Future<void> updatePassword(String password) =>
      sb.auth.updateUser(UserAttributes(password: password));

  static Future<void> updateMyName(String name) async {
    await sb.from('profiles').update({'name': name.trim()}).eq('id', uid!);
  }

  // ------------------------------------------------------------------ ADS
  /// Anuncios vigentes de un tipo ('popup' o 'banner') para los alumnos.
  static Future<List<Ad>> activeAds({required String type}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final data = await sb
        .from('ads')
        .select()
        .eq('ad_type', type)
        .eq('is_active', true)
        .lte('starts_at', now)
        .gte('ends_at', now)
        .order('created_at', ascending: false);
    return data.map(Ad.fromMap).toList();
  }

  /// Todos los anuncios (administradores).
  static Future<List<Ad>> ads() async {
    final data =
        await sb.from('ads').select().order('starts_at', ascending: false);
    return data.map(Ad.fromMap).toList();
  }

  static Future<Ad?> ad(String id) async {
    final data = await sb.from('ads').select().eq('id', id).maybeSingle();
    return data == null ? null : Ad.fromMap(data);
  }

  static Future<void> saveAd(Ad a) async {
    final row = {
      'title': a.title.trim(),
      'ad_type': a.adType,
      'media_type': a.mediaType,
      'media_url': a.mediaUrl.trim(),
      'link_url': (a.linkUrl ?? '').trim().isEmpty ? null : a.linkUrl!.trim(),
      'starts_at': a.startsAt.toUtc().toIso8601String(),
      'ends_at': a.endsAt.toUtc().toIso8601String(),
      'is_active': a.isActive,
    };
    if (a.id == null) {
      await sb.from('ads').insert(row);
    } else {
      await sb.from('ads').update(row).eq('id', a.id!);
    }
  }

  static Future<void> setAdActive(String id, bool active) =>
      sb.from('ads').update({'is_active': active}).eq('id', id);

  static Future<void> deleteAd(String id) =>
      sb.from('ads').delete().eq('id', id);

  // ------------------------------------------------------------ CATEGORIES
  static Future<List<CategoryItem>> categories() async {
    final data = await sb.from('categories').select().order('name');
    return data.map(CategoryItem.fromMap).toList();
  }

  static Future<void> saveCategory(
      {String? id,
      required String name,
      String? description,
      String? groupId}) async {
    final row = {
      'name': name.trim(),
      'description':
          (description ?? '').trim().isEmpty ? null : description!.trim(),
      'group_id': groupId,
    };
    if (id == null) {
      await sb.from('categories').insert(row);
    } else {
      await sb.from('categories').update(row).eq('id', id);
    }
  }

  static Future<void> deleteCategory(String id) =>
      sb.from('categories').delete().eq('id', id);

  // -------------------------------------------------------- QUESTION GROUPS
  /// Grupos de preguntas compartidas (vacío si aún no se ejecutó el SQL).
  static Future<List<QuestionGroup>> questionGroups() async {
    try {
      final data = await sb.from('question_groups').select().order('name');
      return data.map(QuestionGroup.fromMap).toList();
    } on PostgrestException {
      return [];
    }
  }

  static Future<void> saveQuestionGroup(
      {String? id, required String name, String? description}) async {
    final row = {
      'name': name.trim(),
      'description':
          (description ?? '').trim().isEmpty ? null : description!.trim(),
    };
    if (id == null) {
      await sb.from('question_groups').insert(row);
    } else {
      await sb.from('question_groups').update(row).eq('id', id);
    }
  }

  static Future<void> deleteQuestionGroup(String id) async {
    try {
      await sb.from('question_groups').delete().eq('id', id);
    } on PostgrestException {
      throw Exception(
          'No se puede eliminar: este grupo tiene preguntas compartidas. '
          'Cámbialas a otro grupo o a una categoría primero.');
    }
  }

  // ------------------------------------------------------------- QUESTIONS
  static Future<List<Question>> questions(
      {String? categoryId, bool onlyActive = false}) async {
    var q = sb.from('questions').select('*, question_options(*)');
    if (categoryId != null) q = q.eq('category_id', categoryId);
    if (onlyActive) q = q.eq('is_active', true);
    final data = await q.order('created_at', ascending: false);
    return data.map(Question.fromMap).toList();
  }

  static Future<Question?> question(String id) async {
    final data = await sb
        .from('questions')
        .select('*, question_options(*)')
        .eq('id', id)
        .maybeSingle();
    return data == null ? null : Question.fromMap(data);
  }

  static Future<void> saveQuestion(Question q, {List<String> removedOptionIds = const []}) async {
    final row = {
      // Compartida -> pertenece a un grupo; exclusiva -> a una categoría
      'category_id': q.isShared ? null : q.categoryId,
      'group_id': q.isShared ? q.groupId : null,
      'statement': q.statement.trim(),
      'media_type': (q.mediaUrl ?? '').isEmpty ? null : q.mediaType,
      'media_url': (q.mediaUrl ?? '').isEmpty ? null : q.mediaUrl,
      'explanation':
          (q.explanation ?? '').trim().isEmpty ? null : q.explanation!.trim(),
      'points': q.points,
      'is_active': q.isActive,
    };

    String questionId;
    if (q.id == null) {
      final inserted = await sb
          .from('questions')
          .insert({...row, 'created_by': uid})
          .select('id')
          .single();
      questionId = inserted['id'];
    } else {
      await sb.from('questions').update(row).eq('id', q.id!);
      questionId = q.id!;
    }

    if (removedOptionIds.isNotEmpty) {
      try {
        await sb
            .from('question_options')
            .delete()
            .inFilter('id', removedOptionIds);
      } on PostgrestException {
        throw Exception(
            'Algunas opciones no se pudieron borrar porque ya fueron respondidas por alumnos. '
            'Si necesitas cambiarlas, desactiva esta pregunta y crea una nueva.');
      }
    }

    final newOptions = <Map<String, dynamic>>[];
    for (var i = 0; i < q.options.length; i++) {
      final o = q.options[i];
      final optRow = {
        'question_id': questionId,
        'content': o.content.trim(),
        'media_url': (o.mediaUrl ?? '').isEmpty ? null : o.mediaUrl,
        'is_correct': o.isCorrect,
        'position': i + 1,
      };
      if (o.id == null) {
        newOptions.add(optRow);
      } else {
        await sb.from('question_options').update(optRow).eq('id', o.id!);
      }
    }
    if (newOptions.isNotEmpty) {
      await sb.from('question_options').insert(newOptions);
    }
  }

  static Future<void> setQuestionActive(String id, bool active) =>
      sb.from('questions').update({'is_active': active}).eq('id', id);

  static Future<void> deleteQuestion(String id) async {
    try {
      await sb.from('question_options').delete().eq('question_id', id);
      await sb.from('questions').delete().eq('id', id);
    } on PostgrestException {
      throw Exception(
          'No se puede eliminar: la pregunta ya se usa en un cuestionario o tiene respuestas. '
          'Puedes desactivarla para que no aparezca en el banco.');
    }
  }

  // ------------------------------------------------- RESÚMENES CON IA
  /// Resumen personal ya guardado (o null si aún no se ha generado).
  static Future<Map<String, dynamic>?> savedStudySummary(String resultId) async {
    try {
      final d = await sb
          .from('study_summaries')
          .select('summary')
          .eq('result_id', resultId)
          .maybeSingle();
      return d == null ? null : Map<String, dynamic>.from(d['summary'] as Map);
    } catch (_) {
      return null; // si la tabla aún no existe, se muestra el botón
    }
  }

  /// Genera (o recupera) el resumen personal de un resultado.
  static Future<Map<String, dynamic>> generateStudySummary(
      String resultId) async {
    final res = await sb.functions.invoke('study-summary',
        body: {'type': 'student', 'result_id': resultId});
    final data = res.data;
    if (data is Map && data['summary'] is Map) {
      return Map<String, dynamic>.from(data['summary'] as Map);
    }
    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }
    throw Exception('No se pudo generar el resumen. Intenta de nuevo.');
  }

  /// Resumen grupal guardado: {summary, results_count, created_at} o null.
  static Future<Map<String, dynamic>?> savedGroupSummary(String quizId) async {
    try {
      final d = await sb
          .from('quiz_group_summaries')
          .select('summary, results_count, created_at')
          .eq('quiz_id', quizId)
          .maybeSingle();
      return d == null ? null : Map<String, dynamic>.from(d);
    } catch (_) {
      return null;
    }
  }

  /// Genera (o recupera) el resumen grupal de una evaluación.
  static Future<Map<String, dynamic>> generateGroupSummary(
      String quizId) async {
    final res = await sb.functions
        .invoke('study-summary', body: {'type': 'group', 'quiz_id': quizId});
    final data = res.data;
    if (data is Map && data['summary'] is Map) {
      return Map<String, dynamic>.from(data);
    }
    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }
    throw Exception('No se pudo generar el resumen. Intenta de nuevo.');
  }

  // ------------------------------------------------------------------- IA
  /// Pide a la IA (Edge Function "generate-distractors") [count] opciones incorrectas.
  static Future<List<String>> generateDistractors({
    required String statement,
    required String correctAnswer,
    required int count,
    String? mediaType,
    String? mediaUrl,
    String? category,
  }) async {
    final res = await sb.functions.invoke('generate-distractors', body: {
      'statement': statement,
      'correct_answer': correctAnswer,
      'count': count,
      'media_type': mediaType,
      'media_url': mediaUrl,
      'category': category,
    });
    final data = res.data;
    if (data is Map && data['distractors'] is List) {
      final list =
          (data['distractors'] as List).map((e) => e.toString()).toList();
      if (list.length < count) {
        throw Exception(
            'La IA devolvió menos opciones de las esperadas. Publica la versión más reciente de la función generate-distractors en Supabase.');
      }
      return list;
    }
    if (data is Map && data['error'] != null) {
      throw Exception(data['error'].toString());
    }
    throw Exception('La IA no devolvió opciones. Intenta de nuevo.');
  }

  // --------------------------------------------------------------- MEDIA
  static Future<String> uploadMedia(Uint8List bytes, String fileName,
      {String folder = 'questions'}) async {
    final clean = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}_$clean';
    await sb.storage.from(AppConfig.mediaBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: _mime(clean), upsert: true),
        );
    return sb.storage.from(AppConfig.mediaBucket).getPublicUrl(path);
  }

  static String _mime(String name) {
    final ext = name.split('.').last.toLowerCase();
    return switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'gif' => 'image/gif',
      'webp' => 'image/webp',
      'mp4' => 'video/mp4',
      'webm' => 'video/webm',
      'mov' => 'video/quicktime',
      _ => 'application/octet-stream',
    };
  }

  // --------------------------------------------------------------- QUIZZES
  static Future<List<Quiz>> quizzes({String? categoryId}) async {
    var q = sb
        .from('quizzes')
        .select('*, categories(name), quiz_questions(count)');
    if (categoryId != null) q = q.eq('category_id', categoryId);
    final data = await q.order('opens_at', ascending: false);
    return data.map(Quiz.fromMap).toList();
  }

  static Future<List<String>> quizQuestionIds(String quizId) async {
    final data = await sb
        .from('quiz_questions')
        .select('question_id, position')
        .eq('quiz_id', quizId)
        .order('position');
    return data.map((e) => e['question_id'] as String).toList();
  }

  static Future<Map<String, dynamic>?> quizRow(String id) =>
      sb.from('quizzes').select().eq('id', id).maybeSingle();

  static Future<int> quizResultCount(String quizId) async {
    final data = await sb.from('results').select('id').eq('quiz_id', quizId);
    return data.length;
  }

  static Future<String> saveQuiz({
    String? id,
    required String categoryId,
    required String title,
    String? description,
    required DateTime opensAt,
    required DateTime closesAt,
    required bool isPublished,
    required List<String> questionIds,
  }) async {
    final row = {
      'category_id': categoryId,
      'title': title.trim(),
      'description':
          (description ?? '').trim().isEmpty ? null : description!.trim(),
      'opens_at': opensAt.toUtc().toIso8601String(),
      'closes_at': closesAt.toUtc().toIso8601String(),
      'is_published': isPublished,
    };

    String quizId;
    if (id == null) {
      final inserted = await sb
          .from('quizzes')
          .insert({...row, 'created_by': uid})
          .select('id')
          .single();
      quizId = inserted['id'];
    } else {
      await sb.from('quizzes').update(row).eq('id', id);
      quizId = id;
    }

    await sb.from('quiz_questions').delete().eq('quiz_id', quizId);
    if (questionIds.isNotEmpty) {
      await sb.from('quiz_questions').insert([
        for (var i = 0; i < questionIds.length; i++)
          {'quiz_id': quizId, 'question_id': questionIds[i], 'position': i + 1}
      ]);
    }
    return quizId;
  }

  static Future<void> setQuizPublished(String id, bool published) =>
      sb.from('quizzes').update({'is_published': published}).eq('id', id);

  static Future<void> deleteQuiz(String id) async {
    try {
      await sb.from('quiz_questions').delete().eq('quiz_id', id);
      await sb.from('quizzes').delete().eq('id', id);
    } on PostgrestException {
      throw Exception(
          'No se puede eliminar un cuestionario que ya tiene resultados. Puedes despublicarlo.');
    }
  }

  // --------------------------------------------------------- STUDENT FLOW
  /// Cuestionarios publicados de mi categoría (RLS filtra automáticamente).
  static Future<List<Quiz>> myQuizzes() async {
    final data = await sb
        .from('quizzes')
        .select()
        .order('opens_at', ascending: false);
    return data.map(Quiz.fromMap).toList();
  }

  static Future<List<QuizResult>> myResults() async {
    final data = await sb
        .from('results')
        .select('*, quizzes(title)')
        .eq('student_id', uid!)
        .order('created_at', ascending: false);
    return data.map(QuizResult.fromMap).toList();
  }

  static Future<List<PlayQuestion>> startQuiz(String quizId) async {
    final data =
        await sb.rpc('get_quiz_for_student', params: {'p_quiz_id': quizId});
    return (data as List)
        .map((e) => PlayQuestion.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<String> submitQuiz(
      String quizId, Map<String, String> answers) async {
    final id = await sb.rpc('submit_quiz',
        params: {'p_quiz_id': quizId, 'p_answers': answers});
    return id as String;
  }

  static Future<Map<String, dynamic>> review(String resultId) async {
    final data = await sb
        .rpc('get_result_review', params: {'p_result_id': resultId});
    return Map<String, dynamic>.from(data as Map);
  }

  static Future<Map<String, dynamic>> top10({String? categoryId}) async {
    final data = await sb.rpc('get_category_top10',
        params: {'p_category_id': categoryId});
    return Map<String, dynamic>.from(data as Map);
  }

  // ------------------------------------------------------------ DASHBOARD
  static Future<Map<String, int>> dashboardStats({required bool isAdmin}) async {
    final students = await sb
        .from('profiles')
        .count(CountOption.exact)
        .not('role', 'in', '(admin,coach)');
    final results = await sb.from('results').count(CountOption.exact);
    int questions = 0;
    int openQuizzes = 0;
    if (isAdmin) {
      questions = await sb
          .from('questions')
          .count(CountOption.exact)
          .eq('is_active', true);
      final now = DateTime.now().toUtc().toIso8601String();
      openQuizzes = await sb
          .from('quizzes')
          .count(CountOption.exact)
          .eq('is_published', true)
          .lte('opens_at', now)
          .gte('closes_at', now);
    }
    return {
      'students': students,
      'results': results,
      'questions': questions,
      'openQuizzes': openQuizzes,
    };
  }

  // --------------------------------------------------------- ADMIN RESULTS
  static Future<List<QuizResult>> results({
    String? category,
    String? quizId,
    String? studentId,
  }) async {
    var q = sb.from('results').select('*, quizzes(title)');
    if (category != null) q = q.eq('category', category);
    if (quizId != null) q = q.eq('quiz_id', quizId);
    if (studentId != null) q = q.eq('student_id', studentId);
    final data = await q.order('created_at', ascending: false);
    return data.map(QuizResult.fromMap).toList();
  }

  static Future<List<Profile>> students() async {
    final data = await sb
        .from('profiles')
        .select()
        .not('role', 'in', '(admin,coach)')
        .order('name');
    return data.map(Profile.fromMap).toList();
  }

  static Future<Profile?> profileById(String id) async {
    final data = await sb.from('profiles').select().eq('id', id).maybeSingle();
    return data == null ? null : Profile.fromMap(data);
  }

  static Future<void> updateStudent(String id,
      {required String name, String? categoryId}) async {
    await sb
        .from('profiles')
        .update({'name': name.trim(), 'category_id': categoryId}).eq('id', id);
  }

  /// Borra un resultado para permitir un nuevo intento.
  static Future<void> deleteResult(String id) async {
    await sb.from('result_answers').delete().eq('result_id', id);
    await sb.from('results').delete().eq('id', id);
  }
}

/// Convierte errores técnicos en mensajes claros en español.
String friendlyError(Object? e) {
  if (e is AuthException) {
    final m = e.message.toLowerCase();
    if (m.contains('invalid login')) return 'Correo o contraseña incorrectos.';
    if (m.contains('email not confirmed')) {
      return 'Debes confirmar tu correo. Revisa tu bandeja de entrada (y spam).';
    }
    if (m.contains('already registered') || m.contains('already exists')) {
      return 'Ya existe una cuenta con este correo.';
    }
    if (m.contains('password should be')) {
      return 'La contraseña debe tener al menos 6 caracteres.';
    }
    if (m.contains('rate limit') || m.contains('security purposes')) {
      return 'Demasiados intentos. Espera un momento e inténtalo de nuevo.';
    }
    if (m.contains('same password') || m.contains('different from the old')) {
      return 'La nueva contraseña debe ser distinta a la anterior.';
    }
    return e.message;
  }
  if (e is FunctionException) {
    final d = e.details;
    if (d is Map && d['error'] != null) return d['error'].toString();
    if (e.status == 404) {
      return 'La función de IA no está publicada en Supabase.';
    }
    return 'Error al llamar a la IA (código ${e.status}).';
  }
  if (e is PostgrestException) {
    if (e.code == '23505') return 'Ese registro ya existe.';
    if (e.code == '23503') {
      return 'No se puede completar: hay datos relacionados que dependen de este registro.';
    }
    if (e.code == '42501') return 'No tienes permiso para realizar esta acción.';
    return e.message;
  }
  final s = e.toString();
  return s.startsWith('Exception: ') ? s.substring(11) : s;
}
