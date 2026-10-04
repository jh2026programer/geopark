import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../config/app_info.dart';
import '../config/documentos.dart';
import '../services/auth_service.dart';
import '../widgets/boton_volver.dart';
import '../widgets/seccion.dart';
import 'documento_screen.dart';

class ConfiguracionScreen extends StatefulWidget {
  const ConfiguracionScreen({super.key});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

/// Estado del permiso de ubicación, para mostrarlo y saber a qué ajuste
/// llevar al usuario.
enum _EstadoUbicacion {
  revisando('Revisando…', Color(0xFF6B8FB5)),
  lista('Activa y precisa', Color(0xFF22C55E)),
  aproximada('Solo aproximada', Color(0xFFFBBF24)),
  gpsApagado('GPS apagado', Color(0xFFFBBF24)),
  sinPermiso('Sin permiso', Color(0xFFF87171));

  const _EstadoUbicacion(this.texto, this.color);

  final String texto;
  final Color color;
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen>
    with WidgetsBindingObserver {
  static const _azul = Color(0xFF5B9BD5);
  static const _verde = Color(0xFF22C55E);
  static const _morado = Color(0xFFA78BFA);
  static const _naranja = Color(0xFFFB923C);

  final _authService = AuthService();
  _EstadoUbicacion _ubicacion = _EstadoUbicacion.revisando;
  String? _version;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _revisarUbicacion();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) {
        setState(() => _version = '${info.version} (${info.buildNumber})');
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver de los ajustes del celular se actualiza el estado.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _revisarUbicacion();
  }

  Future<void> _revisarUbicacion() async {
    var estado = _EstadoUbicacion.lista;
    try {
      final permiso = await Geolocator.checkPermission();
      if (!await Geolocator.isLocationServiceEnabled()) {
        estado = _EstadoUbicacion.gpsApagado;
      } else if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        estado = _EstadoUbicacion.sinPermiso;
      } else if (await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced) {
        estado = _EstadoUbicacion.aproximada;
      }
    } catch (_) {
      estado = _EstadoUbicacion.sinPermiso;
    }
    if (mounted) setState(() => _ubicacion = estado);
  }

  Future<void> _corregirUbicacion() async {
    switch (_ubicacion) {
      case _EstadoUbicacion.gpsApagado:
        await Geolocator.openLocationSettings();
      case _EstadoUbicacion.sinPermiso:
        final permiso = await Geolocator.requestPermission();
        if (permiso == LocationPermission.deniedForever) {
          await Geolocator.openAppSettings();
        }
        _revisarUbicacion();
      case _EstadoUbicacion.aproximada:
        await Geolocator.openAppSettings();
      case _EstadoUbicacion.lista:
      case _EstadoUbicacion.revisando:
        break;
    }
  }

  String get _ayudaUbicacion => switch (_ubicacion) {
    _EstadoUbicacion.lista => 'Todo listo para calcular tu tiempo de llegada',
    _EstadoUbicacion.aproximada =>
      'Toca para activar "Usar ubicación precisa" (obligatoria para reservar)',
    _EstadoUbicacion.gpsApagado => 'Toca para encender la ubicación',
    _EstadoUbicacion.sinPermiso =>
      'Toca para dar el permiso (obligatorio para reservar)',
    _EstadoUbicacion.revisando => 'Revisando el permiso…',
  };

  void _abrirDocumento(Documento documento) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DocumentoScreen(documento: documento)),
    );
  }

  void _verLicencias() {
    showLicensePage(
      context: context,
      applicationName: AppInfo.nombreApp,
      applicationVersion: _version,
      applicationLegalese:
          '${AppInfo.institucion} (${AppInfo.siglas})\n'
          'Mapas y rutas: © TomTom · © colaboradores de OpenStreetMap',
    );
  }

  // ✅ Función REAL para cambiar contraseña
  Future<void> _cambiarContrasena() async {
    final currentUser = _authService.usuarioActual;
    if (currentUser == null) {
      _mostrarMensaje('No hay usuario autenticado', isError: true);
      return;
    }

    final TextEditingController currentPassController = TextEditingController();
    final TextEditingController nuevaPassController = TextEditingController();
    final TextEditingController confirmPassController = TextEditingController();
    bool isLoading = false;

    // ✅ Variables para mostrar/ocultar contraseñas
    bool _showCurrentPass = false;
    bool _showNewPass = false;
    bool _showConfirmPass = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A2A),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Cambiar contraseña',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ✅ Contraseña actual con ojo
                TextField(
                  controller: currentPassController,
                  obscureText: !_showCurrentPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Contraseña actual',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showCurrentPass
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showCurrentPass = !_showCurrentPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // ✅ Nueva contraseña con ojo
                TextField(
                  controller: nuevaPassController,
                  obscureText: !_showNewPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Nueva contraseña',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showNewPass ? Icons.visibility : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showNewPass = !_showNewPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // ✅ Confirmar contraseña con ojo
                TextField(
                  controller: confirmPassController,
                  obscureText: !_showConfirmPass,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Confirmar nueva contraseña',
                    hintStyle: TextStyle(color: Colors.grey.shade600),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _showConfirmPass
                            ? Icons.visibility
                            : Icons.visibility_off,
                        color: Colors.grey.shade500,
                        size: 20,
                      ),
                      onPressed: () {
                        setDialogState(() {
                          _showConfirmPass = !_showConfirmPass;
                        });
                      },
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade800),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Cancelar',
                  style: TextStyle(color: Color(0xFF3D6E9E)),
                ),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        final currentPass = currentPassController.text.trim();
                        final nuevaPass = nuevaPassController.text.trim();
                        final confirmPass = confirmPassController.text.trim();

                        if (currentPass.isEmpty ||
                            nuevaPass.isEmpty ||
                            confirmPass.isEmpty) {
                          _mostrarMensaje(
                            'Completa todos los campos',
                            isError: true,
                          );
                          return;
                        }

                        if (nuevaPass.length < 6) {
                          _mostrarMensaje(
                            'La nueva contraseña debe tener mínimo 6 caracteres',
                            isError: true,
                          );
                          return;
                        }

                        if (nuevaPass != confirmPass) {
                          _mostrarMensaje(
                            'Las contraseñas no coinciden',
                            isError: true,
                          );
                          return;
                        }

                        setDialogState(() => isLoading = true);

                        try {
                          await _authService.cambiarContrasena(
                            actual: currentPass,
                            nueva: nuevaPass,
                          );

                          if (mounted) {
                            Navigator.pop(context);
                            _mostrarMensaje(
                              '✅ Contraseña actualizada correctamente',
                              isError: false,
                            );
                          }
                        } on FirebaseAuthException catch (e) {
                          setDialogState(() => isLoading = false);
                          if (e.code == 'wrong-password') {
                            _mostrarMensaje(
                              'Contraseña actual incorrecta',
                              isError: true,
                            );
                          } else if (e.code == 'requires-recent-login') {
                            _mostrarMensaje(
                              'Debes cerrar sesión y volver a iniciar para cambiar la contraseña',
                              isError: true,
                            );
                          } else {
                            _mostrarMensaje(
                              'Error: ${e.message}',
                              isError: true,
                            );
                          }
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          _mostrarMensaje('Error: $e', isError: true);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2171E5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Actualizar'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _mostrarMensaje(String mensaje, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final correo = _authService.usuarioActual?.email ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: const Color(0xFF0D1B3E),
            child: const SafeArea(
              bottom: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 8, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BotonVolver(color: Color(0xFF4A7FA5)),
                    SizedBox(height: 6),
                    Text(
                      'Configuración',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Tu cuenta, permisos e información de la app',
                      style: TextStyle(color: Color(0xFF6B8FB5), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
              children: [
                TarjetaSeccion(
                  icono: Icons.person_outline,
                  titulo: 'Cuenta',
                  color: _azul,
                  children: [
                    ItemSeccion(
                      icono: Icons.mail_outline,
                      titulo: 'Correo institucional',
                      subtitulo: correo,
                      color: _azul,
                      extremo: const Icon(
                        Icons.lock_outline,
                        color: Color(0xFF3A3A50),
                        size: 15,
                      ),
                    ),
                    ItemSeccion(
                      icono: Icons.lock_reset,
                      titulo: 'Cambiar contraseña',
                      subtitulo: 'Necesitas tu contraseña actual',
                      color: _azul,
                      alPulsar: _cambiarContrasena,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.location_on_outlined,
                  titulo: 'Ubicación',
                  color: _verde,
                  children: [
                    ItemSeccion(
                      icono: Icons.my_location,
                      titulo: 'Permiso de ubicación',
                      subtitulo: _ayudaUbicacion,
                      color: _ubicacion.color,
                      alPulsar: _ubicacion == _EstadoUbicacion.lista
                          ? null
                          : _corregirUbicacion,
                      extremo: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: _ubicacion.color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          _ubicacion.texto,
                          style: TextStyle(
                            color: _ubicacion.color,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    ItemSeccion(
                      icono: Icons.shield_outlined,
                      titulo: 'Cómo usamos tu ubicación',
                      subtitulo:
                          'Solo para calcular tu llegada y guiarte; no '
                          'guardamos tu recorrido',
                      color: _verde,
                      alPulsar: () => _abrirDocumento(Documentos.privacidad),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.info_outline,
                  titulo: 'Acerca de ${AppInfo.nombreApp}',
                  color: _morado,
                  children: [
                    ItemSeccion(
                      icono: Icons.apps,
                      titulo: 'Versión',
                      subtitulo: _version ?? '…',
                      color: _morado,
                    ),
                    const ItemSeccion(
                      icono: Icons.school_outlined,
                      titulo: AppInfo.institucion,
                      subtitulo: '${AppInfo.sede} · Proyecto académico',
                      color: _morado,
                    ),
                    const ItemSeccion(
                      icono: Icons.map_outlined,
                      titulo: 'Mapas y rutas',
                      subtitulo: '© TomTom · © colaboradores de OpenStreetMap',
                      color: _morado,
                    ),
                    ItemSeccion(
                      icono: Icons.code,
                      titulo: 'Licencias de software',
                      subtitulo: 'Componentes de código abierto que usa la app',
                      color: _morado,
                      alPulsar: _verLicencias,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TarjetaSeccion(
                  icono: Icons.description_outlined,
                  titulo: 'Legal',
                  color: _naranja,
                  children: [
                    ItemSeccion(
                      icono: Icons.gavel_outlined,
                      titulo: 'Términos y condiciones',
                      color: _naranja,
                      alPulsar: () => _abrirDocumento(Documentos.terminos),
                    ),
                    ItemSeccion(
                      icono: Icons.privacy_tip_outlined,
                      titulo: 'Política de privacidad',
                      color: _naranja,
                      alPulsar: () => _abrirDocumento(Documentos.privacidad),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
