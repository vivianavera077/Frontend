import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:stylemate/core/constants/stylemate_constants.dart';
import 'package:stylemate/core/theme/stylemate_colors.dart';
import 'package:stylemate/core/theme/stylemate_typography.dart';
import 'package:stylemate/core/widgets/stylemate_button.dart';
import 'package:stylemate/core/widgets/stylemate_photo.dart';
import 'package:stylemate/features/auth/widgets/stylemate_logo.dart';
import 'package:stylemate/features/history/models/repeticion_umbral.dart';
import 'package:stylemate/features/outfit/data/saved_outfit_service.dart';
import 'package:stylemate/features/outfit/models/saved_outfit.dart';
import 'package:stylemate/features/profile/models/profile_data.dart';
import 'package:stylemate/features/profile/data/profile_photo_store.dart';
import 'package:stylemate/features/profile/models/profile_preferences.dart';
import 'package:stylemate/features/profile/view_models/profile_view_model.dart';
import 'package:stylemate/features/wardrobe/data/photo_picker.dart';
import 'package:stylemate/features/profile/views/profile_settings_screen.dart';
import 'package:stylemate/features/wardrobe/models/garment.dart';
import 'package:stylemate/features/wardrobe/view_models/wardrobe_view_model.dart';
import 'package:stylemate/features/wardrobe/widgets/garment_color_view.dart';

/// P04 — Perfil propio (RF-106).
///
/// Los datos se obtienen solo de la sesión autenticada a través de
/// [ProfileViewModel]; no hay parámetros externos ni consultas a otras cuentas.
/// TASK-189: la presentación usa la paleta Old Money (crema, dorado y marrón
/// oscuro) sin cambiar la lógica de preferencias, guardado, sesión ni foto.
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
        backgroundColor: StyleMateColors.oldMoneyCream,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: StyleMateColors.oldMoneyGold.withValues(alpha: 0.55),
          ),
        ),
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
                      foregroundColor: _oldMoneyText,
                      backgroundColor: _oldMoneyCream,
                      borderColor: _oldMoneyGold,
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
                      backgroundColor: _oldMoneyGold,
                      foregroundColor: _oldMoneyText,
                      borderColor: _oldMoneyGold,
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
      backgroundColor: _oldMoneyBackground,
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
                      // TASK-200: ancho común 84; el logo domina sobre el
                      // título de 26 sin perder el espacio para el texto.
                      const StyleMateLogo(width: 84),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Mi perfil',
                          style: const TextStyle(
                            fontFamily: StyleMateTypography.fontDisplay,
                            fontFamilyFallback:
                                StyleMateTypography.fontFamilyFallback,
                            fontSize: 26,
                            fontWeight: FontWeight.w600,
                            color: _oldMoneyText,
                            height: 1.1,
                          ),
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
                Expanded(
                  child: Text(
                    'No pudimos actualizar tu perfil.',
                    style: TextStyle(fontSize: 12, color: _oldMoneyWine),
                  ),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: vm.load,
                    style: TextButton.styleFrom(foregroundColor: _oldMoneyText),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Reintentar'),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ] else if (vm.status == ProfileLoadStatus.loading) ...<Widget>[
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _oldMoneyGold,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Actualizando tus preferencias…',
                    style: TextStyle(fontSize: 12, color: _oldMoneyMuted),
                  ),
                ),
                Flexible(
                  child: TextButton(
                    onPressed: vm.load,
                    style: TextButton.styleFrom(foregroundColor: _oldMoneyText),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Reintentar'),
                    ),
                  ),
                ),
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
                color: _oldMoneyGold,
              ),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Cargando tu perfil…',
                style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _oldMoneyCard(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Icon(Icons.error_outline, size: 40, color: _oldMoneyGold),
          const SizedBox(height: 12),
          const Text(
            'No pudimos cargar tu perfil. Revisa tu conexión e inténtalo de '
            'nuevo.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: _oldMoneyText,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 20),
          StyleMateButton(
            label: 'Reintentar',
            backgroundColor: _oldMoneyGold,
            foregroundColor: _oldMoneyText,
            borderColor: _oldMoneyGold,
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
    // La misma consulta alimenta el contador del encabezado y el segmento de
    // outfits; se pide una sola vez.
    final servicio = widget.savedOutfitService;
    if (servicio != null) {
      _outfitsFuture ??= servicio
          .listMine(profile.userId)
          .timeout(const Duration(seconds: 10));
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

  /// Tarjeta de identidad Old Money: avatar circular con foto o hasta dos
  /// iniciales en Playfair, «+» para elegir foto, nombre, colección real y el
  /// engranaje de Ajustes a la derecha.
  Widget _buildIdentidad(ProfileData perfil) {
    final nombre = perfil.name;
    final iniciales = _iniciales(nombre);
    final prendas = widget.wardrobe?.garments.length ?? 0;

    return Semantics(
      container: true,
      label: 'Perfil de $nombre',
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
        decoration: _oldMoneyCard(),
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    GestureDetector(
                      key: const ValueKey<String>('perfil-avatar'),
                      onTap: _verFotoPerfil,
                      child: Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: StyleMateColors.oldMoneyGoldSoft,
                          border: Border.all(color: _oldMoneyGold, width: 2),
                        ),
                        child: ClipOval(
                          child: _fotoPerfil == null
                              ? Center(
                                  child: Text(
                                    iniciales,
                                    key: const ValueKey<String>(
                                      'perfil-avatar-iniciales',
                                    ),
                                    style: const TextStyle(
                                      fontFamily:
                                          StyleMateTypography.fontDisplay,
                                      fontFamilyFallback: StyleMateTypography
                                          .fontFamilyFallback,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 1,
                                      color: _oldMoneyText,
                                    ),
                                  ),
                                )
                              : Image.memory(
                                  _fotoPerfil!,
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Foto de perfil',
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
                          color: _oldMoneyGold,
                          shape: const CircleBorder(),
                          child: InkWell(
                            key: const ValueKey<String>('perfil-foto-boton'),
                            customBorder: const CircleBorder(),
                            onTap: _elegirFotoPerfil,
                            child: const Padding(
                              padding: EdgeInsets.all(6),
                              child: Icon(
                                Icons.add,
                                size: 18,
                                color: _oldMoneyText,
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
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                    color: _oldMoneyText,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 6),
                _buildColeccionResumen(prendas),
                const SizedBox(height: 4),
                Text(
                  perfil.email ?? 'Sin correo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12.5, color: _oldMoneyMuted),
                ),
              ],
            ),
            Positioned(
              top: -6,
              right: -6,
              child: IconButton(
                key: const ValueKey('perfil-ajustes-icono'),
                tooltip: 'Ajustes',
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_outlined, color: _oldMoneyText),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// `N prendas · M outfits` con los conteos reales de la sesión (singular
  /// respetado). La lista de outfits es la misma que usa la pestaña. TASK-208:
  /// sin el prefijo «Colección personal» y con más aire entre caracteres.
  Widget _buildColeccionResumen(int prendas) {
    return FutureBuilder<List<SavedOutfit>>(
      future: _outfitsFuture,
      initialData: const <SavedOutfit>[],
      builder: (context, snapshot) {
        final outfits = snapshot.data?.length ?? 0;
        final prendasTexto = prendas == 1 ? '1 prenda' : '$prendas prendas';
        final outfitsTexto = outfits == 1 ? '1 outfit' : '$outfits outfits';
        return Text(
          '$prendasTexto · $outfitsTexto',
          key: const ValueKey<String>('perfil-subtitulo-coleccion'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            color: _oldMoneyMuted,
            height: 1.35,
          ),
        );
      },
    );
  }

  /// Dos pestañas mitad y mitad con subrayado dorado en la activa.
  Widget _buildSegmentos() {
    return Row(
      children: <Widget>[
        Expanded(child: _segmentoBoton('Outfits', 0)),
        Expanded(child: _segmentoBoton('Preferencias', 1)),
      ],
    );
  }

  Widget _segmentoBoton(String etiqueta, int indice) {
    final activo = _segmento == indice;
    return Semantics(
      button: true,
      selected: activo,
      child: InkWell(
        key: ValueKey<String>('perfil-segmento-$indice'),
        onTap: () => setState(() => _segmento = indice),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  etiqueta,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                    fontSize: 16,
                    fontWeight: activo ? FontWeight.w700 : FontWeight.w500,
                    letterSpacing: 0.3,
                    color: activo ? _oldMoneyText : _oldMoneyMuted,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 2,
              color: activo ? _oldMoneyGold : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPreferenciasSegmento(ProfileData profile) {
    final colores = ProfilePreferenceCatalog.normalizeColores(profile.colores);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (!profile.hasPreferences)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: _oldMoneyCard(),
            child: Column(
              children: const <Widget>[
                Icon(Icons.palette_outlined, size: 34, color: _oldMoneyGold),
                SizedBox(height: 10),
                Text(
                  ProfileData.emptyPreferencesMessage,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: _oldMoneyMuted,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          )
        else ...<Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _oldMoneyCard(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _tituloPreferencia('Color favorito'),
                const SizedBox(height: 12),
                if (colores.isEmpty)
                  const Text(
                    'Ninguno',
                    style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
                  )
                else
                  Wrap(
                    spacing: 16,
                    runSpacing: 14,
                    children: <Widget>[
                      for (final id in colores) _colorElegido(id),
                    ],
                  ),
              ],
            ),
          ),
          if (profile.tono != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: _oldMoneyCard(),
              child: Row(
                children: <Widget>[
                  Container(
                    key: ValueKey<String>('perfil-pref-tono-${profile.tono}'),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color:
                          _tonosPiel[profile.tono] ??
                          StyleMateColors.oldMoneyGoldSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: _oldMoneyGold),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        _tituloPreferencia('Tono de piel'),
                        const SizedBox(height: 2),
                        Text(
                          ProfilePreferenceCatalog.label(
                            profile.tono!,
                            ProfilePreferenceCatalog.tonoLabels,
                          ),
                          style: const TextStyle(
                            fontSize: 13,
                            color: _oldMoneyMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
        const SizedBox(height: 12),
        _buildUmbralCard(),
      ],
    );
  }

  Widget _tituloPreferencia(String titulo) => Text(
    titulo,
    style: const TextStyle(
      fontFamily: StyleMateTypography.fontDisplay,
      fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
      fontSize: 16,
      fontWeight: FontWeight.w600,
      color: _oldMoneyText,
    ),
  );

  /// Bolita grande con el nombre debajo: el color nunca es el único indicador.
  Widget _colorElegido(String id) {
    final etiqueta = ProfilePreferenceCatalog.label(
      id,
      ProfilePreferenceCatalog.colorLabels,
    );
    return Semantics(
      label: 'Color favorito: $etiqueta',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            key: ValueKey<String>('perfil-pref-color-$id'),
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: ProfilePreferenceCatalog.colorSwatches[id],
              shape: BoxShape.circle,
              border: Border.all(color: _oldMoneyGold, width: 1.2),
            ),
          ),
          const SizedBox(height: 5),
          SizedBox(
            width: 64,
            child: Text(
              etiqueta,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: _oldMoneyMuted,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOutfitsSegmento(ProfileData profile) {
    final servicio = widget.savedOutfitService;
    if (servicio == null) {
      return const Text(
        'Los outfits guardados no están disponibles en esta sesión.',
        style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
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
              child: CircularProgressIndicator(color: _oldMoneyGold),
            ),
          );
        }
        if (snapshot.hasError) {
          return Column(
            children: <Widget>[
              const Text(
                'No pudimos cargar tus outfits guardados.',
                style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
              ),
              TextButton(
                onPressed: _recargarOutfits,
                style: TextButton.styleFrom(foregroundColor: _oldMoneyText),
                child: const Text('Reintentar'),
              ),
            ],
          );
        }
        final outfits = snapshot.data ?? const <SavedOutfit>[];
        if (outfits.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Todavía no tienes outfits guardados.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: _oldMoneyMuted),
                ),
              ),
              _resumenPreferencias(profile),
            ],
          );
        }
        // TASK-191: cuadrícula de 2 columnas. Cada tarjeta conserva su altura
        // intrínseca (foto cuadrada + nombre), así que a 320 dp o con fuente
        // ampliada el texto crece hacia abajo en lugar de desbordar.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            LayoutBuilder(
              builder: (context, constraints) {
                const double separacion = 10;
                final double ancho = (constraints.maxWidth - separacion) / 2;
                return Wrap(
                  spacing: separacion,
                  runSpacing: separacion,
                  children: <Widget>[
                    for (final outfit in outfits)
                      SizedBox(width: ancho, child: _tarjetaOutfit(outfit)),
                  ],
                );
              },
            ),
            _resumenPreferencias(profile),
            // TASK-191: sin FAB «+». En Perfil no existe una acción real de
            // alta de outfit; un botón decorativo se omite y se documenta.
          ],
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

  /// TASK-191: tarjeta cuadrada tipo flat-lay. Arriba la foto cuadrada con el
  /// collage real de prendas; debajo, el nombre derivado de datos reales y el
  /// menú de 3 puntos con las mismas acciones de siempre.
  Widget _tarjetaOutfit(SavedOutfit outfit) {
    final prendas = outfit.itemsOrdenados.take(5).toList(growable: false);
    final nombre = _nombreOutfit(outfit);
    return Semantics(
      button: true,
      label: 'Ver detalle de $nombre',
      child: GestureDetector(
        key: ValueKey<String>('perfil-outfit-${outfit.id}'),
        onTap: () => _expandirOutfit(outfit),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: _oldMoneyCream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _oldMoneyGold.withValues(alpha: 0.55)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: StyleMateColors.oldMoneyPhotoBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _oldMoneyGold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: prendas.isEmpty
                      ? const Center(
                          child: Icon(Icons.checkroom, color: _oldMoneyMuted),
                        )
                      : _collagePrendas(prendas),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      nombre,
                      key: ValueKey<String>(
                        'perfil-outfit-nombre-${outfit.id}',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: StyleMateTypography.fontDisplay,
                        fontFamilyFallback:
                            StyleMateTypography.fontFamilyFallback,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        height: 1.2,
                        color: _oldMoneyText,
                      ),
                    ),
                  ),
                  IconButton(
                    key: ValueKey<String>('perfil-outfit-menu-${outfit.id}'),
                    tooltip: 'Opciones del outfit',
                    iconSize: 18,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    color: _oldMoneyText,
                    onPressed: () => _menuOutfit(outfit),
                    icon: const Icon(Icons.more_vert),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Collage legible de hasta cinco fotos reales con `BoxFit.contain` sobre
  /// fondo transparente. Una foto ausente deja el marcador honesto de
  /// [StyleMatePhoto]; nunca se inventa una imagen.
  Widget _collagePrendas(List<ItemGuardado> prendas) {
    Widget celda(ItemGuardado item) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: StyleMatePhoto(
          imageUrl: _fotoDePrenda(item.garmentId),
          semanticLabel: _nombreDePrenda(item.garmentId),
          fit: BoxFit.contain,
          backgroundColor: Colors.transparent,
          cacheWidth: 160,
          borderRadius: 8,
          emptyLabel: '',
        ),
      ),
    );

    // Filas equilibradas según la cantidad: 1; 2; 2+1; 2+2; 3+2.
    final cantidades = switch (prendas.length) {
      1 => const <int>[1],
      2 => const <int>[1, 1],
      3 => const <int>[2, 1],
      4 => const <int>[2, 2],
      _ => const <int>[3, 2],
    };
    final filas = <Widget>[];
    var inicio = 0;
    for (final cantidad in cantidades) {
      final items = prendas.sublist(inicio, inicio + cantidad);
      inicio += cantidad;
      filas.add(
        Expanded(
          child: Row(children: <Widget>[for (final item in items) celda(item)]),
        ),
      );
    }
    return Column(children: filas);
  }

  /// Nombre real del outfit, derivado de sus prendas: los colores más
  /// repetidos (hasta dos, en orden de aparición), luego el rol dominante, la
  /// ocasión o el estilo guardados y, si no hay nada, un marcador honesto.
  /// Nunca un nombre fijo inventado.
  String _nombreOutfit(SavedOutfit outfit) {
    final colores = _coloresPredominantes(outfit);
    if (colores.isNotEmpty) {
      return 'Look ${colores.join(' & ')}';
    }
    final rol = _rolDominante(outfit);
    if (rol != null) {
      return 'Conjunto $rol';
    }
    final contexto = outfit.ocasion ?? outfit.estilo;
    if (contexto != null && contexto.trim().isNotEmpty) {
      return 'Look ${_capitalizar(contexto.trim())}';
    }
    return 'Outfit guardado';
  }

  /// Cuenta el color real de cada prenda del outfit y devuelve los del conteo
  /// máximo (hasta dos, en orden de aparición). Dos prendas del mismo color
  /// cuentan juntas y un empate se une con « & » en el nombre.
  List<String> _coloresPredominantes(SavedOutfit outfit) {
    final conteo = <String, int>{};
    final orden = <String>[];
    for (final item in outfit.itemsOrdenados) {
      final etiqueta = _colorDePrenda(_prendaPorId(item.garmentId));
      if (etiqueta == null) {
        continue;
      }
      if (!conteo.containsKey(etiqueta)) {
        orden.add(etiqueta);
        conteo[etiqueta] = 0;
      }
      conteo[etiqueta] = conteo[etiqueta]! + 1;
    }
    if (conteo.isEmpty) {
      return const <String>[];
    }
    final maximo = conteo.values.reduce((a, b) => a > b ? a : b);
    return orden
        .where((etiqueta) => conteo[etiqueta] == maximo)
        .take(2)
        .toList(growable: false);
  }

  /// Color legible de una prenda: la etiqueta del catálogo si su nombre es un
  /// ID conocido y, si no, el nombre aproximado de su muestra real
  /// ([muestraColorPrenda]). Sin color guardado devuelve null: no se inventa.
  String? _colorDePrenda(Garment? prenda) {
    if (prenda == null) {
      return null;
    }
    final nombre = prenda.color ?? prenda.colorDominante;
    final visible = nombreColorVisible(nombre);
    if (visible.isEmpty) {
      return null;
    }
    final delCatalogo =
        ProfilePreferenceCatalog.colorLabels[normalizarNombreColor(visible)];
    if (delCatalogo != null) {
      return delCatalogo;
    }
    return nombreColorAproximado(
      muestraColorPrenda(nombre, prenda.colorDominante),
    );
  }

  /// Rol más repetido entre las prendas del outfit (el primero en caso de
  /// empate); null si ningún item trae un rol legible.
  String? _rolDominante(SavedOutfit outfit) {
    final conteo = <String, int>{};
    final orden = <String>[];
    for (final item in outfit.itemsOrdenados) {
      final rol = item.etiquetaRol.trim();
      if (rol.isEmpty) {
        continue;
      }
      if (!conteo.containsKey(rol)) {
        orden.add(rol);
        conteo[rol] = 0;
      }
      conteo[rol] = conteo[rol]! + 1;
    }
    if (conteo.isEmpty) {
      return null;
    }
    final maximo = conteo.values.reduce((a, b) => a > b ? a : b);
    return _capitalizar(orden.firstWhere((rol) => conteo[rol] == maximo));
  }

  Garment? _prendaPorId(String id) {
    final armario = widget.wardrobe;
    if (armario == null) {
      return null;
    }
    for (final prenda in armario.garments) {
      if (prenda.id == id) {
        return prenda;
      }
    }
    return null;
  }

  static String _capitalizar(String texto) =>
      texto.isEmpty ? texto : texto[0].toUpperCase() + texto.substring(1);

  /// Línea resumen con datos reales del perfil. Omite las partes vacías y no
  /// pinta nada si no hay preferencias que mostrar.
  Widget _resumenPreferencias(ProfileData perfil) {
    final colores = <String>[];
    for (final id in perfil.colores) {
      final limpio = id.trim();
      if (limpio.isEmpty) {
        continue;
      }
      final etiqueta = ProfilePreferenceCatalog.label(
        limpio,
        ProfilePreferenceCatalog.colorLabels,
      );
      if (!colores.contains(etiqueta)) {
        colores.add(etiqueta);
      }
    }
    final tono = perfil.tono?.trim() ?? '';
    final partes = <String>[
      if (colores.isNotEmpty) 'Colores favoritos: ${colores.join(', ')}',
      if (tono.isNotEmpty)
        'Tono: ${ProfilePreferenceCatalog.label(tono, ProfilePreferenceCatalog.tonoLabels)}',
    ];
    if (partes.isEmpty) {
      return const SizedBox.shrink();
    }
    final dias = perfil.repeticionUmbralDias;
    partes.add('Aviso: ${dias == 1 ? '1 día' : '$dias días'}');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        partes.join(' | '),
        key: const ValueKey<String>('perfil-outfits-resumen'),
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.2,
          height: 1.4,
          color: _oldMoneyMuted,
        ),
      ),
    );
  }

  Future<void> _menuOutfit(SavedOutfit outfit) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: _oldMoneyCream,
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
                  color: _oldMoneyGold,
                ),
                title: const Text(
                  'Marcar como usado',
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _oldMoneyText,
                  ),
                ),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _marcarUsado(outfit);
                },
              ),
              ListTile(
                key: ValueKey<String>('perfil-outfit-eliminar-${outfit.id}'),
                leading: const Icon(Icons.delete_outline, color: _oldMoneyWine),
                title: const Text(
                  'Eliminar outfit',
                  style: TextStyle(
                    fontFamily: StyleMateTypography.fontDisplay,
                    fontFamilyFallback: StyleMateTypography.fontFamilyFallback,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _oldMoneyWine,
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
        backgroundColor: _oldMoneyCream,
        title: const Text(
          '¿Eliminar outfit?',
          style: TextStyle(color: _oldMoneyText),
        ),
        content: const Text(
          'Se quitará de tus outfits guardados. No se puede deshacer.',
          style: TextStyle(color: _oldMoneyText),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            style: TextButton.styleFrom(foregroundColor: _oldMoneyMuted),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: _oldMoneyWine),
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
        backgroundColor: _oldMoneyCream,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: _oldMoneyGold.withValues(alpha: 0.55)),
        ),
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
                        fontFamily: StyleMateTypography.fontDisplay,
                        fontFamilyFallback:
                            StyleMateTypography.fontFamilyFallback,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: _oldMoneyText,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Cerrar',
                    color: _oldMoneyText,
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

  /// RF-609: tarjeta compacta dentro de las preferencias. Cuatro chips con la
  /// anatomía de TASK-044; el valor se envía al backend, nunca se calcula aquí.
  Widget _buildUmbralCard() {
    final vm = widget.viewModel;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _oldMoneyCard(),
      child: Semantics(
        container: true,
        label:
            'Aviso de repetición. Umbral actual: '
            '${UmbralRepeticion.etiqueta(vm.repeticionUmbralDias)}.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tituloPreferencia('Aviso de repetición'),
            const SizedBox(height: 8),
            // Cuatro opciones compactas del mismo ancho. A 320 dp o con fuente
            // ampliada se reparten en dos filas para que el número completo
            // siga visible sin desbordes.
            LayoutBuilder(
              builder: (context, constraints) {
                final escala = MediaQuery.textScalerOf(context).scale(1);
                final porFila = (constraints.maxWidth < 300 || escala > 1.3)
                    ? 2
                    : 4;
                final valores = UmbralRepeticion.valores;
                final filas = <Widget>[];
                for (
                  var inicio = 0;
                  inicio < valores.length;
                  inicio += porFila
                ) {
                  final grupo = valores
                      .skip(inicio)
                      .take(porFila)
                      .toList(growable: false);
                  filas.add(
                    Row(
                      children: <Widget>[
                        for (var i = 0; i < grupo.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          Expanded(child: _buildUmbralOpcion(grupo[i])),
                        ],
                      ],
                    ),
                  );
                  if (inicio + porFila < valores.length) {
                    filas.add(const SizedBox(height: 6));
                  }
                }
                return Column(children: filas);
              },
            ),
            const SizedBox(height: 8),
            const Text(
              'Te avisaremos si vuelves a usar una combinación dentro de este '
              'periodo. No bloquea ni cuenta guardados sin uso.',
              style: TextStyle(
                fontSize: 11,
                color: _oldMoneyMuted,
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
                    color: _oldMoneyText,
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
  /// Sin visto: al seleccionar solo se pinta el fondo dorado suave, para que
  /// el número completo («30») siga visible. El ancho lo fija el [Expanded]
  /// de la fila y la etiqueta ocupa todo ese ancho, centrada.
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
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$dias',
              textAlign: TextAlign.center,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontSize: 13,
                fontWeight: seleccionado ? FontWeight.w600 : FontWeight.w500,
                color: _oldMoneyText,
              ),
            ),
          ),
        ),
        selected: seleccionado,
        showCheckmark: false,
        onSelected: (_) => _onUmbralTocado(dias),
        backgroundColor: _oldMoneyCream,
        selectedColor: StyleMateColors.oldMoneyGoldSoft,
        side: BorderSide(
          color: seleccionado ? _oldMoneyGold : _oldMoneyLine,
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

  /// Hasta dos iniciales elegantes; «?» cuando no hay nombre real.
  static String _iniciales(String nombre) {
    final limpio = nombre.trim();
    if (limpio.isEmpty || limpio == ProfileData.fallbackName) {
      return '?';
    }
    final partes = limpio
        .split(RegExp(r'\s+'))
        .where((parte) => parte.isNotEmpty)
        .toList(growable: false);
    if (partes.isEmpty) {
      return '?';
    }
    final primera = partes.first.characters.first.toUpperCase();
    if (partes.length == 1) {
      return primera;
    }
    return primera + partes[1].characters.first.toUpperCase();
  }

  /// Muestras orientativas de cada tono de piel (no representan a la persona).
  static const Map<String, Color> _tonosPiel = <String, Color>{
    'claro': Color(0xFFF7D9C4),
    'medio-claro': Color(0xFFEDC2A4),
    'medio': Color(0xFFD9A377),
    'medio-oscuro': Color(0xFFB97C4E),
    'oscuro': Color(0xFF7A4A2B),
    'prefiero-no-indicarlo': StyleMateColors.line,
  };
}

// Paleta Old Money compartida por las vistas de perfil (TASK-189). Son aliases
// de los tokens existentes: no se redefinen colores en la pantalla.
const Color _oldMoneyBackground = StyleMateColors.oldMoneyBackground;
const Color _oldMoneyCream = StyleMateColors.oldMoneyCream;
const Color _oldMoneyGold = StyleMateColors.oldMoneyGold;
const Color _oldMoneyText = StyleMateColors.oldMoneyText;
const Color _oldMoneyMuted = StyleMateColors.oldMoneyMuted;
const Color _oldMoneyLine = StyleMateColors.oldMoneyLine;
const Color _oldMoneyWine = Color(0xFF7A2E2E);

BoxDecoration _oldMoneyCard({double radius = 18}) => BoxDecoration(
  color: _oldMoneyCream,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: _oldMoneyGold.withValues(alpha: 0.55)),
);
