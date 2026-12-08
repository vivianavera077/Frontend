import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_theme.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/auth/widgets/auth_button.dart';
import 'package:stylemate/features/auth/widgets/auth_card.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/data/profile_photo_store.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/profile/views/profile_settings_screen.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';

/// P04 — Perfil propio (RF-106).
///
/// Los datos se obtienen solo de la sesión autenticada a través de
/// [ProfileViewModel]; no hay parámetros externos ni consultas a otras cuentas.
/// Las preferencias no existen todavía: se muestra el estado vacío acordado.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.viewModel,
    required this.onSignOutRequested,
    required this.onVerGuardados,
    this.savedOutfitService,
    this.wardrobe,
  });

  final ProfileViewModel viewModel;

  /// Servicio real de outfits guardados, inyectado desde la sesión para
  /// listarlos, marcarlos como usados o eliminarlos.
  final SavedOutfitService? savedOutfitService;

  /// Inventario de la sesión, solo para resolver las fotos de las prendas
  /// guardadas. Nunca consulta otra cuenta.
  final WardrobeViewModel? wardrobe;

  /// Delega el cierre real al `AuthGateViewModel`; la navegación limpia la
  /// realiza el gate con `pushNamedAndRemoveUntil`.
  final Future<void> Function() onSignOutRequested;

  /// TASK-018: abre P20 desde Perfil, sin pantalla intermedia ni botones
  /// nuevos en «Generar outfit». El UID lo toma P20 del servicio inyectado.
  final VoidCallback onVerGuardados;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with WidgetsBindingObserver {
  /// 0 = Outfits, 1 = Preferencias (pestañas tipo TikTok).
  int _segmento = 0;

  /// Foto de perfil elegida por la usuaria (preferencia local, por cuenta).
  Uint8List? _fotoPerfil;
  final ProfilePhotoStore _photoStore = const ProfilePhotoStore();

  /// Lista de outfits guardados ya pedida; se invalida tras eliminar.
  Future<List<SavedOutfit>>? _outfitsFuture;

  /// RF-609: resalta el chip tocado mientras se confirma la escritura; el
  /// valor definitivo solo se anuncia cuando la lectura persistida lo valida.
  int? _umbralPendiente;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.viewModel.addListener(_onViewModelChanged);
    widget.viewModel.load();
    _cargarFotoPerfil();
  }

  /// El shell puede reconstruir la ruta con un [ProfileViewModel] nuevo.
  /// Hay que engancharse al nuevo y pedirle carga: si no, se queda en
  /// `loading` para siempre y «Editar perfil» muestra «Cargando…» eterno.
  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.viewModel, widget.viewModel)) {
      return;
    }
    oldWidget.viewModel.removeListener(_onViewModelChanged);
    widget.viewModel.addListener(_onViewModelChanged);
    widget.viewModel.load();
    _outfitsFuture = null;
    _cargarFotoPerfil();
  }

  String get _uidPerfil =>
      widget.viewModel.data?.userId ??
      widget.viewModel.sessionRepository.currentProfile?.userId ??
      '';

  Future<void> _cargarFotoPerfil() async {
    final bytes = await _photoStore.leer(_uidPerfil);
    if (mounted && bytes != null) {
      setState(() => _fotoPerfil = bytes);
    }
  }

  /// Elige una foto propia de la galería (con permiso) y la guarda local.
  Future<void> _elegirFotoPerfil() async {
    final uid = _uidPerfil;
    if (uid.isEmpty) {
      return;
    }
    final picker = DevicePhotoPicker();
    final permiso = await picker.requestGalleryPermission();
    if (!mounted) {
      return;
    }
    if (permiso != PhotoPermission.granted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Necesitamos permiso para abrir tu galería.'),
        ),
      );
      return;
    }
    final resultado = await picker.pickFromGallery();
    if (!mounted ||
        resultado.status != PhotoPickStatus.picked ||
        resultado.localPath == null) {
      return;
    }
    final bytes = await _photoStore.guardarDesde(uid, resultado.localPath!);
    if (!mounted) {
      return;
    }
    if (bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No pudimos guardar la foto de perfil.')),
      );
      return;
    }
    setState(() => _fotoPerfil = bytes);
  }

  Future<void> _eliminarFotoPerfil() async {
    await _photoStore.limpiar();
    if (mounted) {
      setState(() => _fotoPerfil = null);
    }
  }

  /// Abre la foto en grande con las opciones de eliminar o cambiar.
  Future<void> _verFotoPerfil() async {
    final foto = _fotoPerfil;
    if (foto == null) {
      await _elegirFotoPerfil();
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: StyleMateTheme.complementary,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  foto,
                  height: 300,
                  fit: BoxFit.contain,
                  semanticLabel: 'Foto de perfil',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: StyleMateButton(
                      key: const ValueKey<String>('perfil-foto-eliminar'),
                      label: 'Eliminar foto',
                      icon: Icons.delete_outline,
                      variant: StyleMateButtonType.secondary,
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        _eliminarFotoPerfil();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: StyleMateButton(
                      key: const ValueKey<String>('perfil-foto-cambiar'),
                      label: 'Cambiar foto',
                      icon: Icons.photo_camera_outlined,
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                        _elegirFotoPerfil();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Al desbloquear el celular, si el perfil quedó sin datos o con error, se
  /// vuelve a cargar solo: la usuaria no debe cerrar sesión para verlo.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      return;
    }
    final vm = widget.viewModel;
    if (vm.status == ProfileLoadStatus.error || vm.data == null) {
      vm.load();
    }
  }

  void _onViewModelChanged() {
    if (!mounted) {
      return;
    }
    setState(() {
      // Solo se retira el resaltado cuando el servicio confirmó (o restauró)
      // el valor; nunca antes, para no fingir un guardado no verificado.
      if (widget.viewModel.avisoUmbral != null) {
        _umbralPendiente = null;
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.viewModel.removeListener(_onViewModelChanged);
    super.dispose();
  }

  /// El chip deja de estar pendiente en cuanto el ViewModel publica el valor
  /// persistido (confirmado o restaurado tras un fallo).
  void _onUmbralTocado(int dias) {
    setState(() => _umbralPendiente = dias);
    widget.viewModel.guardarUmbral(dias);
  }

  /// Ajustes de la cuenta: engranaje con editar perfil y cerrar sesión dentro.
  Future<void> _openSettings() {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProfileSettingsScreen(
          viewModel: widget.viewModel,
          onSignOutRequested: widget.onSignOutRequested,
          fotoPerfil: _fotoPerfil,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StyleMateTheme.complementary,
      body: SafeArea(
        // TASK-139: pegado arriba, no centrado. Si el segmento es más bajo
        // que la pantalla, Center recentraba todo y el encabezado se movía
        // al cambiar de pestaña; así ambos segmentos parten del mismo
        // padding superior.
        child: Align(
          alignment: Alignment.topCenter,
          // TASK-046: ancho máximo; a 320 dp no desborda.
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: StyleMateConstants.appMaxWidth.toDouble(),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: <Widget>[
                      const StyleMateLogo(width: 56),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Mi perfil',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        key: const ValueKey('perfil-ajustes-icono'),
                        tooltip: 'Ajustes',
                        onPressed: _openSettings,
                        icon: const Icon(
                          Icons.settings_outlined,
                          color: StyleMateTheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildStatusContent(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusContent() {
    final vm = widget.viewModel;
    // El perfil se dibuja SIEMPRE que haya identidad (servicio, caché o
    // sesión). La consulta pendiente solo añade una línea con «Reintentar»:
    // nunca reemplaza la pantalla por un círculo.
    final perfil = vm.data ?? vm.sessionRepository.currentProfile;
    if (perfil != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (vm.status == ProfileLoadStatus.error) ...<Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'No pudimos actualizar tu perfil.',
                    style: TextStyle(fontSize: 12, color: StyleMateTheme.error),
                  ),
                ),
                TextButton(onPressed: vm.load, child: const Text('Reintentar')),
              ],
            ),
            const SizedBox(height: 8),
          ] else if (vm.status == ProfileLoadStatus.loading) ...<Widget>[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Actualizando tus preferencias…',
                    style: TextStyle(fontSize: 12, color: StyleMateTheme.muted),
                  ),
                ),
                TextButton(onPressed: vm.load, child: const Text('Reintentar')),
              ],
            ),
            const SizedBox(height: 8),
          ],
          _buildReady(),
        ],
      );
    }
    switch (widget.viewModel.status) {
      case ProfileLoadStatus.loading:
      case ProfileLoadStatus.saving:
        return _buildLoading();
      case ProfileLoadStatus.error:
        return _buildError();
      case ProfileLoadStatus.ready:
        return _buildReady();
    }
  }

  Widget _buildLoading() {
    return Semantics(
      label: 'Cargando tu perfil',
      child: const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: <Widget>[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: StyleMateTheme.primary,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cargando tu perfil…',
                style: TextStyle(fontSize: 13, color: StyleMateTheme.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return AuthCard(
      error: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(
            Icons.error_outline,
            size: 40,
            color: StyleMateTheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'No pudimos cargar tu perfil. Revisa tu conexión e inténtalo de '
            'nuevo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: StyleMateTheme.contrast,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Reintentar',
            onPressed: () => widget.viewModel.load(),
          ),
        ],
      ),
    );
  }

  Widget _buildReady() {
    // Respaldo de sesión: el perfil completo se dibuja aunque la fila remota
    // todavía no haya llegado.
    final profile =
        widget.viewModel.data ??
        widget.viewModel.sessionRepository.currentProfile;
    if (profile == null) {
      return _buildError();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildIdentidad(profile),
        const SizedBox(height: 16),
        _buildSegmentos(),
        const SizedBox(height: 14),
        if (_segmento == 0)
          _buildOutfitsSegmento(profile)
        else
          _buildPreferenciasSegmento(profile),
      ],
    );
  }

  /// Dos pestañas mitad y mitad, como en una app social: Outfits y Preferencias.
  Widget _buildSegmentos() {
    return Row(
      children: <Widget>[
        Expanded(child: _segmentoBoton('Outfits', Icons.checkroom_outlined, 0)),
        const SizedBox(width: 8),
        Expanded(
          child: _segmentoBoton('Preferencias', Icons.palette_outlined, 1),
        ),
      ],
    );
  }

  Widget _segmentoBoton(String etiqueta, IconData icono, int indice) {
    final activo = _segmento == indice;
    return Semantics(
      button: true,
      selected: activo,
      child: InkWell(
        key: ValueKey<String>('perfil-segmento-$indice'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _segmento = indice),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: activo
                ? StyleMateTheme.secondary
                : StyleMateTheme.complementary,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: activo ? const Color(0xFFB39DDB) : StyleMateTheme.line,
              width: activo ? 1.5 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(
                icono,
                size: 18,
                color: activo ? StyleMateTheme.contrast : StyleMateTheme.muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  etiqueta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                    color: activo
                        ? StyleMateTheme.contrast
                        : StyleMateTheme.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPreferenciasSegmento(ProfileData profile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AuthCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!profile.hasPreferences)
                const Text(
                  ProfileData.emptyPreferencesMessage,
                  style: TextStyle(
                    fontSize: 14,
                    color: StyleMateTheme.muted,
                    height: 1.5,
                  ),
                )
              else ...[
                _preferenciaLinea(
                  'Color favorito',
                  ProfilePreferenceCatalog.summary(
                    profile.colores,
                    ProfilePreferenceCatalog.colorLabels,
                  ),
                ),
                if (profile.tono != null) ...[
                  const SizedBox(height: 8),
                  _preferenciaLinea(
                    'Tono de piel',
                    ProfilePreferenceCatalog.label(
                      profile.tono!,
                      ProfilePreferenceCatalog.tonoLabels,
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildUmbralCard(),
      ],
    );
  }

  Widget _preferenciaLinea(String label, String value) => Text.rich(
    TextSpan(
      children: <InlineSpan>[
        TextSpan(
          text: '$label: ',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        TextSpan(text: value),
      ],
    ),
    style: const TextStyle(
      fontSize: 14,
      height: 1.5,
      color: StyleMateTheme.contrast,
    ),
  );

  Widget _buildOutfitsSegmento(ProfileData profile) {
    final servicio = widget.savedOutfitService;
    if (servicio == null) {
      return const Text(
        'Los outfits guardados no están disponibles en esta sesión.',
        style: TextStyle(fontSize: 13, color: StyleMateTheme.muted),
      );
    }
    // Con límite: una consulta colgada no puede dejar el indicador eterno.
    _outfitsFuture ??= servicio
        .listMine(profile.userId)
        .timeout(const Duration(seconds: 10));
    return FutureBuilder<List<SavedOutfit>>(
      future: _outfitsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: CircularProgressIndicator(color: StyleMateTheme.primary),
            ),
          );
        }
        if (snapshot.hasError) {
          return Column(
            children: <Widget>[
              const Text(
                'No pudimos cargar tus outfits guardados.',
                style: TextStyle(fontSize: 13, color: StyleMateTheme.muted),
              ),
              TextButton(
                onPressed: _recargarOutfits,
                child: const Text('Reintentar'),
              ),
            ],
          );
        }
        final outfits = snapshot.data ?? const <SavedOutfit>[];
        if (outfits.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Todavía no tienes outfits guardados.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: StyleMateTheme.muted),
            ),
          );
        }
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.9,
          ),
          itemCount: outfits.length,
          itemBuilder: (context, index) => _tarjetaOutfit(outfits[index]),
        );
      },
    );
  }

  void _recargarOutfits() {
    setState(() => _outfitsFuture = null);
  }

  String? _fotoDePrenda(String id) {
    final armario = widget.wardrobe;
    if (armario == null) return null;
    for (final prenda in armario.garments) {
      if (prenda.id == id) return prenda.photoUrl;
    }
    return null;
  }

  String _nombreDePrenda(String id) {
    final armario = widget.wardrobe;
    if (armario != null) {
      for (final prenda in armario.garments) {
        if (prenda.id == id) {
          final nombre = prenda.nombreEtiqueta?.trim() ?? '';
          return nombre.isNotEmpty ? nombre : prenda.categoria;
        }
      }
    }
    return 'Prenda';
  }

  Widget _tarjetaOutfit(SavedOutfit outfit) {
    final prendas = outfit.itemsOrdenados.take(4).toList(growable: false);
    return GestureDetector(
      key: ValueKey<String>('perfil-outfit-${outfit.id}'),
      onTap: () => _expandirOutfit(outfit),
      child: Container(
        decoration: BoxDecoration(
          color: StyleMateTheme.complementary,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 32, 8, 8),
                child: prendas.isEmpty
                    ? const Center(
                        child: Icon(
                          Icons.checkroom,
                          color: StyleMateTheme.muted,
                        ),
                      )
                    : Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        alignment: WrapAlignment.center,
                        children: <Widget>[
                          for (final item in prendas)
                            SizedBox(
                              width: 54,
                              height: 54,
                              child: StyleMatePhoto(
                                imageUrl: _fotoDePrenda(item.garmentId),
                                semanticLabel: _nombreDePrenda(item.garmentId),
                                fit: BoxFit.contain,
                                backgroundColor: Colors.transparent,
                                cacheWidth: 128,
                                emptyLabel: '',
                              ),
                            ),
                        ],
                      ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: IconButton(
                key: ValueKey<String>('perfil-outfit-menu-${outfit.id}'),
                tooltip: 'Opciones del outfit',
                iconSize: 18,
                onPressed: () => _menuOutfit(outfit),
                icon: const Icon(Icons.more_vert),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _menuOutfit(SavedOutfit outfit) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: StyleMateTheme.complementary,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ListTile(
                key: ValueKey<String>('perfil-outfit-usado-${outfit.id}'),
                leading: const Icon(
                  Icons.check_circle_outline,
                  color: StyleMateTheme.primary,
                ),
                title: const Text(
                  'Marcar como usado',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2E1A47),
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _marcarUsado(outfit);
                },
              ),
              ListTile(
                key: ValueKey<String>('perfil-outfit-eliminar-${outfit.id}'),
                leading: const Icon(
                  Icons.delete_outline,
                  color: Colors.redAccent,
                ),
                title: const Text(
                  'Eliminar outfit',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.redAccent,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _eliminarOutfit(outfit);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _marcarUsado(SavedOutfit outfit) async {
    final servicio = widget.savedOutfitService;
    // `SavedOutfitUsageService` es una capacidad aparte, no un subtipo de
    // `SavedOutfitService`: se comprueba y se convierte de forma explícita.
    final uso = servicio is SavedOutfitUsageService
        ? servicio as SavedOutfitUsageService
        : null;
    if (uso == null) {
      _avisar('Marcar como usado no está disponible en esta sesión.');
      return;
    }
    final hoy = DateTime.now();
    final fecha =
        '${hoy.year.toString().padLeft(4, '0')}-'
        '${hoy.month.toString().padLeft(2, '0')}-'
        '${hoy.day.toString().padLeft(2, '0')}';
    try {
      final resultado = await uso.marcarComoUsado(
        outfitId: outfit.id,
        fechaUso: fecha,
        solicitudId: 'perfil-${hoy.microsecondsSinceEpoch}',
        hoy: fecha,
        garmentIds: <String>[for (final item in outfit.items) item.garmentId],
      );
      if (!mounted) return;
      _avisar(
        resultado.duplicado
            ? 'Ese uso ya estaba registrado.'
            : 'Outfit marcado como usado.',
      );
    } catch (_) {
      if (mounted) _avisar('No pudimos marcar el outfit como usado.');
    }
  }

  Future<void> _eliminarOutfit(SavedOutfit outfit) async {
    final servicio = widget.savedOutfitService;
    final uid = widget.viewModel.data?.userId ?? '';
    if (servicio == null || uid.isEmpty) {
      return;
    }
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('¿Eliminar outfit?'),
        content: const Text(
          'Se quitará de tus outfits guardados. No se puede deshacer.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !mounted) {
      return;
    }
    try {
      await servicio.remove(outfit.id, uid);
      if (!mounted) return;
      _recargarOutfits();
      _avisar('Outfit eliminado.');
    } catch (_) {
      if (mounted) _avisar('No pudimos eliminar el outfit.');
    }
  }

  void _avisar(String mensaje) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(mensaje)));
  }

  Future<void> _expandirOutfit(SavedOutfit outfit) async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: StyleMateTheme.complementary,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      'Tu outfit',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: StyleMateTheme.contrast,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Solo las fotos reales de las prendas, sin etiquetas ni datos.
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: <Widget>[
                  for (final item in outfit.itemsOrdenados)
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: StyleMatePhoto(
                        imageUrl: _fotoDePrenda(item.garmentId),
                        semanticLabel: _nombreDePrenda(item.garmentId),
                        fit: BoxFit.contain,
                        backgroundColor: Colors.transparent,
                        cacheWidth: 160,
                        emptyLabel: '',
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tarjeta de identidad profesional: avatar con la inicial del nombre y
  /// datos de la sesión. Las métricas viven ahora en las pestañas.
  Widget _buildIdentidad(ProfileData perfil) {
    final nombre = perfil.name;
    final inicial = nombre.trim().isEmpty
        ? '?'
        : nombre.trim().characters.first.toUpperCase();

    return Semantics(
      container: true,
      label: 'Perfil de $nombre',
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              StyleMateTheme.secondary,
              StyleMateTheme.complementary,
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: StyleMateTheme.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                GestureDetector(
                  key: const ValueKey<String>('perfil-avatar'),
                  onTap: _verFotoPerfil,
                  child: CircleAvatar(
                    radius: 38,
                    backgroundColor: const Color(0xFFB39DDB),
                    backgroundImage: _fotoPerfil == null
                        ? null
                        : MemoryImage(_fotoPerfil!),
                    child: _fotoPerfil != null
                        ? null
                        : Text(
                            inicial,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w700,
                              color: StyleMateTheme.contrast,
                            ),
                          ),
                  ),
                ),
                // Mini botón para elegir una foto propia de la galería.
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Semantics(
                    button: true,
                    label: 'Elegir foto de perfil',
                    child: Material(
                      color: StyleMateTheme.tertiary,
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const ValueKey<String>('perfil-foto-boton'),
                        customBorder: const CircleBorder(),
                        onTap: _elegirFotoPerfil,
                        child: const Padding(
                          padding: EdgeInsets.all(5),
                          child: Icon(
                            Icons.add,
                            size: 16,
                            color: StyleMateTheme.contrast,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              nombre,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              perfil.email ?? 'Sin correo',
              style: const TextStyle(fontSize: 13, color: StyleMateTheme.muted),
            ),
          ],
        ),
      ),
    );
  }

  /// RF-609: tarjeta compacta dentro de las preferencias. Cuatro chips con la
  /// anatomía de TASK-044; el valor se envía al backend, nunca se calcula aquí.
  Widget _buildUmbralCard() {
    final vm = widget.viewModel;
    return AuthCard(
      child: Semantics(
        container: true,
        label:
            'Aviso de repetición. Umbral actual: '
            '${UmbralRepeticion.etiqueta(vm.repeticionUmbralDias)}.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aviso de repetición',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: StyleMateTheme.contrast,
              ),
            ),
            const SizedBox(height: 8),
            // Cuatro opciones compactas del mismo ancho en una sola línea.
            Row(
              children: <Widget>[
                for (
                  var i = 0;
                  i < UmbralRepeticion.valores.length;
                  i++
                ) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: _buildUmbralOpcion(UmbralRepeticion.valores[i]),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Te avisaremos si vuelves a usar una combinación dentro de este '
              'periodo. No bloquea ni cuenta guardados sin uso.',
              style: TextStyle(
                fontSize: 11,
                color: StyleMateTheme.muted,
                height: 1.4,
              ),
            ),
            if (vm.avisoUmbral != null) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  vm.avisoUmbral!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: StyleMateTheme.contrast,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// RF-609 / TASK-139: opción de días compacta y de ancho estable.
  ///
  /// Sin visto: al seleccionar solo se pinta el fondo morado, para que el
  /// número completo («30») siga visible. El ancho lo fija el [Expanded] de
  /// la fila y la etiqueta ocupa todo ese ancho, centrada.
  Widget _buildUmbralOpcion(int dias) {
    final vm = widget.viewModel;
    final seleccionado = (_umbralPendiente ?? vm.repeticionUmbralDias) == dias;
    return Semantics(
      button: true,
      selected: seleccionado,
      label: UmbralRepeticion.etiqueta(dias),
      onTap: () => _onUmbralTocado(dias),
      excludeSemantics: true,
      child: ChoiceChip(
        key: ValueKey<String>('chip-$dias'),
        label: SizedBox(
          width: double.infinity,
          child: Text(
            '$dias',
            textAlign: TextAlign.center,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 13,
              fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w500,
              color: StyleMateTheme.contrast,
            ),
          ),
        ),
        selected: seleccionado,
        showCheckmark: false,
        onSelected: (_) => _onUmbralTocado(dias),
        backgroundColor: StyleMateTheme.complementary,
        selectedColor: StyleMateTheme.secondary,
        side: BorderSide(
          color: seleccionado ? const Color(0xFFB39DDB) : StyleMateTheme.line,
          width: seleccionado ? 1.5 : 1,
        ),
        labelPadding: EdgeInsets.zero,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
