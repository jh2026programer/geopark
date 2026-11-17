// Crea en los emuladores locales de Firebase una cuenta de prueba con una
// reserva activa de 10 min, y una cuenta admin (ver
// tool/prueba_cancelar_main.dart).
// Uso: node tool/sembrar_emuladores.mjs
const NS = 'testfirebase-61235-default-rtdb';
const DB = 'http://127.0.0.1:9000';
const AUTH = 'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1';
const correo = 'prueba.emulador@uts.edu.co';
const clave = 'emulador-local-123';

async function json(url, opciones) {
  const r = await fetch(url, opciones);
  const cuerpo = await r.text();
  if (!r.ok) throw new Error(`${r.status} ${cuerpo}`);
  return cuerpo ? JSON.parse(cuerpo) : null;
}

async function cuentaDe(email) {
  const cuerpo = { method: 'POST', headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ email, password: clave, returnSecureToken: true }) };
  try {
    return (await json(`${AUTH}/accounts:signUp?key=falsa`, cuerpo)).localId;
  } catch {
    return (await json(`${AUTH}/accounts:signInWithPassword?key=falsa`, cuerpo)).localId;
  }
}
const uid = await cuentaDe(correo);
const uidAdmin = await cuentaDe('admin.emulador@uts.edu.co');
const ahora = Date.now();
const expira = ahora + 10 * 60 * 1000;
const id = `RES-${ahora}`;
const fecha = new Date(ahora);

const datos = {
  [`usuarios/${uid}`]: {
    nombre: 'Prueba Emulador', nombres: 'Prueba', apellidos: 'Emulador',
    email: correo, placa: 'ABC12D', marca: 'Yamaha', color: 'Negro', rol: 'usuario',
  },
  [`usuarios/${uidAdmin}`]: { nombre: 'Admin Emulador', email: 'admin.emulador@uts.edu.co', placa: '', rol: 'admin' },
  'configuracion/duracionReservaMin': 10,
  'espacios/S1-001': { sotano: 1, numero: 1, estado: 2, usuarioId: uid, reservaId: id, expiraEn: expira },
  'espacios/S1-002': { sotano: 1, numero: 2, estado: 0 },
  [`reservas/${id}`]: {
    usuarioId: uid, espacio: 'S1-001', sotano: 1, numero: 1, estado: 'activa',
    fecha: `${fecha.getDate()}/${fecha.getMonth() + 1}/${fecha.getFullYear()}`,
    horaInicio: `${String(fecha.getHours()).padStart(2, '0')}:${String(fecha.getMinutes()).padStart(2, '0')}`,
    fechaReserva: fecha.toISOString(), fechaExpiracion: new Date(expira).toISOString(), expiraEn: expira,
  },
  [`reservasVigentes/${uid}`]: id,
};
await json(`${DB}/.json?ns=${NS}`, {
  method: 'PATCH', headers: { Authorization: 'Bearer owner' }, body: JSON.stringify(datos),
});
console.log(`Listo: ${uid} con la reserva ${id}`);
