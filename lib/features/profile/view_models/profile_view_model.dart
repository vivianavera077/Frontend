import 'package:flutter/widgets.dart';
import 'package:stylemate/core/config/api_config_service.dart';
import 'package:stylemate/core/config/app_config.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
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
  }) : _apiConfig = apiConfig ?? ApiConfigService.instance,
       _healthService = healthService ?? ApiHealthService();

  final SessionRepository sessionRepository;
  final ProfileService profileService;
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

  /// Lee nombre y preferencias de `profiles` para la usuaria de la sesión.
  /// El correo se mantiene como dato de sesión, no se inventa.
  Future<void> load() async {
    _status = ProfileLoadStatus.loading;
    _errorMessage = null;
    _data = null;
    _emit();

    final session = sessionRepository.currentProfile;
    if (session == null) {
      _status = ProfileLoadStatus.error;
      _errorMessage = noSessionMessage;
      _emit();
      return;
    }

    try {
      final row = await profileService.fetchOwn(session.userId);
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
    } on ProfileServiceException catch (error) {
      _errorMessage = error.message;
      _status = ProfileLoadStatus.error;
    } catch (_) {
      _errorMessage = unexpectedLoadMessage;
      _status = ProfileLoadStatus.error;
    }
    _emit();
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
    _emit();

    try {
      await profileService.updatePreferences(
        uid,
        nombre: savedNombre,
        estilos: estilos,
        colores: colores,
        tono: _draftTono,
        repeticionUmbralDias: _repeticionUmbralDias,
      );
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
      _emit();
      return false;
    } catch (_) {
      _saving = false;
      _status = ProfileLoadStatus.error;
      _errorMessage = unexpectedSaveMessage;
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
      escrito = await profileService.updateRepeticionUmbral(uid, dias);
      if (escrito) {
        persistido = await profileService.fetchRepeticionUmbralPersistido(uid);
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
