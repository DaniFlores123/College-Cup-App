# College Cup · Plataforma de evaluaciones (Flutter Web + Supabase)

## 1. Crear el proyecto

```bash
flutter create college_cup --platforms=web
cd college_cup
```

Reemplaza `pubspec.yaml` y la carpeta `lib/` con los de este paquete, copia `assets/` (pon ahí tu `logo.png`) y ejecuta:

```bash
flutter pub get
```

## 2. Configurar Supabase

1. **SQL Editor** → pega y ejecuta `supabase/setup.sql`.
2. Al final del SQL, descomenta la línea `update public.profiles set role = 'admin' ...` con tu correo y ejecútala para crear tu primer administrador.
3. **Authentication → Sign In / Providers → Email**: activa *Confirm email*.
4. **Authentication → URL Configuration**:
   - *Site URL*: la URL donde publiques la app (ej. `https://evaluaciones.collegecup-ca.com`).
   - *Redirect URLs*: agrega `http://localhost:3000/**` y `https://TU-DOMINIO/**`.
5. En `lib/config.dart` pega tu `Project URL` y tu `anon public key` (Project Settings → API).

## 3. Ejecutar

```bash
flutter run -d chrome --web-port 3000
```

## 4. Publicar

```bash
flutter build web --release
```

Sube la carpeta `build/web` a Netlify, Vercel, Firebase Hosting o tu servidor.

## Colores

Todos los colores de marca están en `lib/theme/app_theme.dart` → clase `CCColors`.
Cambia los valores hexadecimales para ajustar toda la app.

## Estructura

```
lib/
├─ main.dart                  Arranque, Supabase, idioma español
├─ config.dart                URL y llave de Supabase
├─ router.dart                Rutas + redirección por rol
├─ theme/app_theme.dart       Colores y estilos College Cup
├─ models/models.dart         Profile, Question, Quiz, QuizResult…
├─ services/
│  ├─ api.dart                Todas las consultas a Supabase
│  └─ auth_state.dart         Sesión y perfil del usuario
├─ utils/                     CSV, fechas, descarga web
├─ widgets/                   Componentes reutilizables + menú responsivo
└─ screens/
   ├─ auth/                   Login, registro, recuperar contraseña
   ├─ student/                Inicio, examen, calificaciones, Top 10
   ├─ admin/                  Panel, banco de preguntas, evaluaciones, resultados, alumnos, categorías
   ├─ review_screen.dart      Revisión de respuestas (alumno y admin)
   └─ profile_screen.dart     Perfil de usuario
```
