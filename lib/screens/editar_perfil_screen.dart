import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/auth_service.dart';
import '../services/usuario_service.dart';

class EditarPerfilScreen extends StatefulWidget {
  final String nombre;
  final String correo;
  final String placa;
  final String? fotoUrl;
  final Function(String, String, String?) onGuardar;

  const EditarPerfilScreen({
    super.key,
    required this.nombre,
    required this.correo,
    required this.placa,
    this.fotoUrl,
    required this.onGuardar,
  });

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late TextEditingController nombreController;
  late TextEditingController placaController;
  bool _isLoading = false;
  File? _selectedImage;
  String? _fotoUrlActual;
  final ImagePicker _picker = ImagePicker();
  final _authService = AuthService();
  final _usuarioService = UsuarioService();

  @override
  void initState() {
    super.initState();
    nombreController = TextEditingController(text: widget.nombre);
    placaController = TextEditingController(text: widget.placa);
    _fotoUrlActual = widget.fotoUrl;
  }

  @override
  void dispose() {
    nombreController.dispose();
    placaController.dispose();
    super.dispose();
  }

  Future<void> _seleccionarImagen() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A2A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(
                Icons.photo_library,
                color: Color(0xFF2171E5),
              ),
              title: const Text(
                'Galería',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () async {
                Navigator.pop(context);
                final XFile? image = await _picker.pickImage(
                  source: ImageSource.gallery,
                  imageQuality: 80,
                );
                if (image != null) {
                  setState(() {
                    _selectedImage = File(image.path);
                  });
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFF2171E5)),
              title: const Text(
                'Cámara',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () async {
                Navigator.pop(context);
                final XFile? image = await _picker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 80,
                );
                if (image != null) {
                  setState(() {
                    _selectedImage = File(image.path);
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<String?> _subirImagen(String userId) async {
    if (_selectedImage == null) return _fotoUrlActual;

    try {
      return await _usuarioService.subirFotoPerfil(userId, _selectedImage!);
    } catch (e) {
      print("Error subiendo imagen: $e");
      return null;
    }
  }

  Future<void> _guardar() async {
    final nuevoNombre = nombreController.text.trim();
    final nuevaPlaca = placaController.text.trim().toUpperCase();

    if (nuevoNombre.isEmpty || nuevaPlaca.isEmpty) {
      _mostrarError('Por favor completa todos los campos');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final userId = _authService.usuarioActual?.uid;
      if (userId == null) {
        _mostrarError('Usuario no autenticado');
        return;
      }

      // Subir imagen si hay una nueva
      final nuevaFotoUrl = await _subirImagen(userId);

      // Guardar en Firebase Database
      await _usuarioService.actualizarPerfil(
        userId,
        nombre: nuevoNombre,
        placa: nuevaPlaca,
        fotoUrl: nuevaFotoUrl,
      );

      // Notificar a la pantalla principal
      widget.onGuardar(nuevoNombre, nuevaPlaca, nuevaFotoUrl);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Perfil actualizado'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      _mostrarError('Error al guardar: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _mostrarError(String mensaje) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    final inicial = widget.nombre.isNotEmpty
        ? widget.nombre[0].toUpperCase()
        : 'U';
    final imageToShow = _selectedImage != null
        ? FileImage(_selectedImage!)
        : (_fotoUrlActual != null ? NetworkImage(_fotoUrlActual!) : null)
              as ImageProvider?;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: Column(
        children: [
          // Topbar
          Container(
            decoration: const BoxDecoration(color: Color(0xFF0D1B3E)),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Botón volver
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.arrow_back,
                            color: Color(0xFF4A7FA5),
                            size: 14,
                          ),
                          SizedBox(width: 7),
                          Text(
                            'Volver',
                            style: TextStyle(
                              color: Color(0xFF4A7FA5),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Editar perfil',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Actualiza tu información',
                      style: TextStyle(color: Color(0xFF3D6E9E), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Body
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  // Avatar edit area
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _seleccionarImagen,
                          child: Stack(
                            children: [
                              Container(
                                width: 80,
                                height: 80,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF1A5CB0),
                                      Color(0xFF0D2D6E),
                                    ],
                                  ),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF2171E5,
                                    ).withOpacity(0.5),
                                    width: 2,
                                  ),
                                ),
                                child: ClipOval(
                                  child: imageToShow != null
                                      ? Image(
                                          image: imageToShow,
                                          fit: BoxFit.cover,
                                          width: 80,
                                          height: 80,
                                        )
                                      : Center(
                                          child: Text(
                                            inicial,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 32,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                        ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2171E5),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: const Color(0xFF0A0A0F),
                                      width: 2,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    color: Colors.white,
                                    size: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.nombre,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Estudiante UTS · ${widget.correo}',
                          style: const TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Formulario
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Campo Nombre completo
                        const Text(
                          'NOMBRE COMPLETO',
                          style: TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF13131F),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.person_outline,
                                color: Color(0xFF2171E5),
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: TextField(
                                  controller: nombreController,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'Tu nombre',
                                    hintStyle: TextStyle(
                                      color: Color(0xFF2A3A50),
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Campo Correo institucional (bloqueado)
                        const Text(
                          'CORREO INSTITUCIONAL',
                          style: TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF13131F),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.email_outlined,
                                color: Color(0xFF2A3A50),
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  widget.correo,
                                  style: const TextStyle(
                                    color: Color(0xFF2A3A50),
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.lock,
                                color: Color(0xFF2A3A50),
                                size: 13,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'El correo institucional no se puede modificar',
                          style: TextStyle(
                            color: Color(0xFF2A3A50),
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Campo Placa
                        const Text(
                          'PLACA DE MOTOCICLETA',
                          style: TextStyle(
                            color: Color(0xFF3D6E9E),
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF13131F),
                            border: Border.all(
                              color: Colors.white.withOpacity(0.08),
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.two_wheeler,
                                color: Color(0xFF2171E5),
                                size: 16,
                              ),
                              const SizedBox(width: 9),
                              Expanded(
                                child: TextField(
                                  controller: placaController,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                  decoration: const InputDecoration(
                                    hintText: 'ABC-123',
                                    hintStyle: TextStyle(
                                      color: Color(0xFF2A3A50),
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Botón Guardar
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _guardar,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2171E5),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              elevation: 0,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                      color: Colors.white,
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.save,
                                        color: Colors.white,
                                        size: 17,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Guardar cambios',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
