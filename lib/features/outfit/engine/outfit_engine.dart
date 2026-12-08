import 'package:flutter/foundation.dart';
import 'package:stylemate/features/outfit/engine/generation_result.dart';
import 'package:stylemate/features/outfit/engine/outfit_proposal.dart';
import 'package:stylemate/features/outfit/models/outfit_context.dart';
import 'package:stylemate/features/wardrobe/data/color_normalizer.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/models/garment_form_state.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// Versión de las reglas deterministas (RF-310). Cambiar el algoritmo exige
/// subirla: la misma semilla con otra versión produce otra identidad.
// ignore: constant_identifier_names
const int REGLA_VERSION = 1;

/// Número máximo de candidatos por rol antes de combinar (rendimiento) y
/// número máximo de propuestas entregadas. Sin relleno: nunca se inventan
/// conjuntos para alcanzar estas cotas.
const int _topNPorRol = 5;
const int _maxPropuestas = 6;

/// RF-318: texto legible compartido por asistente, resultados y motor. Sin
/// códigos, IDs ni terminología técnica.
const String mensajeAnclaNoDisponible =
    'Esta prenda debe estar disponible para combinarla. Puedes revisar su estado en la ficha.';

/// RF-319: avisos de la sustitución de una sola pieza.
const String mensajeSinSustituto =
    'No encontramos otra opción compatible para esta pieza';
const String mensajeCambioCorrecto =
    'Prenda cambiada. Las demás piezas y tu prenda principal siguen igual.';
const String mensajeAnclaNoSustituible =
    'Esta prenda es tu prenda principal y no se puede cambiar en esta búsqueda.';

/// RF-320: motivos breves, en español y sin IDs, para el resultado de la
/// sustitución. `aviso` sigue siendo el texto del liveRegion aprobado en RF-319.
const String motivoCambioCorrecto =
    'Ancla conservada; disponibilidad, color, estilo, clima y ocasión revisados.';
const String motivoSinSustituto =
    'No hay otra prenda disponible del mismo rol que cumpla tus criterios.';
const String motivoPiezaNoDisponible =
    'Una prenda del conjunto ya no está disponible. No hicimos cambios.';
const String motivoAnclaNoDisponible =
    'Tu prenda principal ya no está disponible. No hicimos cambios.';

/// TASK-146: la prenda cambiada manualmente no se puede conservar.
const String mensajePrendaFijadaNoDisponible =
    'La prenda que quieres conservar ya no está disponible. Elige otra o '
    'vuelve al outfit anterior.';
const String mensajePrendaFijadaSinCategoria =
    'La prenda que quieres conservar no tiene una categoría que podamos '
    'combinar.';

/// TASK-153: ya no quedan combinaciones nuevas que ofrecer.
const String mensajeSinCombinacionesNuevas =
    'No hay más combinaciones nuevas con tu selección.';

/// Capas que el motor añade después de la estructura base; el ancla también
/// puede ocuparlas y entonces se fija antes de cualquier selección genérica.
const Set<RolPrenda> _rolesOpcionales = <RolPrenda>{
  RolPrenda.chaqueta,
  RolPrenda.accesorio,
  RolPrenda.cartera,
};

/// Motor determinista de outfits (RF-307/308/309/310).
///
/// Es Dart puro e inyectable: no consulta red, base de datos, Storage ni el
/// reloj. Toda la información llega en un [OutfitContext] ya filtrado por el
/// `WardrobeViewModel` de la sesión (prendas propias, activas y disponibles).
/// La misma entrada y la misma semilla dan siempre la misma salida.
class OutfitEngine {
  const OutfitEngine();

  /// Semilla estable derivada de la selección, sin azar no sembrado.
  ///
  /// Permite que dos generaciones de la misma selección coincidan y que
  /// «Reproducir» repita exactamente el resultado.
  static int semillaPara(OutfitContext contexto) => _hashEstable(
    <String>[
      contexto.uid,
      contexto.fechaCivil ?? '',
      contexto.ocasion ?? '',
      contexto.clima ?? '',
      contexto.tipoCalzado ?? '',
      '$REGLA_VERSION',
    ].join('|'),
  );

  GenerationResult generate(OutfitContext contexto, {int semilla = 1}) =>
      _generar(contexto, semilla: semilla);

  /// TASK-146: nuevas combinaciones conservando [prendaFijadaId] (la prenda
  /// cambiada manualmente) y variando el resto. Misma semilla y mismas reglas
  /// duras; la firma pública de [generate] no cambia.
  GenerationResult generarConservando(
    OutfitContext contexto, {
    required String prendaFijadaId,
    int semilla = 1,
  }) => _generar(contexto, semilla: semilla, prendaFijadaId: prendaFijadaId);

  /// TASK-153: firma completa de una propuesta (rol, ID y posición). Dos
  /// propuestas con la misma firma son la misma combinación y no deben
  /// repetirse entre usos de «Otra propuesta» o «Combinar conservando».
  static String firmaCompleta(OutfitProposal propuesta) => propuesta.items
      .map((item) => '${item.rol.name}:${item.garmentId}@${item.posicion}')
      .join('|');

  /// TASK-153: cuántos roles principales cambian respecto de [referencia].
  static int cambiosPrincipales(
    OutfitProposal propuesta,
    OutfitProposal referencia,
  ) {
    var cambios = 0;
    for (final rol in _rolesPrincipales) {
      if (propuesta.roles[rol] != referencia.roles[rol]) {
        cambios++;
      }
    }
    return cambios;
  }

  /// TASK-153: cambios totales por hueco (rol+posición), contando también las
  /// piezas que desaparecen respecto de [referencia].
  static int cambiosRespecto(
    OutfitProposal propuesta,
    OutfitProposal referencia,
  ) {
    String clave(ItemPropuesta item) => '${item.rol.name}@${item.posicion}';
    final previos = <String, String>{
      for (final item in referencia.items) clave(item): item.garmentId,
    };
    final actuales = <String, String>{
      for (final item in propuesta.items) clave(item): item.garmentId,
    };
    var cambios = 0;
    for (final entrada in previos.entries) {
      if (actuales[entrada.key] != entrada.value) {
        cambios++;
      }
    }
    for (final entrada in actuales.entries) {
      if (!previos.containsKey(entrada.key)) {
        cambios++;
      }
    }
    return cambios;
  }

  /// TASK-153: nuevas combinaciones completas, sin repetir las firmas de
  /// [excluir] y priorizando las que más cambian respecto de [referencia].
  ///
  /// Prueba varias semillas derivadas de [semilla], por lo que el mismo estado
  /// produce siempre las mismas opciones. Con [prendaFijadaId] conserva esa
  /// prenda y varía el resto; sin él regenera el outfit completo.
  GenerationResult generarOpcionesNuevas(
    OutfitContext contexto, {
    int semilla = 1,
    String? prendaFijadaId,
    Set<String> excluir = const <String>{},
    OutfitProposal? referencia,
    int intentos = 8,
  }) {
    final vistos = <String>{...excluir};
    final candidatos = <OutfitProposal>[];
    for (var intento = 0; intento < intentos; intento++) {
      final resultado = _generar(
        contexto,
        semilla: semilla + intento * 97,
        prendaFijadaId: prendaFijadaId,
      );
      for (final propuesta in resultado.outfits) {
        if (vistos.add(firmaCompleta(propuesta))) {
          candidatos.add(propuesta);
        }
      }
      if (candidatos.length >= _maxPropuestas) {
        break;
      }
    }
    if (referencia != null) {
      candidatos.sort((a, b) {
        final porPrincipal = cambiosPrincipales(
          b,
          referencia,
        ).compareTo(cambiosPrincipales(a, referencia));
        if (porPrincipal != 0) {
          return porPrincipal;
        }
        final porTotal = cambiosRespecto(
          b,
          referencia,
        ).compareTo(cambiosRespecto(a, referencia));
        return porTotal != 0
            ? porTotal
            : firmaCompleta(a).compareTo(firmaCompleta(b));
      });
    }
    if (candidatos.isEmpty) {
      return GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.sinCoincidencias,
        explicacion: mensajeSinCombinacionesNuevas,
      );
    }
    return GenerationResult(
      outfits: List<OutfitProposal>.unmodifiable(candidatos),
      estado: EstadoGeneracion.listo,
      explicacion: 'Nuevas combinaciones con tus prendas disponibles.',
    );
  }

  GenerationResult _generar(
    OutfitContext contexto, {
    int semilla = 1,
    String? prendaFijadaId,
  }) {
    final ocasion = contexto.ocasion;
    final clima = contexto.clima;

    // RF-317/318: el ancla se resuelve por ID dentro del inventario propio ya
    // filtrado. Si no está activa y disponible, no se genera nada: jamás se
    // entrega un outfit que la omita ni se cambia su estado automáticamente.
    final anclaId = contexto.anclaId;
    Garment? ancla;
    RolPrenda? rolAncla;
    if (anclaId != null && anclaId.isNotEmpty) {
      for (final prenda in contexto.prendasElegibles) {
        if (prenda.id == anclaId && prenda.activa && prenda.estaDisponible) {
          ancla = prenda;
          break;
        }
      }
      if (ancla == null) {
        return GenerationResult(
          outfits: const <OutfitProposal>[],
          estado: EstadoGeneracion.sinCoincidencias,
          explicacion: mensajeAnclaNoDisponible,
        );
      }
      rolAncla = rolDe(ancla);
      if (rolAncla == null) {
        return GenerationResult(
          outfits: const <OutfitProposal>[],
          estado: EstadoGeneracion.sinCoincidencias,
          explicacion: 'Tu prenda principal no tiene una categoría que podamos combinar. Elige otra prenda.',
        );
      }
    }

    // TASK-146: prenda cambiada manualmente que debe conservarse al pedir
    // nuevas combinaciones. Se trata como una segunda pieza fija, además del
    // ancla, sin tocar `OutfitContext` ni el contrato de la API.
    Garment? prendaFijada;
    RolPrenda? rolFijado;
    final fijadaId = prendaFijadaId?.trim();
    if (fijadaId != null && fijadaId.isNotEmpty && fijadaId != anclaId) {
      for (final prenda in <Garment>[
        ...contexto.prendasElegibles,
        ...contexto.accesoriosElegibles,
        ...contexto.carterasElegibles,
      ]) {
        if (prenda.id == fijadaId && prenda.activa && prenda.estaDisponible) {
          prendaFijada = prenda;
          break;
        }
      }
      if (prendaFijada == null) {
        return GenerationResult(
          outfits: const <OutfitProposal>[],
          estado: EstadoGeneracion.sinCoincidencias,
          explicacion: mensajePrendaFijadaNoDisponible,
        );
      }
      rolFijado = rolDe(prendaFijada);
      if (rolFijado == null) {
        return GenerationResult(
          outfits: const <OutfitProposal>[],
          estado: EstadoGeneracion.sinCoincidencias,
          explicacion: mensajePrendaFijadaSinCategoria,
        );
      }
    }

    // RF-216 / RF-309: se reutiliza la función aprobada del armario, sin
    // reimplementar sus etiquetas ni sus reglas de disponibilidad.
    final faltantes = _faltantesEsenciales(contexto.prendasElegibles);
    if (faltantes.isNotEmpty) {
      return GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.insuficiente,
        faltantes: faltantes,
        explicacion: mensajeEsenciales(faltantes),
      );
    }

    final elegibles = <String, Garment>{};
    for (final prenda in <Garment>[
      ...contexto.prendasElegibles,
      ...contexto.accesoriosElegibles,
      ...contexto.carterasElegibles,
    ]) {
      if (prenda.id.isNotEmpty) {
        elegibles.putIfAbsent(prenda.id, () => prenda);
      }
    }

    final porCategoria = <String, List<Garment>>{};
    for (final prenda in contexto.prendasElegibles) {
      if (!prenda.activa || !prenda.estaDisponible) {
        continue;
      }
      final categoria = _categoria(prenda);
      porCategoria.putIfAbsent(categoria, () => <Garment>[]).add(prenda);
    }

    final estiloObjetivo = _estiloObjetivo(elegibles.values);
    final contextoEvaluado = _Evaluacion(
      ocasion: ocasion,
      clima: clima,
      estilo: estiloObjetivo,
    );

    // RF-307: igualdad exacta normalizada. Nunca se buscan sinónimos ni se
    // sustituye un tipo por otro (botas ≠ tacones).
    final preferencia = _preferenciaCalzado(contexto.tipoCalzado);
    // RF-402: los mismos criterios alimentan las reglas duras de todas las
    // capas, incluidos accesorio y cartera, y la propuesta guardada.
    final criterios = CriteriosOutfit(
      ocasion: ocasion,
      clima: clima,
      calzadoSolicitado: preferencia,
      estilo: estiloObjetivo,
    );
    if (ancla != null &&
        rolAncla == RolPrenda.calzado &&
        preferencia != null &&
        MetadataMatcher.normalizar(ancla.subcategoria ?? '') != preferencia) {
      return GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.sinCoincidencias,
        explicacion:
            'Tu prenda principal no coincide con el tipo de calzado elegido. '
            'Cambia la preferencia o elige otra prenda.',
      );
    }
    final tipoCartera = contexto.tipoCartera;
    if (ancla != null &&
        rolAncla == RolPrenda.cartera &&
        tipoCartera != null &&
        MetadataMatcher.normalizar(ancla.subcategoria ?? '') !=
            MetadataMatcher.normalizar(tipoCartera)) {
      return GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.sinCoincidencias,
        explicacion:
            'Tu prenda principal no coincide con el tipo de cartera elegido. '
            'Cambia la preferencia o elige otra prenda.',
      );
    }
    var calzado =
        porCategoria[GarmentFormState.categoriaCalzado] ?? const <Garment>[];
    if (preferencia != null) {
      calzado = calzado
          .where(
            (prenda) =>
                MetadataMatcher.normalizar(prenda.subcategoria ?? '') ==
                preferencia,
          )
          .toList(growable: false);
      if (calzado.isEmpty) {
        return GenerationResult(
          outfits: const <OutfitProposal>[],
          estado: EstadoGeneracion.sinCoincidencias,
          explicacion:
              'No encontramos calzado de ese tipo. ¿Cambias la preferencia?',
        );
      }
    }

    var top = _top(
      porCategoria['blusas-tops'] ?? const <Garment>[],
      contextoEvaluado,
    );
    var pantalones = _top(
      porCategoria['pantalones'] ?? const <Garment>[],
      contextoEvaluado,
    );
    var faldas = _top(
      porCategoria['faldas'] ?? const <Garment>[],
      contextoEvaluado,
    );
    var shorts = _top(
      porCategoria['shorts'] ?? const <Garment>[],
      contextoEvaluado,
    );
    var vestidos = _top(
      porCategoria['vestidos'] ?? const <Garment>[],
      contextoEvaluado,
    );
    final chaquetas = _top(
      porCategoria['chaquetas'] ?? const <Garment>[],
      contextoEvaluado,
    );
    var zapatos = _top(calzado, contextoEvaluado);

    // RF-401: solo IDs reales del inventario propio ya filtrado. RF-402:
    // descartar bajas o no disponibles antes de ocupar un hueco del top-N;
    // el resto de reglas duras se comprueba al seleccionar, con los colores
    // ya fijados de cada propuesta.
    final accesorios = contexto.incluirAccesorios
        ? _top(
            contexto.accesoriosElegibles
                .where((prenda) => prenda.activa && prenda.estaDisponible)
                .toList(),
            contextoEvaluado,
          )
        : const <Garment>[];
    final carterasDisponibles = contexto.incluirCartera
        ? contexto.carterasElegibles.where(
            (prenda) =>
                prenda.activa &&
                prenda.estaDisponible &&
                (contexto.tipoCartera == null ||
                    MetadataMatcher.normalizar(prenda.subcategoria ?? '') ==
                        MetadataMatcher.normalizar(contexto.tipoCartera!)),
          )
        : const <Garment>[];
    final carteras = _top(carterasDisponibles.toList(), contextoEvaluado);

    // RF-317: la lista del rol del ancla se reduce a la propia prenda. Así
    // aparece exactamente una vez en TODAS las propuestas, sin sustituirla ni
    // retirarla; las reglas de los demás roles se mantienen intactas.
    if (ancla != null) {
      switch (rolAncla!) {
        case RolPrenda.superior:
          top = <Garment>[ancla];
        case RolPrenda.inferior:
          final categoriaAncla = _categoria(ancla);
          pantalones = categoriaAncla == 'pantalones'
              ? <Garment>[ancla]
              : const <Garment>[];
          faldas = categoriaAncla == 'faldas'
              ? <Garment>[ancla]
              : const <Garment>[];
          shorts = categoriaAncla == 'shorts'
              ? <Garment>[ancla]
              : const <Garment>[];
        case RolPrenda.vestido:
          vestidos = <Garment>[ancla];
        case RolPrenda.calzado:
          zapatos = <Garment>[ancla];
        case RolPrenda.chaqueta:
        case RolPrenda.accesorio:
        case RolPrenda.cartera:
          // Capas opcionales: se fijan dentro de evaluar().
          break;
      }
    }

    // TASK-146: la prenda fijada reduce su rol a esa única prenda. Un vestido
    // fijado ocupa el cuerpo completo y excluye blusa/top y short/pantalón.
    if (prendaFijada != null) {
      switch (rolFijado!) {
        case RolPrenda.superior:
          top = <Garment>[prendaFijada];
        case RolPrenda.inferior:
          final categoriaFijada = _categoria(prendaFijada);
          if (categoriaFijada == 'pantalones') {
            pantalones = <Garment>[prendaFijada];
          } else if (categoriaFijada == 'faldas') {
            faldas = <Garment>[prendaFijada];
          } else if (categoriaFijada == 'shorts') {
            shorts = <Garment>[prendaFijada];
          }
        case RolPrenda.vestido:
          vestidos = <Garment>[prendaFijada];
          top = const <Garment>[];
          pantalones = const <Garment>[];
          faldas = const <Garment>[];
          shorts = const <Garment>[];
        case RolPrenda.calzado:
          zapatos = <Garment>[prendaFijada];
        case RolPrenda.chaqueta:
        case RolPrenda.accesorio:
        case RolPrenda.cartera:
          // Capas opcionales: se fijan dentro de evaluar().
          break;
      }
    }

    final candidatos = <_Candidato>[];

    void evaluar(Map<RolPrenda, Garment> base) {
      // `roles` sigue siendo la vista de compatibilidad del contrato v1 (un ID
      // por rol); `items` es la fuente de verdad cuando hay varios accesorios.
      final roles = Map<RolPrenda, Garment>.from(base);
      final items = <ItemPropuesta>[
        for (final entrada in base.entries)
          ItemPropuesta(rol: entrada.key, garmentId: entrada.value.id),
      ];
      final porId = <String, Garment>{
        for (final entrada in base.entries) entrada.value.id: entrada.value,
      };
      final usados = <String>{...porId.keys};

      void agregar(Garment prenda, RolPrenda rol, {String? subtipo}) {
        final posicion = items.where((item) => item.rol == rol).length;
        items.add(
          ItemPropuesta(
            rol: rol,
            garmentId: prenda.id,
            subtipo: subtipo,
            posicion: posicion,
          ),
        );
        porId.putIfAbsent(prenda.id, () => prenda);
        usados.add(prenda.id);
        roles.putIfAbsent(rol, () => prenda);
      }

      // RF-402: la compatibilidad de un complemento se mide contra TODAS las
      // prendas ya fijadas en ESTA propuesta, nunca contra una lista global.
      List<String> coloresFijados() {
        final colores = <String>[];
        for (final item in items) {
          final prenda = porId[item.garmentId];
          if (prenda == null) {
            continue;
          }
          final color = OutfitEngine._color(prenda);
          if (color.isNotEmpty) {
            colores.add(color);
          }
        }
        return colores;
      }

      bool compatible(Garment prenda, RolPrenda rol) => _cumpleRestricciones(
        prenda,
        rol: rol,
        criterios: criterios,
        anclaId: anclaId,
        yaUsados: usados,
        otrosColores: coloresFijados(),
        preferenciaCalzado: preferencia,
      );

      var conCapa = false;
      if (ancla != null) {
        final rol = rolAncla!;
        if (_rolesOpcionales.contains(rol)) {
          agregar(
            ancla,
            rol,
            subtipo: rol == RolPrenda.accesorio ? _subtipo(ancla) : null,
          );
          if (rol == RolPrenda.chaqueta) {
            conCapa = true;
          }
        } else if (roles[rol]?.id != ancla.id) {
          // Red de seguridad: las listas base ya se reducen al ancla.
          return;
        }
      }
      if (prendaFijada != null) {
        final rol = rolFijado!;
        if (_rolesOpcionales.contains(rol)) {
          if ((rol == RolPrenda.chaqueta || rol == RolPrenda.cartera) &&
              rolAncla == rol &&
              ancla!.id != prendaFijada.id) {
            return;
          }
          agregar(
            prendaFijada,
            rol,
            subtipo: rol == RolPrenda.accesorio ? _subtipo(prendaFijada) : null,
          );
          if (rol == RolPrenda.chaqueta) {
            conCapa = true;
          }
        } else if (roles[rol]?.id != prendaFijada.id) {
          return;
        }
      }
      // TASK-146: chaqueta y vestido comparten silueta. Con manga corta o
      // larga no se añade chaqueta; sin mangas o con tiras sí. Solo se usa la
      // `subcategoria` disponible: si no declara mangas, no se inventa nada y
      // se conserva el comportamiento anterior.
      final vestidoBase = base[RolPrenda.vestido];
      final permiteChaqueta =
          vestidoBase == null || _chaquetaPermitidaConVestido(vestidoBase);
      if (rolAncla != RolPrenda.chaqueta &&
          rolFijado != RolPrenda.chaqueta &&
          permiteChaqueta &&
          contexto.incluirChaqueta != false) {
        final chaqueta = _primeraNoUsada(chaquetas, usados, (prenda) {
          if (contexto.incluirChaqueta == true) {
            return compatible(prenda, RolPrenda.chaqueta);
          }
          if (clima == null || clima.isEmpty) {
            return true;
          }
          final etiqueta = prenda.clima?.trim() ?? '';
          return etiqueta.isEmpty ||
              MetadataMatcher.coincideClima(prenda, clima);
        });
        if (chaqueta != null) {
          agregar(chaqueta, RolPrenda.chaqueta);
          conCapa = true;
        }
      }

      // TASK-067/contrato v5 §1: hasta `maxAccesorios` (0..3) con IDs
      // DISTINTOS. Dos piezas reales del mismo subtipo —o sin subtipo— son
      // accesorios distintos y ocupan posiciones consecutivas; el subtipo ya no es
      // un filtro duro. La cartera sigue siendo independiente y única.
      var conComplementos = false;
      if (contexto.incluirAccesorios && rolAncla != RolPrenda.accesorio) {
        while (items.where((item) => item.rol == RolPrenda.accesorio).length <
            contexto.maxAccesorios) {
          final accesorio = _primeraNoUsada(
            accesorios,
            usados,
            (prenda) => compatible(prenda, RolPrenda.accesorio),
          );
          if (accesorio == null) {
            break;
          }
          final subtipo = _subtipo(accesorio);
          agregar(
            accesorio,
            RolPrenda.accesorio,
            subtipo: subtipo.isEmpty ? null : subtipo,
          );
          conComplementos = true;
        }
      }
      if (contexto.incluirCartera &&
          rolAncla != RolPrenda.cartera &&
          !roles.containsKey(RolPrenda.cartera)) {
        final cartera = _primeraNoUsada(
          carteras,
          usados,
          (prenda) => compatible(prenda, RolPrenda.cartera),
        );
        if (cartera != null) {
          agregar(cartera, RolPrenda.cartera);
          conComplementos = true;
        }
      }

      // Un mismo ID jamás ocupa dos huecos y ningún rol obligatorio queda
      // desplazado: las estructuras base ya se construyen con listas no vacías.
      if (usados.length != items.length) {
        return;
      }
      for (final entrada in base.entries) {
        if (roles[entrada.key]?.id != entrada.value.id) {
          return;
        }
      }

      final prendas = <Garment>[
        for (final item in items) porId[item.garmentId]!,
      ];
      var puntaje = prendas.fold<int>(
        0,
        (total, prenda) => total + _puntajePrenda(prenda, contextoEvaluado),
      );

      if (conCapa && (clima == 'frio' || clima == 'lluvioso')) {
        puntaje += 2;
      }
      final calzadoElegido = base[RolPrenda.calzado]!;
      final lluviaConSandalias =
          clima == 'lluvioso' &&
          MetadataMatcher.normalizar(calzadoElegido.subcategoria ?? '') ==
              'sandalias';
      if (lluviaConSandalias) {
        puntaje -= 2;
      }

      final colores = <String>[];
      for (final prenda in prendas) {
        final color = _color(prenda);
        if (color.isNotEmpty) {
          colores.add(color);
        }
      }
      var puntajeColor = 0;
      for (var i = 0; i < colores.length; i++) {
        for (var j = i + 1; j < colores.length; j++) {
          puntajeColor += _puntajeColor(colores[i], colores[j]);
        }
      }
      puntaje += puntajeColor;

      final compatibilidad = _compatibilidadClima(prendas, clima);
      final explicacion = _explicacion(conComplementos: conComplementos);
      // Sin accesorios adicionales se mantiene la clave v1: la semilla, el
      // desempate FNV y la identidad de la propuesta no cambian (RF-310/311).
      final clave = items.length == roles.length
          ? _claveRoles(roles)
          : _claveItems(items);
      candidatos.add(
        _Candidato(
          roles: Map<RolPrenda, Garment>.unmodifiable(roles),
          items: _ordenItemsMotor(items),
          puntaje: puntaje,
          explicacion: explicacion,
          compatibilidad: compatibilidad,
          hash: _hashEstable('$clave|$semilla|$REGLA_VERSION'),
          clave: clave,
        ),
      );
    }

    // RF-308: cuatro estructuras cerradas. Las tres primeras comparten top;
    // la cuarta usa vestido como pieza única de cuerpo.
    for (final topPrenda in top) {
      for (final zapato in zapatos) {
        for (final inferior in pantalones) {
          evaluar(<RolPrenda, Garment>{
            RolPrenda.superior: topPrenda,
            RolPrenda.inferior: inferior,
            RolPrenda.calzado: zapato,
          });
        }
        for (final inferior in faldas) {
          evaluar(<RolPrenda, Garment>{
            RolPrenda.superior: topPrenda,
            RolPrenda.inferior: inferior,
            RolPrenda.calzado: zapato,
          });
        }
        for (final inferior in shorts) {
          evaluar(<RolPrenda, Garment>{
            RolPrenda.superior: topPrenda,
            RolPrenda.inferior: inferior,
            RolPrenda.calzado: zapato,
          });
        }
      }
    }
    for (final vestido in vestidos) {
      for (final zapato in zapatos) {
        evaluar(<RolPrenda, Garment>{
          RolPrenda.vestido: vestido,
          RolPrenda.calzado: zapato,
        });
      }
    }

    if (candidatos.isEmpty) {
      return GenerationResult(
        outfits: const <OutfitProposal>[],
        estado: EstadoGeneracion.sinCoincidencias,
        explicacion:
            'No encontramos una combinación completa con tus prendas '
            'y esta selección.',
      );
    }

    // RF-311: se conserva el desempate FNV de `_comparar` y se añade solo una
    // penalización de similitud entre propuestas ya seleccionadas. Las reglas
    // duras RF-307–310 y la semilla no se tocan: la misma entrada da el mismo
    // orden y la misma identidad de propuesta.
    final orden = ordenarConVariedadIndices(
      firmas: [
        for (final candidato in candidatos)
          firmaRolesPrincipales(candidato.rolesIds),
      ],
      puntajes: [for (final candidato in candidatos) candidato.puntaje],
      hashes: [for (final candidato in candidatos) candidato.hash],
      claves: [for (final candidato in candidatos) candidato.clave],
    );
    final ordenados = [for (final indice in orden) candidatos[indice]];
    final outfits = <OutfitProposal>[];
    for (
      var indice = 0;
      indice < ordenados.length && indice < _maxPropuestas;
      indice++
    ) {
      final candidato = ordenados[indice];
      final roles = <RolPrenda, String>{
        for (final entrada in candidato.roles.entries)
          entrada.key: entrada.value.id,
      };
      outfits.add(
        OutfitProposal(
          id:
              'v$REGLA_VERSION-s$semilla-i${indice + 1}-'
              '${candidato.hash.toRadixString(16)}',
          roles: roles,
          items: candidato.items,
          fechaCivil: contexto.fechaCivil,
          criterios: criterios,
          versionReglas: REGLA_VERSION,
          semilla: semilla,
          puntaje: candidato.puntaje,
          explicacion: candidato.explicacion,
          compatibilidadClima: candidato.compatibilidad,
        ),
      );
    }

    return GenerationResult(
      outfits: outfits,
      estado: EstadoGeneracion.listo,
      explicacion: 'Propuestas creadas solo con tus prendas disponibles.',
    );
  }

  // --- Reglas declaradas y versionadas -----------------------------------

  /// Tabla de formalidad por ocasión y estilo. Los metadatos vacíos son
  /// neutros: nunca se inventa un estilo para penalizar una prenda.
  static const Map<String, Map<String, int>>
  _formalidad = <String, Map<String, int>>{
    'evento_formal': <String, int>{'formal': 2, 'casual': -2, 'deportivo': -2},
    'salida_casual': <String, int>{'casual': 2, 'formal': -2, 'deportivo': 0},
    'trabajo': <String, int>{'formal': 2, 'deportivo': -2},
    'universidad': <String, int>{'casual': 1, 'formal': -1},
    'cita': <String, int>{'formal': 1, 'deportivo': -1},
    'fiesta': <String, int>{'formal': 1, 'deportivo': -1},
  };

  static const Set<String> _neutros = <String>{
    'negro',
    'blanco',
    'gris',
    'beige',
    'cafe',
  };

  static const Set<String> _complementarios = <String>{
    'amarillo|azul',
    'rojo|verde',
    'amarillo|morado',
    'rosa|verde',
    'blanco|negro',
  };

  static const Set<String> _choques = <String>{
    'azul|cafe',
    'cafe|morado',
    'rojo|rosa',
    'amarillo|verde',
    'naranja|rojo',
  };

  static int _puntajePrenda(Garment prenda, _Evaluacion contexto) {
    var puntaje = 0;
    final clima = contexto.clima;
    if (clima != null && clima.isNotEmpty) {
      final etiquetaClima = prenda.clima?.trim() ?? '';
      if (etiquetaClima.isNotEmpty) {
        puntaje += MetadataMatcher.coincideClima(prenda, clima) ? 3 : -3;
      }
    }
    final ocasion = contexto.ocasion;
    if (ocasion != null && ocasion.isNotEmpty && prenda.ocasiones.isNotEmpty) {
      puntaje += MetadataMatcher.coincideOcasion(prenda, ocasion) ? 3 : 0;
    }
    final estilo = _idEstilo(prenda.estilo);
    if (ocasion != null && estilo.isNotEmpty) {
      puntaje += _formalidad[ocasion]?[estilo] ?? 0;
    }
    if (contexto.estilo != null &&
        estilo.isNotEmpty &&
        estilo == contexto.estilo) {
      puntaje += 1;
    }
    return puntaje;
  }

  /// Armonía por ID/slug normalizado. Los colores personalizados se
  /// normalizan con el mismo slug que M2 y caen en neutro (0): nunca se
  /// inventa una relación de complementariedad no declarada.
  static int _puntajeColor(String primero, String segundo) {
    if (primero.isEmpty || segundo.isEmpty) {
      return 0;
    }
    if (_neutros.contains(primero) || _neutros.contains(segundo)) {
      return 1;
    }
    final par = _par(primero, segundo);
    if (_complementarios.contains(par)) {
      return 1;
    }
    if (_choques.contains(par)) {
      return -1;
    }
    return 0;
  }

  static String _par(String a, String b) {
    final ordenado = <String>[a, b]..sort();
    return '${ordenado[0]}|${ordenado[1]}';
  }

  static CompatibilidadClima _compatibilidadClima(
    Iterable<Garment> prendas,
    String? clima,
  ) {
    if (clima == null || clima.isEmpty) {
      return CompatibilidadClima.neutra;
    }
    var compatibles = 0;
    var incompatibles = 0;
    for (final prenda in prendas) {
      final etiqueta = prenda.clima?.trim() ?? '';
      if (etiqueta.isEmpty) {
        continue;
      }
      if (MetadataMatcher.coincideClima(prenda, clima)) {
        compatibles++;
      } else {
        incompatibles++;
      }
    }
    if (compatibles > 0 && incompatibles == 0) {
      return CompatibilidadClima.compatible;
    }
    if (incompatibles > 0 && compatibles == 0) {
      return CompatibilidadClima.incompatible;
    }
    if (compatibles > 0) {
      return CompatibilidadClima.mixta;
    }
    return CompatibilidadClima.neutra;
  }

  /// TASK-067/contrato v5 §2: sin frases «Para `clima`» ni «Para `ocasión`»
  /// ni sustitutos redundantes. Solo se afirma lo verificable: complementos
  /// reales del armario o un conjunto armado con prendas disponibles.
  static String _explicacion({required bool conComplementos}) => conComplementos
      ? 'Complementos de tu armario que armonizan con tu conjunto.'
      : 'Conjunto armado solo con tus prendas disponibles.';

  // --- Utilidades puras ----------------------------------------------------

  /// RF-216/RF-308: un vestido cubre parte superior e inferior. La función del
  /// armario exige una blusa/top aunque exista vestido; aquí se descuenta solo
  /// ese grupo cuando hay un vestido disponible. La regla del armario no se
  /// modifica (fuera de esta tarea).
  static List<String> _faltantesEsenciales(List<Garment> prendas) {
    final faltantes = calcularEsencialesFaltantes(prendas).toList();
    final hayVestido = prendas.any(
      (prenda) =>
          prenda.activa &&
          prenda.estaDisponible &&
          _categoria(prenda) == 'vestidos',
    );
    if (hayVestido) {
      faltantes.remove('parte superior');
    }
    return faltantes;
  }

  static String _categoria(Garment prenda) =>
      prenda.categoria.trim().toLowerCase();

  /// Subtipo canónico de un complemento, derivado de la `subcategoria` real.
  /// Vacío significa «sin subtipo declarado»: cuenta como un único cubo para
  /// no proponer dos piezas indistinguibles (RF-404).
  static String _subtipo(Garment prenda) =>
      MetadataMatcher.normalizar(prenda.subcategoria ?? '')
          .replaceAll(' ', '_');

  /// Orden fijo de lectura de P19: rol y, dentro del rol, posición.
  static List<ItemPropuesta> _ordenItemsMotor(Iterable<ItemPropuesta> items) {
    final copia = items.toList()
      ..sort((a, b) {
        final porRol = a.rol.orden.compareTo(b.rol.orden);
        if (porRol != 0) {
          return porRol;
        }
        final porPosicion = a.posicion.compareTo(b.posicion);
        return porPosicion != 0
            ? porPosicion
            : a.garmentId.compareTo(b.garmentId);
      });
    return List<ItemPropuesta>.unmodifiable(copia);
  }

  /// Clave heredada (RF-311): solo roles principales/opcionales monovaluados.
  /// Se conserva para no cambiar la identidad ni el orden de las propuestas
  /// que no tienen accesorios adicionales.
  static String _claveRoles(Map<RolPrenda, Garment> roles) {
    final partes =
        roles.entries
            .map((entrada) => '${entrada.key.name}:${entrada.value.id}')
            .toList()
          ..sort();
    return partes.join('|');
  }

  /// Identidad completa de una propuesta: TODOS los IDs, subtipos y posiciones.
  static String _claveItems(List<ItemPropuesta> items) {
    final partes = <String>[
      for (final item in items)
        '${item.rol.name}:${item.subtipo ?? ''}:${item.garmentId}@${item.posicion}',
    ]..sort();
    return partes.join('|');
  }

  /// RF-317: rol natural de una prenda según su categoría guardada. Las
  /// subcategorías se respetan donde hay regla dura (calzado y cartera).
  static RolPrenda? rolDe(Garment prenda) => switch (_categoria(prenda)) {
    'blusas-tops' => RolPrenda.superior,
    'pantalones' || 'faldas' || 'shorts' => RolPrenda.inferior,
    'vestidos' => RolPrenda.vestido,
    GarmentFormState.categoriaCalzado => RolPrenda.calzado,
    'chaquetas' => RolPrenda.chaqueta,
    'accesorios' => RolPrenda.accesorio,
    'carteras' => RolPrenda.cartera,
    _ => null,
  };

  /// TASK-146: regla de chaqueta con vestido usando solo metadatos reales.
  ///
  /// `Garment` no tiene un campo de manga: la única fuente es `subcategoria`.
  /// «sin mangas», «tiras», «strapless» o «bandeau» permiten chaqueta; si
  /// menciona manga (corta o larga) no se propone. Sin dato se conserva la
  /// regla anterior (chaqueta permitida) para no inventar mangas.
  static bool _chaquetaPermitidaConVestido(Garment vestido) {
    final sub = MetadataMatcher.normalizar(vestido.subcategoria ?? '');
    if (sub.isEmpty) {
      return true;
    }
    if (sub.contains('sin manga') ||
        sub.contains('tiras') ||
        sub.contains('strapless') ||
        sub.contains('bandeau')) {
      return true;
    }
    return !sub.contains('manga');
  }

  static String _idEstilo(String? valor) =>
      MetadataMatcher.normalizar(valor ?? '').replaceAll(' ', '_');

  static String _color(Garment prenda) {
    final dominante = prenda.colorDominante?.trim() ?? '';
    final nombre = prenda.color?.trim() ?? '';
    return slugColor(dominante.isNotEmpty ? dominante : nombre);
  }

  static String? _preferenciaCalzado(String? valor) {
    if (valor == null) {
      return null;
    }
    final normalizado = MetadataMatcher.normalizar(valor);
    return normalizado.isEmpty || normalizado == 'cualquiera'
        ? null
        : normalizado;
  }

  static String? _estiloObjetivo(Iterable<Garment> elegibles) {
    final conteos = <String, int>{};
    for (final prenda in elegibles) {
      final estilo = _idEstilo(prenda.estilo);
      if (estilo.isNotEmpty) {
        conteos[estilo] = (conteos[estilo] ?? 0) + 1;
      }
    }
    String? mejor;
    var mayor = 0;
    for (final id in const <String>['casual', 'formal', 'deportivo']) {
      final cuenta = conteos[id] ?? 0;
      if (cuenta > mayor) {
        mayor = cuenta;
        mejor = id;
      }
    }
    for (final entrada in conteos.entries) {
      if (entrada.value > mayor) {
        mayor = entrada.value;
        mejor = entrada.key;
      }
    }
    return mejor;
  }

  static List<Garment> _top(List<Garment> prendas, _Evaluacion contexto) {
    final ordenados = List<Garment>.from(prendas)
      ..sort((a, b) {
        final diferencia = _puntajePrenda(
          b,
          contexto,
        ).compareTo(_puntajePrenda(a, contexto));
        if (diferencia != 0) {
          return diferencia;
        }
        final hash = _hashEstable(a.id).compareTo(_hashEstable(b.id));
        return hash != 0 ? hash : a.id.compareTo(b.id);
      });
    return List<Garment>.unmodifiable(
      ordenados.take(_topNPorRol).toList(growable: false),
    );
  }

  static Garment? _primeraNoUsada(
    List<Garment> prendas,
    Set<String> usados,
    bool Function(Garment)? filtro,
  ) {
    for (final prenda in prendas) {
      if (!usados.contains(prenda.id) && (filtro == null || filtro(prenda))) {
        return prenda;
      }
    }
    return null;
  }

  /// Desempate original `_comparar` (puntaje, hash FNV y clave), conservado
  /// sin cambios de semántica y reutilizado para comparar índices.
  static int _comparar(
    int puntajeA,
    int hashA,
    String claveA,
    int puntajeB,
    int hashB,
    String claveB,
  ) {
    final puntaje = puntajeB.compareTo(puntajeA);
    if (puntaje != 0) {
      return puntaje;
    }
    if (hashA != hashB) {
      return hashA.compareTo(hashB);
    }
    return claveA.compareTo(claveB);
  }

  /// RF-311: roles que definen la identidad de un conjunto. Chaqueta,
  /// accesorio y cartera son opcionales y no cambian la firma de similitud.
  static const Set<RolPrenda> _rolesPrincipales = <RolPrenda>{
    RolPrenda.superior,
    RolPrenda.inferior,
    RolPrenda.vestido,
    RolPrenda.calzado,
  };

  /// Firma inmutable de las prendas en roles principales. Pura: dos firmas
  /// iguales significan que las propuestas solo difieren en piezas opcionales.
  static String firmaRolesPrincipales(Map<RolPrenda, String> roles) {
    final partes = <String>[];
    for (final rol in _rolesPrincipales) {
      final id = roles[rol];
      if (id != null) {
        partes.add('${rol.name}:$id');
      }
    }
    partes.sort();
    return partes.join('|');
  }

  /// Penalización de similitud: cuántas propuestas ya elegidas usan exactamente
  /// las mismas prendas en roles principales. Método puro e inyectable; 0
  /// significa variedad y un valor mayor desplaza la propuesta al final.
  static int penalizacionSimilitud(
    Map<RolPrenda, String> roles,
    Iterable<Map<RolPrenda, String>> yaElegidos,
  ) => _penalizacionFirma(
    firmaRolesPrincipales(roles),
    yaElegidos.map(firmaRolesPrincipales),
  );

  static int _penalizacionFirma(String firma, Iterable<String> elegidas) =>
      elegidas.fold<int>(0, (total, otra) => total + (otra == firma ? 1 : 0));

  /// Ordena candidatos por variedad → compatibilidad → desempate FNV estable.
  ///
  /// Puro e inyectable: recibe listas paralelas del mismo largo y devuelve los
  /// índices ordenados, sin mutar entradas ni consultar red, BD, Storage, reloj
  /// o azar. Los hashes llegan calculados con semilla y [REGLA_VERSION], por lo
  /// que la misma entrada produce siempre el mismo orden (RF-310 intacto).
  static List<int> ordenarConVariedadIndices({
    required List<String> firmas,
    required List<int> puntajes,
    required List<int> hashes,
    required List<String> claves,
  }) {
    final largo = firmas.length;
    assert(
      puntajes.length == largo &&
          hashes.length == largo &&
          claves.length == largo,
    );
    final restantes = List<int>.generate(largo, (indice) => indice)
      ..sort(
        (a, b) => _comparar(
          puntajes[a],
          hashes[a],
          claves[a],
          puntajes[b],
          hashes[b],
          claves[b],
        ),
      );
    final elegidos = <int>[];
    final firmasElegidas = <String>[];
    while (restantes.isNotEmpty) {
      var mejor = 0;
      var mejorPenalizacion = _penalizacionFirma(
        firmas[restantes.first],
        firmasElegidas,
      );
      for (var i = 1; i < restantes.length; i++) {
        final penalizacion = _penalizacionFirma(
          firmas[restantes[i]],
          firmasElegidas,
        );
        final mejorActual = _comparar(
          puntajes[restantes[i]],
          hashes[restantes[i]],
          claves[restantes[i]],
          puntajes[restantes[mejor]],
          hashes[restantes[mejor]],
          claves[restantes[mejor]],
        );
        if (penalizacion < mejorPenalizacion ||
            (penalizacion == mejorPenalizacion && mejorActual < 0)) {
          mejor = i;
          mejorPenalizacion = penalizacion;
        }
      }
      final elegido = restantes.removeAt(mejor);
      elegidos.add(elegido);
      firmasElegidas.add(firmas[elegido]);
    }
    return List<int>.unmodifiable(elegidos);
  }

  /// FNV-1a de 32 bits: estable entre plataformas y ejecuciones, a diferencia
  /// de `Object.hash`, que puede cambiar entre versiones de Dart.
  static int _hashEstable(String valor) {
    var hash = 0x811c9dc5;
    for (final unidad in valor.codeUnits) {
      hash ^= unidad;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return hash;
  }
}

class _Evaluacion {
  const _Evaluacion({
    required this.ocasion,
    required this.clima,
    required this.estilo,
  });

  final String? ocasion;
  final String? clima;
  final String? estilo;
}

class _Candidato {
  const _Candidato({
    required this.roles,
    required this.items,
    required this.puntaje,
    required this.explicacion,
    required this.compatibilidad,
    required this.hash,
    required this.clave,
  });

  final Map<RolPrenda, Garment> roles;

  /// Todas las piezas (incluidos los accesorios adicionales), en orden fijo.
  /// Solo viven dentro del motor: la propuesta expone IDs y posiciones.
  final List<ItemPropuesta> items;
  final int puntaje;
  final String explicacion;
  final CompatibilidadClima compatibilidad;
  final int hash;
  final String clave;

  /// Solo los IDs por rol: lo que la firma de similitud necesita, sin exponer
  /// objetos `Garment` ni puntajes a la interfaz.
  Map<RolPrenda, String> get rolesIds => <RolPrenda, String>{
    for (final entrada in roles.entries) entrada.key: entrada.value.id,
  };
}

/// RF-319: firma inyectable de la sustitución pura de una pieza.
typedef CambiadorPieza = CambioPiezaResultado Function(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
);

/// TASK-024/Fase B: firma inyectable de la consulta pura de compatibles.
///
/// Reutiliza exactamente las reglas de [cambiarPieza]; no consulta red, base de
/// datos, Storage ni reloj, y devuelve el mismo orden determinista.
typedef ConsultorAlternativas = List<Garment> Function(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
);

/// TASK-024/Fase B: sustitución con ID elegido explícitamente.
///
/// El parámetro opcional mantiene la firma anterior intacta: quien no ofrece
/// un ID sigue obteniendo el comportamiento de siempre.
typedef CambiadorPiezaForzado = CambioPiezaResultado Function(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  String? prendaIdForzada,
});

/// TASK-042/F4: sustitución de una pieza concreta por posición. Permite cambiar
/// UN accesorio sin tocar los demás, el ancla ni la recomendación del agente.
typedef CambiadorItemForzado = CambioPiezaResultado Function(
  OutfitProposal propuesta,
  RolPrenda rol,
  int posicion,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  String? prendaIdForzada,
});

/// TASK-042/F4: alternativas para una posición concreta del mismo rol.
typedef ConsultorAlternativasItem = List<Garment> Function(
  OutfitProposal propuesta,
  RolPrenda rol,
  int posicion,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
);

/// RF-319: salida de `cambiarPieza`. `propuesta` es siempre una propuesta
/// válida: cuando no hay sustituto se devuelve la original sin cambios.
@immutable
class CambioPiezaResultado {
  const CambioPiezaResultado({
    required this.propuesta,
    required this.sustituido,
    required this.aviso,
    this.motivo = '',
  });

  final OutfitProposal propuesta;
  final bool sustituido;
  final String aviso;

  /// RF-320: explicación breve en español de por qué se cambió (o no) la
  /// pieza, con las restricciones que se volvieron a comprobar.
  final String motivo;
}

/// RF-320: revalúa una prenda candidata contra TODAS las restricciones
/// obligatorias antes de aceptarla. Los metadatos vacíos son neutros (no se
/// inventa un valor); cuando existen y contradicen la selección, se rechaza.
bool _cumpleRestricciones(
  Garment prenda, {
  required RolPrenda rol,
  required CriteriosOutfit criterios,
  required String? anclaId,
  required Set<String> yaUsados,
  required List<String> otrosColores,
  required String? preferenciaCalzado,
}) {
  if (prenda.id.isEmpty || !prenda.activa || !prenda.estaDisponible) {
    return false;
  }
  if (anclaId != null && anclaId.isNotEmpty && prenda.id == anclaId) {
    return false;
  }
  if (yaUsados.contains(prenda.id) || OutfitEngine.rolDe(prenda) != rol) {
    return false;
  }
  // Preferencia obligatoria de calzado: igualdad exacta normalizada.
  if (rol == RolPrenda.calzado &&
      preferenciaCalzado != null &&
      MetadataMatcher.normalizar(prenda.subcategoria ?? '') !=
          preferenciaCalzado) {
    return false;
  }
  final clima = criterios.clima;
  if (clima != null &&
      clima.isNotEmpty &&
      (prenda.clima?.trim().isNotEmpty ?? false) &&
      !MetadataMatcher.coincideClima(prenda, clima)) {
    return false;
  }
  final ocasion = criterios.ocasion;
  if (ocasion != null &&
      ocasion.isNotEmpty &&
      prenda.ocasiones.isNotEmpty &&
      !MetadataMatcher.coincideOcasion(prenda, ocasion)) {
    return false;
  }
  // Estilo: solo se rechaza un choque declarado con la ocasión, no una
  // preferencia distinta (RF-322: los pesos nunca anulan reglas duras).
  final estilo = OutfitEngine._idEstilo(prenda.estilo);
  if (ocasion != null &&
      estilo.isNotEmpty &&
      OutfitEngine._formalidad[ocasion]?[estilo] == -2) {
    return false;
  }
  // Color: se rechaza el choque explícito con otra pieza ya fijada.
  final color = OutfitEngine._color(prenda);
  if (color.isNotEmpty) {
    for (final otro in otrosColores) {
      if (OutfitEngine._puntajeColor(color, otro) < 0) {
        return false;
      }
    }
  }
  return true;
}

/// Datos comunes ya calculados por la revalidación RF-320. Los comparten la
/// consulta de alternativas y la sustitución para que no existan dos copias
/// de las reglas en el motor ni una reimplementación en la interfaz.
class _BaseCambio {
  const _BaseCambio({
    required this.actualId,
    required this.porId,
    required this.yaUsados,
    required this.otrosColores,
    required this.evaluacion,
    required this.preferenciaCalzado,
    required this.criterios,
    required this.anclaId,
    required this.posicion,
  });

  final String actualId;
  final int posicion;
  final Map<String, Garment> porId;
  final Set<String> yaUsados;
  final List<String> otrosColores;
  final _Evaluacion evaluacion;
  final String? preferenciaCalzado;
  final CriteriosOutfit criterios;
  final String? anclaId;
}

/// Resultado de revalidar la propuesta antes de ofrecer o aplicar un cambio.
/// Sin [base] no hay sustitución posible y los textos explican por qué.
class _PreparacionCambio {
  const _PreparacionCambio({this.base, this.aviso, this.motivo});

  final _BaseCambio? base;
  final String? aviso;
  final String? motivo;
}

/// RF-320: revaluación compartida. Conserva el orden y los textos exactos de
/// la comprobación que ya hacía `cambiarPieza`; no modifica la propuesta.
_PreparacionCambio _prepararCambio(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  int posicion = 0,
}) {
  final actualId = propuesta.itemEn(rol, posicion)?.garmentId;
  if (actualId == null) {
    return const _PreparacionCambio(
      aviso: mensajeSinSustituto,
      motivo: motivoSinSustituto,
    );
  }
  if (anclaId != null && anclaId.isNotEmpty && actualId == anclaId) {
    return const _PreparacionCambio(
      aviso: mensajeAnclaNoSustituible,
      motivo: 'La prenda principal se conserva y no se sustituye.',
    );
  }

  final porId = <String, Garment>{
    for (final prenda in inventario) prenda.id: prenda,
  };
  // TODOS los IDs, incluidos los accesorios adicionales: ningún otro hueco
  // puede volver a usar el ID elegido ni colisionar con él.
  final yaUsados = <String>{
    for (final item in propuesta.items)
      if (item.garmentId != actualId) item.garmentId,
  };
  if (anclaId != null && anclaId.isNotEmpty) {
    yaUsados.add(anclaId);
  }
  final otrosColores = <String>[];
  for (final item in propuesta.items) {
    if (item.rol == rol && item.posicion == posicion) {
      continue;
    }
    final prenda = porId[item.garmentId];
    if (prenda == null) {
      continue;
    }
    final color = OutfitEngine._color(prenda);
    if (color.isNotEmpty) {
      otrosColores.add(color);
    }
  }
  final evaluacion = _Evaluacion(
    ocasion: criterios.ocasion,
    clima: criterios.clima,
    estilo: criterios.estilo,
  );
  final preferencia = OutfitEngine._preferenciaCalzado(
    criterios.calzadoSolicitado,
  );

  // Antes de buscar alternativas se revalúan las piezas que se conservan.
  final ancla = anclaId == null || anclaId.isEmpty ? null : porId[anclaId];
  if (ancla != null && (!ancla.activa || !ancla.estaDisponible)) {
    return const _PreparacionCambio(
      aviso: mensajeAnclaNoDisponible,
      motivo: motivoAnclaNoDisponible,
    );
  }
  for (final item in propuesta.items) {
    if ((item.rol == rol && item.posicion == posicion) ||
        item.garmentId == anclaId) {
      continue;
    }
    final retenida = porId[item.garmentId];
    if (retenida != null && (!retenida.activa || !retenida.estaDisponible)) {
      return const _PreparacionCambio(
        aviso: motivoPiezaNoDisponible,
        motivo: motivoPiezaNoDisponible,
      );
    }
  }

  return _PreparacionCambio(
    base: _BaseCambio(
      actualId: actualId,
      porId: porId,
      yaUsados: yaUsados,
      otrosColores: List<String>.unmodifiable(otrosColores),
      evaluacion: evaluacion,
      preferenciaCalzado: preferencia,
      criterios: criterios,
      anclaId: anclaId,
      posicion: posicion,
    ),
  );
}

/// Filtra y ordena los compatibles con EXACTAMENTE el comparador que ya usaba
/// `cambiarPieza` (puntos, penalización de similitud, hash, ID). El desempate
/// por posición de entrada solo estabiliza IDs repetidos; no cambia el orden
/// de ningún inventario con IDs únicos.
List<Garment> _candidatosOrdenados(
  _BaseCambio base,
  RolPrenda rol,
  List<Garment> inventario,
  OutfitProposal propuesta,
) {
  final candidatos = <Garment>[];
  final puntos = <String, int>{};
  final penalizaciones = <String, int>{};
  final hashes = <String, int>{};
  final posiciones = <String, int>{};

  for (var indice = 0; indice < inventario.length; indice++) {
    final prenda = inventario[indice];
    if (prenda.id == base.actualId || puntos.containsKey(prenda.id)) {
      continue;
    }
    if (!_cumpleRestricciones(
      prenda,
      rol: rol,
      criterios: base.criterios,
      anclaId: base.anclaId,
      yaUsados: base.yaUsados,
      otrosColores: base.otrosColores,
      preferenciaCalzado: base.preferenciaCalzado,
    )) {
      continue;
    }
    var valor = OutfitEngine._puntajePrenda(prenda, base.evaluacion);
    final color = OutfitEngine._color(prenda);
    for (final otro in base.otrosColores) {
      valor += OutfitEngine._puntajeColor(color, otro);
    }
    final roles = Map<RolPrenda, String>.from(propuesta.roles)
      ..[rol] = prenda.id;
    final penalizacion = OutfitEngine.penalizacionSimilitud(roles, [
      propuesta.roles,
    ]);
    final hash = OutfitEngine._hashEstable(
      '${OutfitEngine.firmaRolesPrincipales(roles)}|'
      '${propuesta.semilla}|${propuesta.versionReglas}|${prenda.id}',
    );
    candidatos.add(prenda);
    puntos[prenda.id] = valor;
    penalizaciones[prenda.id] = penalizacion;
    hashes[prenda.id] = hash;
    posiciones[prenda.id] = indice;
  }

  candidatos.sort((a, b) {
    final porPuntos = puntos[b.id]!.compareTo(puntos[a.id]!);
    if (porPuntos != 0) {
      return porPuntos;
    }
    final porPenalizacion = penalizaciones[a.id]!.compareTo(
      penalizaciones[b.id]!,
    );
    if (porPenalizacion != 0) {
      return porPenalizacion;
    }
    final porHash = hashes[a.id]!.compareTo(hashes[b.id]!);
    if (porHash != 0) {
      return porHash;
    }
    final porId = a.id.compareTo(b.id);
    if (porId != 0) {
      return porId;
    }
    return posiciones[a.id]!.compareTo(posiciones[b.id]!);
  });
  return List<Garment>.unmodifiable(candidatos);
}

/// TASK-024/Fase B: alternativas compatibles del mismo rol, en el orden que
/// ya usaba la sustitución secuencial. La primera coincide con la pieza que
/// `cambiarPieza` elegiría sin ID forzado.
///
/// Función pura: no consulta red, BD, Storage ni reloj; no guarda, no registra
/// uso y no toca el motor de recomendación, los pesos ni la semilla.
List<Garment> alternativasCompatibles(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
) => alternativasParaItem(propuesta, rol, 0, inventario, criterios, anclaId);

/// TASK-042/F4: compatibles para UNA posición concreta de un rol. Con varios
/// accesorios, los demás IDs se excluyen de la búsqueda y se conservan.
List<Garment> alternativasParaItem(
  OutfitProposal propuesta,
  RolPrenda rol,
  int posicion,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId,
) {
  final preparacion = _prepararCambio(
    propuesta,
    rol,
    inventario,
    criterios,
    anclaId,
    posicion: posicion,
  );
  final base = preparacion.base;
  if (base == null) {
    return const <Garment>[];
  }
  return _candidatosOrdenados(base, rol, inventario, propuesta);
}

/// RF-319: sustituye una sola pieza por otra del MISMO [RolPrenda], con las
/// reglas vigentes de disponibilidad, calzado, ocasión, clima, estilo y color.
///
/// Función pura e inyectable: no consulta red, BD, Storage ni reloj; no
/// recalcula el outfit completo, no guarda y no registra uso. Conserva todos
/// los demás IDs, la semilla, la versión y la identidad de la propuesta. El
/// ancla nunca entra en la búsqueda ni puede ocupar otro rol.
CambioPiezaResultado cambiarPieza(
  OutfitProposal propuesta,
  RolPrenda rol,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  String? prendaIdForzada,
}) => cambiarItem(
  propuesta,
  rol,
  0,
  inventario,
  criterios,
  anclaId,
  prendaIdForzada: prendaIdForzada,
);

/// TASK-042/F4: sustituye solo el ítem de [rol] en [posicion]. Los otros
/// accesorios, el ancla, la semilla, la versión y la explicación se conservan;
/// la revalidación RF-320 se aplica igual que en `cambiarPieza`.
CambioPiezaResultado cambiarItem(
  OutfitProposal propuesta,
  RolPrenda rol,
  int posicion,
  List<Garment> inventario,
  CriteriosOutfit criterios,
  String? anclaId, {
  String? prendaIdForzada,
}) {
  final preparacion = _prepararCambio(
    propuesta,
    rol,
    inventario,
    criterios,
    anclaId,
    posicion: posicion,
  );
  final base = preparacion.base;
  if (base == null) {
    return CambioPiezaResultado(
      propuesta: propuesta,
      sustituido: false,
      aviso: preparacion.aviso ?? mensajeSinSustituto,
      motivo: preparacion.motivo ?? motivoSinSustituto,
    );
  }

  final ordenados = _candidatosOrdenados(base, rol, inventario, propuesta);
  if (ordenados.isEmpty) {
    return CambioPiezaResultado(
      propuesta: propuesta,
      sustituido: false,
      aviso: mensajeSinSustituto,
      motivo: motivoSinSustituto,
    );
  }

  // Sin ID forzado se elige la primera opción del mismo orden determinista
  // de siempre. Con ID forzado solo se aplica si sobrevivió a la revalidación
  // y está entre los compatibles; si no, la propuesta queda intacta.
  Garment? elegida;
  if (prendaIdForzada == null) {
    elegida = ordenados.first;
  } else {
    for (final prenda in ordenados) {
      if (prenda.id == prendaIdForzada) {
        elegida = prenda;
        break;
      }
    }
    if (elegida == null) {
      return CambioPiezaResultado(
        propuesta: propuesta,
        sustituido: false,
        aviso: mensajeSinSustituto,
        motivo: motivoSinSustituto,
      );
    }
  }

  final elegidaFinal = elegida;
  final subtipoNuevo = rol == RolPrenda.accesorio
      ? OutfitEngine._subtipo(elegidaFinal)
      : null;
  final cambiados = <ItemPropuesta>[
    for (final item in propuesta.items)
      item.rol == rol && item.posicion == posicion
          ? ItemPropuesta(
              rol: rol,
              garmentId: elegidaFinal.id,
              subtipo: (subtipoNuevo ?? '').isEmpty ? null : subtipoNuevo,
              posicion: item.posicion,
            )
          : item,
  ];
  final ordenadosItems = OutfitEngine._ordenItemsMotor(cambiados);
  final nuevosRoles = <RolPrenda, String>{};
  for (final item in ordenadosItems) {
    nuevosRoles.putIfAbsent(item.rol, () => item.garmentId);
  }
  final nueva = OutfitProposal(
    id: propuesta.id,
    roles: nuevosRoles,
    items: ordenadosItems,
    fechaCivil: propuesta.fechaCivil,
    criterios: criterios,
    versionReglas: propuesta.versionReglas,
    semilla: propuesta.semilla,
    puntaje: propuesta.puntaje,
    explicacion: propuesta.explicacion,
    compatibilidadClima: propuesta.compatibilidadClima,
    // TASK-051: sustituir una pieza no descarta la instantánea de maquillaje.
    maquillaje: propuesta.maquillaje,
  );
  return CambioPiezaResultado(
    propuesta: nueva,
    sustituido: true,
    aviso: mensajeCambioCorrecto,
    motivo: motivoCambioCorrecto,
  );
}

// --- TASK-025/Fase C: validación previa de «Usar este outfit» (P19) --------

/// Resultado de revalidar la propuesta del agente antes de aplicarla al
/// outfit principal. Ningún valor autoriza una aplicación parcial.
enum ResultadoUsarRecomendacion {
  /// Todas las piezas son reales, están disponibles y pasan las reglas duras.
  aplicable,

  /// Los IDs ya coinciden con el outfit principal: no se muta nada.
  yaAplicada,

  /// La prenda principal elegida no está en la sugerencia (decisión ORQ 2).
  anclaIncompatible,

  /// Alguna prenda dejó de estar activa o disponible.
  prendaNoDisponible,

  /// Falta una pieza, un ID es ajeno al inventario o los roles no son válidos.
  incompleta,
}

/// Salida pura de [validarRecomendacionParaUsar]. [roles] solo contiene IDs
/// cuando [resultado] es [ResultadoUsarRecomendacion.aplicable].
@immutable
class ValidacionRecomendacion {
  const ValidacionRecomendacion(
    this.resultado,
    this.roles, {
    this.items = const <ItemPropuesta>[],
  });

  final ResultadoUsarRecomendacion resultado;

  /// Vista de compatibilidad: el primer ID de cada rol.
  final Map<RolPrenda, String> roles;

  /// Todas las piezas aceptadas, incluidos los accesorios adicionales.
  final List<ItemPropuesta> items;

  bool get esAplicable => resultado == ResultadoUsarRecomendacion.aplicable;
}

bool _mismosIdsOrdenados(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// TASK-025/Fase C (decisión ORQ 1): revalúa la sugerencia COMPLETA del agente
/// contra el inventario de la sesión y las reglas duras ya existentes, sin
/// reimplementarlas en la vista.
///
/// Función pura e inyectable: no consulta red, BD, Storage ni reloj; no puntúa,
/// no ordena, no toca la semilla, los pesos, el agente ni el feedback. Solo
/// devuelve los roles aplicables o el motivo por el que no se aplica nada.
ValidacionRecomendacion validarRecomendacionParaUsar({
  required List<String> idsRecomendados,
  required List<Garment> inventario,
  required CriteriosOutfit criterios,
  required String? anclaId,
  required Map<RolPrenda, String> rolesActuales,
  int? maxAccesorios,
}) {
  const vacio = <RolPrenda, String>{};
  final sugeridos =
      idsRecomendados
          .map((id) => id.trim())
          .where((id) => id.isNotEmpty)
          .toList()
        ..sort();
  final actuales = rolesActuales.values.map((id) => id.trim()).toList()..sort();
  if (_mismosIdsOrdenados(actuales, sugeridos)) {
    return const ValidacionRecomendacion(
      ResultadoUsarRecomendacion.yaAplicada,
      vacio,
    );
  }

  final porId = <String, Garment>{
    for (final prenda in inventario) prenda.id: prenda,
  };
  final tieneAncla = anclaId != null && anclaId.isNotEmpty;
  RolPrenda? rolAncla;
  if (tieneAncla) {
    for (final entrada in rolesActuales.entries) {
      if (entrada.value == anclaId) {
        rolAncla = entrada.key;
        break;
      }
    }
    final ancla = porId[anclaId];
    if (ancla == null ||
        rolAncla == null ||
        !sugeridos.contains(anclaId) ||
        OutfitEngine.rolDe(ancla) != rolAncla) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.anclaIncompatible,
        vacio,
      );
    }
    if (!ancla.activa || !ancla.estaDisponible) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.prendaNoDisponible,
        vacio,
      );
    }
  }

  final roles = <RolPrenda, String>{};
  final items = <ItemPropuesta>[];
  final vistos = <String>{};
  var posicionAccesorio = 0;
  final topeAccesorios = maxAccesorios == null
      ? 3
      : (maxAccesorios < 0 ? 0 : (maxAccesorios > 3 ? 3 : maxAccesorios));
  for (final id in sugeridos) {
    final prenda = porId[id];
    if (prenda == null || vistos.contains(id)) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.incompleta,
        vacio,
      );
    }
    if (!prenda.activa || !prenda.estaDisponible) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.prendaNoDisponible,
        vacio,
      );
    }
    final rol = OutfitEngine.rolDe(prenda);
    if (rol == null) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.incompleta,
        vacio,
      );
    }
    final rolFinal = id == anclaId ? rolAncla! : rol;
    if (rolFinal == RolPrenda.accesorio) {
      // TASK-067: hasta `maxAccesorios` IDs distintos, sin filtro de subtipo.
      // El mismo subtipo (o ninguno) no descarta una pieza real. Se rechaza el
      // conjunto completo, nunca una parte.
      if (posicionAccesorio >= topeAccesorios) {
        return const ValidacionRecomendacion(
          ResultadoUsarRecomendacion.incompleta,
          vacio,
        );
      }
      final subtipo = OutfitEngine._subtipo(prenda);
      items.add(
        ItemPropuesta(
          rol: rolFinal,
          garmentId: id,
          subtipo: subtipo.isEmpty ? null : subtipo,
          posicion: posicionAccesorio,
        ),
      );
      posicionAccesorio++;
    } else {
      if (roles.containsKey(rolFinal)) {
        return const ValidacionRecomendacion(
          ResultadoUsarRecomendacion.incompleta,
          vacio,
        );
      }
      items.add(ItemPropuesta(rol: rolFinal, garmentId: id));
    }
    roles.putIfAbsent(rolFinal, () => id);
    vistos.add(id);
  }
  if (tieneAncla && roles[rolAncla!] != anclaId) {
    return const ValidacionRecomendacion(
      ResultadoUsarRecomendacion.anclaIncompatible,
      vacio,
    );
  }

  final estructuraCompleta =
      roles.containsKey(RolPrenda.calzado) &&
      (roles.containsKey(RolPrenda.vestido) ||
          (roles.containsKey(RolPrenda.superior) &&
              roles.containsKey(RolPrenda.inferior)));
  // TASK-146: el vestido ocupa el cuerpo completo; no se acepta mezclado con
  // blusa/top ni con short/pantalón/falda.
  final mezclaVestido =
      roles.containsKey(RolPrenda.vestido) &&
      (roles.containsKey(RolPrenda.superior) ||
          roles.containsKey(RolPrenda.inferior));
  if (!estructuraCompleta || mezclaVestido) {
    return const ValidacionRecomendacion(
      ResultadoUsarRecomendacion.incompleta,
      vacio,
    );
  }

  // Revalidación con EXACTAMENTE la regla dura compartida. El ancla se
  // comprueba con `anclaId: null` porque la propia regla la excluye como
  // candidata de sustitución; ya se verificó su identidad y disponibilidad.
  final preferencia = OutfitEngine._preferenciaCalzado(
    criterios.calzadoSolicitado,
  );
  for (var indice = 0; indice < items.length; indice++) {
    final item = items[indice];
    final id = item.garmentId;
    final otrosColores = <String>[];
    final yaUsados = <String>{};
    for (var otro = 0; otro < items.length; otro++) {
      if (otro == indice) {
        continue;
      }
      yaUsados.add(items[otro].garmentId);
      final color = OutfitEngine._color(porId[items[otro].garmentId]!);
      if (color.isNotEmpty) {
        otrosColores.add(color);
      }
    }
    final cumple = _cumpleRestricciones(
      porId[id]!,
      rol: item.rol,
      criterios: criterios,
      anclaId: id == anclaId ? null : anclaId,
      yaUsados: yaUsados,
      otrosColores: otrosColores,
      preferenciaCalzado: preferencia,
    );
    if (!cumple) {
      return const ValidacionRecomendacion(
        ResultadoUsarRecomendacion.incompleta,
        vacio,
      );
    }
  }

  return ValidacionRecomendacion(
    ResultadoUsarRecomendacion.aplicable,
    Map<RolPrenda, String>.unmodifiable(roles),
    items: OutfitEngine._ordenItemsMotor(items),
  );
}

/// Firma inyectable de la validación pura de P19. Permite probar la interfaz y
/// el ViewModel sin motor real, sin red y sin datos privados.
typedef ValidadorRecomendacion = ValidacionRecomendacion Function({
  required List<String> idsRecomendados,
  required List<Garment> inventario,
  required CriteriosOutfit criterios,
  required String? anclaId,
  required Map<RolPrenda, String> rolesActuales,
  int? maxAccesorios,
});
