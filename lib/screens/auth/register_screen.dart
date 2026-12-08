import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../services/api.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  String? _categoryId;
  bool _busy = false;
  bool _sent = false;
  late final Future<List<CategoryItem>> _categories = Api.categories();

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Api.signUp(
        email: _email.text,
        password: _pass.text,
        name: _name.text,
        categoryId: _categoryId!,
      );
      // Con confirmación por correo activa, Supabase NO inicia sesión:
      // mostramos el aviso para que revise su correo.
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_sent) {
      return AuthLayout(
        title: 'Revisa tu correo 📬',
        subtitle: 'Te enviamos un enlace de verificación.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: CCColors.success.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                'Enviamos un correo a ${_email.text.trim()}. '
                'Abre el enlace para activar tu cuenta y luego inicia sesión. '
                'Si no lo ves, revisa la carpeta de spam.',
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => context.go('/login'),
              child: const Text('Ir a iniciar sesión'),
            ),
          ],
        ),
      );
    }

    return AuthLayout(
      title: 'Crear cuenta',
      subtitle: 'Regístrate como alumno de College Cup.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nombre completo',
                prefixIcon: Icon(Icons.badge_outlined),
              ),
              validator: (v) =>
                  (v ?? '').trim().length < 3 ? 'Ingresa tu nombre' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: validateEmail,
            ),
            const SizedBox(height: 16),
            FutureBuilder<List<CategoryItem>>(
              future: _categories,
              builder: (context, snap) {
                final cats = snap.data ?? const <CategoryItem>[];
                return DropdownButtonFormField<String>(
                  initialValue: _categoryId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Categoría',
                    prefixIcon: const Icon(Icons.category_outlined),
                    helperText: snap.hasError
                        ? 'No se pudieron cargar las categorías'
                        : null,
                  ),
                  items: [
                    for (final c in cats)
                      DropdownMenuItem(value: c.id, child: Text(c.name)),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                  validator: (v) => v == null ? 'Elige tu categoría' : null,
                );
              },
            ),
            const SizedBox(height: 16),
            PasswordField(controller: _pass, action: TextInputAction.next),
            const SizedBox(height: 16),
            PasswordField(
              controller: _pass2,
              label: 'Confirmar contraseña',
              onSubmitted: _submit,
              validator: (v) =>
                  v != _pass.text ? 'Las contraseñas no coinciden' : null,
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: Colors.white))
                  : const Text('Crear cuenta'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => context.go('/login'),
              child: const Text('Ya tengo cuenta · Iniciar sesión'),
            ),
          ],
        ),
      ),
    );
  }
}
