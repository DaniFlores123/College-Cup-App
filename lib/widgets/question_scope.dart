import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import 'common.dart';

/// Color para identificar preguntas compartidas por un grupo.
const sharedColor = Color(0xFF0F8B8D);

QuestionGroup? groupById(List<QuestionGroup> groups, String? id) =>
    id == null ? null : groups.where((g) => g.id == id).firstOrNull;

CategoryItem? categoryById(List<CategoryItem> cats, String? id) =>
    id == null ? null : cats.where((c) => c.id == id).firstOrNull;

/// Categorías que pertenecen a un grupo.
List<CategoryItem> categoriesOfGroup(List<CategoryItem> cats, String groupId) =>
    cats.where((c) => c.groupId == groupId).toList();

/// Texto corto: "Compartida · Fútbol 11" o "Solo U14".
String scopeLabel(
    Question q, List<CategoryItem> cats, List<QuestionGroup> groups) {
  if (q.isShared) {
    final g = groupById(groups, q.groupId);
    return g == null ? 'Compartida' : 'Compartida · ${g.name}';
  }
  return 'Solo ${categoryById(cats, q.categoryId)?.name ?? '—'}';
}

/// ¿Se puede usar esta pregunta en las evaluaciones de [cat]?
/// Sí, si es exclusiva de esa categoría o compartida por su grupo.
bool availableFor(Question q, CategoryItem? cat) {
  if (cat == null) return false;
  if (q.isShared) return cat.groupId != null && q.groupId == cat.groupId;
  return q.categoryId == cat.id;
}

class ScopeChip extends StatelessWidget {
  final Question question;
  final List<CategoryItem> cats;
  final List<QuestionGroup> groups;

  const ScopeChip(
      {super.key,
      required this.question,
      required this.cats,
      required this.groups});

  @override
  Widget build(BuildContext context) {
    final shared = question.isShared;
    return StatusChip(
      label: scopeLabel(question, cats, groups),
      color: shared ? sharedColor : CCColors.primary,
      icon: shared ? Icons.groups_rounded : Icons.person_pin_rounded,
    );
  }
}
