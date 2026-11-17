// Pruebas de las reglas de seguridad (database.rules.json) contra el
// emulador local de Realtime Database. No toca la base de datos real.
//
// Ejecutar desde la raíz del proyecto:
//   firebase emulators:exec --only database "node test/reglas/reglas_test.mjs"
//
// Cada caso dice si la operación DEBE permitirse (✔) o rechazarse (✘).

const NS = 'testfirebase-61235-default-rtdb';
const BASE = `http://127.0.0.1:${process.env.FIREBASE_DATABASE_EMULATOR_PORT ?? 9000}`;
const MIN = 60 * 1000;
const ahora = Date.now();

// ---- Cliente REST del emulador ----------------------------------------------

/** `como`: 'owner' (salta reglas), null (sin sesión) o un uid. */
async function pedir(metodo, ruta, { como = null, cuerpo, consulta = {} } = {}) {
  const params = new URLSearchParams({ ns: NS, ...consulta });
  const headers = { 'Content-Type': 'application/json' };
  if (como === 'owner') {
    headers.Authorization = 'Bearer owner';
  } else if (como) {
    // Simula una sesión de Firebase Auth con ese uid.
    headers.Authorization = 'Bearer owner';
    params.set('auth_variable_override', JSON.stringify({ uid: como }));
  }
  const res = await fetch(`${BASE}/${ruta}.json?${params}`, {
    method: metodo,
    headers,
    body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
  });
  const texto = await res.text();
  return { ok: res.ok, status: res.status, cuerpo: texto };
}

const leer = (ruta, como, consulta) => pedir('GET', ruta, { como, consulta });
const escribir = (ruta, cuerpo, como) => pedir('PUT', ruta, { como, cuerpo });
const actualizar = (ruta, cuerpo, como) => pedir('PATCH', ruta, { como, cuerpo });
const borrar = (ruta, como) => pedir('DELETE', ruta, { como });

// ---- Datos de partida --------------------------------------------------------

const espacio = (numero, extra = {}) => ({ sotano: 1, numero, estado: 0, ...extra });
const reserva = (usuarioId, espacioId, estado, expiraEn, extra = {}) => ({
  usuarioId, espacio: espacioId, sotano: 1, numero: Number(espacioId.slice(3)),
  estado, expiraEn, fecha: '1/1/2026', horaInicio: '08:00', ...extra,
});

async function sembrar() {
  const r = await escribir('', {
    usuarios: {
      est1: { nombre: 'Est 1', email: 'e1@uts.edu.co', placa: 'AAA11A', rol: 'usuario' },
      est2: { nombre: 'Est 2', email: 'e2@uts.edu.co', placa: 'BBB22B', rol: 'usuario' },
      est4: { nombre: 'Est 4', email: 'e4@uts.edu.co', placa: 'DDD44D', rol: 'usuario' },
      adm: { nombre: 'Admin', email: 'a@admin.uts.edu.co', placa: '', rol: 'admin' },
      sup: { nombre: 'Super', email: 's@admin.uts.edu.co', placa: '', rol: 'super_admin' },
    },
    espacios: {
      'S1-001': espacio(1),
      'S1-002': espacio(2, { estado: 2, usuarioId: 'est2', reservaId: 'R2', expiraEn: ahora + 10 * MIN }),
      'S1-003': espacio(3, { estado: 2, usuarioId: 'u3', reservaId: 'R3', expiraEn: ahora - 1 * MIN }),
      'S1-004': espacio(4, { estado: 1, usuarioId: 'u4', reservaId: 'R4' }),
      'S1-005': espacio(5, { estado: 2, usuarioId: 'u5', reservaId: 'R5', expiraEn: ahora - 1 * MIN }),
      'S1-006': espacio(6, { estado: 2, usuarioId: 'u6', reservaId: 'R6', expiraEn: ahora + 10 * MIN }),
      'S1-007': espacio(7),
      'S1-008': espacio(8, { estado: 2, usuarioId: 'u8b', reservaId: 'R7', expiraEn: ahora + 10 * MIN }),
      'S1-009': espacio(9, { estado: 2, usuarioId: 'u9b', reservaId: 'R8', expiraEn: ahora + 10 * MIN }),
    },
    reservas: {
      R2: reserva('est2', 'S1-002', 'activa', ahora + 10 * MIN),
      R3: reserva('u3', 'S1-003', 'activa', ahora - 1 * MIN),
      R4: reserva('u4', 'S1-004', 'en_curso', ahora - 30 * MIN),
      R5: reserva('u5', 'S1-005', 'activa', ahora - 1 * MIN),
      R6: reserva('u6', 'S1-006', 'activa', ahora + 10 * MIN),
      R7: reserva('u8b', 'S1-008', 'activa', ahora + 10 * MIN),
      R8: reserva('u9b', 'S1-009', 'activa', ahora + 10 * MIN),
      R4b: reserva('u4b', 'S2-001', 'en_curso', ahora - 30 * MIN),
    },
    // Una reserva vigente por cuenta. u7 tiene un puntero huérfano (su reserva
    // ya no existe).
    reservasVigentes: { est2: 'R2', u3: 'R3', u4: 'R4', u5: 'R5', u6: 'R6', u7: 'RVIEJA' },
  }, 'owner');
  if (!r.ok) throw new Error(`No se pudo sembrar: ${r.status} ${r.cuerpo}`);
}

// ---- Casos -------------------------------------------------------------------

const resultados = [];
async function caso(descripcion, debePermitir, operacion) {
  const r = await operacion();
  const paso = r.ok === debePermitir;
  resultados.push(paso);
  const marca = debePermitir ? '✔' : '✘';
  console.log(`${paso ? 'OK  ' : 'FALLA'} [${marca}] ${descripcion}` +
    (paso ? '' : `  → status ${r.status} ${r.cuerpo.slice(0, 120)}`));
}

const liberar = (id, uid) => ({
  [`reservasVigentes/${uid}`]: null,
  [`espacios/${id}/estado`]: 0,
  [`espacios/${id}/usuarioId`]: null,
  [`espacios/${id}/reservaId`]: null,
  [`espacios/${id}/expiraEn`]: null,
});

async function main() {
  await sembrar();

  console.log('\n— usuarios —');
  await caso('estudiante lee su propio usuario', true, () => leer('usuarios/est1', 'est1'));
  await caso('estudiante lee otro usuario', false, () => leer('usuarios/est2', 'est1'));
  await caso('admin lee un usuario', true, () => leer('usuarios/est1', 'adm'));
  await caso('estudiante lista todos los usuarios', false, () => leer('usuarios', 'est1'));
  await caso('super_admin lista todos los usuarios', true, () => leer('usuarios', 'sup'));
  await caso('estudiante edita su nombre', true, () => actualizar('usuarios/est1', { nombre: 'Nuevo' }, 'est1'));
  await caso('estudiante se pone rol admin', false, () => actualizar('usuarios/est1', { rol: 'admin' }, 'est1'));
  await caso('registro nuevo como estudiante', true, () =>
    escribir('usuarios/nuevo1', { nombre: 'N', email: 'n@uts.edu.co', placa: 'XYZ12A', rol: 'usuario' }, 'nuevo1'));
  await caso('registro nuevo con el rol viejo "estudiante"', false, () =>
    escribir('usuarios/nuevo3', { nombre: 'N', email: 'n3@uts.edu.co', placa: 'XYZ12A', rol: 'estudiante' }, 'nuevo3'));
  await caso('registro nuevo con rol admin', false, () =>
    escribir('usuarios/nuevo2', { nombre: 'N', email: 'n@admin.uts.edu.co', placa: 'XYZ12A', rol: 'admin' }, 'nuevo2'));
  const registro = (extra) => ({ nombre: 'Ana Ruiz', nombres: 'Ana', apellidos: 'Ruiz', email: 'ana@uts.edu.co', placa: 'JHD65W', rol: 'usuario', ...extra });
  await caso('registro con nombres, apellidos y placa válida', true, () => escribir('usuarios/nuevo4', registro(), 'nuevo4'));
  await caso('registro con placa de formato inválido', false, () => escribir('usuarios/nuevo5', registro({ placa: 'ABC123' }), 'nuevo5'));
  await caso('registro con placa en minúsculas', false, () => escribir('usuarios/nuevo5', registro({ placa: 'jhd65w' }), 'nuevo5'));
  await caso('registro con placa con guion (la app la guarda sin guion)', false, () => escribir('usuarios/nuevo5', registro({ placa: 'JHD-65W' }), 'nuevo5'));
  await caso('registro con marca, color y autorización con hora del servidor', true, () => escribir('usuarios/nuevo6', registro({ marca: 'Yamaha', color: 'Negro', aceptoPoliticaEn: { '.sv': 'timestamp' } }), 'nuevo6'));
  await caso('autorización con fecha inventada', false, () => escribir('usuarios/nuevo5', registro({ aceptoPoliticaEn: 123 }), 'nuevo5'));
  await caso('registro con marca de 1 letra', false, () => escribir('usuarios/nuevo5', registro({ marca: 'Y' }), 'nuevo5'));
  await caso('registro con color vacío', false, () => escribir('usuarios/nuevo5', registro({ color: '' }), 'nuevo5'));
  await caso('estudiante cambia marca y color de su moto', true, () => actualizar('usuarios/est1', { marca: 'AKT', color: 'Rojo' }, 'est1'));
  await caso('registro con apellidos de 1 letra', false, () => escribir('usuarios/nuevo5', registro({ apellidos: 'R' }), 'nuevo5'));
  await caso('estudiante cambia su placa a una válida', true, () => actualizar('usuarios/est1', { placa: 'AAA11B' }, 'est1'));
  await caso('estudiante cambia su placa a una inválida', false, () => actualizar('usuarios/est1', { placa: 'cualquiera' }, 'est1'));
  await caso('admin promueve a un usuario', false, () => actualizar('usuarios/est4', { rol: 'admin' }, 'adm'));
  await caso('super_admin promueve a un usuario', true, () => actualizar('usuarios/est4', { rol: 'admin' }, 'sup'));
  const personal = (rol) => ({ nombre: 'Nuevo', email: 'n@correo.uts.edu.co', placa: '', rol });
  await caso('super_admin crea el perfil de un admin nuevo', true, () => escribir('usuarios/nuevoAdm', personal('admin'), 'sup'));
  await caso('super_admin crea el perfil de otro super_admin', true, () => escribir('usuarios/nuevoSup', personal('super_admin'), 'sup'));
  await caso('admin crea el perfil de otra persona', false, () => escribir('usuarios/otro1', personal('admin'), 'adm'));
  await caso('estudiante crea el perfil de otra persona', false, () => escribir('usuarios/otro2', personal('usuario'), 'est1'));
  await caso('estudiante cambia el rol de otro', false, () => actualizar('usuarios/est2', { rol: 'usuario' }, 'est1'));

  console.log('\n— una reserva vigente por cuenta —');
  await caso('estudiante reclama su reserva vigente (libre)', true, () => escribir('reservasVigentes/est1', 'R1', 'est1'));
  await caso('estudiante reclama una segunda reserva vigente', false, () => escribir('reservasVigentes/est1', 'R7', 'est1'));
  await caso('estudiante reclama la reserva vigente de otro', false, () => escribir('reservasVigentes/est4', 'RZ', 'est1'));
  await caso('estudiante lee su reserva vigente', true, () => leer('reservasVigentes/est1', 'est1'));
  await caso('estudiante lee la reserva vigente de otro', false, () => leer('reservasVigentes/est2', 'est1'));
  await caso('otro borra la reserva vigente de alguien (aún activa)', false, () => borrar('reservasVigentes/est2', 'est1'));
  await caso('dueño borra su puntero huérfano (reserva inexistente)', true, () => borrar('reservasVigentes/u7', 'u7'));
  await caso('reservar espacio sin haber reclamado la reserva vigente', false, () =>
    actualizar('espacios/S1-007', { estado: 2, usuarioId: 'u8', reservaId: 'R88', expiraEn: ahora + 10 * MIN }, 'u8'));

  console.log('\n— espacios —');
  await caso('sin sesión no lee espacios', false, () => leer('espacios', null));
  await caso('estudiante lee espacios', true, () => leer('espacios', 'est1'));
  await caso('estudiante reserva un espacio libre', true, () =>
    actualizar('espacios/S1-001', { estado: 2, usuarioId: 'est1', reservaId: 'R1', expiraEn: ahora + 10 * MIN }, 'est1'));
  await caso('estudiante reserva un espacio ya reservado', false, () =>
    actualizar('espacios/S1-002', { estado: 2, usuarioId: 'est1', reservaId: 'RX', expiraEn: ahora + 10 * MIN }, 'est1'));
  await caso('estudiante reserva a nombre de otro', false, () =>
    actualizar('espacios/S1-007', { estado: 2, usuarioId: 'est2', reservaId: 'RX', expiraEn: ahora + 10 * MIN }, 'est1'));
  await caso('estudiante reserva con plazo de 2 horas', false, () =>
    actualizar('espacios/S1-007', { estado: 2, usuarioId: 'est1', reservaId: 'R1', expiraEn: ahora + 120 * MIN }, 'est1'));
  await caso('estudiante crea un espacio', false, () => escribir('espacios/S9-999', { sotano: 9, numero: 999, estado: 0 }, 'est1'));
  await caso('admin crea un espacio', false, () => escribir('espacios/S9-999', { sotano: 9, numero: 999, estado: 0 }, 'adm'));
  await caso('super_admin crea un espacio', true, () => escribir('espacios/S9-999', { sotano: 9, numero: 999, estado: 0 }, 'sup'));
  await caso('admin elimina un espacio', false, () => borrar('espacios/S9-999', 'adm'));
  await caso('super_admin elimina un espacio', true, () => borrar('espacios/S9-999', 'sup'));
  await caso('admin cambia el sótano de un espacio', false, () => actualizar('espacios/S1-007', { sotano: 2 }, 'adm'));
  await caso('estudiante ocupa un espacio (entrada)', false, () => actualizar('espacios/S1-007', { estado: 1 }, 'est1'));

  console.log('\n— reservas: creación y lectura —');
  await caso('estudiante crea su reserva (espacio ya reclamado por ella)', true, () =>
    escribir('reservas/R1', reserva('est1', 'S1-001', 'activa', ahora + 10 * MIN), 'est1'));
  await caso('estudiante crea reserva sin haber reclamado el espacio', false, () =>
    escribir('reservas/R9', reserva('est1', 'S1-002', 'activa', ahora + 10 * MIN), 'est1'));
  await caso('estudiante crea reserva a nombre de otro', false, () =>
    escribir('reservas/R8', reserva('est2', 'S1-001', 'activa', ahora + 10 * MIN), 'est1'));
  await caso('estudiante borra su reserva vigente mientras sigue activa', false, () => borrar('reservasVigentes/est1', 'est1'));
  await caso('estudiante lee su reserva', true, () => leer('reservas/R1', 'est1'));
  await caso('estudiante lee reserva ajena', false, () => leer('reservas/R2', 'est1'));
  await caso('admin lee reserva ajena', true, () => leer('reservas/R2', 'adm'));
  await caso('estudiante consulta sus reservas (orderBy usuarioId)', true, () =>
    leer('reservas', 'est1', { orderBy: '"usuarioId"', equalTo: '"est1"' }));
  await caso('estudiante consulta reservas de otro', false, () =>
    leer('reservas', 'est1', { orderBy: '"usuarioId"', equalTo: '"est2"' }));
  await caso('estudiante lee todas las reservas', false, () => leer('reservas', 'est1'));
  await caso('admin lee todas las reservas', true, () => leer('reservas', 'adm'));

  console.log('\n— reservas: transiciones —');
  await caso('estudiante expira reserva ajena NO vencida', false, () =>
    actualizar('', { 'reservas/R2/estado': 'expirada', ...liberar('S1-002', 'est2') }, 'est1'));
  await caso('estudiante expira reserva ajena vencida (perezosa)', true, () =>
    actualizar('', { 'reservas/R3/estado': 'expirada', ...liberar('S1-003', 'u3') }, 'est1'));
  await caso('estudiante cancela reserva ajena', false, () =>
    actualizar('', { 'reservas/R2/estado': 'cancelada', ...liberar('S1-002', 'est2') }, 'est1'));
  await caso('estudiante marca su reserva como completada', false, () =>
    actualizar('reservas/R1', { estado: 'completada' }, 'est1'));
  await caso('estudiante cancela y a la vez cambia el espacio', false, () =>
    actualizar('reservas/R1', { estado: 'cancelada', espacio: 'S1-007' }, 'est1'));
  await caso('estudiante cambia el usuario de su reserva (ruta hija)', false, () =>
    actualizar('', { 'reservas/R1/usuarioId': 'est2' }, 'est1'));
  await caso('dueña cancela su reserva', true, () =>
    actualizar('', { 'reservas/R2/estado': 'cancelada', ...liberar('S1-002', 'est2') }, 'est2'));
  await caso('admin registra entrada de reserva vencida', false, () =>
    actualizar('', { 'reservas/R5/estado': 'en_curso', 'espacios/S1-005/estado': 1, 'espacios/S1-005/expiraEn': null }, 'adm'));
  await caso('admin registra entrada de reserva vigente', true, () =>
    actualizar('', { 'reservas/R6/estado': 'en_curso', 'espacios/S1-006/estado': 1, 'espacios/S1-006/expiraEn': null }, 'adm'));
  await caso('admin registra salida', true, () =>
    actualizar('', { 'reservas/R4/estado': 'completada', ...liberar('S1-004', 'u4') }, 'adm'));
  await caso('admin registra entrada con su uid (entradaPor)', true, () =>
    actualizar('', { 'reservas/R7/estado': 'en_curso', 'reservas/R7/entradaPor': 'adm', 'espacios/S1-008/estado': 1, 'espacios/S1-008/expiraEn': null }, 'adm'));
  await caso('admin registra entrada a nombre de otro admin', false, () =>
    actualizar('', { 'reservas/R8/estado': 'en_curso', 'reservas/R8/entradaPor': 'sup', 'espacios/S1-009/estado': 1, 'espacios/S1-009/expiraEn': null }, 'adm'));
  await caso('fin con la hora del servidor', true, () =>
    actualizar('', { 'reservas/R4b/finalizadaEn': { '.sv': 'timestamp' } }, 'adm'));
  await caso('fin con una hora inventada', false, () =>
    actualizar('', { 'reservas/R4b/finalizadaEn': 123 }, 'adm'));
  await caso('admin cancela una reserva (cancelada_admin)', true, () =>
    actualizar('', { 'reservas/R1/estado': 'cancelada_admin', ...liberar('S1-001', 'est1') }, 'adm'));
  await caso('estado de reserva inventado', false, () => actualizar('reservas/R6', { estado: 'pausada' }, 'adm'));

  console.log('\n— historial de auditoría —');
  const log = { accion: 'forzar_estado', espacioId: 'S1-007', superAdminId: 'sup', estadoAnterior: 2, estadoNuevo: 0, motivo: 'Bloqueado por error', timestamp: ahora };
  await caso('admin escribe en la auditoría', false, () => escribir('historialAuditoria/L1', { ...log, superAdminId: 'adm' }, 'adm'));
  await caso('super_admin registra un override', true, () => escribir('historialAuditoria/L1', log, 'sup'));
  await caso('super_admin modifica un registro existente', false, () => escribir('historialAuditoria/L1', { ...log, motivo: 'otro' }, 'sup'));
  await caso('super_admin registra sin motivo', false, () => escribir('historialAuditoria/L2', { ...log, motivo: '' }, 'sup'));
  await caso('estudiante lee la auditoría', false, () => leer('historialAuditoria', 'est1'));
  await caso('registro de auditoría con acción inventada', false, () =>
    escribir('historialAuditoria/L3', { ...log, accion: 'borrar_todo' }, 'sup'));
  await caso('super_admin: override que libera un espacio en curso, cancela su reserva y audita (atómico)', true, () =>
    actualizar('', {
      'espacios/S1-006/estado': 0, 'espacios/S1-006/usuarioId': null, 'espacios/S1-006/reservaId': null,
      'espacios/S1-006/expiraEn': null, 'espacios/S1-006/horaEntrada': null,
      'reservas/R6/estado': 'cancelada_admin', 'reservasVigentes/u6': null,
      'historialAuditoria/L4': { ...log, espacioId: 'S1-006', estadoAnterior: 1, reservaId: 'R6' },
    }, 'sup'));
  await caso('super_admin: registra la eliminación de un espacio', true, () =>
    escribir('historialAuditoria/L5', { accion: 'eliminar_espacio', espacioId: 'S1-007', superAdminId: 'sup', motivo: 'Espacio dañado', timestamp: ahora }, 'sup'));

  console.log('\n— espacios fuera de servicio —');
  await escribir('espacios/S2-050', { sotano: 2, numero: 50, estado: 0, fueraDeServicio: true }, 'owner');
  await escribir('reservasVigentes/u9', 'R9X', 'owner');
  await caso('reservar un espacio fuera de servicio', false, () =>
    actualizar('espacios/S2-050', { estado: 2, usuarioId: 'u9', reservaId: 'R9X', expiraEn: ahora + 10 * MIN }, 'u9'));
  await caso('admin habilita un espacio (solo super_admin)', false, () => actualizar('espacios/S2-050', { fueraDeServicio: null }, 'adm'));
  await caso('admin inhabilita un espacio (solo super_admin)', false, () => actualizar('espacios/S1-007', { fueraDeServicio: true }, 'adm'));
  await caso('super_admin inhabilita un espacio y lo audita', true, () =>
    actualizar('', {
      'espacios/S1-007/fueraDeServicio': true,
      'historialAuditoria/L7': { accion: 'inhabilitar_espacio', espacioId: 'S1-007', superAdminId: 'sup', motivo: 'Espacio inhabilitado', timestamp: ahora },
    }, 'sup'));
  await caso('super_admin lo vuelve a habilitar', true, () => actualizar('espacios/S2-050', { fueraDeServicio: null }, 'sup'));
  await caso('ya habilitado se puede reservar', true, () =>
    actualizar('espacios/S2-050', { estado: 2, usuarioId: 'u9', reservaId: 'R9X', expiraEn: ahora + 10 * MIN }, 'u9'));

  console.log('\n— configuración (duración de la reserva) —');
  await caso('estudiante lee la configuración', true, () => leer('configuracion', 'est1'));
  await caso('admin cambia la duración', false, () => actualizar('configuracion', { duracionReservaMin: 15 }, 'adm'));
  await caso('super_admin cambia la duración a 15 min', true, () =>
    actualizar('configuracion', { duracionReservaMin: 15, actualizadoPor: 'sup', actualizadoEn: ahora }, 'sup'));
  await caso('super_admin pone 45 min (máximo 30)', false, () => actualizar('configuracion', { duracionReservaMin: 45 }, 'sup'));
  await caso('super_admin pone 0 min', false, () => actualizar('configuracion', { duracionReservaMin: 0 }, 'sup'));

  console.log('\n— suspensiones —');
  const susp = (extra) => ({ motivo: 'No llegó varias veces', desde: ahora, por: 'sup', indefinida: false, hasta: ahora + 60 * MIN, ...extra });
  await caso('admin suspende una cuenta', false, () => escribir('suspensiones/s1', susp(), 'adm'));
  await caso('super_admin suspende una cuenta (1 día)', true, () => escribir('suspensiones/s1', susp(), 'sup'));
  await caso('super_admin suspende sin motivo', false, () => escribir('suspensiones/s2', susp({ motivo: '' }), 'sup'));
  await caso('super_admin suspende sin fecha ni indefinida', false, () => escribir('suspensiones/s2', susp({ hasta: null }), 'sup'));
  await caso('super_admin suspende indefinidamente', true, () => escribir('suspensiones/s3', susp({ indefinida: true, hasta: null }), 'sup'));
  await caso('usuario lee su suspensión', true, () => leer('suspensiones/s1', 's1'));
  await caso('usuario lee la suspensión de otro', false, () => leer('suspensiones/s3', 's1'));
  await caso('usuario se quita su suspensión', false, () => borrar('suspensiones/s1', 's1'));
  await caso('suspendido (1 día) intenta reservar', false, () => escribir('reservasVigentes/s1', 'RS1', 's1'));
  await caso('suspendido indefinido intenta reservar', false, () => escribir('reservasVigentes/s3', 'RS3', 's3'));
  await escribir('suspensiones/s4', susp({ hasta: ahora - 1 * MIN }), 'owner');
  await caso('suspensión ya vencida: puede reservar', true, () => escribir('reservasVigentes/s4', 'RS4', 's4'));
  await caso('super_admin revoca una suspensión', true, () => borrar('suspensiones/s1', 'sup'));
  await caso('tras la revocación puede reservar', true, () => escribir('reservasVigentes/s1', 'RS1', 's1'));
  await caso('auditoría de una suspensión (sin espacio)', true, () =>
    escribir('historialAuditoria/L6', { accion: 'suspender_cuenta', superAdminId: 'sup', motivo: 'No llegó varias veces', timestamp: ahora, usuarioId: 's1' }, 'sup'));

  console.log('\n— horario del parqueadero —');
  // Hora de Colombia (UTC-5) ahora, igual que en las reglas.
  const msCol = Date.now() - 5 * 60 * MIN;
  const minuto = Math.floor((msCol % 86400000) / 60000);
  const diaSem = (Math.floor(msCol / 86400000) + 4) % 7;
  const dias = (abierto) => Object.fromEntries([0, 1, 2, 3, 4, 5, 6].map((d) => [`d${d}`, abierto(d)]));
  const todoElDia = { aperturaMin: 0, cierreMin: 1440, dias: dias(() => true) };
  await caso('admin cambia el horario', false, () => escribir('configuracion/horario', todoElDia, 'adm'));
  await caso('super_admin pone un horario (abierto ahora)', true, () => escribir('configuracion/horario', todoElDia, 'sup'));
  await caso('super_admin pone un horario que cierra antes de abrir', false, () =>
    escribir('configuracion/horario', { aperturaMin: 800, cierreMin: 600, dias: dias(() => true) }, 'sup'));
  await caso('super_admin pone un día inválido', false, () =>
    escribir('configuracion/horario', { ...todoElDia, dias: { d9: true } }, 'sup'));
  await caso('dentro del horario: puede reservar', true, () => escribir('reservasVigentes/h1', 'RH1', 'h1'));
  await escribir('configuracion/horario', { aperturaMin: 0, cierreMin: 1440, dias: dias((d) => d !== diaSem) }, 'sup');
  await caso('hoy no abre: no puede reservar', false, () => escribir('reservasVigentes/h2', 'RH2', 'h2'));
  const cerradoAhora = minuto < 1430
    ? { aperturaMin: minuto + 5, cierreMin: minuto + 10 }
    : { aperturaMin: 0, cierreMin: Math.max(1, minuto - 5) };
  await escribir('configuracion/horario', { ...cerradoAhora, dias: dias(() => true) }, 'sup');
  await caso('fuera de la hora: no puede reservar', false, () => escribir('reservasVigentes/h3', 'RH3', 'h3'));
  await caso('auditoría del cambio de horario', true, () =>
    escribir('historialAuditoria/L8', { accion: 'cambiar_horario', superAdminId: 'sup', motivo: 'Horario: L-V → todos los días', timestamp: ahora }, 'sup'));
  await borrar('configuracion/horario', 'sup');
  await caso('sin horario configurado: no restringe', true, () => escribir('reservasVigentes/h4', 'RH4', 'h4'));

  const fallas = resultados.filter((p) => !p).length;
  console.log(`\n${resultados.length - fallas}/${resultados.length} casos correctos`);
  process.exit(fallas === 0 ? 0 : 1);
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
