# 🅿️ Parking UTS - Sistema de Gestión de Parqueadero

Aplicación móvil desarrollada en Flutter para la gestión de reservas del parqueadero de las Unidades Tecnológicas de Santander (UTS).

---

## 📱 Descripción

Parking UTS es una aplicación que permite a estudiantes y personal administrativo de la UTS reservar espacios en el parqueadero institucional de manera ágil y segura. La app cuenta con autenticación por correo institucional, generación de códigos QR, gestión de reservas en tiempo real y un panel de control para administradores.

---

## 🚀 Características Principales

| # | Característica | Descripción |
|---|----------------|-------------|
| 1 | Autenticación | Login con correo institucional (@uts.edu.co / @admin.uts.edu.co) |
| 2 | Reserva de espacios | Mapa interactivo con 24 espacios (Sección A y B) |
| 3 | Códigos QR | Generación de QR único por reserva |
| 4 | Temporizador | 10 minutos de validez para el QR |
| 5 | Historial de reservas | Estados: activa, en curso, completada, cancelada |
| 6 | Panel administrador | Estadísticas en tiempo real |
| 7 | Escaneo QR | Registrar entrada y salida de estudiantes |
| 8 | Perfil de usuario | Foto, datos personales y estadísticas |
| 9 | Notificaciones | Alertas internas de reservas |
| 10 | Modo oscuro | Diseño oscuro en toda la aplicación |

---

## 🛠️ Tecnologías Utilizadas

| Tecnología | Versión | Uso |
|------------|---------|-----|
| Flutter | SDK ^3.9.2 | Framework principal |
| Dart | 3.x | Lenguaje de programación |
| Firebase Core | ^3.12.1 | Inicialización de Firebase |
| Firebase Auth | ^5.5.1 | Autenticación de usuarios |
| Firebase Database | ^11.3.4 | Realtime Database |
| Firebase Storage | ^12.4.4 | Almacenamiento de imágenes |
| qr_flutter | ^4.1.0 | Generación de códigos QR |
| mobile_scanner | ^3.5.6 | Escaneo de códigos QR |
| image_picker | ^1.0.5 | Selección de fotos de perfil |
| url_launcher | ^6.3.0 | Apertura de enlaces externos |

---

## 📋 Requisitos del Sistema

| Plataforma | Versión |
|------------|---------|
| Android | 8.0 (Oreo) o superior |
| iOS | 13.0 o superior |
| Internet | Conexión estable |
| Correo | @uts.edu.co o @admin.uts.edu.co |

---
## Estructura del proyecto
parkinguts/
├── android/
├── assets/
│   └── Imagen/
├── build/
├── ios/
├── lib/
│   ├── main.dart
│   └── screens/
│       ├── admin_home_screen.dart
│       ├── admin_qr_screen.dart
│       ├── admin_reservas_screen.dart
│       ├── auth_screen.dart
│       ├── ayuda_soporte_screen.dart
│       ├── configuracion_screen.dart
│       ├── editar_perfil_screen.dart
│       ├── home_screen.dart
│       ├── inicio_screen.dart
│       ├── login_screen.dart
│       ├── notificaciones_screen.dart
│       ├── olvide_contrasena_screen.dart
│       ├── perfil_screen.dart
│       ├── qr_screen.dart
│       ├── register_screen.dart
│       ├── reservar_screen.dart
│       └── reservas_screen.dart
├── linux/
├── macos/
├── test/
├── web/
├── windows/
├── .gitignore
├── .metadata
├── pubspec.yaml
└── README.md

Licencia
Este proyecto es propiedad de las Unidades Tecnológicas de Santander (UTS).

Autores
Desarrollado por estudiantes de Aplicaciones Móviles - Unidades Tecnológicas de Santander