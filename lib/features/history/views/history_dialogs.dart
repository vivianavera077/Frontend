import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/models/history_models.dart';

/// Puerto del selector nativo. En pruebas se inyecta una función determinista;
/// en producción es `showDatePicker` con locales en español (TASK-055 §5).
typedef FechaPicker = Future<DateTime?> Function({
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
});

/// Límite real de repetición para planificar (TASK-209).
///
/// Solo interfaz: usa `ultimoUso` y `umbralDias` de la respuesta real de
/// `consultarRepeticion`; no recalcula la regla. Si la consulta falla devuelve
/// `null`: nunca se inventa un límite y el backend sigue validando.
class LimitePlanificacion {
  const LimitePlanificacion({
    required this.primeraFecha,
    required this.umbralDias,
  });

  final DateTime primeraFecha;
  final int umbralDias;

  static Future<LimitePlanificacion?> consultar(
    HistoryService service,
    String outfitId,
  ) async {
    try {
      final info = await service.consultarRepeticion(outfitId: outfitId);
      final ultimo = FechaCivil.desdeTexto(info.ultimoUso);
      if (ultimo == null) {
        return null;
      }
      return LimitePlanificacion(
        primeraFecha: DateTime(
          ultimo.year,
          ultimo.month,
          ultimo.day + info.umbralDias,
        ),
        umbralDias: info.umbralDias,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Abre el selector nativo con el contexto de la vista que lo pide; las
/// pruebas inyectan [picker] y no dependen de plataforma. Sin estado global.
Future<DateTime?> abrirSelectorFecha({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  FechaPicker? picker,
}) async {
  if (picker != null) {
    return picker(
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
  }
  final inicio = initialDate.isBefore(firstDate) ? firstDate : initialDate;
  final fin = inicio.isAfter(lastDate) ? lastDate : inicio;
  return showDatePicker(
    context: context,
    initialDate: inicio,
    firstDate: firstDate,
    lastDate: fin,
    locale: const Locale('es'),
  );
}

/// Confirmación centrada, no descartable, con foco inicial en la opción segura
/// y botones de 48 px. Reutiliza el patrón de `_confirmarEliminar` de P20.
Future<bool> confirmarAccionHistorial({
  required BuildContext context,
  required String titulo,
  required String contenido,
  required String etiquetaCancelar,
  required String etiquetaConfirmar,
  String? claveDialogo,
  String? claveCancelar,
  String? claveConfirmar,
}) async {
  final resultado = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AlertDialog(
      key: claveDialogo == null ? null : ValueKey<String>(claveDialogo),
      backgroundColor: StyleMateTheme.complementary,
      title: Text(
        titulo,
        style: const TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: StyleMateTheme.contrast,
        ),
      ),
      content: Text(
        contenido,
        style: const TextStyle(
          fontSize: 14,
          color: StyleMateTheme.muted,
          height: 1.5,
        ),
      ),
      actions: <Widget>[
        SizedBox(
          height: 48,
          child: TextButton(
            key: claveCancelar == null ? null : ValueKey<String>(claveCancelar),
            autofocus: true,
            onPressed: () => Navigator.of(context).pop<bool>(false),
            child: Text(etiquetaCancelar),
          ),
        ),
        SizedBox(
          height: 48,
          child: TextButton(
            key: claveConfirmar == null
                ? null
                : ValueKey<String>(claveConfirmar),
            onPressed: () => Navigator.of(context).pop<bool>(true),
            child: Text(etiquetaConfirmar),
          ),
        ),
      ],
    ),
  );
  return resultado == true;
}

Future<DateTime?> _pedirFecha({
  required BuildContext context,
  required DateTime fechaInicial,
  required DateTime primera,
  required DateTime ultima,
  required String titulo,
  required String ayuda,
  String? avisoLimite,
  required String etiquetaConfirmar,
  required FechaPicker? picker,
  required String claveDialogo,
}) async {
  // Se usa un diálogo propio (no showDatePicker directo) para que la usuaria
  // vea la fecha elegida y el aviso de efecto antes de confirmar.
  final confirmada = await showDialog<DateTime>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      // La selección inicial también respeta el rango: sin esto se podría
      // confirmar una fecha anterior al límite sin tocar el selector.
      var seleccion = fechaInicial.isBefore(primera)
          ? primera
          : fechaInicial.isAfter(ultima)
          ? ultima
          : fechaInicial;
      return StatefulBuilder(
        builder: (contextDialog, setState) => AlertDialog(
          key: ValueKey<String>(claveDialogo),
          backgroundColor: StyleMateTheme.complementary,
          title: Text(
            titulo,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: StyleMateTheme.contrast,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (avisoLimite != null) ...[
                Text(
                  avisoLimite,
                  key: ValueKey<String>('$claveDialogo-limite'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                ayuda,
                style: const TextStyle(
                  fontSize: 12,
                  color: StyleMateTheme.contrast,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  key: ValueKey<String>('$claveDialogo-elegir'),
                  onPressed: () async {
                    final fecha = await abrirSelectorFecha(
                      context: contextDialog,
                      initialDate: seleccion,
                      firstDate: primera,
                      lastDate: ultima,
                      picker: picker,
                    );
                    if (fecha == null) {
                      return;
                    }
                    final civil = DateTime(fecha.year, fecha.month, fecha.day);
                    if (civil.isBefore(primera) || civil.isAfter(ultima)) {
                      return;
                    }
                    setState(() => seleccion = civil);
                  },
                  child: Text(
                    'Fecha: ${FechaCivil.legible(FechaCivil.aTexto(seleccion))}',
                  ),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            SizedBox(
              height: 48,
              child: TextButton(
                key: ValueKey<String>('$claveDialogo-cancelar'),
                autofocus: true,
                onPressed: () => Navigator.of(contextDialog).pop<DateTime>(),
                child: const Text('Cancelar'),
              ),
            ),
            SizedBox(
              height: 48,
              child: TextButton(
                key: ValueKey<String>('$claveDialogo-confirmar'),
                onPressed: () =>
                    Navigator.of(contextDialog).pop<DateTime>(seleccion),
                child: Text(etiquetaConfirmar),
              ),
            ),
          ],
        ),
      );
    },
  );
  return confirmada;
}

/// RF-603/610: hoy por defecto, `lastDate: hoy`, nunca futuro.
Future<DateTime?> pedirFechaUso({
  required BuildContext context,
  required DateTime hoy,
  FechaPicker? picker,
}) => _pedirFecha(
  context: context,
  fechaInicial: hoy,
  primera: DateTime(hoy.year - 1, hoy.month, hoy.day),
  ultima: hoy,
  titulo: 'Marcar como usado',
  ayuda:
      'Elige el día en que realmente usaste el outfit. No se permiten fechas '
      'futuras.',
  etiquetaConfirmar: 'Confirmar uso',
  picker: picker,
  claveDialogo: 'dialogo-fecha-uso',
);

/// RF-606: `firstDate` es la mayor entre mañana y el límite real de
/// repetición (TASK-209); planificar nunca cuenta como uso. Sin límite conocido
/// el selector abre normal y el backend sigue validando.
Future<DateTime?> pedirFechaPlan({
  required BuildContext context,
  required DateTime hoy,
  DateTime? fechaInicial,
  DateTime? primeraFecha,
  int? umbralDias,
  FechaPicker? picker,
}) {
  final manana = FechaCivil.siguienteDia(hoy);
  final limite = primeraFecha != null && primeraFecha.isAfter(manana)
      ? primeraFecha
      : null;
  return _pedirFecha(
    context: context,
    fechaInicial: fechaInicial ?? manana,
    primera: limite ?? manana,
    ultima: DateTime(hoy.year + 2, hoy.month, hoy.day),
    titulo: 'Planificar outfit',
    ayuda: 'Planificar no cuenta como uso.',
    avisoLimite: limite == null || umbralDias == null
        ? null
        : 'No puedes usar este outfit hasta: '
              '${FechaCivil.legible(FechaCivil.aTexto(limite))} '
              '(aviso de repetición de $umbralDias días).',
    etiquetaConfirmar: 'Guardar planificación',
    picker: picker,
    claveDialogo: 'dialogo-fecha-plan',
  );
}
