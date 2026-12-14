DateTime? _date(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

int _int(dynamic v) => v is int ? v : int.tryParse('${v ?? 0}') ?? 0;

double _double(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('${v ?? 0}') ?? 0;

class Profile {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? category;
  final String? categoryId;
  final DateTime? createdAt;

  Profile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.category,
    this.categoryId,
    this.createdAt,
  });

  bool get isAdmin => role == 'admin';
  bool get isCoach => role == 'coach';

  /// Admin o coach: ven el panel administrativo.
  bool get isStaff => isAdmin || isCoach;

  String get roleLabel => switch (role) {
        'admin' => 'Administrador',
        'coach' => 'Coach',
        _ => 'Alumno',
      };

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  factory Profile.fromMap(Map<String, dynamic> m) => Profile(
        id: m['id'],
        name: m['name'] ?? '',
        email: m['email'] ?? '',
        role: m['role'] ?? 'student',
        category: m['category'],
        categoryId: m['category_id'],
        createdAt: _date(m['created_at']),
      );
}

class CategoryItem {
  final String id;
  final String name;
  final String? description;

  /// Grupo de preguntas compartidas al que pertenece (ej. "Fútbol 11").
  final String? groupId;

  CategoryItem(
      {required this.id, required this.name, this.description, this.groupId});

  factory CategoryItem.fromMap(Map<String, dynamic> m) => CategoryItem(
        id: m['id'],
        name: m['name'] ?? '',
        description: m['description'],
        groupId: m['group_id'],
      );
}

/// Grupo de categorías que comparten preguntas (ej. Fútbol 11, Fútbol 9, Voleibol).
class QuestionGroup {
  final String id;
  final String name;
  final String? description;

  QuestionGroup({required this.id, required this.name, this.description});

  factory QuestionGroup.fromMap(Map<String, dynamic> m) => QuestionGroup(
        id: m['id'],
        name: m['name'] ?? '',
        description: m['description'],
      );
}

class QuestionOption {
  String? id;
  String content;
  String? mediaUrl;
  bool isCorrect;
  int position;

  QuestionOption({
    this.id,
    this.content = '',
    this.mediaUrl,
    this.isCorrect = false,
    this.position = 0,
  });

  factory QuestionOption.fromMap(Map<String, dynamic> m) => QuestionOption(
        id: m['id'],
        content: m['content'] ?? '',
        mediaUrl: m['media_url'],
        isCorrect: m['is_correct'] == true,
        position: _int(m['position']),
      );
}

class Question {
  String? id;

  /// Categoría dueña (solo si la pregunta es exclusiva de una categoría).
  String categoryId;

  /// Grupo dueño (solo si la pregunta es compartida por un grupo).
  String? groupId;
  String statement;
  String? mediaType; // 'image' | 'video' | null
  String? mediaUrl;
  String? explanation;
  int points;
  bool isActive;
  List<QuestionOption> options;

  Question({
    this.id,
    this.categoryId = '',
    this.groupId,
    this.statement = '',
    this.mediaType,
    this.mediaUrl,
    this.explanation,
    this.points = 1,
    this.isActive = true,
    List<QuestionOption>? options,
  }) : options = options ?? [];

  /// true = compartida por todas las categorías de su grupo.
  bool get isShared => (groupId ?? '').isNotEmpty;

  factory Question.fromMap(Map<String, dynamic> m) {
    final opts = (m['question_options'] as List? ?? m['options'] as List? ?? [])
        .map((e) => QuestionOption.fromMap(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return Question(
      id: m['id'],
      categoryId: m['category_id'] ?? '',
      groupId: m['group_id'],
      statement: m['statement'] ?? '',
      mediaType: m['media_type'],
      mediaUrl: m['media_url'],
      explanation: m['explanation'],
      points: _int(m['points'] ?? 1),
      isActive: m['is_active'] != false,
      options: opts,
    );
  }
}

class Quiz {
  final String id;
  final String categoryId;
  final String title;
  final String? description;
  final DateTime opensAt;
  final DateTime closesAt;
  final bool isPublished;
  final String? categoryName;
  final int questionCount;

  Quiz({
    required this.id,
    required this.categoryId,
    required this.title,
    this.description,
    required this.opensAt,
    required this.closesAt,
    required this.isPublished,
    this.categoryName,
    this.questionCount = 0,
  });

  bool get isOpen {
    final now = DateTime.now();
    return isPublished && now.isAfter(opensAt) && now.isBefore(closesAt);
  }

  bool get isUpcoming => DateTime.now().isBefore(opensAt);
  bool get isClosed => DateTime.now().isAfter(closesAt);

  factory Quiz.fromMap(Map<String, dynamic> m) {
    int count = 0;
    final qq = m['quiz_questions'];
    if (qq is List && qq.isNotEmpty) {
      final first = qq.first;
      count = first is Map && first.containsKey('count')
          ? _int(first['count'])
          : qq.length;
    }
    return Quiz(
      id: m['id'],
      categoryId: m['category_id'],
      title: m['title'] ?? '',
      description: m['description'],
      opensAt: _date(m['opens_at']) ?? DateTime.now(),
      closesAt: _date(m['closes_at']) ?? DateTime.now(),
      isPublished: m['is_published'] == true,
      categoryName: (m['categories'] is Map) ? m['categories']['name'] : null,
      questionCount: count,
    );
  }
}

class QuizResult {
  final String id;
  final String studentId;
  final String studentName;
  final String studentEmail;
  final String? category;
  final int score;
  final int total;
  final double percentage;
  final String level;
  final DateTime? createdAt;
  final String? quizId;
  final String? quizTitle;

  QuizResult({
    required this.id,
    required this.studentId,
    required this.studentName,
    required this.studentEmail,
    this.category,
    required this.score,
    required this.total,
    required this.percentage,
    required this.level,
    this.createdAt,
    this.quizId,
    this.quizTitle,
  });

  factory QuizResult.fromMap(Map<String, dynamic> m) => QuizResult(
        id: m['id'],
        studentId: m['student_id'] ?? '',
        studentName: m['student_name'] ?? '',
        studentEmail: m['student_email'] ?? '',
        category: m['category'],
        score: _int(m['score']),
        total: _int(m['total']),
        percentage: _double(m['percentage']),
        level: m['level'] ?? '',
        createdAt: _date(m['created_at']),
        quizId: m['quiz_id'],
        quizTitle: (m['quizzes'] is Map) ? m['quizzes']['title'] : null,
      );
}

/// Pregunta tal como la ve el alumno durante el examen / revisión.
class PlayQuestion {
  final String id;
  final String statement;
  final String? mediaType;
  final String? mediaUrl;
  final String? explanation;
  final int points;
  final List<QuestionOption> options;
  final String? selectedOptionId;
  final bool isCorrect;

  PlayQuestion({
    required this.id,
    required this.statement,
    this.mediaType,
    this.mediaUrl,
    this.explanation,
    required this.points,
    required this.options,
    this.selectedOptionId,
    this.isCorrect = false,
  });

  factory PlayQuestion.fromMap(Map<String, dynamic> m) => PlayQuestion(
        id: m['id'],
        statement: m['statement'] ?? '',
        mediaType: m['media_type'],
        mediaUrl: m['media_url'],
        explanation: m['explanation'],
        points: _int(m['points'] ?? 1),
        options: (m['options'] as List? ?? [])
            .map((e) => QuestionOption.fromMap(Map<String, dynamic>.from(e)))
            .toList(),
        selectedOptionId: m['selected_option_id'],
        isCorrect: m['is_correct'] == true,
      );
}

class LeaderboardRow {
  final int rank;
  final String name;
  final int score;
  final int total;
  final double percentage;
  final String level;
  final bool isMe;

  LeaderboardRow({
    required this.rank,
    required this.name,
    required this.score,
    required this.total,
    required this.percentage,
    required this.level,
    required this.isMe,
  });

  factory LeaderboardRow.fromMap(Map<String, dynamic> m) => LeaderboardRow(
        rank: _int(m['rank']),
        name: m['student_name'] ?? '',
        score: _int(m['score']),
        total: _int(m['total']),
        percentage: _double(m['percentage']),
        level: m['level'] ?? '',
        isMe: m['is_me'] == true,
      );
}

/// Anuncio publicitario.
/// [adType]: 'popup' (grande, al entrar) o 'banner' (inferior permanente).
class Ad {
  final String? id;
  String title;
  String adType;
  String mediaType; // 'image' | 'video'
  String mediaUrl;
  String? linkUrl;
  DateTime startsAt;
  DateTime endsAt;
  bool isActive;

  Ad({
    this.id,
    this.title = '',
    this.adType = 'popup',
    this.mediaType = 'image',
    this.mediaUrl = '',
    this.linkUrl,
    required this.startsAt,
    required this.endsAt,
    this.isActive = true,
  });

  bool get isVideo => mediaType == 'video';
  bool get isPopup => adType == 'popup';

  bool get isLive {
    final now = DateTime.now();
    return isActive && now.isAfter(startsAt) && now.isBefore(endsAt);
  }

  bool get isUpcoming => DateTime.now().isBefore(startsAt);
  bool get isExpired => DateTime.now().isAfter(endsAt);

  factory Ad.fromMap(Map<String, dynamic> m) => Ad(
        id: m['id'],
        title: m['title'] ?? '',
        adType: m['ad_type'] ?? 'popup',
        mediaType: m['media_type'] ?? 'image',
        mediaUrl: m['media_url'] ?? '',
        linkUrl: m['link_url'],
        startsAt: _date(m['starts_at']) ?? DateTime.now(),
        endsAt: _date(m['ends_at']) ?? DateTime.now(),
        isActive: m['is_active'] != false,
      );
}
