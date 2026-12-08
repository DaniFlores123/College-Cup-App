import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Diseño compartido de las pantallas de acceso:
/// panel de marca a la izquierda (escritorio) + formulario.
class AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final wide = context.width >= 900;
    final t = Theme.of(context).textTheme;

    final form = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: EdgeInsets.all(context.isMobile ? 22 : 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!wide) ...[
                    const Center(child: CCLogo(size: 48)),
                    const SizedBox(height: 24),
                  ],
                  Text(title,
                      style: t.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: CCColors.primary)),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      style: t.bodyMedium?.copyWith(color: CCColors.muted)),
                  const SizedBox(height: 26),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (!wide) {
      return Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [CCColors.primary, CCColors.background],
              stops: [0.0, 0.45],
            ),
          ),
          child: SafeArea(child: form),
        ),
      );
    }

    return Scaffold(
      body: Row(children: [
        Expanded(
          flex: 5,
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [CCColors.primary, CCColors.primaryDark],
              ),
            ),
            padding: const EdgeInsets.all(56),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CCLogo(size: 52, light: true),
                const Spacer(),
                Text('Evaluaciones\nteóricas',
                    style: t.displaySmall?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.1)),
                const SizedBox(height: 16),
                Container(width: 64, height: 5, color: CCColors.accent),
                const SizedBox(height: 16),
                Text(
                  'Pon a prueba tus conocimientos, revisa tus resultados '
                  'y compite por el Top 10 de tu categoría.',
                  style: t.titleMedium
                      ?.copyWith(color: Colors.white70, height: 1.5),
                ),
                const Spacer(flex: 2),
                Text('© ${DateTime.now().year} College Cup',
                    style: t.bodySmall?.copyWith(color: Colors.white54)),
              ],
            ),
          ),
        ),
        Expanded(flex: 6, child: form),
      ]),
    );
  }
}

/// Campo de contraseña con botón para mostrar/ocultar.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputAction action;
  final VoidCallback? onSubmitted;

  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Contraseña',
    this.validator,
    this.action = TextInputAction.done,
    this.onSubmitted,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hide,
      textInputAction: widget.action,
      onFieldSubmitted: (_) => widget.onSubmitted?.call(),
      autofillHints: const [AutofillHints.password],
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline_rounded),
        suffixIcon: IconButton(
          tooltip: _hide ? 'Mostrar' : 'Ocultar',
          icon: Icon(_hide ? Icons.visibility_rounded : Icons.visibility_off_rounded),
          onPressed: () => setState(() => _hide = !_hide),
        ),
      ),
      validator: widget.validator ??
          ((v) => (v == null || v.length < 6)
              ? 'Mínimo 6 caracteres'
              : null),
    );
  }
}

String? validateEmail(String? v) {
  final s = (v ?? '').trim();
  if (s.isEmpty) return 'Ingresa tu correo';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)) {
    return 'Correo no válido';
  }
  return null;
}
