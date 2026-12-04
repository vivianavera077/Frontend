import 'package:stylemate/features/outfit/models/generation_options.dart';

/// Consejo de maquillaje opcional y genérico (RF-312 / M5).
///
/// Función pura: depende únicamente de los IDs de ocasión y clima elegidos en
/// el asistente. No nombra productos del armario, atributos personales ni
/// características faciales; no consulta red, BD, Storage, reloj ni azar.
/// El mismo contexto produce siempre el mismo texto.
String consejoMaquillaje(String? ocasion, String? clima) {
  final tono = _tono(ocasion);
  final acabado = _acabado(clima);
  final dia = GenerationOptions.etiquetaClima(clima ?? '').toLowerCase();
  final cuando = dia.isEmpty ? '' : ' para un día $dia';
  return '$tono y $acabado$cuando. Puedes omitirlo sin afectar tu outfit.';
}

String _tono(String? ocasion) => switch (ocasion) {
  'evento_formal' => 'Tonos sobrios',
  'trabajo' => 'Tonos discretos',
  'cita' => 'Tonos cálidos',
  'fiesta' => 'Tonos cálidos',
  'salida_casual' => 'Tonos naturales',
  'universidad' => 'Tonos naturales',
  _ => 'Tonos naturales',
};

String _acabado(String? clima) => switch (clima) {
  'calido' => 'acabado ligero',
  'templado' => 'acabado ligero',
  'frio' => 'acabado reconfortante',
  'lluvioso' => 'acabado duradero',
  _ => 'acabado ligero',
};
