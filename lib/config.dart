/// Configuración de Supabase.
/// Supabase Dashboard > Project Settings > API
class AppConfig {
  static const supabaseUrl = 'https://addapyiwqhyawuemgtcb.supabase.co';
  static const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFkZGFweWl3cWh5YXd1ZW1ndGNiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTEyMTAwODUsImV4cCI6MjEwNjc4NjA4NX0.tMpjuSiP_GVogmNE-y_La3k5oDz_yNzEiZ1WxJNocUY';

  /// Bucket de Storage donde se guardan imágenes y videos de preguntas.
  static const mediaBucket = 'quiz-media';
}