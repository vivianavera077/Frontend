import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/config/supabase_bootstrap.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/data/services/profile_service.dart';
import 'package:stylemate/data/services/supabase_auth_gateway.dart';
import 'package:stylemate/features/auth/views/login_screen.dart';
import 'package:stylemate/features/auth/views/recovery_new_password_screen.dart';
import 'package:stylemate/features/auth/views/recovery_request_screen.dart';
import 'package:stylemate/features/history/data/history_service.dart';
import 'package:stylemate/features/history/data/supabase_history_remote.dart';
import 'package:stylemate/features/history/view_models/historial_view_model.dart';
import 'package:stylemate/features/history/views/history_tab.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/outfit_routes.dart';
import 'package:stylemate/features/outfit/models/outfit_resultados_argumentos.dart';
import 'package:stylemate/features/outfit/models/saved_outfits_args.dart';
import 'package:stylemate/features/outfit/view_models/outfit_generation_view_model.dart';
import 'package:stylemate/features/outfit/views/generate_outfit_screen.dart';
import 'package:stylemate/features/outfit/views/outfit_results_screen.dart';
import 'package:stylemate/features/outfit/views/saved_outfits_screen.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/profile/views/profile_screen.dart';
import 'package:stylemate/features/session/data/session_repository.dart';
import 'package:stylemate/features/session/view_models/auth_gate_view_model.dart';
import 'package:stylemate/features/session/views/auth_gate.dart';
import 'package:stylemate/features/session/views/private_root.dart';
import 'package:stylemate/features/session/views/private_shell.dart';
import 'package:stylemate/features/session/views/splash_screen.dart';
import 'package:stylemate/features/stats/data/stats_service.dart';
import 'package:stylemate/features/stats/data/supabase_stats_remote.dart';
import 'package:stylemate/features/stats/view_models/estadisticas_view_model.dart';
import 'package:stylemate/features/wardrobe/data/garment_service.dart';
import 'package:stylemate/features/wardrobe/makeup/data/makeup_product_service.dart';
import 'package:stylemate/features/wardrobe/makeup/models/makeup_product.dart';
import 'package:stylemate/features/wardrobe/makeup/view_models/makeup_inventory_view_model.dart';
import 'package:stylemate/features/wardrobe/makeup/views/makeup_inventory_section.dart';
import 'package:stylemate/features/wardrobe/makeup/views/makeup_product_form_screen.dart';
import 'package:stylemate/features/wardrobe/data/photo_compressor.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/wardrobe/data/photo_validator.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/capture_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/gallery_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/register_view_model.dart';
import 'package:stylemate/features/wardrobe/view_models/shared_wardrobe.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/views/camera_screen.dart';
import 'package:stylemate/features/wardrobe/views/gallery_screen.dart';
import 'package:stylemate/features/wardrobe/views/garment_detail_screen.dart';
import 'package:stylemate/features/wardrobe/views/register_screen.dart';
import 'package:stylemate/features/wardrobe/views/wardrobe_screen.dart';
import 'package:stylemate/features/wardrobe/wardrobe_routes.dart';

/// Punto de entrada de StyleMate (Flutter/Dart Android, RF-101/102/103).
///
/// La configuración llega por `--dart-define` (`SUPABASE_URL`,
/// `SUPABASE_ANON_KEY`, `API_BASE_URL`). Sin ella la app abre en modo
/// visualización y muestra un aviso: no hay credenciales en el repositorio ni
/// sesiones simuladas.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Contrato v6: la usuaria nunca configura un servidor. Supabase se inicializa
  // con la configuración pública compilada y RLS protege cada consulta.
  await SupabaseBootstrap.initialize();
  runApp(const StyleMateApp());
}

class StyleMateApp extends StatefulWidget {
  const StyleMateApp({super.key});

  @override
  State<StyleMateApp> createState() => _StyleMateAppState();
}

class _StyleMateAppState extends State<StyleMateApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final SupabaseAuthGateway _authGateway;
  late final SessionRepository _sessionRepository;
  late final ProfileService _profileService;
  late final AuthGateViewModel _authGate;
  late final GarmentService _garmentService;

  /// RF-314: mismo UID de sesión que el armario; sin fotos ni URLs guardadas.
  late final SavedOutfitService _savedOutfitService;

  /// Contrato v6 (M6): Supabase directo con RLS y el JWT de la sesión. Mismo
  /// puerto inyectable de siempre; nunca un fake en producción ni `user_id`
  /// enviado desde el cliente.
  late final HistoryService _historyService;
  late final HistorialViewModel _historialViewModel;

  /// Contrato v6 (M7): Supabase directo con RLS. El inventario total es
  /// independiente del periodo y solo cuentan los usos confirmados.
  late final StatsService _statsService;
  late final EstadisticasViewModel _estadisticasViewModel;
  late final PhotoPickerPort _photoPicker;

  /// TASK-091: inventario de maquillaje propio. Misma sesión que el armario;
  /// el servicio HTTP envía solo el JWT y el Storage usa bucket privado.
  late final MakeupProductService _makeupService;
  late final MakeupPhotoStore _makeupPhotoStore;
  MakeupInventoryViewModel? _makeupInventory;
  String? _makeupInventoryUid;

  /// TASK-016 (corrección): una sola instancia por sesión para P11 y P18/P19.
  final SharedWardrobe _sharedWardrobe = SharedWardrobe();

  /// TASK-016 (corrección): el asistente P18/P19 comparte UNA instancia por
  /// sesión. Recrearlo en cada `build` capturaba elegibles viejas antes de que
  /// terminara `reloadIfInvalid()` del shell (condición de carrera).
  OutfitGenerationViewModel? _outfitGeneration;
  String? _outfitGenerationUid;

  /// TASK-035 (#4): acción del shell para ir a la pestaña «Armario». Se
  /// captura desde dentro del `VolverAlArmarioScope` y se reutiliza en P19,
  /// que es una ruta apilada y no ve ese InheritedWidget. Sin rutas nuevas.
  VoidCallback? _volverAlArmarioDelShell;

  void _registrarVolverAlArmario(VoidCallback? accion) {
    _volverAlArmarioDelShell = accion;
  }

  OutfitGenerationViewModel _outfitGenerationFor(WardrobeViewModel wardrobe) {
    final actual = _outfitGeneration;
    if (actual != null &&
        _outfitGenerationUid == wardrobe.uid &&
        identical(actual.wardrobe, wardrobe)) {
      return actual;
    }
    // Cambió la cuenta (o el inventario compartido): el VM anterior pierde su
    // listener y nunca arrastra elegibles de otra sesión.
    actual?.dispose();
    final siguiente = OutfitGenerationViewModel(
      uid: wardrobe.uid,
      wardrobe: wardrobe,
    );
    _outfitGeneration = siguiente;
    _outfitGenerationUid = wardrobe.uid;
    return siguiente;
  }

  /// Abre el formulario de maquillaje con el picker real ya aprobado para
  /// cámara/galería (permisos, validación y compresión).
  Future<bool?> _abrirFormularioMaquillaje(
    BuildContext context,
    MakeupProduct? producto,
  ) =>
      Navigator.of(context)
          .pushNamed<bool>(WardrobeRoutes.makeupForm, arguments: producto);

  /// UID de la sesión vigente; nunca un identificador externo.
  String get _currentUid => _sessionRepository.currentProfile?.userId ?? '';

  WardrobeViewModel _wardrobe() => _sharedWardrobe.forSession(
    uid: _currentUid,
    garmentService: _garmentService,
  );

  /// Una sola instancia por cuenta: al cambiar de sesión se descarta la anterior
  /// para no arrastrar productos ni URLs firmadas de otra usuaria.
  MakeupInventoryViewModel _makeupFor(String uid) {
    final actual = _makeupInventory;
    if (actual != null && _makeupInventoryUid == uid) {
      return actual;
    }
    actual?.dispose();
    final siguiente = MakeupInventoryViewModel(
      uid: uid,
      service: _makeupService,
      photoStore: _makeupPhotoStore,
    );
    _makeupInventory = siguiente;
    _makeupInventoryUid = uid;
    return siguiente;
  }

  /// Contrato v7: resuelve la foto del producto citado por el agente con el
  /// mismo bucket privado del inventario, sin guardar la ruta en la APK.
  Future<String> _resolverFotoMaquillaje(String fotoPath) =>
      _makeupPhotoStore.signedUrl(fotoPath);

  /// TASK-035/RF-407: tras una mutación confirmada (alta o edición, incluido
  /// el color de una misma ficha) el inventario compartido se recarga. La
  /// regeneración de las propuestas sigue siendo explícita: la pide la usuaria
  /// con «Generar nuevas opciones», nunca en silencio.
  void _onWardrobeMutated() {
    final inventario = _wardrobe();
    inventario.markInvalido();
    unawaited(inventario.reloadIfInvalid());
  }

  WardrobeScreen _buildWardrobeScreen({BuildContext? context}) {
    final uid = _currentUid;
    return WardrobeScreen(
      viewModel: _wardrobe(),
      makeupViewModel: uid.isEmpty ? null : _makeupFor(uid),
      onAbrirFormularioMaquillaje: context == null
          ? null
          : (producto) => _abrirFormularioMaquillaje(context, producto),
    );
  }

  /// P18 recibe el mismo inventario que P11: altas, bajas y cambios de
  /// disponibilidad se reflejan en los elegibles sin recargar el navegador.
  GenerateOutfitScreen _buildOutfitScreen(WardrobeViewModel wardrobe) {
    return GenerateOutfitScreen(viewModel: _outfitGenerationFor(wardrobe));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Un único adaptador para sesión y recuperación: la sesión temporal del
    // enlace y el cierre posterior usan el mismo cliente de Supabase Auth.
    _authGateway = SupabaseSdkAuthGateway();
    _sessionRepository = GatewaySessionRepository(gateway: _authGateway);
    _profileService = SupabaseProfileService();
    // TASK-085: un solo puerto de Storage para armario e historial. Las URLs
    // firmadas se regeneran con el mismo adaptador en cada pantalla.
    final garmentRemote = SupabaseGarmentRemote();
    _garmentService = DefaultGarmentService(remote: garmentRemote);
    _savedOutfitService = DefaultSavedOutfitService();
    _historyService = DefaultHistoryService(
      remote: SupabaseHistoryRemote(signedUrlResolver: garmentRemote.signedUrl),
    );
    _historialViewModel = HistorialViewModel(service: _historyService);
    _statsService = DefaultStatsService(remote: SupabaseStatsRemote());
    _estadisticasViewModel = EstadisticasViewModel(service: _statsService);
    _photoPicker = DevicePhotoPicker();
    _makeupService = HttpMakeupProductService();
    _makeupPhotoStore = SupabaseMakeupPhotoStore();
    _authGate = AuthGateViewModel(repository: _sessionRepository);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authGate.dispose();
    _outfitGeneration?.dispose();
    _historialViewModel.dispose();
    _estadisticasViewModel.dispose();
    _makeupInventory?.dispose();
    _sharedWardrobe.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) {
      return;
    }
    // TASK-085: al volver del fondo las URLs de hace una hora pueden haber
    // caducado. Se renuevan sin recargar la pantalla ni perder filtros.
    if (_sessionRepository.currentProfile != null) {
      unawaited(_wardrobe().refrescarFotos());
      unawaited(_historialViewModel.refrescarFotos());
    }
  }

  @override
  Widget build(BuildContext context) {
    // El gate envuelve al navegador y comparte su clave: sigue vivo aunque
    // `pushNamedAndRemoveUntil` retiren todas las rutas al cerrar sesión.
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AuthGate(
      viewModel: _authGate,
      navigatorKey: _navigatorKey,
      child: MaterialApp(
        title: StyleMateConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: StyleMateTheme.light(reduceMotion: reduceMotion),
        themeMode: ThemeMode.light,
        themeAnimationDuration: reduceMotion
            ? Duration.zero
            : StyleMateTheme.motionStandard,
        themeAnimationCurve: Curves.easeOut,
        // Revisión Web de Viviana: `showDatePicker` abría gris/blanco porque
        // MaterialApp sólo aceptaba en-US y no cargaba textos de calendario en
        // español. La app usa `material_ui`, no `flutter/material.dart`: su
        // bundle incluye los delegates de material, widgets y cupertino.
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('es'), Locale('en')],
        locale: const Locale('es'),
        navigatorKey: _navigatorKey,
        home: const SplashScreen(),
        routes: <String, WidgetBuilder>{
          SessionRoutes.splash: (_) => const SplashScreen(),
          SessionRoutes.login: (_) =>
              LoginScreen(onAuthenticated: _authGate.notifyAuthenticated),
          SessionRoutes.recoveryRequest: (_) =>
              RecoveryRequestScreen(gateway: _authGateway),
          SessionRoutes.recovery: (_) => RecoveryNewPasswordScreen(
            gateway: _authGateway,
            onCompleted: _authGate.notifyRecoveryCompleted,
          ),
          SessionRoutes.privateRoot: (contextoPrivado) {
            // Una sola instancia inyectada en las tres pestañas: la recarga
            // bajo demanda del shell y los elegibles de P18 ven lo mismo.
            final wardrobe = _wardrobe();
            return PrivateRoot(
              child: PrivateShell(
                profile: ProfileScreen(
                  viewModel: ProfileViewModel(
                    sessionRepository: _sessionRepository,
                    profileService: _profileService,
                  ),
                  // M7/RF-711: al salir se retira cualquier cifra cacheada de
                  // la cuenta anterior; la sesión nueva vuelve a consultar.
                  onSignOutRequested: () async {
                    _estadisticasViewModel.limpiarPorCambioDeCuenta();
                    await _authGate.signOut();
                  },
                  // TASK-018: Perfil abre P20 directamente, sin pantalla
                  // intermedia ni botones nuevos en «Generar outfit».
                  onVerGuardados: () => Navigator.of(contextoPrivado).pushNamed(
                    SavedOutfitsScreen.routeName,
                    arguments: const SavedOutfitsArgs(OrigenGuardados.perfil),
                  ),
                ),
                wardrobe: _CapturarVolverAlArmario(
                  onScope: _registrarVolverAlArmario,
                  child: WardrobeScreen(
                    viewModel: wardrobe,
                    makeupViewModel: wardrobe.uid.isEmpty
                        ? null
                        : _makeupFor(wardrobe.uid),
                    onAbrirFormularioMaquillaje: (producto) =>
                        _abrirFormularioMaquillaje(contextoPrivado, producto),
                  ),
                ),
                maquillaje: wardrobe.uid.isEmpty
                    ? null
                    : MakeupInventorySection(
                        viewModel: _makeupFor(wardrobe.uid),
                        abrirFormulario: (producto) =>
                            _abrirFormularioMaquillaje(
                              contextoPrivado,
                              producto,
                            ),
                      ),
                outfits: _buildOutfitScreen(wardrobe),
                history: HistoryTab(
                  viewModel: _historialViewModel,
                  wardrobeViewModel: wardrobe,
                  estadisticasViewModel: _estadisticasViewModel,
                  resolverFotoMaquillaje: _resolverFotoMaquillaje,
                ),
                wardrobeViewModel: wardrobe,
              ),
            );
          },
          WardrobeRoutes.wardrobe: (contextoArmario) => PrivateRoot(
            child: _buildWardrobeScreen(context: contextoArmario),
          ),
          // RF-317: P15 reutiliza esta ruta y entrega la prenda como ancla;
          // sin argumento el asistente abre como siempre, sin ancla.
          OutfitRoutes.generar: (contextoGenerar) {
            final viewModel = _outfitGenerationFor(_wardrobe());
            final argumento = ModalRoute.of(contextoGenerar)
                ?.settings
                .arguments;
            if (argumento is Garment) {
              viewModel.setAncla(argumento);
            }
            return PrivateRoot(
              child: GenerateOutfitScreen(viewModel: viewModel),
            );
          },
          WardrobeRoutes.camera: (_) => CameraScreen(
            viewModel: CaptureViewModel(
              picker: _photoPicker,
              garmentService: _garmentService,
              uid: _currentUid,
            ),
          ),
          WardrobeRoutes.gallery: (_) => GalleryScreen(
            viewModel: GalleryViewModel(
              picker: _photoPicker,
              garmentService: _garmentService,
              uid: _currentUid,
            ),
          ),
        },
        // P14 necesita el `PreparedPhoto` elegido como argumento: las rutas
        // estáticas de `routes` no reciben `settings.arguments`.
        onGenerateRoute: (settings) {
          // P19 se apila sobre P18: no cambia los destinos del shell ni el
          // orden en que Perfil cierra la navegación inferior.
          if (settings.name == OutfitRoutes.resultados) {
            final argumentos = settings.arguments;
            if (argumentos is! OutfitResultadosArgumentos) {
              return null;
            }
            return MaterialPageRoute<String>(
              settings: settings,
              builder: (contextoP19) => PrivateRoot(
                child: OutfitResultsScreen(
                  argumentos: argumentos,
                  wardrobeViewModel: _wardrobe(),
                  savedOutfitService: _savedOutfitService,
                  resolverFotoMaquillaje: _resolverFotoMaquillaje,
                  // TASK-035 (#4): usa la acción del shell/pestaña y cierra
                  // solo P19; no apila otra ruta ni reinicia el IndexedStack.
                  onVolverAlArmario: () {
                    _volverAlArmarioDelShell?.call();
                    final navegador = Navigator.of(contextoP19);
                    if (navegador.canPop()) {
                      navegador.pop();
                    }
                  },
                  // TASK-085: «Volver al inicio» es la ruta principal directa.
                  // `pushNamedAndRemoveUntil` retira P18/P19 y deja una sola
                  // copia del shell; nunca se apilan rutas duplicadas.
                  onVolverAlInicio: () => Navigator.of(contextoP19)
                      .pushNamedAndRemoveUntil(
                        SessionRoutes.privateRoot,
                        (_) => false,
                      ),
                  // TASK-035/RF-406: flujo M2 existente (cámara → registro con
                  // PreparedPhoto). El retorno no regenera: P19 conserva la
                  // propuesta, el ancla, la recomendación y la selección.
                  onRegistrarAccesorio: () async {
                    final photo = await Navigator.of(contextoP19)
                        .pushNamed<PreparedPhoto>(WardrobeRoutes.camera);
                    if (photo == null || !contextoP19.mounted) {
                      return;
                    }
                    await Navigator.of(contextoP19).pushNamed<bool>(
                      WardrobeRoutes.register,
                      arguments: photo,
                    );
                  },
                  // P20 se apila desde P19 sin tocar la navegación inferior.
                  onVerGuardados: () => Navigator.of(contextoP19).pushNamed(
                    SavedOutfitsScreen.routeName,
                    arguments: const SavedOutfitsArgs(
                      OrigenGuardados.propuestas,
                    ),
                  ),
                ),
              ),
            );
          }
          // P20 — Mis outfits guardados (RF-314). No añade destino al shell.
          if (settings.name == SavedOutfitsScreen.routeName) {
            final origen = SavedOutfitsArgs.from(settings.arguments);
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (contextoP20) => PrivateRoot(
                child: SavedOutfitsScreen(
                  uid: _currentUid,
                  service: _savedOutfitService,
                  wardrobeViewModel: _wardrobe(),
                  args: origen,
                  // Deep link sin pila: vuelve al shell en una sola ruta, sin
                  // historial del navegador ni destinos duplicados.
                  onSalirSinPila: () => Navigator.of(contextoP20)
                      .pushNamedAndRemoveUntil(
                        SessionRoutes.privateRoot,
                        (_) => false,
                      ),
                ),
              ),
            );
          }
          if (settings.name == WardrobeRoutes.garmentDetail) {
            final garment = settings.arguments;
            if (garment is! Garment) {
              return null;
            }
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) => GarmentDetailScreen(
                garment: garment,
                garmentService: _garmentService,
                uid: _currentUid,
              ),
            );
          }
          if (settings.name == WardrobeRoutes.edit) {
            final garment = settings.arguments;
            if (garment is! Garment) {
              return null;
            }
            // P16 reutiliza P14B con la prenda existente: precarga metadatos,
            // ID de solo lectura y guarda con UPDATE (sin duplicados).
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) => RegisterScreen(
                viewModel: RegisterViewModel.forEdit(
                  garmentService: _garmentService,
                  uid: _currentUid,
                  garment: garment,
                  onMutated: _onWardrobeMutated,
                  compressor: const ImagePackagePhotoCompressor(),
                ),
              ),
            );
          }
          // TASK-091: alta/edición de maquillaje propio. Sin argumento se da
          // de alta; con un MakeupProduct se edita. No toca el guardarropa M2.
          if (settings.name == WardrobeRoutes.makeupForm) {
            final argumento = settings.arguments;
            if (argumento != null && argumento is! MakeupProduct) {
              return null;
            }
            final uid = _currentUid;
            if (uid.isEmpty) {
              return null;
            }
            return MaterialPageRoute<bool>(
              settings: settings,
              builder: (_) => MakeupProductFormScreen(
                viewModel: _makeupFor(uid),
                photoStore: _makeupPhotoStore,
                picker: _photoPicker,
                producto: argumento as MakeupProduct?,
              ),
            );
          }
          if (settings.name != WardrobeRoutes.register) {
            return null;
          }
          final photo = settings.arguments;
          if (photo is! PreparedPhoto) {
            return null;
          }
          return MaterialPageRoute<bool>(
            settings: settings,
            builder: (_) => RegisterScreen(
              viewModel: RegisterViewModel(
                garmentService: _garmentService,
                uid: _currentUid,
                photo: photo,
                photoBytes: photo.bytes,
                validator: const MagicBytesPhotoValidator(),
                compressor: const ImagePackagePhotoCompressor(),
                onMutated: _onWardrobeMutated,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// TASK-035 (#4): publica hacia las rutas apiladas la acción del shell que
/// conmuta a la pestaña «Armario». No crea rutas ni sustituye la navegación
/// inferior: solo observa el `VolverAlArmarioScope` ya aprobado.
class _CapturarVolverAlArmario extends StatefulWidget {
  const _CapturarVolverAlArmario({required this.onScope, required this.child});

  final void Function(VoidCallback?) onScope;
  final Widget child;

  @override
  State<_CapturarVolverAlArmario> createState() =>
      _CapturarVolverAlArmarioState();
}

class _CapturarVolverAlArmarioState extends State<_CapturarVolverAlArmario> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.onScope(VolverAlArmarioScope.of(context)?.onVolverAlArmario);
  }

  @override
  void dispose() {
    widget.onScope(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
