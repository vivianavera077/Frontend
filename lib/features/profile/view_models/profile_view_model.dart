import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/profile/data/profile_cache.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/session/data/session_repository.dart';

/// Estados del perfil y de la edición (P04 y P06/P07/P08).
enum ProfileLoadStatus { loading, saving, ready, error }

/// ViewModel del perfil propio (RF-106 y RF-107/108/109, TASK-005).
///
/// Lee y escribe **únicamente** la fila de la usuaria autenticada: el UID se
/// toma de `SessionRepository.currentProfile` y se pasa al servicio inyectado.
/// Mantiene un borrador local para que editar un grupo no pise los demás y
/// para enviar un solo UPDATE al guardar.
class ProfileViewModel extends ChangeNotifier {
  ProfileViewModel({
    required this.sessionRepository,
    required this.profileService,
    ApiConfigService? apiConfig,
    ApiHealthService? healthService,
    ProfileCache? cache,
  }) : _apiConfig = apiConfig ?? ApiConfigService.instance,
       _healthService = healthService ?? ApiHealthService(),
       _cache = cache ?? const ProfileCache();

  final SessionRepository sessionRepository;
  final ProfileService profileService;
  final ProfileCache _cache;
  final ApiConfigService _apiConfig;
  final ApiHealthService _healthService;

  static const String noSessionMessage =
      'No hay una sesión activa. Vuelve a iniciar sesión.';
  static const String unexpectedLoadMessage =
      'No pudimos cargar tu perfil. Revisa tu conexión e inténtalo de nuevo.';
  static const String unexpectedSaveMessage =
      'No pudimos guardar tus cambios. Revisa tu conexión e inténtalo de nuevo.';

  ProfileLoadStatus _status = ProfileLoadStatus.loading;
  ProfileData? _data;
  String? _errorMessage;
  bool _saving = false;
  bool _disposed = false;

  /// `true` si el último error vino de guardar (no de cargar). Permite que la
  /// pantalla de edición ofrezca «Reintentar» solo cuando reintentar la carga
  /// tiene sentido, sin descartar el borrador tras un fallo de guardado.
  bool _errorAlGuardar = false;

  // Borrador de la edición: ningún valor se escribe hasta `save()`.
  String _draftNombre = '';
  final Set<String> _draftEstilos = <String>{};
  final Set<String> _draftColores = <String>{};
  String? _draftTono;

  // RF-609: umbral del aviso de repetición, leído y escrito por el servicio.
  int _repeticionUmbralDias = UmbralRepeticion.predeterminado;
  bool _guardandoUmbral = false;
  String? _avisoUmbral;

  // TASK-067: diagnóstico del servidor; la URL nunca es un secreto.
  bool _probandoConexion = false;
  String? _avisoConexion;
  ApiHealthEstado? _estadoConexion;

  ProfileLoadStatus get status => _status;
  ProfileData? get data => _data;
  String? get errorMessage => _errorMessage;
  bool get isSaving => _saving;
  bool get errorAlGuardar => _errorAlGuardar;

  String get draftNombre => _draftNombre;
  List<String> get draftEstilos => List<String>.unmodifiable(_draftEstilos);
  List<String> get draftColores => List<String>.unmodifiable(_draftColores);
  String? get draftTono => _draftTono;

  int get repeticionUmbralDias => _repeticionUmbralDias;
  bool get guardandoUmbral => _guardandoUmbral;
  String? get avisoUmbral => _avisoUmbral;

  /// TASK-067: dirección efectiva de la API y resultado de la prueba de salud.
  String get direccionServidor => _apiConfig.baseUrl;
  bool get probandoConexion => _probandoConexion;
  String? get avisoConexion => _avisoConexion;
  ApiHealthEstado? get estadoConexion => _estadoConexion;

  void _emit() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// Carga en curso compartida: dos llamadas seguidas no duplican consultas
  /// ni dejan la pantalla esperando una carga que ya no existe.
  Future<void>? _loadEnCurso;

  /// Lee nombre y preferencias de `profiles` para la usuaria de la sesión.
  /// El correo se mantiene como dato de sesión, no se inventa.
  ///
  /// Es idempotente mientras hay una carga en curso y siempre termina en
  /// `ready` o `error`: nunca deja el estado en `loading`.
  Future<void> load() {
    final enCurso = _loadEnCurso;
    if (enCurso != null) {
      return enCurso;
    }
    final future = _load();
    _loadEnCurso = future;
    return future.whenComplete(() {
      if (identical(_loadEnCurso, future)) {
        _loadEnCurso = null;
      }
    });
  }

  Future<void> _load() async {
    debugPrint('[PERFIL] load inicio');
    _status = ProfileLoadStatus.loading;
    _errorMessage = null;
    _errorAlGuardar = false;
    _emit();

    try {
      // Al abrir la app o volver del bloqueo la sesión puede tardar en
      // restaurarse: se espera hasta ~6 s en vez de declararla ausente antes de
      // tiempo (era la causa de «sin nombre, sin correo» y del círculo eterno).
      var session = sessionRepository.currentProfile;
      for (var espera = 0; espera < 12 && session == null; espera++) {
        debugPrint('[PERFIL] sin sesión todavía; espera ${espera + 1}');
        await Future<void>.delayed(const Duration(milliseconds: 500));
        session = sessionRepository.currentProfile;
      }
      if (session == null) {
        debugPrint('[PERFIL] sesión ausente -> error');
        _status = ProfileLoadStatus.error;
        _errorMessage = noSessionMessage;
        _emit();
        return;
      }
      debugPrint('[PERFIL] sesión ${session.userId}');

      // La sesión nunca se "vacía" por una recarga: se conserva la identidad ya
      // conocida (correo/nombre) mientras se refrescan las preferencias. Si el
      // celular se bloquea o la red falla, el perfil no aparece sin nombre.
      _data ??= session;
      // Y si existe una copia local de un uso anterior, se muestra al instante
      // (también sin red) mientras se consulta el servidor.
      if (_data == session) {
        // En paralelo y sin bloquear: si el almacenamiento local tarda o se
        // cuelga, la consulta al servidor sigue igual y el perfil no espera.
        _cache
            .leer(session.userId)
            .then((guardado) {
              if (_disposed ||
                  guardado == null ||
                  _status == ProfileLoadStatus.ready) {
                return;
              }
              _data = guardado;
              _seedDraft();
              _repeticionUmbralDias = guardado.repeticionUmbralDias;
              _emit();
            })
            .catchError((Object _) {});
      }
      _emit();

      // Un fallo pasajero de red (wifi que rota, token que se renueva) no debe
      // exigir cerrar sesión: se reintenta hasta 3 veces con espera breve.
      for (var intento = 0; intento < 2; intento++) {
        try {
          debugPrint('[PERFIL] fetch intento ${intento + 1}');
          final row = await profileService
              .fetchOwn(session.userId)
              .timeout(const Duration(seconds: 8));
          debugPrint('[PERFIL] fetch ok: ${row.nombre}');
          _data = ProfileData.fromRow(
            userId: session.userId,
            email: session.email,
            row: row,
          );
          _seedDraft();
          // TASK-067: una sola lectura. El umbral viene en la misma fila, sin una
          // segunda consulta que pueda desincronizarse con el perfil mostrado.
          _repeticionUmbralDias = UmbralRepeticion.normalizar(
            row.repeticionUmbralDias,
          );
          _status = ProfileLoadStatus.ready;
          _emit();
          // La copia local se actualiza solo con datos confirmados del servidor.
          // No se espera: la caché es un extra y no puede retener la carga.
          unawaited(_cache.guardar(_data!));
          return;
        } on ProfileServiceException catch (error) {
          debugPrint('[PERFIL] error servicio: ${error.message}');
          _errorMessage = error.message;
        } catch (error) {
          debugPrint('[PERFIL] error inesperado: $error');
          _errorMessage = unexpectedLoadMessage;
        }
        if (intento < 1) {
          await Future<void>.delayed(const Duration(seconds: 1));
        }
      }
      debugPrint('[PERFIL] agotados los intentos -> error');
      _status = ProfileLoadStatus.error;
    } catch (error) {
      // Un fallo inesperado también sale de la carga con mensaje.
      debugPrint('[PERFIL] load inesperado: $error');
      _errorMessage = unexpectedLoadMessage;
    } finally {
      // Ninguna ruta puede dejar la pantalla en «Cargando…» indefinida.
      if (_status == ProfileLoadStatus.loading) {
        _status = ProfileLoadStatus.error;
        _errorMessage ??= unexpectedLoadMessage;
      }
      _emit();
    }
  }

  /// Copia el perfil cargado al borrador al entrar a editar o descartar.
  void startEditing() {
    if (_data == null) {
      return;
    }
    _seedDraft();
    _errorMessage = null;
    _emit();
  }

  void _seedDraft() {
    final current = _data;
    _draftNombre = current?.nombre ?? '';
    _draftEstilos
      ..clear()
      ..addAll(current?.estilos ?? const <String>[]);
    _draftColores
      ..clear()
      ..addAll(current?.colores ?? const <String>[]);
    _draftTono = current?.tono;
  }

  void setNombre(String value) {
    _draftNombre = value;
    _emit();
  }

  /// Permite volver a «Prefiero no indicarlo» (deseleccionar es reversible).
  void setTono(String? id) {
    if (id != null && !ProfilePreferenceCatalog.tonoIds.contains(id)) {
      return;
    }
    _draftTono = id;
    _emit();
  }

  void toggleEstilo(String id) {
    if (!ProfilePreferenceCatalog.estiloIds.contains(id)) {
      return;
    }
    _toggle(_draftEstilos, id);
  }

  void toggleColor(String id) {
    if (!ProfilePreferenceCatalog.colorIds.contains(id)) {
      return;
    }
    _toggle(_draftColores, id);
  }

  /// Reemplaza el borrador de colores desde texto libre separado por comas,
  /// punto y coma o barra. Acepta ID o etiqueta exacta y, si no, coincidencia
  /// parcial. Devuelve `false` si no reconoció ningún color.
  bool setColoresDesdeTexto(String texto) {
    final tokens = texto
        .split(RegExp(r'[,;/]+'))
        .map((token) => token.trim().toLowerCase())
        .where((token) => token.isNotEmpty);
    final encontrados = <String>{};
    for (final token in tokens) {
      String? id;
      for (final entrada in ProfilePreferenceCatalog.colorLabels.entries) {
        if (entrada.key == token || entrada.value.toLowerCase() == token) {
          id = entrada.key;
          break;
        }
      }
      if (id == null) {
        for (final entrada in ProfilePreferenceCatalog.colorLabels.entries) {
          final etiqueta = entrada.value.toLowerCase();
          if (etiqueta.startsWith(token) || token.startsWith(etiqueta)) {
            id = entrada.key;
            break;
          }
        }
      }
      if (id != null) {
        encontrados.add(id);
      }
    }
    if (encontrados.isEmpty) {
      return false;
    }
    _draftColores
      ..clear()
      ..addAll(encontrados);
    _emit();
    return true;
  }

  void _toggle(Set<String> selection, String id) {
    if (!selection.remove(id)) {
      selection.add(id);
    }
    _emit();
  }

  /// Guarda el borrador con un solo UPDATE. Devuelve `true` si se aplicó.
  /// Un segundo intento mientras el primero está en curso se descarta.
  Future<bool> save() async {
    if (_saving || _data == null) {
      return false;
    }

    final nombre = _draftNombre.trim();
    final estilos = ProfilePreferenceCatalog.normalizeEstilos(_draftEstilos);
    final colores = ProfilePreferenceCatalog.normalizeColores(_draftColores);
    final savedNombre = nombre.isEmpty ? null : nombre;
    final uid = _data!.userId;

    _saving = true;
    _status = ProfileLoadStatus.saving;
    _errorMessage = null;
    _errorAlGuardar = false;
    _emit();

    try {
      await profileService
          .updatePreferences(
            uid,
            nombre: savedNombre,
            estilos: estilos,
            colores: colores,
            tono: _draftTono,
            repeticionUmbralDias: _repeticionUmbralDias,
          )
          .timeout(const Duration(seconds: 15));
      _data = ProfileData(
        userId: uid,
        email: _data!.email,
        nombre: savedNombre,
        estilos: estilos,
        colores: colores,
        tono: _draftTono,
        repeticionUmbralDias: _repeticionUmbralDias,
      );
      _saving = false;
      _status = ProfileLoadStatus.ready;
      _emit();
      return true;
    } on ProfileServiceException catch (error) {
      _saving = false;
      _status = ProfileLoadStatus.error;
      _errorMessage = error.message;
      _errorAlGuardar = true;
      _emit();
      return false;
    } catch (_) {
      _saving = false;
      _status = ProfileLoadStatus.error;
      _errorMessage = unexpectedSaveMessage;
      _errorAlGuardar = true;
      _emit();
      return false;
    }
  }

  /// TASK-067: persiste la dirección escrita y prueba el MISMO endpoint con
  /// esa URL. Un fallo de transporte, 401/403, 5xx o un cuerpo roto se informa
  /// con el texto acordado, sin IP, ruta completa ni JWT.
  Future<void> probarConexion(String valor) async {
    if (_probandoConexion) {
      return;
    }
    _probandoConexion = true;
    _avisoConexion = null;
    _estadoConexion = null;
    _emit();
    try {
      if (AppConfig.normalizeBaseUrl(valor) != _apiConfig.baseUrl) {
        await _apiConfig.guardarBaseUrl(valor);
      }
      final resultado = await _healthService.probarConexion();
      _avisoConexion = resultado.mensaje;
      _estadoConexion = resultado.estado;
    } on ApiConfigException catch (error) {
      _avisoConexion = error.message;
      _estadoConexion = ApiHealthEstado.respuestaInvalida;
    } catch (_) {
      _avisoConexion = ApiHealthMensajes.respuestaInvalida;
      _estadoConexion = ApiHealthEstado.respuestaInvalida;
    }
    _probandoConexion = false;
    _emit();
  }

  /// RF-609: escribe, VUELVE A LEER y solo entonces confirma. Nunca reverte
  /// silenciosamente a 7 ni anuncia un éxito que no quedó persistido.
  Future<bool> guardarUmbral(int dias) async {
    if (_guardandoUmbral || !UmbralRepeticion.esValido(dias)) {
      return false;
    }
    final uid = _data?.userId ?? sessionRepository.currentProfile?.userId;
    if (uid == null || uid.isEmpty) {
      _avisoUmbral =
          'Tu umbral sigue en '
          '${UmbralRepeticion.etiqueta(_repeticionUmbralDias)}.';
      _emit();
      return false;
    }
    final anterior = _repeticionUmbralDias;
    _guardandoUmbral = true;
    _avisoUmbral = null;
    _emit();
    var escrito = false;
    int? persistido;
    try {
      escrito = await profileService
          .updateRepeticionUmbral(uid, dias)
          .timeout(const Duration(seconds: 15));
      if (escrito) {
        persistido = await profileService
            .fetchRepeticionUmbralPersistido(uid)
            .timeout(const Duration(seconds: 15));
      }
    } catch (_) {
      escrito = false;
    }
    final confirmado = escrito && persistido == dias;
    final efectivo = confirmado
        ? dias
        : (persistido != null && UmbralRepeticion.esValido(persistido)
              ? persistido
              : anterior);
    _repeticionUmbralDias = efectivo;
    _data = _data == null
        ? null
        : ProfileData(
            userId: _data!.userId,
            email: _data!.email,
            nombre: _data!.nombre,
            estilos: _data!.estilos,
            colores: _data!.colores,
            tono: _data!.tono,
            repeticionUmbralDias: efectivo,
          );
    _avisoUmbral = confirmado
        ? 'Aviso configurado a ${UmbralRepeticion.etiqueta(dias)}.'
        : 'No pudimos guardar el umbral. Tu aviso sigue en '
              '${UmbralRepeticion.etiqueta(efectivo)}.';
    _guardandoUmbral = false;
    _emit();
    return confirmado;
  }
}
