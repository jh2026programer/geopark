# Genera database.rules.json. Uso (desde la raíz del proyecto):
#   python tool/gen_reglas.py
# Pruebas: firebase emulators:exec --only database "node test/reglas/reglas_test.mjs"
import json
import os
AUTH = "auth != null"
ROL = "root.child('usuarios').child(auth.uid).child('rol').val()"
ADMIN = f"({AUTH} && ({ROL} === 'admin' || {ROL} === 'super_admin'))"
SUPER = f"({AUTH} && {ROL} === 'super_admin')"
MAX_PLAZO_MS = 31 * 60 * 1000  # 30 min (opción c) + 1 min de margen

def vencido(nodo='data'):
    return f"({nodo}.child('expiraEn').exists() && {nodo}.child('expiraEn').val() < now)"

# ---------- espacios/$espacioId (data/newData = el espacio) ----------
ED, EN = "data.child('estado').val()", "newData.child('estado').val()"
VIGENTE_PROPIA = "root.child('reservasVigentes').child(auth.uid).val()"
reservar = (f"({ED} === 0 && {EN} === 2 && data.child('fueraDeServicio').val() !== true"
            f" && newData.child('usuarioId').val() === auth.uid"
            f" && newData.child('reservaId').isString() && newData.child('expiraEn').isNumber()"
            f" && {VIGENTE_PROPIA} === newData.child('reservaId').val())")
liberar_propia = f"({ED} === 2 && {EN} === 0 && data.child('usuarioId').val() === auth.uid)"
expirar_esp = f"({ED} === 2 && {EN} === 0 && {vencido()})"
# El admin puede todo sobre un espacio existente, salvo registrar la entrada
# (2 -> 1) de una reserva ya vencida.
admin_esp = f"({ADMIN} && !({ED} === 2 && {EN} === 1 && {vencido()}))"
espacio = {
    ".write": f"{AUTH} && data.exists() && newData.exists() && ({admin_esp} || {reservar} || {liberar_propia} || {expirar_esp})",
    ".validate": (f"{SUPER} || !data.exists() || (newData.child('sotano').val() === data.child('sotano').val()"
                  f" && newData.child('numero').val() === data.child('numero').val()"
                  f" && newData.child('fueraDeServicio').val() === data.child('fueraDeServicio').val())"),
    "sotano": {".validate": "newData.isNumber()"},
    "numero": {".validate": "newData.isNumber()"},
    "estado": {".validate": "newData.isNumber() && (newData.val() === 0 || newData.val() === 1 || newData.val() === 2)"},
    "usuarioId": {".validate": "newData.isString()"},
    "reservaId": {".validate": "newData.isString()"},
    "horaEntrada": {".validate": "newData.isString()"},
    "expiraEn": {".validate": f"newData.isNumber() && newData.val() <= now + {MAX_PLAZO_MS}"},
    "fueraDeServicio": {".validate": "newData.isBoolean()"},
    "$otro": {".validate": False},
}

# ---------- reservas/$reservaId (data/newData = la reserva) ----------
RD, RN = "data.child('estado').val()", "newData.child('estado').val()"
crear = (f"(!data.exists() && newData.child('usuarioId').val() === auth.uid && {RN} === 'activa'"
         f" && newData.child('expiraEn').isNumber()"
         f" && {VIGENTE_PROPIA} === $reservaId"
         f" && root.child('espacios').child(newData.child('espacio').val()).child('reservaId').val() === $reservaId)")
cancelar_propia = f"(data.child('usuarioId').val() === auth.uid && {RD} === 'activa' && {RN} === 'cancelada')"
expirar_res = f"({RD} === 'activa' && {RN} === 'expirada' && {vencido()})"
admin_res = (f"({ADMIN} && ({RD} === {RN}"
             f" || ({RD} === 'activa' && ({RN} === 'cancelada_admin' || {RN} === 'expirada'"
             f" || ({RN} === 'en_curso' && !{vencido()})))"
             f" || ({RD} === 'en_curso' && ({RN} === 'completada' || {RN} === 'cancelada_admin'))))")
reserva = {
    ".read": f"{AUTH} && (data.child('usuarioId').val() === auth.uid || {ADMIN})",
    ".write": (f"{AUTH} && ({SUPER} || {crear} || (data.exists() && newData.exists()"
               f" && ({admin_res} || {cancelar_propia} || {expirar_res})))"),
    # Datos que identifican la reserva: no cambian (salvo super_admin).
    ".validate": (f"{SUPER} || !data.exists() || (newData.child('usuarioId').val() === data.child('usuarioId').val()"
                  f" && newData.child('espacio').val() === data.child('espacio').val()"
                  f" && newData.child('expiraEn').val() === data.child('expiraEn').val())"),
    "estado": {".validate": "newData.isString() && newData.val().matches(/^(activa|en_curso|completada|cancelada|cancelada_admin|expirada)$/)"},
    "expiraEn": {".validate": f"newData.isNumber() && newData.val() <= now + {MAX_PLAZO_MS}"},
    # Trazabilidad: cada quien solo puede registrarse a sí mismo, y la hora
    # de fin es la del servidor.
    "entradaPor": {".validate": "newData.isString() && newData.val() === auth.uid"},
    "salidaPor": {".validate": "newData.isString() && newData.val() === auth.uid"},
    "canceladaPor": {".validate": "newData.isString() && newData.val() === auth.uid"},
    "finalizadaEn": {".validate": "newData.isNumber() && newData.val() === now"},
}

# ---------- reservasVigentes/$uid (una reserva activa/en curso por cuenta) ----------
# Estado final resultante de la reserva apuntada (newData: tras esta escritura).
FINAL = ("(newData.parent().parent().child('reservas').child(data.val()).child('estado').val() !== 'activa'"
         " && newData.parent().parent().child('reservas').child(data.val()).child('estado').val() !== 'en_curso')")
SUSP = "root.child('suspensiones').child($uid)"
# Horario (hora de Colombia = UTC-5, sin horario de verano). Si nunca se
# configuró, no restringe.
HOR = "root.child('configuracion').child('horario')"
MS_DIA = "((now - 18000000) % 86400000)"
DIA_SEMANA = "(((now - 18000000 - ((now - 18000000) % 86400000)) / 86400000 + 4) % 7)"
EN_HORARIO = (f"(!{HOR}.exists() || ({MS_DIA} >= {HOR}.child('aperturaMin').val() * 60000"
              f" && {MS_DIA} < {HOR}.child('cierreMin').val() * 60000 && ("
              + " || ".join(f"({DIA_SEMANA} === {d} && {HOR}.child('dias').child('d{d}').val() === true)"
                            for d in range(7))
              + ")))")
NO_SUSPENDIDO = (f"(!{SUSP}.exists() || ({SUSP}.child('indefinida').val() !== true"
                 f" && {SUSP}.child('hasta').val() <= now))")
vigente = {
    ".read": f"{AUTH} && (auth.uid === $uid || {ADMIN})",
    ".write": (f"{AUTH} && ({SUPER}"
               # reclamar: solo el dueño y solo si está libre
               f" || (auth.uid === $uid && !data.exists() && newData.isString() && {NO_SUSPENDIDO} && {EN_HORARIO})"
               # liberar: cualquiera, solo si la reserva apuntada ya terminó
               f" || (!newData.exists() && (!data.exists() || {FINAL})))"),
}

# ---------- usuarios/$uid ----------
usuario = {
    ".read": f"{AUTH} && (auth.uid === $uid || {ADMIN})",
    ".write": f"{AUTH} && (auth.uid === $uid || {SUPER})",
    # El rol solo lo cambia un super_admin; al crear la cuenta solo puede ser
    # 'estudiante' (nunca se autoasigna).
    "rol": {".validate": (f"newData.isString() && newData.val().matches(/^(usuario|admin|super_admin)$/)"
                          f" && ({SUPER} || data.val() === newData.val() || (!data.exists() && newData.val() === 'usuario'))")},
    # Placa de moto colombiana: 3 letras, 2 números y 1 letra, en mayúsculas
    # y sin guion (la app la normaliza). Vacía para el personal.
    "placa": {".validate": "newData.isString() && (newData.val() === '' || newData.val().matches(/^[A-Z]{3}[0-9]{2}[A-Z]$/))"},
    "marca": {".validate": "newData.isString() && newData.val().length >= 2 && newData.val().length <= 30"},
    "color": {".validate": "newData.isString() && newData.val().length >= 3 && newData.val().length <= 30"},
    # Cuándo aceptó el tratamiento de datos: hora del servidor; no se cambia.
    "aceptoPoliticaEn": {".validate": "newData.isNumber() && (newData.val() === now || newData.val() === data.val())"},
    "nombre": {".validate": "newData.isString() && newData.val().length <= 120"},
    "nombres": {".validate": "newData.isString() && newData.val().length >= 2 && newData.val().length <= 60"},
    "apellidos": {".validate": "newData.isString() && newData.val().length >= 2 && newData.val().length <= 60"},
}

# ---------- configuracion (parámetros que el super_admin cambia desde la app) ----------
configuracion = {
    ".read": AUTH,
    ".write": SUPER,
    "duracionReservaMin": {".validate": "newData.isNumber() && newData.val() >= 1 && newData.val() <= 30"},
    "actualizadoPor": {".validate": "newData.isString()"},
    "actualizadoEn": {".validate": "newData.isNumber()"},
    # Horario en minutos desde medianoche (hora de Colombia) y días d0..d6
    # (0 = domingo).
    "horario": {
        ".validate": ("newData.hasChildren(['aperturaMin', 'cierreMin', 'dias'])"
                      " && newData.child('aperturaMin').isNumber() && newData.child('cierreMin').isNumber()"
                      " && newData.child('aperturaMin').val() >= 0"
                      " && newData.child('cierreMin').val() > newData.child('aperturaMin').val()"
                      " && newData.child('cierreMin').val() <= 1440"),
        "aperturaMin": {".validate": True},
        "cierreMin": {".validate": True},
        "dias": {
            "$dia": {".validate": "$dia.matches(/^d[0-6]$/) && newData.isBoolean()"},
        },
        "$otro": {".validate": False},
    },
    "$otro": {".validate": False},
}

# ---------- suspensiones/$uid (solo el super_admin suspende o revoca) ----------
suspension = {
    ".read": f"{AUTH} && (auth.uid === $uid || {ADMIN})",
    ".write": SUPER,
    ".validate": ("newData.hasChildren(['motivo', 'desde', 'indefinida', 'por'])"
                  " && newData.child('motivo').isString() && newData.child('motivo').val().length > 0"
                  " && newData.child('indefinida').isBoolean()"
                  " && (newData.child('indefinida').val() === true || newData.child('hasta').isNumber())"),
}

reglas = {"rules": {
    "configuracion": configuracion,
    "suspensiones": {".read": ADMIN, "$uid": suspension},
    "usuarios": {".read": SUPER, "$uid": usuario},
    "espacios": {".read": AUTH, ".write": SUPER, "$espacioId": espacio},
    "reservasVigentes": {"$uid": vigente},
    "reservas": {
        ".read": f"{ADMIN} || ({AUTH} && query.orderByChild === 'usuarioId' && query.equalTo === auth.uid)",
        ".indexOn": ["usuarioId"],
        "$reservaId": reserva,
    },
    "historialAuditoria": {
        ".read": SUPER,
        "$logId": {
            ".write": f"{SUPER} && !data.exists()",
            ".validate": "newData.hasChildren(['accion', 'superAdminId', 'motivo', 'timestamp']) && newData.child('accion').val().matches(/^(forzar_estado|crear_espacio|eliminar_espacio|inhabilitar_espacio|habilitar_espacio|suspender_cuenta|revocar_suspension|cambiar_duracion|cambiar_horario)$/) && newData.child('superAdminId').val() === auth.uid && newData.child('motivo').isString() && newData.child('motivo').val().length > 0",
        },
    },
}}
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "database.rules.json")
open(out, "w", encoding="utf-8", newline="\n").write(json.dumps(reglas, indent=2, ensure_ascii=False) + "\n")
print("ok", len(json.dumps(reglas)))
