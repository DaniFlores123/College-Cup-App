import 'package:flutter/material.dart';

import '../services/api.dart';
import '../services/auth_state.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/common.dart';
import 'auth/auth_layout.dart' show PasswordField;

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _name.text = AppAuth.instance.profile?.name ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    if (_name.text.trim().length < 3) {
      showSnack(context, 'Escribe un nombre válido', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await Api.updateMyName(_name.text);
      await AppAuth.instance.refreshProfile();
      if (mounted) showSnack(context, 'Perfil actualizado ✅');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    final pass = TextEditingController();
    final pass2 = TextEditingController();
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cambiar contraseña'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              PasswordField(controller: pass, label: 'Nueva contraseña'),
              const SizedBox(height: 12),
              PasswordField(
                controller: pass2,
                label: 'Confirmar contraseña',
                validator: (v) =>
                    v != pass.text ? 'Las contraseñas no coinciden' : null,
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.updatePassword(pass.text);
      if (mounted) showSnack(context, 'Contraseña actualizada ✅');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppAuth.instance.profile!;
    final t = Theme.of(context).textTheme;

    Widget infoRow(IconData icon, String label, String value) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icon, color: CCColors.primary),
          title: Text(label,
              style: const TextStyle(fontSize: 12, color: CCColors.muted)),
          subtitle: Text(value,
              style: const TextStyle(
                  fontSize: 15,
                  color: CCColors.text,
                  fontWeight: FontWeight.w600)),
        );

    return ResponsiveBody(
      maxWidth: 720,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(title: 'Mi perfil'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(children: [
                CircleAvatar(
                  radius: 40,
                  backgroundColor: CCColors.primary,
                  foregroundColor: Colors.white,
                  child: Text(p.initials,
                      style: const TextStyle(
                          fontSize: 28, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 12),
                Text(p.name,
                    textAlign: TextAlign.center,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                StatusChip(label: p.roleLabel, color: CCColors.primary),
                const SizedBox(height: 16),
                const Divider(),
                infoRow(Icons.mail_outline_rounded, 'Correo', p.email),
                if (!p.isStaff)
                  infoRow(Icons.category_outlined, 'Categoría',
                      p.category ?? 'Sin asignar'),
                infoRow(Icons.event_outlined, 'Miembro desde',
                    fmtDate(p.createdAt)),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Editar datos',
                      style:
                          t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(spacing: 12, runSpacing: 12, children: [
                    FilledButton.icon(
                      onPressed: _saving ? null : _saveName,
                      icon: const Icon(Icons.save_rounded),
                      label: const Text('Guardar cambios'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _changePassword,
                      icon: const Icon(Icons.lock_reset_rounded),
                      label: const Text('Cambiar contraseña'),
                    ),
                  ]),
                  if (!p.isStaff) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Para cambiar tu categoría o correo, contacta a un administrador.',
                      style: TextStyle(color: CCColors.muted, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: CCColors.danger),
            onPressed: () => AppAuth.instance.signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
  }
}
