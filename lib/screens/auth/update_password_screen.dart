import 'package:flutter/material.dart';

import '../../services/api.dart';
import '../../services/auth_state.dart';
import '../../widgets/common.dart';
import 'auth_layout.dart';

/// Se muestra al abrir el enlace de "recuperar contraseña" del correo.
class UpdatePasswordScreen extends StatefulWidget {
  const UpdatePasswordScreen({super.key});

  @override
  State<UpdatePasswordScreen> createState() => _UpdatePasswordScreenState();
}

class _UpdatePasswordScreenState extends State<UpdatePasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _pass.dispose();
    _pass2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await Api.updatePassword(_pass.text);
      if (!mounted) return;
      showSnack(context, 'Contraseña actualizada correctamente ✅');
      AppAuth.instance.finishRecovery(); // el router te lleva a tu inicio
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Nueva contraseña',
      subtitle: 'Escribe una contraseña nueva para tu cuenta.',
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PasswordField(
                controller: _pass,
                label: 'Nueva contraseña',
                action: TextInputAction.next),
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
                  : const Text('Guardar contraseña'),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => AppAuth.instance.signOut(),
              child: const Text('Cancelar'),
            ),
          ],
        ),
      ),
    );
  }
}
