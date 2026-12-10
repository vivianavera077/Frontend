import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';

/// Autor de un mensaje del chat de estilo.
enum AutorMensaje { asistente, usuaria }

/// Mensaje inmutable del chat «Asistente de estilo».
@immutable
class MensajeChat {
  const MensajeChat.asistente(this.texto) : autor = AutorMensaje.asistente;

  const MensajeChat.usuaria(this.texto) : autor = AutorMensaje.usuaria;

  final AutorMensaje autor;
  final String texto;
}

/// Avatar redondeado del asistente: estrellas sobre lavanda.
class AvatarAsistente extends StatelessWidget {
  const AvatarAsistente({super.key, this.tamano = 32});

  final double tamano;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: tamano,
        height: tamano,
        decoration: BoxDecoration(
          color: StyleMateTheme.secondary,
          borderRadius: BorderRadius.circular(tamano / 3),
          border: Border.all(color: StyleMateTheme.line),
        ),
        child: Icon(
          Icons.auto_awesome,
          size: tamano * 0.55,
          color: StyleMateTheme.primary,
        ),
      ),
    );
  }
}

/// Burbuja de mensaje: asistente a la izquierda (blanca) y usuaria a la derecha
/// (beige Old Money). Conserva una etiqueta semántica por mensaje.
class BurbujaChat extends StatelessWidget {
  const BurbujaChat({super.key, required this.mensaje});

  /// Beige Old Money de las burbujas de la usuaria.
  static const Color fondoUsuaria = StyleMateTheme.secondary;

  final MensajeChat mensaje;

  @override
  Widget build(BuildContext context) {
    final esAsistente = mensaje.autor == AutorMensaje.asistente;
    final texto = Text(
      mensaje.texto,
      style: const TextStyle(
        fontSize: 14,
        height: 1.45,
        color: StyleMateTheme.contrast,
      ),
    );
    final contenido = Container(
      constraints: const BoxConstraints(maxWidth: 280),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: esAsistente ? Colors.white : fondoUsuaria,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(esAsistente ? 4 : 16),
          topRight: Radius.circular(esAsistente ? 16 : 4),
          bottomLeft: const Radius.circular(16),
          bottomRight: const Radius.circular(16),
        ),
        border: esAsistente ? Border.all(color: StyleMateTheme.line) : null,
      ),
      child: texto,
    );

    return Semantics(
      container: true,
      label: '${esAsistente ? 'Asistente de estilo' : 'Tú'}: ${mensaje.texto}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: esAsistente
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const AvatarAsistente(),
                  const SizedBox(width: 8),
                  Flexible(child: contenido),
                ],
              )
            : Align(alignment: Alignment.centerRight, child: contenido),
      ),
    );
  }
}
