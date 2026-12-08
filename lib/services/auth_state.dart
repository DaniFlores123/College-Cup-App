import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../utils/web_helpers.dart';

/// Estado global de sesión + perfil. El router lo escucha para redirigir.
class AppAuth extends ChangeNotifier {
  AppAuth._();
  static final instance = AppAuth._();

  SupabaseClient get _sb => Supabase.instance.client;

  Profile? profile;
  bool loading = true;

  /// true cuando el usuario llegó desde el enlace "recuperar contraseña".
  bool passwordRecovery = false;

  /// true cuando ya se mostró el anuncio grande en esta sesión.
  bool adPopupShown = false;

  StreamSubscription? _sub;

  bool get isLoggedIn => _sb.auth.currentSession != null;
  User? get user => _sb.auth.currentUser;

  Future<void> init() async {
    // Respaldo: el enlace de recuperación trae ?recovery=1 en la URL.
    if (kIsWeb && Uri.base.queryParameters['recovery'] == '1') {
      passwordRecovery = true;
    }
    // Limpia ?code=...&recovery=1 de la barra de direcciones
    // (con retraso, para que Supabase termine de procesar el enlace).
    if (kIsWeb && Uri.base.query.isNotEmpty) {
      Future.delayed(const Duration(seconds: 4), clearUrlQuery);
    }

    _sub = _sb.auth.onAuthStateChange.listen((data) async {
      switch (data.event) {
        case AuthChangeEvent.passwordRecovery:
          passwordRecovery = true;
          break;
        case AuthChangeEvent.signedOut:
          adPopupShown = false;
          profile = null;
          passwordRecovery = false;
          break;
        default:
          break;
      }
      final uid = data.session?.user.id;
      if (uid != null && profile?.id != uid) {
        await loadProfile();
      }
      notifyListeners();
    });

    if (isLoggedIn) await loadProfile();
    loading = false;
    notifyListeners();
  }

  Future<void> loadProfile() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) {
      profile = null;
      return;
    }
    try {
      final data =
          await _sb.from('profiles').select().eq('id', uid).maybeSingle();
      profile = data == null ? null : Profile.fromMap(data);
    } catch (_) {
      profile = null;
    }
  }

  Future<void> refreshProfile() async {
    await loadProfile();
    notifyListeners();
  }

  void finishRecovery() {
    passwordRecovery = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    await _sb.auth.signOut();
    profile = null;
    passwordRecovery = false;
    adPopupShown = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
