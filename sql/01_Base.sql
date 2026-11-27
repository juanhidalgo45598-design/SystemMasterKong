-- Master Kong | Restaurante de presentación | MySQL 8.4
-- Ejecutar el archivo completo como instalador MySQL y detener al primer error.
-- Este esquema es nuevo e independiente de db_masterk_v3.
CREATE DATABASE db_masterk_exposicion CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE db_masterk_exposicion;
SET NAMES utf8mb4;
SET @mk_zona_anterior=@@session.time_zone;
SET time_zone='-05:00';



-- 1. Tablas, restricciones y auditoría
CREATE TABLE persona (
    id_persona INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL,
    apellido VARCHAR(100),
    tipo_documento VARCHAR(20),
    numero_documento VARCHAR(20),
    telefono VARCHAR(20),
    UNIQUE KEY uq_persona_documento (tipo_documento, numero_documento),
    CONSTRAINT ck_persona_nombre CHECK (CHAR_LENGTH(TRIM(nombre)) > 0),
    CONSTRAINT ck_persona_documento CHECK (
        (tipo_documento IS NULL AND numero_documento IS NULL)
        OR (tipo_documento IS NOT NULL AND numero_documento IS NOT NULL
            AND CHAR_LENGTH(TRIM(numero_documento)) > 0
            AND (tipo_documento <> 'DNI' OR numero_documento REGEXP '^[0-9]{8}$'))
    )
) ENGINE=InnoDB;

CREATE TABLE cliente (
    id_cliente INT PRIMARY KEY,
    ruc CHAR(11) CHARACTER SET ascii COLLATE ascii_bin,
    activo BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uq_cliente_ruc (ruc),
    CONSTRAINT fk_cliente_persona FOREIGN KEY (id_cliente) REFERENCES persona(id_persona),
    CONSTRAINT ck_cliente_ruc CHECK (ruc IS NULL OR ruc REGEXP '^[0-9]{11}$'),
    CONSTRAINT ck_cliente_activo CHECK (activo IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE turno (
    id_turno INT AUTO_INCREMENT PRIMARY KEY,
    nombre_turno VARCHAR(50) NOT NULL UNIQUE
) ENGINE=InnoDB;

CREATE TABLE empleado (
    id_empleado INT PRIMARY KEY,
    codigo_empleado VARCHAR(30) NOT NULL UNIQUE,
    id_turno INT NOT NULL,
    CONSTRAINT fk_empleado_persona FOREIGN KEY (id_empleado) REFERENCES persona(id_persona),
    CONSTRAINT fk_empleado_turno FOREIGN KEY (id_turno) REFERENCES turno(id_turno)
) ENGINE=InnoDB;

CREATE TABLE cuenta_operador (
    id_cuenta INT AUTO_INCREMENT PRIMARY KEY,
    id_empleado INT NOT NULL UNIQUE,
    nombre_usuario VARCHAR(100) NOT NULL UNIQUE,
    hash_contrasena VARCHAR(255) CHARACTER SET ascii COLLATE ascii_bin NOT NULL,
    rol ENUM('RECEPCIONISTA','MOZO','COCINA','CAJERO','ADMINISTRADOR') NOT NULL,
    activa BOOLEAN NOT NULL DEFAULT TRUE,
    requiere_cambio_clave BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT fk_cuenta_empleado FOREIGN KEY (id_empleado) REFERENCES empleado(id_empleado),
    CONSTRAINT ck_cuenta_usuario CHECK (nombre_usuario REGEXP '^[A-Za-z0-9._-]{3,100}$'),
    CONSTRAINT ck_cuenta_hash CHECK (CHAR_LENGTH(hash_contrasena) >= 50),
    CONSTRAINT ck_cuenta_flags CHECK (activa IN (0, 1) AND requiere_cambio_clave IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE registro_operacion (
    id_registro INT AUTO_INCREMENT PRIMARY KEY,
    id_cuenta INT NOT NULL,
    tipo_operacion ENUM('REGISTRAR_CLIENTE','REGISTRAR_ESPERA','CANCELAR_ESPERA',
        'RESERVAR','CANCELAR_RESERVA','ASIGNAR','CERRAR_SIN_CONSUMO',
        'CONFIRMAR','DESCARTAR','PREPARAR','MARCAR_LISTO','ENTREGAR','COBRAR',
        'AJUSTAR_INSUMO','CONFIGURAR_PLATILLO','ACTUALIZAR_RECETA') NOT NULL,
    fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    id_registro_afectado INT NOT NULL,
    KEY ix_operacion_cuenta_fecha (id_cuenta, fecha_hora),
    CONSTRAINT fk_operacion_cuenta FOREIGN KEY (id_cuenta) REFERENCES cuenta_operador(id_cuenta)
) ENGINE=InnoDB;

CREATE TABLE evento_seguridad (
    id_evento INT AUTO_INCREMENT PRIMARY KEY,
    id_cuenta_actor INT,
    id_cuenta_objetivo INT,
    tipo_evento ENUM('LOGIN','ACCESO_RESTRINGIDO','ALTA_CUENTA','BAJA_CUENTA',
        'RESTABLECER_CLAVE','CAMBIAR_CLAVE') NOT NULL,
    resultado ENUM('EXITO','RECHAZO','ERROR') NOT NULL,
    fecha_hora DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    usuario_intento VARCHAR(100),
    KEY ix_evento_fecha (fecha_hora),
    CONSTRAINT fk_evento_actor FOREIGN KEY (id_cuenta_actor) REFERENCES cuenta_operador(id_cuenta),
    CONSTRAINT fk_evento_objetivo FOREIGN KEY (id_cuenta_objetivo) REFERENCES cuenta_operador(id_cuenta)
) ENGINE=InnoDB;

CREATE TABLE mesa (
    id_mesa INT AUTO_INCREMENT PRIMARY KEY,
    numero_mesa INT NOT NULL UNIQUE CHECK (numero_mesa > 0),
    capacidad INT NOT NULL CHECK (capacidad > 0)
) ENGINE=InnoDB;

CREATE TABLE lista_espera (
    id_espera INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    id_recepcionista INT NOT NULL,
    cantidad_personas INT NOT NULL CHECK (cantidad_personas > 0),
    fecha_llegada DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('ESPERANDO','ATENDIDA','CANCELADA') NOT NULL DEFAULT 'ESPERANDO',
    cliente_en_espera INT GENERATED ALWAYS AS (CASE WHEN estado = 'ESPERANDO' THEN id_cliente END) STORED,
    UNIQUE KEY uq_cliente_en_espera (cliente_en_espera),
    KEY ix_espera_estado_fecha (estado, fecha_llegada, id_espera),
    CONSTRAINT fk_espera_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    CONSTRAINT fk_espera_recepcionista FOREIGN KEY (id_recepcionista) REFERENCES empleado(id_empleado)
) ENGINE=InnoDB;

-- Una reserva operativa retiene una mesa concreta por decisión de recepción.
-- Se atiende o se cancela manualmente. Si el salón está lleno, se usa la espera.
CREATE TABLE reserva_mesa (
    id_reserva INT AUTO_INCREMENT PRIMARY KEY,
    id_mesa INT NOT NULL,
    id_cliente INT NOT NULL,
    id_recepcionista INT NOT NULL,
    id_espera INT,
    cantidad_personas INT NOT NULL CHECK (cantidad_personas > 0),
    fecha_registro DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_cierre DATETIME,
    estado ENUM('ACTIVA','ATENDIDA','CANCELADA') NOT NULL DEFAULT 'ACTIVA',
    mesa_reservada INT GENERATED ALWAYS AS (CASE WHEN estado='ACTIVA' THEN id_mesa END) STORED,
    espera_reservada INT GENERATED ALWAYS AS (CASE WHEN estado='ACTIVA' THEN id_espera END) STORED,
    UNIQUE KEY uq_mesa_reservada (mesa_reservada),
    UNIQUE KEY uq_espera_reservada (espera_reservada),
    CONSTRAINT fk_reserva_mesa FOREIGN KEY (id_mesa) REFERENCES mesa(id_mesa),
    CONSTRAINT fk_reserva_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    CONSTRAINT fk_reserva_recepcionista FOREIGN KEY (id_recepcionista) REFERENCES empleado(id_empleado),
    CONSTRAINT fk_reserva_espera FOREIGN KEY (id_espera) REFERENCES lista_espera(id_espera),
    CONSTRAINT ck_reserva_cierre CHECK (
        (estado='ACTIVA' AND fecha_cierre IS NULL)
        OR (estado<>'ACTIVA' AND fecha_cierre IS NOT NULL AND fecha_cierre>=fecha_registro)
    )
) ENGINE=InnoDB;

CREATE TABLE atencion (
    id_atencion INT AUTO_INCREMENT PRIMARY KEY,
    id_cliente INT NOT NULL,
    id_mesa INT NOT NULL,
    id_recepcionista INT NOT NULL,
    id_mozo INT NOT NULL,
    id_espera INT UNIQUE,
    id_reserva INT UNIQUE,
    cantidad_personas INT NOT NULL CHECK (cantidad_personas > 0),
    fecha_apertura DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    fecha_cierre DATETIME,
    estado ENUM('ABIERTA','CERRADA') NOT NULL DEFAULT 'ABIERTA',
    mesa_activa INT GENERATED ALWAYS AS (CASE WHEN estado='ABIERTA' THEN id_mesa END) STORED,
    UNIQUE KEY uq_atencion_mesa_activa (mesa_activa),
    KEY ix_atencion_mozo_estado (id_mozo, estado),
    CONSTRAINT fk_atencion_cliente FOREIGN KEY (id_cliente) REFERENCES cliente(id_cliente),
    CONSTRAINT fk_atencion_mesa FOREIGN KEY (id_mesa) REFERENCES mesa(id_mesa),
    CONSTRAINT fk_atencion_recepcion FOREIGN KEY (id_recepcionista) REFERENCES empleado(id_empleado),
    CONSTRAINT fk_atencion_mozo FOREIGN KEY (id_mozo) REFERENCES empleado(id_empleado),
    CONSTRAINT fk_atencion_espera FOREIGN KEY (id_espera) REFERENCES lista_espera(id_espera),
    CONSTRAINT fk_atencion_reserva FOREIGN KEY (id_reserva) REFERENCES reserva_mesa(id_reserva),
    CONSTRAINT ck_atencion_cierre CHECK (
        (estado='ABIERTA' AND fecha_cierre IS NULL)
        OR (estado='CERRADA' AND fecha_cierre IS NOT NULL AND fecha_cierre>=fecha_apertura)
    )
) ENGINE=InnoDB;

ALTER TABLE atencion
    ADD COLUMN id_mesa_secundaria INT NULL AFTER id_mesa,
    ADD COLUMN mesa_secundaria_activa INT GENERATED ALWAYS AS
        (CASE WHEN estado='ABIERTA' THEN id_mesa_secundaria END) STORED,
    ADD UNIQUE KEY uq_atencion_segunda_activa(mesa_secundaria_activa),
    ADD CONSTRAINT fk_atencion_mesa_secundaria FOREIGN KEY(id_mesa_secundaria) REFERENCES mesa(id_mesa),
    ADD CONSTRAINT ck_atencion_mesas_distintas CHECK(id_mesa_secundaria IS NULL OR id_mesa<>id_mesa_secundaria);

CREATE TABLE serie_comprobante (
    tipo_comprobante ENUM('BOLETA','FACTURA') PRIMARY KEY,
    serie VARCHAR(12) NOT NULL,
    siguiente INT NOT NULL CHECK(siguiente>0)
) ENGINE=InnoDB;

CREATE TABLE categoria (
    id_categoria INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    descripcion TEXT,
    estacion ENUM('COCINA','BARRA') NOT NULL DEFAULT 'COCINA'
) ENGINE=InnoDB;

CREATE TABLE platillo (
    id_platillo INT AUTO_INCREMENT PRIMARY KEY,
    id_categoria INT NOT NULL,
    nombre VARCHAR(150) NOT NULL,
    presentacion VARCHAR(80) NOT NULL DEFAULT '',
    descripcion TEXT,
    precio DECIMAL(10,2) NOT NULL CHECK (precio >= 0.01),
    habilitado BOOLEAN NOT NULL DEFAULT TRUE,
    origen_precio ENUM('CARTA_FOTO','AVANCE','OPERADOR') NOT NULL DEFAULT 'OPERADOR',
    UNIQUE KEY uq_platillo_presentacion (nombre, presentacion),
    CONSTRAINT fk_platillo_categoria FOREIGN KEY (id_categoria) REFERENCES categoria(id_categoria),
    CONSTRAINT ck_platillo_habilitado CHECK (habilitado IN (0, 1))
) ENGINE=InnoDB;

CREATE TABLE insumo (
    id_insumo INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(100) NOT NULL UNIQUE,
    stock DECIMAL(14,3) NOT NULL DEFAULT 0 CHECK (stock >= 0),
    stock_minimo DECIMAL(14,3) NOT NULL DEFAULT 0 CHECK (stock_minimo >= 0),
    unidad_medida VARCHAR(20) NOT NULL
) ENGINE=InnoDB;

CREATE TABLE receta (
    id_receta INT AUTO_INCREMENT PRIMARY KEY,
    id_platillo INT NOT NULL,
    id_insumo INT NOT NULL,
    cantidad_requerida DECIMAL(12,3) NOT NULL CHECK (cantidad_requerida > 0),
    UNIQUE KEY uq_receta_platillo_insumo (id_platillo, id_insumo),
    CONSTRAINT fk_receta_platillo FOREIGN KEY (id_platillo) REFERENCES platillo(id_platillo),
    CONSTRAINT fk_receta_insumo FOREIGN KEY (id_insumo) REFERENCES insumo(id_insumo)
) ENGINE=InnoDB;

-- La campaña conserva los nombres que se ven en el material entregado.
-- Las FK opcionales vinculan referencias que pudieron cotejarse con la carta.
CREATE TABLE maridaje_carta (
    id_maridaje INT AUTO_INCREMENT PRIMARY KEY,
    edicion SMALLINT NOT NULL,
    signo VARCHAR(20) NOT NULL,
    plato_sugerido VARCHAR(150) NOT NULL,
    coctel_sugerido VARCHAR(100) NOT NULL,
    bebida_sugerida VARCHAR(100) NOT NULL,
    id_plato INT,
    id_coctel INT,
    id_bebida INT,
    UNIQUE KEY uq_maridaje_signo (edicion, signo),
    CONSTRAINT fk_maridaje_plato FOREIGN KEY (id_plato) REFERENCES platillo(id_platillo),
    CONSTRAINT fk_maridaje_coctel FOREIGN KEY (id_coctel) REFERENCES platillo(id_platillo),
    CONSTRAINT fk_maridaje_bebida FOREIGN KEY (id_bebida) REFERENCES platillo(id_platillo)
) ENGINE=InnoDB;

CREATE TABLE pedido (
    id_pedido INT AUTO_INCREMENT PRIMARY KEY,
    id_atencion INT NOT NULL,
    id_empleado INT NOT NULL,
    fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    estado ENUM('BORRADOR','CONFIRMADO','DESCARTADO') NOT NULL DEFAULT 'BORRADOR',
    atencion_con_borrador INT GENERATED ALWAYS AS (CASE WHEN estado='BORRADOR' THEN id_atencion END) STORED,
    UNIQUE KEY uq_un_borrador_atencion (atencion_con_borrador),
    KEY ix_pedido_atencion_estado (id_atencion, estado),
    CONSTRAINT fk_pedido_atencion FOREIGN KEY (id_atencion) REFERENCES atencion(id_atencion),
    CONSTRAINT fk_pedido_mozo FOREIGN KEY (id_empleado) REFERENCES empleado(id_empleado)
) ENGINE=InnoDB;

CREATE TABLE detalle_pedido (
    id_detalle INT AUTO_INCREMENT PRIMARY KEY,
    id_pedido INT NOT NULL,
    id_platillo INT NOT NULL,
    cantidad INT NOT NULL CHECK (cantidad > 0),
    precio_unitario DECIMAL(10,2) NOT NULL CHECK (precio_unitario >= 0.01),
    subtotal DECIMAL(18,2) GENERATED ALWAYS AS (cantidad * precio_unitario) STORED,
    observaciones VARCHAR(250),
    estado_item ENUM('PENDIENTE','PREPARANDO','LISTO','ENTREGADO') NOT NULL DEFAULT 'PENDIENTE',
    estacion_cocina ENUM('COCINA','BARRA') NOT NULL,
    fecha_actualizacion DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    CONSTRAINT fk_detalle_pedido FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido),
    CONSTRAINT fk_detalle_platillo FOREIGN KEY (id_platillo) REFERENCES platillo(id_platillo)
) ENGINE=InnoDB;

CREATE TABLE comanda (
    id_comanda INT AUTO_INCREMENT PRIMARY KEY,
    id_pedido INT NOT NULL UNIQUE,
    fecha_envio DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_comanda_pedido FOREIGN KEY (id_pedido) REFERENCES pedido(id_pedido)
) ENGINE=InnoDB;

CREATE TABLE consumo_insumo (
    id_detalle INT NOT NULL,
    id_insumo INT NOT NULL,
    cantidad DECIMAL(18,3) NOT NULL CHECK (cantidad > 0),
    PRIMARY KEY (id_detalle, id_insumo),
    CONSTRAINT fk_consumo_detalle FOREIGN KEY (id_detalle) REFERENCES detalle_pedido(id_detalle),
    CONSTRAINT fk_consumo_insumo FOREIGN KEY (id_insumo) REFERENCES insumo(id_insumo)
) ENGINE=InnoDB;

CREATE TABLE pago (
    id_pago INT AUTO_INCREMENT PRIMARY KEY,
    id_atencion INT NOT NULL UNIQUE,
    id_cajero INT NOT NULL,
    monto DECIMAL(18,2) NOT NULL CHECK (monto > 0),
    tipo_pago ENUM('EFECTIVO','TARJETA','YAPE','PLIN') NOT NULL,
    monto_recibido DECIMAL(18,2),
    referencia_transaccion VARCHAR(100),
    fecha_pago DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY ix_pago_fecha_medio (fecha_pago, tipo_pago),
    CONSTRAINT fk_pago_atencion FOREIGN KEY (id_atencion) REFERENCES atencion(id_atencion),
    CONSTRAINT fk_pago_cajero FOREIGN KEY (id_cajero) REFERENCES empleado(id_empleado),
    CONSTRAINT ck_pago_medio CHECK (
        (tipo_pago='EFECTIVO' AND monto_recibido IS NOT NULL AND monto_recibido>=monto
            AND referencia_transaccion IS NULL)
        OR (tipo_pago<>'EFECTIVO' AND monto_recibido IS NULL
            AND referencia_transaccion IS NOT NULL AND CHAR_LENGTH(TRIM(referencia_transaccion))>0)
    )
) ENGINE=InnoDB;

CREATE TABLE comprobante (
    id_comprobante INT AUTO_INCREMENT PRIMARY KEY,
    id_pago INT NOT NULL UNIQUE,
    tipo_comprobante ENUM('BOLETA','FACTURA') NOT NULL,
    serie VARCHAR(12) NOT NULL CHECK (CHAR_LENGTH(TRIM(serie)) > 0),
    numero INT NOT NULL CHECK (numero > 0),
    fecha_emision DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    subtotal DECIMAL(18,2) NOT NULL CHECK (subtotal >= 0),
    igv DECIMAL(18,2) NOT NULL CHECK (igv >= 0),
    total DECIMAL(18,2) GENERATED ALWAYS AS (subtotal+igv) STORED,
    dni CHAR(8) CHARACTER SET ascii COLLATE ascii_bin,
    ruc CHAR(11) CHARACTER SET ascii COLLATE ascii_bin,
    razon_social VARCHAR(150),
    direccion_fiscal VARCHAR(250),
    UNIQUE KEY uq_comprobante_folio (tipo_comprobante, serie, numero),
    CONSTRAINT fk_comprobante_pago FOREIGN KEY (id_pago) REFERENCES pago(id_pago),
    CONSTRAINT ck_comprobante_titular CHECK (
        (tipo_comprobante='BOLETA' AND (dni IS NULL OR dni REGEXP '^[0-9]{8}$')
            AND ruc IS NULL AND razon_social IS NULL AND direccion_fiscal IS NULL)
        OR (tipo_comprobante='FACTURA' AND dni IS NULL AND ruc IS NOT NULL AND ruc REGEXP '^[0-9]{11}$'
            AND razon_social IS NOT NULL AND CHAR_LENGTH(TRIM(razon_social))>0)
    )
) ENGINE=InnoDB;

CREATE TABLE cancelacion_item (
 id_detalle INT PRIMARY KEY, id_cuenta INT NOT NULL, motivo VARCHAR(250) NOT NULL,
 fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(id_detalle) REFERENCES detalle_pedido(id_detalle),
 FOREIGN KEY(id_cuenta) REFERENCES cuenta_operador(id_cuenta)
) ENGINE=InnoDB;

CREATE TABLE mk_lotes_exposicion (
    codigo VARCHAR(30) PRIMARY KEY,
    creado DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ventas_cerradas INT NOT NULL,
    atenciones_abiertas INT NOT NULL,
    operadores_nuevos INT NOT NULL
) ENGINE=InnoDB;

-- 2. Vistas para las pantallas Swing
CREATE VIEW v_clientes_verificacion AS
SELECT c.id_cliente, c.ruc, CASE WHEN p.tipo_documento='DNI' THEN p.numero_documento END AS dni,
       CONCAT_WS(' ',p.nombre,p.apellido) AS nombre_completo,
       IF(c.activo,'ACTIVO','INACTIVO') AS estado,
       p.nombre,p.apellido,p.tipo_documento,p.numero_documento,p.telefono
FROM cliente c JOIN persona p ON p.id_persona=c.id_cliente;

CREATE VIEW v_mesas AS
SELECT m.id_mesa, m.numero_mesa, m.capacidad, a.id_atencion, a.id_mozo,
       CASE WHEN a.id_atencion IS NOT NULL THEN 'Ocupada'
            WHEN r.id_reserva IS NOT NULL THEN 'Reservada'
            ELSE 'Disponible' END AS estado,
       r.id_reserva
FROM mesa m
LEFT JOIN atencion a ON m.id_mesa IN (a.mesa_activa,a.mesa_secundaria_activa)
LEFT JOIN reserva_mesa r ON r.mesa_reservada=m.id_mesa;

CREATE VIEW v_lista_espera AS
SELECT e.id_espera, e.id_cliente, CONCAT_WS(' ',p.nombre,p.apellido) AS nombre_completo,
       e.cantidad_personas, e.fecha_llegada, e.estado, r.id_reserva, r.id_mesa
FROM lista_espera e JOIN persona p ON p.id_persona=e.id_cliente
LEFT JOIN reserva_mesa r ON r.espera_reservada=e.id_espera;

CREATE VIEW v_reservas_activas AS
SELECT r.id_reserva,r.id_mesa,m.numero_mesa,r.id_cliente,
       CONCAT_WS(' ',p.nombre,p.apellido) AS nombre_completo,
       r.id_espera,r.cantidad_personas,r.fecha_registro
FROM reserva_mesa r JOIN mesa m USING (id_mesa)
JOIN persona p ON p.id_persona=r.id_cliente WHERE r.estado='ACTIVA';

CREATE VIEW v_mesas_atencion AS
SELECT a.id_atencion, CONCAT_WS(' y ',m.numero_mesa,s.numero_mesa) AS mesas,
       s.id_mesa AS id_mesa_secundaria,s.numero_mesa AS numero_secundaria,s.capacidad AS capacidad_secundaria
FROM atencion a JOIN mesa m ON m.id_mesa=a.id_mesa
LEFT JOIN mesa s ON s.id_mesa=a.id_mesa_secundaria;

CREATE VIEW v_atenciones_abiertas AS
SELECT a.id_atencion,a.id_mesa,m.numero_mesa,a.id_cliente,a.id_mozo,a.cantidad_personas,a.fecha_apertura,
       CASE WHEN EXISTS (SELECT 1 FROM pedido p WHERE p.id_atencion=a.id_atencion AND p.estado='CONFIRMADO')
            THEN 'EN_ATENCION' ELSE 'PENDIENTE_DE_PEDIDO' END AS estado_servicio, ma.mesas
FROM atencion a JOIN mesa m USING (id_mesa) JOIN v_mesas_atencion ma USING(id_atencion)
WHERE a.estado='ABIERTA';

CREATE VIEW v_disponibilidad_platillo AS
SELECT p.id_platillo, p.nombre, p.presentacion,
       IF(p.presentacion='',p.nombre,CONCAT(p.nombre,' (',p.presentacion,')')) AS nombre_mostrado,
       p.descripcion,p.precio,p.id_categoria, c.nombre AS categoria,c.estacion,p.habilitado,p.origen_precio,
       CASE WHEN p.habilitado=0 THEN 'DESHABILITADO'
            WHEN COUNT(r.id_receta)=0 THEN 'SIN_RECETA'
            WHEN MIN(FLOOR(i.stock/r.cantidad_requerida))<1 THEN 'SIN_STOCK'
            ELSE 'DISPONIBLE' END AS disponibilidad,
       IF(p.habilitado,COALESCE(MIN(FLOOR(i.stock/r.cantidad_requerida)),0),0) AS porciones_disponibles
FROM platillo p JOIN categoria c USING (id_categoria)
LEFT JOIN receta r ON r.id_platillo=p.id_platillo
LEFT JOIN insumo i ON i.id_insumo=r.id_insumo
GROUP BY p.id_platillo,p.nombre,p.presentacion,p.descripcion,p.precio,p.id_categoria,
         c.nombre,c.estacion,p.habilitado,p.origen_precio;

CREATE VIEW v_kds AS
SELECT c.id_comanda,c.fecha_envio,p.id_pedido,a.id_atencion,a.id_mesa,m.numero_mesa,a.id_mozo,
       d.id_detalle,d.id_platillo,t.nombre,t.presentacion,d.cantidad,d.observaciones,
       d.estado_item,d.estacion_cocina,d.fecha_actualizacion,ma.mesas
FROM comanda c JOIN pedido p USING (id_pedido)
JOIN atencion a USING (id_atencion)
JOIN mesa m ON m.id_mesa=a.id_mesa JOIN v_mesas_atencion ma ON ma.id_atencion=a.id_atencion
JOIN detalle_pedido d ON d.id_pedido=p.id_pedido
JOIN platillo t ON t.id_platillo=d.id_platillo
WHERE a.estado='ABIERTA' AND p.estado='CONFIRMADO' AND NOT EXISTS(SELECT 1 FROM cancelacion_item x WHERE x.id_detalle=d.id_detalle);

CREATE VIEW v_detalle_precuenta AS
SELECT p.id_atencion,p.id_pedido,d.id_detalle,d.id_platillo,t.nombre,t.presentacion,d.cantidad,
       d.precio_unitario,d.subtotal,d.observaciones,d.estado_item
FROM pedido p JOIN detalle_pedido d USING (id_pedido) JOIN platillo t USING (id_platillo)
WHERE p.estado='CONFIRMADO' AND NOT EXISTS(SELECT 1 FROM cancelacion_item x WHERE x.id_detalle=d.id_detalle);

CREATE VIEW v_precuenta AS
SELECT a.id_atencion,a.id_mesa,a.estado,COALESCE(SUM(d.subtotal),0.00) AS total,
       COUNT(d.id_detalle) AS lineas,
       COALESCE(SUM(d.estado_item<>'ENTREGADO'),0) AS lineas_por_entregar,
       EXISTS (SELECT 1 FROM pedido q WHERE q.atencion_con_borrador=a.id_atencion) AS tiene_borrador
FROM atencion a LEFT JOIN v_detalle_precuenta d USING (id_atencion)
GROUP BY a.id_atencion,a.id_mesa,a.estado;

CREATE VIEW v_cobros AS
SELECT p.id_atencion,p.id_pago,p.id_cajero,p.fecha_pago,p.monto,p.tipo_pago,p.monto_recibido,
       CASE WHEN p.tipo_pago='EFECTIVO' THEN p.monto_recibido-p.monto END AS vuelto,
       p.referencia_transaccion,c.id_comprobante,c.tipo_comprobante,c.serie,c.numero,c.fecha_emision,
       c.subtotal,c.igv,c.total,c.dni,c.ruc,c.razon_social,c.direccion_fiscal
FROM pago p JOIN comprobante c USING (id_pago);

CREATE VIEW v_ventas_diarias AS
SELECT DATE(fecha_pago) AS fecha, tipo_pago, COUNT(*) AS atenciones_cobradas,
       SUM(monto) AS total_vendido, ROUND(AVG(monto),2) AS consumo_promedio
FROM pago GROUP BY DATE(fecha_pago),tipo_pago;

CREATE VIEW v_ventas_por_hora AS
SELECT DATE(fecha_pago) AS fecha,HOUR(fecha_pago) AS hora,COUNT(*) AS atenciones_cobradas,
       SUM(monto) AS total_vendido
FROM pago GROUP BY DATE(fecha_pago),HOUR(fecha_pago);

CREATE VIEW v_operadores AS
SELECT c.id_cuenta,c.id_empleado,e.codigo_empleado,CONCAT_WS(' ',p.nombre,p.apellido) AS nombre_completo,
       c.nombre_usuario,c.rol,c.activa,t.nombre_turno,c.requiere_cambio_clave
FROM cuenta_operador c JOIN empleado e USING (id_empleado)
JOIN persona p ON p.id_persona=e.id_empleado JOIN turno t USING (id_turno);

CREATE VIEW v_historial_operador AS
SELECT r.id_registro,r.id_cuenta,o.nombre_usuario,o.nombre_completo,o.rol,r.tipo_operacion,
       r.id_registro_afectado,r.fecha_hora
FROM registro_operacion r JOIN v_operadores o USING (id_cuenta);

CREATE VIEW v_borradores AS
 SELECT p.id_pedido,p.id_atencion,p.id_empleado,d.id_detalle,d.id_platillo,t.nombre,t.presentacion,
 d.cantidad,d.precio_unitario,d.subtotal,d.observaciones FROM pedido p
 LEFT JOIN detalle_pedido d USING(id_pedido) LEFT JOIN platillo t USING(id_platillo)
 WHERE p.estado='BORRADOR';

CREATE VIEW v_personal_sin_cuenta AS
 SELECT e.id_empleado,CONCAT_WS(' ',p.nombre,p.apellido,e.codigo_empleado) AS empleado
 FROM empleado e JOIN persona p ON p.id_persona=e.id_empleado
 LEFT JOIN cuenta_operador c USING(id_empleado) WHERE c.id_cuenta IS NULL;

CREATE VIEW v_cancelaciones AS SELECT c.id_detalle,c.motivo,c.fecha,o.nombre_usuario,
 p.id_atencion,t.nombre FROM cancelacion_item c JOIN v_operadores o USING(id_cuenta)
 JOIN detalle_pedido d USING(id_detalle) JOIN pedido p USING(id_pedido) JOIN platillo t USING(id_platillo);

CREATE VIEW v_orientacion_espera AS
SELECT e.id_espera,
 (SELECT MIN(m.numero_mesa) FROM v_mesas m WHERE m.estado='Disponible' AND m.capacidad+1>=e.cantidad_personas) AS mesa_sugerida,
 CASE WHEN EXISTS(SELECT 1 FROM v_mesas m WHERE m.estado='Disponible' AND m.capacidad+1>=e.cantidad_personas)
        OR EXISTS(SELECT 1 FROM v_mesas m JOIN v_mesas s ON m.id_mesa<s.id_mesa
                  WHERE m.estado='Disponible' AND s.estado='Disponible'
                    AND m.capacidad+s.capacidad+2>=e.cantidad_personas) THEN 0
 ELSE NULL END AS minutos_estimados
FROM lista_espera e WHERE e.estado='ESPERANDO';

CREATE VIEW v_turnos_app AS SELECT id_turno,nombre_turno FROM turno;

CREATE VIEW v_insumos_app AS SELECT id_insumo,nombre,stock,stock_minimo,unidad_medida FROM insumo;

CREATE VIEW v_recetas_app AS SELECT id_platillo,id_insumo,cantidad_requerida FROM receta;

CREATE VIEW v_historial_mesa AS
 SELECT d.id_detalle,m.numero_mesa AS mesa,d.id_atencion,d.id_pedido,p.fecha,d.nombre,d.cantidad,d.estado_item,a.id_mozo,ma.mesas
 FROM v_detalle_precuenta d JOIN pedido p USING(id_pedido)
 JOIN atencion a ON a.id_atencion=d.id_atencion JOIN mesa m ON m.id_mesa=a.id_mesa JOIN v_mesas_atencion ma ON ma.id_atencion=a.id_atencion;

CREATE VIEW v_series_app AS SELECT tipo_comprobante,serie,siguiente FROM serie_comprobante;
CREATE VIEW v_unidades_app AS
SELECT 'g' AS unidad_medida UNION SELECT 'ml' UNION SELECT 'unidad'
UNION SELECT unidad_medida FROM insumo;
CREATE VIEW v_categorias_app AS SELECT id_categoria,nombre FROM categoria;

-- 3. Operaciones y reglas de los puestos
DELIMITER $$

CREATE PROCEDURE sp_requerir_rol(
    IN p_cuenta INT, IN p_rol VARCHAR(20), OUT p_empleado INT
)
SQL SECURITY DEFINER
BEGIN
    SET p_empleado=NULL;
    SELECT id_empleado INTO p_empleado FROM cuenta_operador
    WHERE id_cuenta=p_cuenta AND activa=1 AND requiere_cambio_clave=0 AND rol=p_rol
    FOR SHARE;
    IF p_empleado IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Cuenta sin permiso o con cambio de clave pendiente';
    END IF;
END$$

CREATE PROCEDURE sp_validar_hash(IN p_hash VARCHAR(255))
SQL SECURITY DEFINER
BEGIN
    IF p_hash IS NULL OR CHAR_LENGTH(p_hash)<>60
        OR LEFT(p_hash,4) NOT IN ('$2a$','$2b$','$2y$')
        OR SUBSTRING(p_hash,5) NOT REGEXP '^[0-9]{2}[$][./A-Za-z0-9]{53}$' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Se requiere un hash bcrypt generado por la aplicación';
    END IF;
END$$

CREATE PROCEDURE sp_validar_espera(
    IN p_espera INT, IN p_cliente INT, IN p_personas INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_cliente INT;
    DECLARE v_personas INT;
    DECLARE v_estado VARCHAR(12);
    IF p_espera IS NOT NULL THEN
        SELECT id_cliente,cantidad_personas,estado INTO v_cliente,v_personas,v_estado
        FROM lista_espera WHERE id_espera=p_espera FOR UPDATE;
        IF v_cliente IS NULL OR v_cliente<>p_cliente OR v_personas<>p_personas
            OR v_estado<>'ESPERANDO' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo seleccionado ya no está en espera o sus datos no coinciden';
        END IF;
    END IF;
END$$

CREATE PROCEDURE sp_inicializar_admin(
    IN p_nombre VARCHAR(150), IN p_apellido VARCHAR(100), IN p_codigo VARCHAR(30),
    IN p_turno INT, IN p_usuario VARCHAR(100), IN p_hash VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_empleado INT;
    DECLARE v_cuenta INT;
    DECLARE v_sincronizacion INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash);
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    SELECT id_turno INTO v_sincronizacion FROM turno ORDER BY id_turno LIMIT 1 FOR UPDATE;
    IF v_sincronizacion IS NULL OR EXISTS (SELECT 1 FROM cuenta_operador WHERE rol='ADMINISTRADOR') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ya existe un administrador o faltan los turnos. Verifique el esquema de presentación';
    END IF;
    INSERT INTO persona(nombre,apellido) VALUES(TRIM(p_nombre),NULLIF(TRIM(p_apellido),''));
    SET v_empleado=LAST_INSERT_ID();
    INSERT INTO empleado(id_empleado,codigo_empleado,id_turno) VALUES(v_empleado,TRIM(p_codigo),p_turno);
    INSERT INTO cuenta_operador(id_empleado,nombre_usuario,hash_contrasena,rol)
    VALUES(v_empleado,TRIM(p_usuario),p_hash,'ADMINISTRADOR');
    SET v_cuenta=LAST_INSERT_ID();
    INSERT INTO evento_seguridad(id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(v_cuenta,'ALTA_CUENTA','EXITO');
    COMMIT;
    SELECT v_cuenta AS id_cuenta;
END$$

CREATE PROCEDURE sp_obtener_credencial(IN p_usuario VARCHAR(100))
SQL SECURITY DEFINER
SELECT id_cuenta,id_empleado,nombre_usuario,hash_contrasena,rol,activa,requiere_cambio_clave
FROM cuenta_operador WHERE nombre_usuario=TRIM(p_usuario)$$

CREATE PROCEDURE sp_registrar_evento_acceso(
    IN p_cuenta INT, IN p_tipo VARCHAR(25), IN p_resultado VARCHAR(10), IN p_usuario VARCHAR(100)
)
SQL SECURITY DEFINER
BEGIN
    IF COALESCE(p_tipo,'') NOT IN ('LOGIN','ACCESO_RESTRINGIDO')
        OR COALESCE(p_resultado,'') NOT IN ('EXITO','RECHAZO','ERROR') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Evento de acceso no válido';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,tipo_evento,resultado,usuario_intento)
    VALUES(p_cuenta,p_tipo,p_resultado,IF(p_usuario REGEXP '^[A-Za-z0-9._-]{3,100}$',p_usuario,NULL));
END$$

CREATE PROCEDURE sp_cambiar_clave(
    IN p_cuenta INT, IN p_hash_verificado VARCHAR(255), IN p_hash_nuevo VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash_nuevo);
    START TRANSACTION;
    -- El servicio verifica la contraseña actual y envía el hash que leyó.
    UPDATE cuenta_operador SET hash_contrasena=p_hash_nuevo,requiere_cambio_clave=0
    WHERE id_cuenta=p_cuenta AND activa=1 AND hash_contrasena=CAST(p_hash_verificado AS BINARY)
        AND hash_contrasena<>CAST(p_hash_nuevo AS BINARY);
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Cuenta inactiva, credencial modificada o cambio de clave inválido';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,p_cuenta,'CAMBIAR_CLAVE','EXITO');
    COMMIT;
END$$

CREATE PROCEDURE sp_registrar_empleado(
    IN p_cuenta INT, IN p_nombre VARCHAR(150), IN p_apellido VARCHAR(100),
    IN p_dni VARCHAR(20), IN p_codigo VARCHAR(30), IN p_turno INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_codigo),'')='' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique el código del empleado';
    END IF;
    SET p_dni=NULLIF(TRIM(p_dni),'');
    IF p_dni IS NOT NULL THEN
        SELECT id_persona INTO v_id FROM persona
        WHERE tipo_documento='DNI' AND numero_documento=p_dni FOR UPDATE;
    END IF;
    IF v_id IS NULL THEN
        INSERT INTO persona(nombre,apellido,tipo_documento,numero_documento)
        VALUES(TRIM(p_nombre),NULLIF(TRIM(p_apellido),''),IF(p_dni IS NULL,NULL,'DNI'),p_dni);
        SET v_id=LAST_INSERT_ID();
    END IF;
    INSERT INTO empleado(id_empleado,codigo_empleado,id_turno) VALUES(v_id,TRIM(p_codigo),p_turno);
    COMMIT;
    SELECT v_id AS id_empleado;
END$$

CREATE PROCEDURE sp_crear_cuenta(
    IN p_cuenta INT, IN p_empleado INT, IN p_usuario VARCHAR(100),
    IN p_rol VARCHAR(20), IN p_hash VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash);
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(p_rol,'') NOT IN ('RECEPCIONISTA','MOZO','COCINA','CAJERO','ADMINISTRADOR') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rol de operador no válido';
    END IF;
    INSERT INTO cuenta_operador(id_empleado,nombre_usuario,hash_contrasena,rol)
    VALUES(p_empleado,TRIM(p_usuario),p_hash,p_rol);
    SET v_id=LAST_INSERT_ID();
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,v_id,'ALTA_CUENTA','EXITO');
    COMMIT;
    SELECT v_id AS id_cuenta;
END$$

CREATE PROCEDURE sp_restablecer_clave(
    IN p_cuenta INT, IN p_objetivo INT, IN p_hash_temporal VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash_temporal);
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    UPDATE cuenta_operador SET hash_contrasena=p_hash_temporal,requiere_cambio_clave=1
    WHERE id_cuenta=p_objetivo AND activa=1 AND hash_contrasena<>CAST(p_hash_temporal AS BINARY);
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La cuenta no está activa o debe indicar una credencial nueva';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,p_objetivo,'RESTABLECER_CLAVE','EXITO');
    COMMIT;
END$$

CREATE PROCEDURE sp_desactivar_cuenta(IN p_cuenta INT, IN p_objetivo INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF p_cuenta=p_objetivo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Solicite a otro administrador que desactive su cuenta';
    END IF;
    UPDATE cuenta_operador SET activa=0 WHERE id_cuenta=p_objetivo AND activa=1;
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Cuenta sin cambio de estado';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,p_objetivo,'BAJA_CUENTA','EXITO');
    COMMIT;
END$$

CREATE PROCEDURE sp_validar_documento_entrada(IN documento TEXT, IN clase VARCHAR(3), IN requerido BOOLEAN)
SQL SECURITY DEFINER
validacion: BEGIN
    IF documento IS NULL OR OCTET_LENGTH(documento)=0 THEN
        IF NOT requerido THEN LEAVE validacion; END IF;
    END IF;
    IF clase='DNI' AND (COALESCE(CHAR_LENGTH(documento),0)<>8 OR REGEXP_LIKE(documento,'[^0-9]','c')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El DNI debe tener 8 dígitos';
    ELSEIF clase='RUC' AND (COALESCE(CHAR_LENGTH(documento),0)<>11 OR REGEXP_LIKE(documento,'[^0-9]','c')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El RUC debe tener 11 dígitos';
    END IF;
    IF REPLACE(documento,LEFT(documento,1),'')='' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El documento no puede estar compuesto por un solo dígito repetido';
    END IF;
END$$

CREATE PROCEDURE sp_validar_nombres_entrada(IN nombres TEXT, IN apellidos TEXT)
SQL SECURITY DEFINER
BEGIN
    IF nombres IS NULL OR NOT REGEXP_LIKE(nombres,'[[:alpha:]]','c') OR CHAR_LENGTH(nombres)>150
        OR REGEXP_LIKE(nombres,'[^[:alpha:][:M:] ''’-]','c') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Revise los nombres. Use letras, espacios, guiones o apóstrofos';
    END IF;
    IF apellidos IS NOT NULL AND CHAR_LENGTH(TRIM(apellidos))>0 AND (CHAR_LENGTH(apellidos)>100
        OR NOT REGEXP_LIKE(apellidos,'[[:alpha:]]','c')
        OR REGEXP_LIKE(apellidos,'[^[:alpha:][:M:] ''’-]','c')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Revise los apellidos. Use letras, espacios, guiones o apóstrofos';
    END IF;
END$$

CREATE PROCEDURE sp_validar_telefono_entrada(IN telefono TEXT)
SQL SECURITY DEFINER
validacion: BEGIN
    IF telefono IS NULL OR OCTET_LENGTH(telefono)=0 THEN LEAVE validacion; END IF;
    IF REGEXP_LIKE(telefono,'[^0-9]','c') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El teléfono debe tener 9 dígitos';
    END IF;
    IF LEFT(telefono,1)<>'9' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El teléfono debe empezar con 9';
    END IF;
    IF CHAR_LENGTH(telefono)<>9 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El teléfono debe tener 9 dígitos';
    END IF;
    IF telefono='999999999' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El teléfono no puede estar compuesto por un solo dígito repetido';
    END IF;
END$$

CREATE PROCEDURE sp_registrar_cliente(
    IN p_cuenta INT, IN p_nombre VARCHAR(150), IN p_apellido VARCHAR(100),
    IN p_dni VARCHAR(20), IN p_ruc VARCHAR(20), IN p_telefono VARCHAR(20)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_cliente INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    CALL sp_validar_nombres_entrada(p_nombre,p_apellido);
    CALL sp_validar_documento_entrada(p_dni,'DNI',FALSE);
    SET p_dni=NULLIF(p_dni,'');
    CALL sp_validar_documento_entrada(p_ruc,'RUC',FALSE);
    CALL sp_validar_telefono_entrada(p_telefono);
    SET p_ruc=NULLIF(p_ruc,'');
    IF p_ruc IS NOT NULL AND (p_ruc NOT REGEXP '^10[0-9]{9}$'
        OR COALESCE(p_dni,'')<>SUBSTRING(p_ruc,3,8)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique el RUC personal asociado al DNI del cliente';
    END IF;
    IF p_dni IS NOT NULL THEN
        SELECT id_persona INTO v_cliente FROM persona
        WHERE tipo_documento='DNI' AND numero_documento=p_dni FOR UPDATE;
    END IF;
    IF v_cliente IS NULL THEN
        INSERT INTO persona(nombre,apellido,tipo_documento,numero_documento,telefono)
        VALUES(TRIM(p_nombre),NULLIF(TRIM(p_apellido),''),IF(p_dni IS NULL,NULL,'DNI'),
               p_dni,NULLIF(TRIM(p_telefono),''));
        SET v_cliente=LAST_INSERT_ID();
    END IF;
    IF EXISTS (SELECT 1 FROM cliente WHERE id_cliente=v_cliente) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El cliente ya existe. Búsquelo por documento';
    END IF;
    INSERT INTO cliente(id_cliente,ruc) VALUES(v_cliente,p_ruc);
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'REGISTRAR_CLIENTE',v_cliente);
    COMMIT;
    SELECT v_cliente AS id_cliente;
END$$

CREATE PROCEDURE sp_registrar_espera(IN p_cuenta INT, IN p_cliente INT, IN p_personas INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    IF p_personas IS NULL OR p_personas<1 OR NOT EXISTS (
        SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un cliente activo y la cantidad de personas';
    END IF;
    IF EXISTS (SELECT 1 FROM lista_espera WHERE cliente_en_espera=p_cliente) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo ya está en la lista de espera';
    END IF;
    INSERT INTO lista_espera(id_cliente,id_recepcionista,cantidad_personas)
    VALUES(p_cliente,v_recepcion,p_personas);
    SET v_id=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'REGISTRAR_ESPERA',v_id);
    COMMIT;
    SELECT v_id AS id_espera;
END$$

CREATE PROCEDURE sp_cancelar_espera(IN p_cuenta INT, IN p_espera INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_estado VARCHAR(12);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT estado INTO v_estado FROM lista_espera WHERE id_espera=p_espera FOR UPDATE;
    IF COALESCE(v_estado,'')<>'ESPERANDO' OR EXISTS (
        SELECT 1 FROM reserva_mesa WHERE espera_reservada=p_espera
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Grupo fuera de espera o con una reserva activa. Libere la reserva primero';
    END IF;
    UPDATE lista_espera SET estado='CANCELADA' WHERE id_espera=p_espera;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CANCELAR_ESPERA',p_espera);
    COMMIT;
END$$

CREATE PROCEDURE sp_reservar_mesa(
    IN p_cuenta INT, IN p_mesa INT, IN p_cliente INT, IN p_personas INT, IN p_espera INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_capacidad INT;
    DECLARE v_reserva INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT capacidad INTO v_capacidad FROM mesa WHERE id_mesa=p_mesa FOR UPDATE;
    IF v_capacidad IS NULL OR p_personas IS NULL OR p_personas NOT BETWEEN 1 AND v_capacidad+1
        OR EXISTS (SELECT 1 FROM atencion WHERE p_mesa IN(mesa_activa,mesa_secundaria_activa))
        OR EXISTS (SELECT 1 FROM reserva_mesa WHERE mesa_reservada=p_mesa) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Mesa no disponible o no apta para el tamaño del grupo';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El cliente no está activo';
    END IF;
    CALL sp_validar_espera(p_espera,p_cliente,p_personas);
    IF EXISTS (SELECT 1 FROM reserva_mesa WHERE espera_reservada=p_espera) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo ya tiene una reserva activa';
    END IF;
    INSERT INTO reserva_mesa(id_mesa,id_cliente,id_recepcionista,id_espera,cantidad_personas)
    VALUES(p_mesa,p_cliente,v_recepcion,p_espera,p_personas);
    SET v_reserva=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'RESERVAR',v_reserva);
    COMMIT;
    SELECT v_reserva AS id_reserva;
END$$

CREATE PROCEDURE sp_cancelar_reserva(IN p_cuenta INT, IN p_reserva INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_mesa INT;
    DECLARE v_bloqueo INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT id_mesa INTO v_mesa FROM reserva_mesa WHERE id_reserva=p_reserva;
    SELECT id_mesa INTO v_bloqueo FROM mesa WHERE id_mesa=v_mesa FOR UPDATE;
    UPDATE reserva_mesa SET estado='CANCELADA',fecha_cierre=CURRENT_TIMESTAMP
    WHERE id_reserva=p_reserva AND estado='ACTIVA';
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La reserva no está activa';
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CANCELAR_RESERVA',p_reserva);
    COMMIT;
END$$

CREATE PROCEDURE sp_asignar_mesas(
    IN p_cuenta INT, IN p_mesa INT, IN p_segunda INT, IN p_cliente INT, IN p_mozo INT, IN p_personas INT, IN p_espera INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_mozo INT;
    DECLARE v_capacidad INT;
    DECLARE v_primera_capacidad INT;
    DECLARE v_segunda_capacidad INT;
    DECLARE v_capacidad_menor INT;
    DECLARE v_capacidad_mayor INT;
    DECLARE v_atencion INT;
    DECLARE v_reserva INT;
    DECLARE v_cliente_reserva INT;
    DECLARE v_personas_reserva INT;
    DECLARE v_espera_reserva INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT id_empleado INTO v_mozo FROM cuenta_operador
    WHERE id_empleado=p_mozo AND activa=1 AND rol='MOZO' FOR SHARE;
    IF v_mozo IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un mozo con cuenta activa';
    END IF;
    IF p_mesa IS NULL OR p_mesa=p_segunda THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Elija una o dos mesas distintas';
    END IF;
    -- La reserva y la asignación bloquean filas de mesa. Para parejas, el orden siempre es ascendente.
    SELECT capacidad INTO v_capacidad_menor FROM mesa
    WHERE id_mesa=IF(p_segunda IS NULL,p_mesa,LEAST(p_mesa,p_segunda)) FOR UPDATE;
    IF p_segunda IS NOT NULL THEN
        SELECT capacidad INTO v_capacidad_mayor FROM mesa
        WHERE id_mesa=GREATEST(p_mesa,p_segunda) FOR UPDATE;
    END IF;
    SET v_primera_capacidad=IF(p_segunda IS NULL OR p_mesa<p_segunda,v_capacidad_menor,v_capacidad_mayor);
    SET v_segunda_capacidad=IF(p_segunda IS NULL,0,IF(p_mesa<p_segunda,v_capacidad_mayor,v_capacidad_menor));
    IF v_primera_capacidad IS NULL OR v_segunda_capacidad IS NULL OR EXISTS (
        SELECT 1 FROM atencion WHERE estado='ABIERTA' AND
         (mesa_activa IN (p_mesa,p_segunda) OR mesa_secundaria_activa IN (p_mesa,p_segunda))
    ) OR EXISTS (SELECT 1 FROM reserva_mesa WHERE mesa_reservada=p_segunda) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Una mesa ya no está disponible. Elija otra';
    END IF;
    SET v_capacidad=v_primera_capacidad+1+IF(p_segunda IS NULL,0,v_segunda_capacidad+1);
    IF p_personas IS NULL OR p_personas NOT BETWEEN 1 AND v_capacidad THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La combinación seleccionada tiene capacidad insuficiente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El cliente no está activo';
    END IF;
    SELECT id_reserva,id_cliente,cantidad_personas,id_espera
    INTO v_reserva,v_cliente_reserva,v_personas_reserva,v_espera_reserva
    FROM reserva_mesa WHERE mesa_reservada=p_mesa FOR UPDATE;
    IF v_reserva IS NOT NULL AND (p_segunda IS NOT NULL OR v_cliente_reserva<>p_cliente OR v_personas_reserva<>p_personas
        OR NOT (v_espera_reserva <=> p_espera)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La mesa está reservada para otro grupo';
    END IF;
    CALL sp_validar_espera(p_espera,p_cliente,p_personas);
    IF EXISTS (SELECT 1 FROM reserva_mesa
               WHERE espera_reservada=p_espera AND id_mesa<>p_mesa) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo tiene una reserva en otra mesa';
    END IF;
    IF p_espera IS NOT NULL THEN
        UPDATE lista_espera SET estado='ATENDIDA' WHERE id_espera=p_espera;
    END IF;
    IF v_reserva IS NOT NULL THEN
        UPDATE reserva_mesa SET estado='ATENDIDA',fecha_cierre=CURRENT_TIMESTAMP WHERE id_reserva=v_reserva;
    END IF;
    INSERT INTO atencion(id_cliente,id_mesa,id_mesa_secundaria,id_recepcionista,id_mozo,id_espera,id_reserva,cantidad_personas)
    VALUES(p_cliente,p_mesa,p_segunda,v_recepcion,v_mozo,p_espera,v_reserva,p_personas);
    SET v_atencion=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'ASIGNAR',v_atencion);
    COMMIT;
    SELECT v_atencion AS id_atencion;
END$$

CREATE PROCEDURE sp_asignar_mesa(
    IN p_cuenta INT, IN p_mesa INT, IN p_cliente INT, IN p_mozo INT, IN p_personas INT, IN p_espera INT
)
SQL SECURITY DEFINER
BEGIN
    CALL sp_asignar_mesas(p_cuenta,p_mesa,NULL,p_cliente,p_mozo,p_personas,p_espera);
END$$

CREATE PROCEDURE sp_cerrar_sin_consumo(IN p_cuenta INT, IN p_atencion INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_estado VARCHAR(12);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT estado INTO v_estado FROM atencion WHERE id_atencion=p_atencion FOR UPDATE;
    IF COALESCE(v_estado,'')<>'ABIERTA' OR EXISTS (
        SELECT 1 FROM pedido p WHERE p.id_atencion=p_atencion AND (p.estado='BORRADOR' OR (p.estado='CONFIRMADO' AND EXISTS (SELECT 1 FROM detalle_pedido d WHERE d.id_pedido=p.id_pedido AND NOT EXISTS (SELECT 1 FROM cancelacion_item x WHERE x.id_detalle=d.id_detalle))))
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Solo se cierra sin cobro una atención abierta sin pedidos activos';
    END IF;
    UPDATE atencion SET estado='CERRADA',fecha_cierre=CURRENT_TIMESTAMP WHERE id_atencion=p_atencion;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CERRAR_SIN_CONSUMO',p_atencion);
    COMMIT;
END$$

CREATE PROCEDURE sp_abrir_pedido(IN p_cuenta INT, IN p_atencion INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=p_atencion AND estado='ABIERTA' FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Atención cerrada o mozo sin asignación';
    END IF;
    SELECT id_pedido INTO v_id FROM pedido WHERE atencion_con_borrador=p_atencion;
    IF v_id IS NULL THEN
        INSERT INTO pedido(id_atencion,id_empleado) VALUES(p_atencion,v_mozo);
        SET v_id=LAST_INSERT_ID();
    END IF;
    COMMIT;
    SELECT v_id AS id_pedido;
END$$

CREATE PROCEDURE sp_editar_detalle(
    IN p_cuenta INT, IN p_pedido INT, IN p_detalle INT, IN p_platillo INT,
    IN p_cantidad INT, IN p_observaciones VARCHAR(250)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_atencion INT;
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_estado VARCHAR(15);
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_estacion VARCHAR(10);
    DECLARE v_disponibilidad VARCHAR(20);
    DECLARE v_porciones DECIMAL(18,0);
    DECLARE v_nombre VARCHAR(240);
    DECLARE v_mensaje VARCHAR(128);
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_atencion INTO v_atencion FROM pedido WHERE id_pedido=p_pedido;
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=v_atencion AND estado='ABIERTA' FOR UPDATE;
    SELECT estado INTO v_estado FROM pedido WHERE id_pedido=p_pedido FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo OR COALESCE(v_estado,'')<>'BORRADOR'
        OR p_cantidad IS NULL OR p_cantidad<0 OR (p_cantidad=0 AND p_detalle IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido no se puede editar o la cantidad es inválida';
    END IF;
    IF p_detalle IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM detalle_pedido WHERE id_detalle=p_detalle AND id_pedido=p_pedido
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El detalle no pertenece al pedido';
    END IF;
    IF p_cantidad=0 THEN
        DELETE FROM detalle_pedido WHERE id_detalle=p_detalle AND id_pedido=p_pedido;
    ELSE
        SELECT precio,estacion,disponibilidad,porciones_disponibles,nombre_mostrado
        INTO v_precio,v_estacion,v_disponibilidad,v_porciones,v_nombre
        FROM v_disponibilidad_platillo WHERE id_platillo=p_platillo;
        IF v_nombre IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Producto no registrado';
        END IF;
        IF v_disponibilidad<>'DISPONIBLE' OR v_porciones<p_cantidad THEN
            SET v_mensaje=LEFT(CONCAT(
                CASE v_disponibilidad
                    WHEN 'DESHABILITADO' THEN 'Producto deshabilitado: '
                    WHEN 'SIN_RECETA' THEN 'Producto sin receta: '
                    ELSE 'Stock insuficiente para: ' END,v_nombre),128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
        END IF;
        IF p_detalle IS NULL THEN
            INSERT INTO detalle_pedido(id_pedido,id_platillo,cantidad,precio_unitario,observaciones,estacion_cocina)
            VALUES(p_pedido,p_platillo,p_cantidad,v_precio,NULLIF(TRIM(p_observaciones),''),v_estacion);
            SET v_id=LAST_INSERT_ID();
        ELSE
            UPDATE detalle_pedido
            SET precio_unitario=IF(id_platillo=p_platillo,precio_unitario,v_precio),
                id_platillo=p_platillo,cantidad=p_cantidad,
                observaciones=NULLIF(TRIM(p_observaciones),''),estacion_cocina=v_estacion
            WHERE id_detalle=p_detalle AND id_pedido=p_pedido;
            SET v_id=p_detalle;
        END IF;
    END IF;
    COMMIT;
    SELECT v_id AS id_detalle;
END$$

CREATE PROCEDURE sp_descartar_borrador(IN p_cuenta INT, IN p_pedido INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_atencion INT;
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_atencion INTO v_atencion FROM pedido WHERE id_pedido=p_pedido;
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=v_atencion AND estado='ABIERTA' FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Atención cerrada o mozo sin asignación';
    END IF;
    UPDATE pedido SET estado='DESCARTADO' WHERE id_pedido=p_pedido AND estado='BORRADOR';
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido no está en borrador';
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'DESCARTAR',p_pedido);
    COMMIT;
END$$

CREATE PROCEDURE sp_confirmar_pedido(IN p_cuenta INT, IN p_pedido INT)
SQL SECURITY DEFINER
confirmacion: BEGIN
    DECLARE v_atencion INT;
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_atencion_estado VARCHAR(12);
    DECLARE v_pedido_estado VARCHAR(15);
    DECLARE v_comanda INT;
    DECLARE v_mensaje VARCHAR(128);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_atencion INTO v_atencion FROM pedido WHERE id_pedido=p_pedido;
    SELECT id_mozo,estado INTO v_asignado,v_atencion_estado
    FROM atencion WHERE id_atencion=v_atencion FOR UPDATE;
    SELECT estado INTO v_pedido_estado FROM pedido WHERE id_pedido=p_pedido FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido no pertenece a una atención del mozo';
    END IF;
    IF v_pedido_estado='CONFIRMADO' THEN
        SELECT id_comanda INTO v_comanda FROM comanda WHERE id_pedido=p_pedido;
        COMMIT;
        SELECT v_comanda AS id_comanda;
        LEAVE confirmacion;
    END IF;
    IF v_atencion_estado<>'ABIERTA' OR COALESCE(v_pedido_estado,'')<>'BORRADOR'
        OR NOT EXISTS (SELECT 1 FROM detalle_pedido WHERE id_pedido=p_pedido) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido debe ser un borrador con platos y una atención abierta';
    END IF;

    -- Los cambios de receta y habilitación toman bloqueo exclusivo en el
    -- platillo. Bloquear en orden mantiene una sola versión para el consumo.
    BEGIN
        DECLARE v_fin BOOLEAN DEFAULT FALSE;
        DECLARE v_platillo INT;
        DECLARE v_nombre VARCHAR(150);
        DECLARE v_habilitado BOOLEAN;
        DECLARE cur_platillos CURSOR FOR
            SELECT DISTINCT id_platillo FROM detalle_pedido WHERE id_pedido=p_pedido ORDER BY id_platillo;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin=TRUE;
        OPEN cur_platillos;
        escanear_platillos: LOOP
            FETCH cur_platillos INTO v_platillo;
            IF v_fin THEN LEAVE escanear_platillos; END IF;
            SELECT nombre,habilitado INTO v_nombre,v_habilitado
            FROM platillo WHERE id_platillo=v_platillo FOR SHARE;
            IF v_habilitado=0 OR NOT EXISTS (SELECT 1 FROM receta WHERE id_platillo=v_platillo) THEN
                SET v_mensaje=LEFT(CONCAT(IF(v_habilitado=0,'Producto deshabilitado: ','Producto sin receta: '),
                                          v_nombre),128);
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
            END IF;
        END LOOP;
        CLOSE cur_platillos;
    END;

    -- El orden de bloqueo por insumo es común para todos los mozos.
    -- Se adquiere el bloqueo exclusivo antes de insertar el consumo y su FK.
    -- La suma cubre también los platos que comparten un ingrediente.
    BEGIN
        DECLARE v_fin BOOLEAN DEFAULT FALSE;
        DECLARE v_insumo INT;
        DECLARE v_requerido DECIMAL(24,3);
        DECLARE v_stock DECIMAL(14,3);
        DECLARE v_plato VARCHAR(150);
        DECLARE cur_insumos CURSOR FOR
            SELECT r.id_insumo,SUM(d.cantidad*r.cantidad_requerida)
            FROM detalle_pedido d JOIN receta r USING (id_platillo)
            WHERE d.id_pedido=p_pedido GROUP BY r.id_insumo ORDER BY r.id_insumo;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin=TRUE;
        OPEN cur_insumos;
        verificar_insumos: LOOP
            FETCH cur_insumos INTO v_insumo,v_requerido;
            IF v_fin THEN LEAVE verificar_insumos; END IF;
            SELECT stock INTO v_stock FROM insumo WHERE id_insumo=v_insumo FOR UPDATE;
            IF v_stock<v_requerido THEN
                SELECT MIN(t.nombre) INTO v_plato FROM detalle_pedido d
                JOIN platillo t ON t.id_platillo=d.id_platillo
                JOIN receta r ON r.id_platillo=d.id_platillo
                WHERE d.id_pedido=p_pedido AND r.id_insumo=v_insumo;
                SET v_mensaje=LEFT(CONCAT('Stock insuficiente para: ',v_plato),128);
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
            END IF;
            UPDATE insumo SET stock=stock-v_requerido WHERE id_insumo=v_insumo;
        END LOOP;
        CLOSE cur_insumos;
    END;

    INSERT INTO consumo_insumo(id_detalle,id_insumo,cantidad)
    SELECT d.id_detalle,r.id_insumo,d.cantidad*r.cantidad_requerida
    FROM detalle_pedido d JOIN receta r USING (id_platillo) WHERE d.id_pedido=p_pedido;

    UPDATE pedido SET estado='CONFIRMADO' WHERE id_pedido=p_pedido;
    INSERT INTO comanda(id_pedido) VALUES(p_pedido);
    SET v_comanda=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CONFIRMAR',p_pedido);
    COMMIT;
    SELECT v_comanda AS id_comanda;
END$$

CREATE PROCEDURE sp_actualizar_item(IN p_cuenta INT, IN p_detalle INT, IN p_estado VARCHAR(15))
SQL SECURITY DEFINER
BEGIN
    DECLARE v_atencion INT;
    DECLARE v_asignado INT;
    DECLARE v_empleado INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF p_estado IS NULL OR p_estado NOT IN ('PREPARANDO','LISTO','ENTREGADO') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Estado de plato no válido';
    END IF;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    IF p_estado='ENTREGADO' THEN
        CALL sp_requerir_rol(p_cuenta,'MOZO',v_empleado);
    ELSE
        CALL sp_requerir_rol(p_cuenta,'COCINA',v_empleado);
    END IF;
    SELECT p.id_atencion INTO v_atencion FROM detalle_pedido d JOIN pedido p USING (id_pedido)
    WHERE d.id_detalle=p_detalle;
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=v_atencion AND estado='ABIERTA' FOR UPDATE;
    IF v_asignado IS NULL OR (p_estado='ENTREGADO' AND v_asignado<>v_empleado) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La atención no está disponible para este operador';
    END IF;
    UPDATE detalle_pedido d JOIN pedido p ON p.id_pedido=d.id_pedido
    SET d.estado_item=p_estado
    WHERE NOT EXISTS(SELECT 1 FROM cancelacion_item x WHERE x.id_detalle=p_detalle) AND d.id_detalle=p_detalle AND p.estado='CONFIRMADO' AND (
        (d.estado_item='PENDIENTE' AND p_estado='PREPARANDO')
        OR (d.estado_item='PREPARANDO' AND p_estado='LISTO')
        OR (d.estado_item='LISTO' AND p_estado='ENTREGADO')
    );
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El plato no permite esa transición';
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,CASE p_estado WHEN 'PREPARANDO' THEN 'PREPARAR'
        WHEN 'LISTO' THEN 'MARCAR_LISTO' ELSE 'ENTREGAR' END,p_detalle);
    COMMIT;
END$$

CREATE PROCEDURE sp_cobrar_atencion(
    IN p_cuenta INT, IN p_atencion INT, IN p_monto DECIMAL(18,2),
    IN p_medio VARCHAR(10), IN p_recibido VARCHAR(100), IN p_referencia VARCHAR(100),
    IN p_tipo VARCHAR(10), IN p_serie VARCHAR(12), IN p_numero INT, IN p_igv DECIMAL(18,2),
    IN p_dni VARCHAR(20), IN p_ruc VARCHAR(20), IN p_razon VARCHAR(150), IN p_direccion VARCHAR(250)
)
SQL SECURITY DEFINER
cobro: BEGIN
    DECLARE v_cajero INT;
    DECLARE v_recibido DECIMAL(18,2);
    DECLARE v_estado VARCHAR(12);
    DECLARE v_total DECIMAL(18,2);
    DECLARE v_pendientes INT;
    DECLARE v_borrador BOOLEAN;
    DECLARE v_pago INT;
    DECLARE v_comprobante INT;
    DECLARE v_serie VARCHAR(12);
    DECLARE v_numero INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'CAJERO',v_cajero);
    SELECT estado INTO v_estado FROM atencion WHERE id_atencion=p_atencion FOR UPDATE;
    IF EXISTS (SELECT 1 FROM pago WHERE id_atencion=p_atencion) THEN
        COMMIT;
        SELECT id_pago,id_comprobante,vuelto,tipo_comprobante,serie,numero,1 AS recuperado
        FROM v_cobros WHERE id_atencion=p_atencion;
        LEAVE cobro;
    END IF;
    IF COALESCE(v_estado,'')<>'ABIERTA' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La atención no está abierta';
    END IF;
    SELECT total,lineas_por_entregar,tiene_borrador INTO v_total,v_pendientes,v_borrador
    FROM v_precuenta WHERE id_atencion=p_atencion;
    IF v_borrador AND v_pendientes>0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Hay un borrador y platos pendientes de entrega';
    ELSEIF v_borrador THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El mozo debe confirmar o descartar el borrador';
    ELSEIF v_pendientes>0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El mozo debe registrar los platos pendientes de entrega';
    END IF;
    IF COALESCE(p_medio,'') NOT IN ('EFECTIVO','TARJETA','YAPE','PLIN')
        OR p_monto IS NULL OR p_monto<>v_total OR v_total<=0
        OR p_igv IS NULL OR p_igv<0 OR p_igv>v_total THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Importe, IGV o medio de pago no válido';
    END IF;
    SET p_referencia=NULLIF(TRIM(p_referencia),'');
    IF p_medio='EFECTIVO' THEN
        IF p_recibido IS NULL OR NOT REGEXP_LIKE(p_recibido,'^([0-9]+([.,][0-9]{1,2})?|[.,][0-9]{1,2})$','c')
            OR REGEXP_LIKE(p_recibido,'[^0-9.,]','c') THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese un importe sin signo y con hasta dos decimales';
        END IF;
        IF CHAR_LENGTH(SUBSTRING_INDEX(REPLACE(p_recibido,',','.'),'.',1))>16 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El efectivo recibido no puede superar S/ 1 500,00';
        END IF;
        SET v_recibido=CAST(REPLACE(p_recibido,',','.') AS DECIMAL(18,2));
        IF v_recibido>1500.00 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El efectivo recibido no puede superar S/ 1 500,00';
        END IF;
        IF v_recibido<v_total THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El efectivo recibido es insuficiente';
        END IF;
    ELSEIF p_referencia IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Registre la referencia del pago verificado';
    END IF;

    SET p_razon=NULLIF(TRIM(p_razon),'');
    IF p_tipo='BOLETA' THEN
        CALL sp_validar_documento_entrada(p_dni,'DNI',FALSE);
        SET p_dni=NULLIF(p_dni,'');
    ELSEIF p_tipo='FACTURA' THEN
        CALL sp_validar_documento_entrada(p_ruc,'RUC',TRUE);
        IF p_razon IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese la razón social';
        END IF;
    ELSE
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un tipo de comprobante';
    END IF;
    SELECT serie,siguiente INTO v_serie,v_numero FROM serie_comprobante
    WHERE tipo_comprobante=p_tipo FOR UPDATE;
    IF v_serie IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Configure la serie del comprobante';
    END IF;
    UPDATE serie_comprobante SET siguiente=v_numero+1 WHERE tipo_comprobante=p_tipo;
    INSERT INTO pago(id_atencion,id_cajero,monto,tipo_pago,monto_recibido,referencia_transaccion)
    VALUES(p_atencion,v_cajero,v_total,p_medio,v_recibido,
           IF(p_medio='EFECTIVO',NULL,p_referencia));
    SET v_pago=LAST_INSERT_ID();
    INSERT INTO comprobante(id_pago,tipo_comprobante,serie,numero,subtotal,igv,dni,ruc,razon_social,direccion_fiscal)
    VALUES(v_pago,p_tipo,v_serie,v_numero,v_total-p_igv,p_igv,IF(p_tipo='BOLETA',p_dni,NULL),
           IF(p_tipo='FACTURA',p_ruc,NULL),IF(p_tipo='FACTURA',p_razon,NULL),
           IF(p_tipo='FACTURA',NULLIF(TRIM(p_direccion),''),NULL));
    SET v_comprobante=LAST_INSERT_ID();
    UPDATE atencion SET estado='CERRADA',fecha_cierre=CURRENT_TIMESTAMP WHERE id_atencion=p_atencion;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'COBRAR',v_pago);
    COMMIT;
    SELECT v_pago AS id_pago,v_comprobante AS id_comprobante,
           v_recibido-v_total AS vuelto,
           p_tipo AS tipo_comprobante,v_serie AS serie,v_numero AS numero,0 AS recuperado;
END$$

CREATE PROCEDURE sp_guardar_insumo(
    IN p_cuenta INT, IN p_nombre VARCHAR(100), IN p_unidad VARCHAR(20),
    IN p_stock DECIMAL(14,3), IN p_minimo DECIMAL(14,3)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_insumo INT;
    DECLARE v_unidad VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_nombre),'')='' OR COALESCE(TRIM(p_unidad),'')=''
        OR p_stock IS NULL OR p_stock<0 OR p_minimo IS NULL OR p_minimo<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique nombre, unidad y cantidades de inventario válidas';
    END IF;
    SELECT id_insumo,unidad_medida INTO v_insumo,v_unidad FROM insumo
    WHERE nombre=TRIM(p_nombre) FOR UPDATE;
    IF v_insumo IS NULL THEN
        INSERT INTO insumo(nombre,unidad_medida,stock,stock_minimo)
        VALUES(TRIM(p_nombre),TRIM(p_unidad),p_stock,p_minimo);
        SET v_insumo=LAST_INSERT_ID();
    ELSE
        IF v_unidad<>TRIM(p_unidad) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La unidad del insumo existente se conserva para sus recetas e historial';
        END IF;
        UPDATE insumo SET stock=p_stock,stock_minimo=p_minimo WHERE id_insumo=v_insumo;
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_insumo);
    COMMIT;
    SELECT v_insumo AS id_insumo;
END$$

CREATE PROCEDURE sp_configurar_platillo(
    IN p_cuenta INT, IN p_platillo INT, IN p_precio DECIMAL(10,2), IN p_habilitado BOOLEAN
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_precio DECIMAL(10,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    SELECT precio INTO v_precio FROM platillo WHERE id_platillo=p_platillo FOR UPDATE;
    IF v_precio IS NULL OR p_precio IS NULL OR p_precio<0.01
        OR p_habilitado IS NULL OR p_habilitado NOT IN (0,1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Producto, precio o estado no válido';
    END IF;
    UPDATE platillo
    SET origen_precio=IF(v_precio=p_precio,origen_precio,'OPERADOR'),
        precio=p_precio,habilitado=p_habilitado
    WHERE id_platillo=p_platillo;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CONFIGURAR_PLATILLO',p_platillo);
    COMMIT;
END$$

CREATE PROCEDURE sp_crear_platillo(
    IN p_cuenta INT, IN p_nombre VARCHAR(150), IN p_categoria INT, IN p_precio DECIMAL(10,2), IN p_receta JSON
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_platillo INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_nombre),'')='' OR p_precio IS NULL OR p_precio<0.01
        OR p_receta IS NULL OR JSON_TYPE(p_receta)<>'ARRAY'
        OR NOT EXISTS (SELECT 1 FROM categoria WHERE id_categoria=p_categoria) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Revise nombre, categoría, precio y receta';
    END IF;
    INSERT INTO platillo(id_categoria,nombre,precio) VALUES(p_categoria,TRIM(p_nombre),p_precio);
    SET v_platillo=LAST_INSERT_ID();
    INSERT INTO receta(id_platillo,id_insumo,cantidad_requerida)
    SELECT v_platillo,r.id_insumo,r.cantidad FROM JSON_TABLE(p_receta,'$[*]' COLUMNS (
        id_insumo INT PATH '$.id_insumo' ERROR ON EMPTY ERROR ON ERROR,
        cantidad DECIMAL(12,3) PATH '$.cantidad' ERROR ON EMPTY ERROR ON ERROR
    )) r ORDER BY r.id_insumo;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CONFIGURAR_PLATILLO',v_platillo);
    IF JSON_LENGTH(p_receta)>0 THEN
        INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
        VALUES(p_cuenta,'ACTUALIZAR_RECETA',v_platillo);
    END IF;
    COMMIT;
    SELECT v_platillo AS id_platillo;
END$$

CREATE PROCEDURE sp_reemplazar_receta(IN p_cuenta INT, IN p_platillo INT, IN p_receta JSON)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_platillo INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF p_receta IS NULL OR JSON_TYPE(p_receta)<>'ARRAY' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La receta debe enviarse como arreglo de insumos';
    END IF;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    SELECT id_platillo INTO v_platillo FROM platillo WHERE id_platillo=p_platillo FOR UPDATE;
    IF v_platillo IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Producto no registrado';
    END IF;
    DELETE FROM receta WHERE id_platillo=p_platillo;
    INSERT INTO receta(id_platillo,id_insumo,cantidad_requerida)
    SELECT p_platillo,r.id_insumo,r.cantidad
    FROM JSON_TABLE(p_receta,'$[*]' COLUMNS (
        id_insumo INT PATH '$.id_insumo' ERROR ON EMPTY ERROR ON ERROR,
        cantidad DECIMAL(12,3) PATH '$.cantidad' ERROR ON EMPTY ERROR ON ERROR
    )) r ORDER BY r.id_insumo;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'ACTUALIZAR_RECETA',p_platillo);
    COMMIT;
END$$

CREATE PROCEDURE sp_cancelar_item(IN cuenta INT, IN detalle INT, IN razon VARCHAR(250))
BEGIN
 DECLARE empleado_admin INT;
 DECLARE atencion_id INT;
 DECLARE estado_atencion VARCHAR(20);
 DECLARE estado_plato VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL sp_requerir_rol(cuenta,'ADMINISTRADOR',empleado_admin);
 SELECT p.id_atencion INTO atencion_id FROM detalle_pedido d JOIN pedido p USING(id_pedido)
 WHERE d.id_detalle=detalle AND p.estado='CONFIRMADO';
 SELECT estado INTO estado_atencion FROM atencion WHERE id_atencion=atencion_id FOR UPDATE;
 SELECT estado_item INTO estado_plato FROM detalle_pedido WHERE id_detalle=detalle FOR UPDATE;
 IF COALESCE(estado_atencion,'')<>'ABIERTA' OR COALESCE(estado_plato,'')<>'PENDIENTE'
 OR COALESCE(TRIM(razon),'')='' OR EXISTS(SELECT 1 FROM cancelacion_item WHERE id_detalle=detalle) THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Solo puede cancelar una vez un plato pendiente indicando el motivo';
 END IF;
 INSERT INTO cancelacion_item(id_detalle,id_cuenta,motivo) VALUES(detalle,cuenta,TRIM(razon));
 UPDATE insumo i JOIN consumo_insumo c USING(id_insumo) SET i.stock=i.stock+c.cantidad WHERE c.id_detalle=detalle;
 COMMIT;
END$$

CREATE PROCEDURE sp_habilitar_plato_cocina(IN cuenta INT,IN producto INT,IN habilitar BOOLEAN)
BEGIN
 DECLARE cocinero INT;
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 START TRANSACTION;
 CALL sp_requerir_rol(cuenta,'COCINA',cocinero);
 IF habilitar IS NULL OR habilitar NOT IN(0,1) OR NOT EXISTS(SELECT 1 FROM platillo WHERE id_platillo=producto) THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Revise el producto y su disponibilidad'; END IF;
 UPDATE platillo SET habilitado=habilitar WHERE id_platillo=producto;
 INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'CONFIGURAR_PLATILLO',producto);
 COMMIT;
END$$

CREATE PROCEDURE sp_validar_sesion(IN p_cuenta INT, IN p_sello CHAR(64))
SQL SECURITY DEFINER
SELECT 1 FROM cuenta_operador
WHERE id_cuenta=p_cuenta AND activa=1 AND requiere_cambio_clave=0
  AND SHA2(hash_contrasena,256)=p_sello$$

CREATE PROCEDURE sp_registrar_insumo(
    IN p_cuenta INT, IN p_nombre VARCHAR(100), IN p_unidad VARCHAR(20),
    IN p_existencia DECIMAL(14,3), IN p_minimo DECIMAL(14,3)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El insumo ya existe. Seleccione su fila y use Ajustar stock';
    END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_nombre),'')='' OR NOT EXISTS (SELECT 1 FROM v_unidades_app WHERE unidad_medida=TRIM(p_unidad))
        OR p_existencia IS NULL OR p_existencia<0 OR COALESCE(p_minimo,0)<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese nombre, unidad y cantidades no negativas';
    END IF;
    INSERT INTO insumo(nombre,unidad_medida,stock,stock_minimo)
    VALUES(TRIM(p_nombre),TRIM(p_unidad),p_existencia,COALESCE(p_minimo,0));
    SET v_id=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_id);
    COMMIT;
    SELECT v_id AS id_insumo;
END$$

CREATE PROCEDURE sp_ajustar_stock(
    IN p_cuenta INT, IN p_insumo INT, IN p_existencia DECIMAL(14,3), IN p_minimo DECIMAL(14,3)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(p_existencia,0)<0 OR COALESCE(p_minimo,0)<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese cantidades no negativas';
    END IF;
    SELECT id_insumo INTO v_id FROM insumo WHERE id_insumo=p_insumo FOR UPDATE;
    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El insumo seleccionado ya no está disponible';
    END IF;
    UPDATE insumo SET stock=COALESCE(p_existencia,stock),stock_minimo=COALESCE(p_minimo,stock_minimo)
    WHERE id_insumo=v_id;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_id);
    COMMIT;
    SELECT v_id AS id_insumo;
END$$

DELIMITER ;

-- 4. Turnos, mesas, carta e importación del padrón
START TRANSACTION;

INSERT INTO turno(nombre_turno) VALUES ('Mañana'),('Tarde'),('Noche');

-- Plano inicial tomado del avance. Ajustar números y capacidades al salón.
INSERT INTO mesa(numero_mesa,capacidad) VALUES
(1,4),(2,4),(3,4),(4,4),(5,6),(6,6),(7,4),(8,4),
(9,8),(10,4),(11,4),(12,4),(13,6),(14,4),(15,4),(16,4);

INSERT INTO categoria(nombre,descripcion,estacion) VALUES
('Dim Sum','Entradas y bocados tradicionales','COCINA'),
('Min Paos','Panecillos al vapor','COCINA'),
('Sopas','Caldos de la carta','COCINA'),
('Especialidades','Platos de la casa','COCINA'),
('Clásicos','Platos clásicos de la carta','COCINA'),
('Tallarines','Fideos y tallarines','COCINA'),
('Arroces','Chaufas y otras preparaciones de arroz','COCINA'),
('Refrescos','Bebidas sin alcohol de la casa','BARRA'),
('Bebidas clásicas','Bebidas clásicas por vaso','BARRA'),
('Cócteles de autor','Cócteles incluidos en el avance','BARRA'),
('Cócteles clásicos','Cócteles incluidos en el avance','BARRA'),
('Cervezas','Cervezas incluidas en el avance','BARRA');

CREATE TEMPORARY TABLE carga_carta (
    nombre VARCHAR(150) NOT NULL,
    presentacion VARCHAR(80) NOT NULL,
    precio DECIMAL(10,2) NOT NULL,
    categoria VARCHAR(100) NOT NULL,
    origen VARCHAR(10) NOT NULL,
    descripcion TEXT,
    PRIMARY KEY (nombre,presentacion)
) ENGINE=InnoDB;

INSERT INTO carga_carta(nombre,presentacion,precio,categoria,origen,descripcion) VALUES
('WO TIP CAO','6 unidades',25.90,'Dim Sum','CARTA_FOTO',NULL),
('PATITAS AL VAPOR','',17.90,'Dim Sum','CARTA_FOTO',NULL),
('COSTILLA AL VAPOR','',21.90,'Dim Sum','CARTA_FOTO',NULL),
('SIU KAO NEW STYLE (SPICY)','6 unidades',22.90,'Dim Sum','CARTA_FOTO',NULL),
('WANTÁN PICANTE','6 unidades',22.90,'Dim Sum','CARTA_FOTO',NULL),
('BOLA DE CARNE','4 unidades',19.90,'Dim Sum','CARTA_FOTO',NULL),
('SIU MAI','5 unidades',24.90,'Dim Sum','CARTA_FOTO',NULL),
('JAKAO','5 unidades',24.90,'Dim Sum','CARTA_FOTO',NULL),
('NO MAI KAY','2 unidades',20.90,'Dim Sum','CARTA_FOTO',NULL),
('SIU LONG PAO','4 unidades',22.90,'Dim Sum','CARTA_FOTO',NULL),
('WANTÁN FRITO ESPECIAL','8 unidades',23.90,'Dim Sum','CARTA_FOTO',NULL),
('ROLL PRIMAVERA','4 unidades',21.90,'Dim Sum','CARTA_FOTO',NULL),
('COSTILLA AL AJO','',40.90,'Dim Sum','CARTA_FOTO',NULL),
('ROLL DE LANGOSTINOS','4 unidades',28.90,'Dim Sum','CARTA_FOTO',NULL),
('SIU KAO FRITO','6 unidades',21.90,'Dim Sum','CARTA_FOTO',NULL),
('PATO ASADO','1/2 pato',78.90,'Dim Sum','CARTA_FOTO',NULL),
('PATO ASADO','1/4 pecho',42.90,'Dim Sum','CARTA_FOTO',NULL),
('PATO ASADO','1/4 pierna',40.90,'Dim Sum','CARTA_FOTO',NULL),
('CHA SIU CON NABO ENCURTIDO','Porción entera',44.90,'Dim Sum','CARTA_FOTO',NULL),
('CHA SIU CON NABO ENCURTIDO','1/2 porción',31.90,'Dim Sum','CARTA_FOTO',NULL),
('CHANCHO CROCANTE','',39.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN CARNE','',21.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN VEGETARIANO','',19.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN CHA SIU','',24.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN SOLO','',14.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN LANGOSTINOS','',27.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN DE ROLL DE LANGOSTINOS','',31.90,'Dim Sum','CARTA_FOTO',NULL),
('CHIN CHON FAN GAU NAM','',37.90,'Dim Sum','CARTA_FOTO',NULL),
('KAY PAO','3 unidades',17.90,'Min Paos','CARTA_FOTO',NULL),
('CHA SIU PAO','3 unidades',17.90,'Min Paos','CARTA_FOTO',NULL),
('SANCHI PAO DE CHANCHO','3 unidades',21.90,'Min Paos','CARTA_FOTO',NULL),
('LAI WON PAO','3 unidades',16.90,'Min Paos','CARTA_FOTO',NULL),
('TAU SAO PAO','3 unidades',16.90,'Min Paos','CARTA_FOTO',NULL),
('PANDA PAO (CHOCOLATE Y MANÍ)','3 unidades',19.90,'Min Paos','CARTA_FOTO',NULL),
('ERIZO PAO (LÚCUMA)','3 unidades',19.90,'Min Paos','CARTA_FOTO',NULL),
('OVEJA PAO (FRESA)','3 unidades',18.90,'Min Paos','CARTA_FOTO',NULL),
('OSITO PAO (CREMA CON LECHE CONDENSADA Y PECANAS)','3 unidades',18.90,'Min Paos','CARTA_FOTO',NULL),
('POLLITO PAO (NARANJITA CHINA)','3 unidades',18.90,'Min Paos','CARTA_FOTO',NULL),
('CHANCHO PAO (CREMA CON PECANAS)','3 unidades',18.90,'Min Paos','CARTA_FOTO',NULL),
('SOPA WANTÁN DE LA CASA','',32.90,'Sopas','CARTA_FOTO',NULL),
('SOPA WANTÁN ESPECIAL','',30.90,'Sopas','CARTA_FOTO',NULL),
('SOPA WANTÁN DE CHANCHO ASADO','',27.90,'Sopas','CARTA_FOTO',NULL),
('SOPA DE CARNE PICANTE','',28.90,'Sopas','CARTA_FOTO',NULL),
('SOPA SIU KAO CON LANGOSTINOS','',27.90,'Sopas','CARTA_FOTO',NULL),
('SOPA SIU KAO CON LANGOSTINOS PICANTE','',28.90,'Sopas','CARTA_FOTO',NULL),
('SOPA GAU NAM CON SA HO FAN','',34.90,'Sopas','CARTA_FOTO',NULL),
('SOPA PAC POW','',23.90,'Sopas','CARTA_FOTO',NULL),
('KRU YOC DULCE','',47.90,'Especialidades','CARTA_FOTO',NULL),
('POLLO 5 SABORES','',52.90,'Especialidades','CARTA_FOTO',NULL),
('KAM LU WANTÁN','',58.90,'Especialidades','CARTA_FOTO',NULL),
('TAY PA A LA PLANCHA','',62.90,'Especialidades','CARTA_FOTO',NULL),
('MAPU TOFU PICANTE','',43.90,'Especialidades','CARTA_FOTO',NULL),
('BALSAMINA CON COSTILLA','',54.90,'Especialidades','CARTA_FOTO',NULL),
('BALSAMINA CON CARNE Y TAUSI','',49.90,'Especialidades','CARTA_FOTO',NULL),
('GAU NAM CON NABO EN CACEROLA','',47.90,'Especialidades','CARTA_FOTO',NULL),
('POLLO WACT KAY','',49.90,'Especialidades','CARTA_FOTO',NULL),
('VAINITA SALTEADA CON CARNE DE CERDO','',38.90,'Especialidades','CARTA_FOTO',NULL),
('TOFU RELLENO CON CHANCHO Y HONGOS A LA CACEROLA','',46.90,'Especialidades','CARTA_FOTO',NULL),
('CHI JAU KAY CON CHAMPIÑÓN Y WAN YI','',48.90,'Especialidades','CARTA_FOTO',NULL),
('LO HON CHAI EN CACEROLA','',38.90,'Especialidades','CARTA_FOTO',NULL),
('LANGOSTINO CON TAUSI','',49.90,'Especialidades','CARTA_FOTO',NULL),
('PESCADO CON TOFU','',48.90,'Especialidades','CARTA_FOTO',NULL),
('LANGOSTINOS CON ALMENDRAS','',59.90,'Especialidades','CARTA_FOTO',NULL),
('CHANCHO ASADO CON VERDURAS AL AJO','',44.90,'Clásicos','CARTA_FOTO',NULL),
('CHANCHO ASADO CON FREJOLITO CHINO','',44.90,'Clásicos','CARTA_FOTO',NULL),
('CHANCHO ASADO CON TAMARINDO','',46.90,'Clásicos','CARTA_FOTO',NULL),
('CARNE CON HONGOS Y VERDURAS','',48.90,'Clásicos','CARTA_FOTO',NULL),
('CHICHARRÓN DE POLLO','',38.90,'Clásicos','CARTA_FOTO',NULL),
('CHOI SAN SALTEADO AL AJO','',27.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO EN TROZOS CON FRUTA','',45.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO EN TROZOS CON HONGOS Y VERDURAS','',45.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO EN TROZO CON TAUSI Y VERDURAS','',44.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO ENROLLADO EN SALSA DE OSTIÓN','',46.90,'Clásicos','CARTA_FOTO',NULL),
('LIMON KAY','Porción entera',40.90,'Clásicos','CARTA_FOTO',NULL),
('LIMON KAY','1/2 porción',28.90,'Clásicos','CARTA_FOTO',NULL),
('CHI JAU KAY','Porción entera',40.90,'Clásicos','CARTA_FOTO',NULL),
('CHI JAU KAY','1/2 porción',28.90,'Clásicos','CARTA_FOTO',NULL),
('TI PA KAY','Porción entera',40.90,'Clásicos','CARTA_FOTO',NULL),
('TI PA KAY','1/2 porción',28.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO CON VERDURAS','Porción entera',42.90,'Clásicos','CARTA_FOTO',NULL),
('POLLO CON VERDURAS','1/2 porción',30.90,'Clásicos','CARTA_FOTO',NULL),
('SA HO FAN SALTEADO CON CARNE','Seco',44.90,'Tallarines','CARTA_FOTO',NULL),
('SA HO FAN SALTEADO CON CARNE','Jugoso',46.90,'Tallarines','CARTA_FOTO',NULL),
('MAIFAN SALTEADO AL CURRY CON CHANCHO Y LANGOSTINOS','',45.90,'Tallarines','CARTA_FOTO',NULL),
('TALLARÍN SAM SI','',48.90,'Tallarines','CARTA_FOTO',NULL),
('LOU MING CON CHANCHO ASADO','',44.90,'Tallarines','CARTA_FOTO',NULL),
('TALLARÍN TAY PA','',64.90,'Tallarines','CARTA_FOTO',NULL),
('LOU MING CON HONGOS SALTEADO','',40.90,'Tallarines','CARTA_FOTO',NULL),
('TALLARÍN SALTEADO CON POLLO EN TROZO','',46.90,'Tallarines','CARTA_FOTO',NULL),
('SA HO FAN CON GAU NAM','',49.90,'Tallarines','CARTA_FOTO',NULL),
('CHOW MEIN CON CHANCHO ASADO','',40.90,'Tallarines','CARTA_FOTO',NULL),
('FANSI CON LANGOSTINOS','',42.90,'Tallarines','CARTA_FOTO',NULL),
('TALLARÍN DE CHANCHO ASADO CON VERDURAS','',48.90,'Tallarines','CARTA_FOTO',NULL),
('CHAUFA CON CHANCHO ASADO','',26.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA SAM SI','',29.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA DE LANGOSTINOS','',29.90,'Arroces','CARTA_FOTO',NULL),
('AEROPUERTO SAM SI','',31.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA DE PATO','',32.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA DE POLLO','',25.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA CON VERDURAS','',22.90,'Arroces','CARTA_FOTO',NULL),
('CHAUFA DE CARNE CON LECHUGA','',29.90,'Arroces','CARTA_FOTO',NULL),
('ARROZ BLANCO','',6.90,'Arroces','CARTA_FOTO',NULL),
('CHINITA','',16.00,'Refrescos','CARTA_FOTO','Camu camu, naranjita china, maracuyá, sirope y hielo.'),
('FUSIÓN','',16.00,'Refrescos','CARTA_FOTO','Maracuyá, piña, sirope, soda y hielo.'),
('FRUTOS ROJOS','',16.00,'Refrescos','CARTA_FOTO','Frutos rojos, sirope de té rojo, soda y hielo.'),
('PANDAN ICE TEA','',18.00,'Refrescos','CARTA_FOTO','Té de jazmín, maracuyá, pera, piña picada, nata de pandan y hielo.'),
('LYCHEE SODA','',18.00,'Refrescos','CARTA_FOTO','Pulpa de fresa, albahaca, bobba de lychee, sirope, soda y hielo.'),
('MANGO TAPIOCA','',18.00,'Refrescos','CARTA_FOTO','Mango, leche de coco, tapioca blanca y hielo.'),
('PINKY FRESH','',16.00,'Refrescos','CARTA_FOTO','Guanábana, camu camu, crema de coco, sirope y hielo.'),
('TROPICAL','',16.00,'Refrescos','CARTA_FOTO','Piña, hierba luisa, jengibre, sirope y hielo.'),
('NARANJADA','Vaso',12.00,'Bebidas clásicas','CARTA_FOTO',NULL),
('LIMONADA','Vaso',12.00,'Bebidas clásicas','CARTA_FOTO',NULL),
('LIMONADA HIERBA LUISA','Vaso',13.00,'Bebidas clásicas','CARTA_FOTO',NULL),
('TÉ HELADO CLÁSICO','Vaso',10.00,'Bebidas clásicas','CARTA_FOTO',NULL),
('MISTER KONG','',26.00,'Cócteles de autor','AVANCE',NULL),
('LADY KONG','',26.00,'Cócteles de autor','AVANCE',NULL),
('CANTÓN MULE','',26.00,'Cócteles de autor','AVANCE',NULL),
('KUMQUAT JULEP','',26.00,'Cócteles de autor','AVANCE',NULL),
('LIMA FRESH','',28.00,'Cócteles de autor','AVANCE',NULL),
('HONG BAO','',28.00,'Cócteles de autor','AVANCE',NULL),
('NIU SHEN','',28.00,'Cócteles de autor','AVANCE',NULL),
('YING YANG','',30.00,'Cócteles de autor','AVANCE',NULL),
('ASIA MARTINI','',30.00,'Cócteles de autor','AVANCE',NULL),
('JAZMÍN IMPERIAL','',30.00,'Cócteles de autor','AVANCE',NULL),
('LYCHEE MARTINI','',35.00,'Cócteles de autor','AVANCE',NULL),
('LYCHEE COLADA','',35.00,'Cócteles de autor','AVANCE',NULL),
('MOSCOW MULE','',26.00,'Cócteles clásicos','AVANCE',NULL),
('PISCO MULE','',26.00,'Cócteles clásicos','AVANCE',NULL),
('PISCO PUNCH','',26.00,'Cócteles clásicos','AVANCE',NULL),
('HIERBA LUISA PUNCH','',26.00,'Cócteles clásicos','AVANCE',NULL),
('CHILCANO','',26.00,'Cócteles clásicos','AVANCE',NULL),
('PISCO SOUR','',26.00,'Cócteles clásicos','AVANCE',NULL),
('CUSQUEÑA','',12.00,'Cervezas','AVANCE',NULL),
('PILSEN','',11.00,'Cervezas','AVANCE',NULL);

INSERT INTO platillo(id_categoria,nombre,presentacion,precio,origen_precio,descripcion)
SELECT c.id_categoria,x.nombre,x.presentacion,x.precio,x.origen,x.descripcion
FROM carga_carta x LEFT JOIN categoria c ON c.nombre=x.categoria;

DROP TEMPORARY TABLE carga_carta;

-- Ritual de la Fortuna 2026. Se transcribieron las once filas completas.
-- La fila inferior está tapada. Los nombres sin precio quedan como sugerencias.
CREATE TEMPORARY TABLE carga_maridaje (
    signo VARCHAR(20) PRIMARY KEY,
    plato VARCHAR(150) NOT NULL,
    coctel VARCHAR(100) NOT NULL,
    bebida VARCHAR(100) NOT NULL,
    nombre_plato VARCHAR(150),
    nombre_coctel VARCHAR(150),
    nombre_bebida VARCHAR(150)
) ENGINE=InnoDB;

INSERT INTO carga_maridaje VALUES
('RATA','Langostinos al tausi','Pagoda','Fusión','LANGOSTINO CON TAUSI',NULL,'FUSIÓN'),
('BUEY','Carne con hongos','Ki Lin Guardián','Té Oolong',NULL,NULL,NULL),
('TIGRE','Pollo 5 sabores','Mister Kong','Linterna de la suerte','POLLO 5 SABORES','MISTER KONG',NULL),
('CONEJO','Tallarín con pollo en trozos','Lady Kong','Verde fusión','TALLARÍN SALTEADO CON POLLO EN TROZO','LADY KONG',NULL),
('DRAGÓN','Botecitos Felicidad','Loto rosa','Lychee Soda',NULL,NULL,'LYCHEE SODA'),
('SERPIENTE','Lo Mein de hongos','Monje en calma','Pandam Ice Tea',NULL,NULL,'PANDAN ICE TEA'),
('CABALLO','Mapu Tofu Laimien','Hong Bao','Chá de la casa',NULL,'HONG BAO',NULL),
('CABRA','Hoi Sam Siu Long Pao','Ying Yang','Pinky Fresh',NULL,'YING YANG','PINKY FRESH'),
('MONO','Fortuna Bites','Danza de León','Mango Tapioca',NULL,NULL,'MANGO TAPIOCA'),
('GALLO','Gallina Pachikay Imperial','Pisco Punch','Tropical',NULL,'PISCO PUNCH','TROPICAL'),
('PERRO','Pollo con hongos y tausi','Cantón Mule','Jazmín puro',NULL,'CANTÓN MULE',NULL);

INSERT INTO maridaje_carta(edicion,signo,plato_sugerido,coctel_sugerido,bebida_sugerida,
                           id_plato,id_coctel,id_bebida)
SELECT 2026,x.signo,x.plato,x.coctel,x.bebida,p.id_platillo,c.id_platillo,b.id_platillo
FROM carga_maridaje x
LEFT JOIN platillo p ON p.nombre=x.nombre_plato AND p.presentacion=''
LEFT JOIN platillo c ON c.nombre=x.nombre_coctel AND c.presentacion=''
LEFT JOIN platillo b ON b.nombre=x.nombre_bebida AND b.presentacion='';

DROP TEMPORARY TABLE carga_maridaje;

INSERT INTO insumo (nombre, stock, unidad_medida) VALUES 
('Arroz blanco', 50000, 'g'),
('Pollo (Pechuga)', 20000, 'g'),
('Chancho Asado', 15000, 'g'),
('Huevos', 500, 'unidades'),
('Cebollita china', 3000, 'g'),
('Láminas de wantan', 1000, 'unidades'),
('Carne de res', 15000, 'g'),
('Fideos (Tallarín)', 20000, 'g'),
('Pisco quebranta', 10000, 'ml'),
('Zumo de limón', 5000, 'ml'),
('Jarabe de goma', 5000, 'ml'),
('Clara de huevo', 500, 'unidades');
INSERT INTO receta (id_platillo,id_insumo,cantidad_requerida)
SELECT p.id_platillo,i.id_insumo,r.cantidad
FROM (
    SELECT 'CHAUFA DE POLLO' AS plato,'Arroz blanco' AS insumo,300 AS cantidad
    UNION ALL SELECT 'CHAUFA DE POLLO','Pollo (Pechuga)',150
    UNION ALL SELECT 'CHAUFA DE POLLO','Huevos',2
    UNION ALL SELECT 'CHAUFA DE POLLO','Cebollita china',30
    UNION ALL SELECT 'CHAUFA CON CHANCHO ASADO','Arroz blanco',300
    UNION ALL SELECT 'CHAUFA CON CHANCHO ASADO','Chancho Asado',150
    UNION ALL SELECT 'PISCO SOUR','Pisco quebranta',90
    UNION ALL SELECT 'PISCO SOUR','Zumo de limón',30
    UNION ALL SELECT 'PISCO SOUR','Jarabe de goma',30
    UNION ALL SELECT 'PISCO SOUR','Clara de huevo',1
) r JOIN platillo p ON p.nombre=r.plato AND p.presentacion='' JOIN insumo i ON i.nombre=r.insumo;


-- Se conserva el nombre completo tal como llegó. Por ello, en las filas
-- importadas persona.nombre contiene el nombre completo y apellido queda NULL.
-- El DNI identifica a persona y el RUC personal a su perfil de cliente.
CREATE TEMPORARY TABLE carga_clientes (
    dni CHAR(8) CHARACTER SET ascii COLLATE ascii_bin PRIMARY KEY,
    ruc CHAR(11) CHARACTER SET ascii COLLATE ascii_bin NOT NULL UNIQUE,
    nombre_completo VARCHAR(150) NOT NULL,
    activo BOOLEAN NOT NULL
) ENGINE=InnoDB;

INSERT INTO carga_clientes(ruc,dni,nombre_completo,activo) VALUES
('10452159428','45215942','GARCIA CHANCO CARLOS AUGUSTO',1),
('10806173695','80617369','TOQUE GOMEZ ALEJANDRO',1),
('10706792126','70679212','HUAYANAY JUAREZ ARIEL ABRAHAM',1),
('10758072075','75807207','RAMIREZ VALVERDE DAVID ELIAS',1),
('10100214283','10021428','FERNANDEZ OSORIO CARLA GUADALUPE',1),
('10463572734','46357273','DAZA ROSALES GILDER',1),
('10467658099','46765809','FIESTAS CHERRE JAVIER SEBASTIAN',1),
('10198672004','19867200','QUISPE CAMAYO BERNARDINA',1),
('10463982711','46398271','SONCCO MAMANI IRMA',1),
('10482736110','48273611','CHAMPA CORDERO KITHNER ENMERSON',1),
('10293373685','29337368','CASANI BARBACHAN LUIS ANTONIO',1),
('10446716005','44671600','VILCA ARIAS RENZO',1),
('10097476646','09747664','GUZMAN ROLDAN GLORIA ROCIO',1),
('10423882471','42388247','CALDERON BERROSPI MICHAEL JONATAN',1),
('10753654165','75365416','CABANA TITO KARIN TATIANA',1),
('10458044924','45804492','HUAYMACARI VARGAS ROBERT',1),
('10732167329','73216732','LAZARO VERA GIULIANNA KRISTELL',1),
('10315456466','31545646','PALMA VARGAS MARLENNE',1),
('10078881190','07888119','CAYCHO CUYA PABLO PEDRO',1),
('10438327610','43832761','MAMANI PAJA ALEJANDRO',1),
('10002359702','00235970','VILELA FARIAS FELIX',1),
('10040845050','04084505','NESTARES HILARIO WALTER RAUL',1),
('10806536879','80653687','SANCHEZ MAYORCA MARLENY ADELY',1),
('10441396886','44139688','LANDEON VILCHEZ MILSEN PAULINO',1),
('10306452784','30645278','ADRIAN HUAMANI PEDRO ALEJANDRO',1),
('10717046850','71704685','CAMARENA YARINGAÑO DAVID JHOSEP',1),
('10803668910','80366891','OVIEDO VILELA LUIS ALEJANDRO',1),
('10458034287','45803428','MALLQUI MORALES NAYDA ISABEL',1),
('10198884826','19888482','BALBIN PALIAN PRISCILA',1),
('10740258635','74025863','ABRIL YACO ANDREINA GABINA',1),
('10072567230','07256723','AGUILAR ARCE RAFAEL MARTIN',1),
('10308381876','30838187','PANTIGOSO DE DIAZ ELENA CLARA',1),
('10752287339','75228733','CHUNGUILLO CORAL ALLISSON DAYANA',1),
('10176164781','17616478','SANDOVAL VALDERA RAFAEL',1),
('10078212255','07821225','VALLEJOS OBERTI CESAR ERNESTO',1),
('10744895800','74489580','SILVA CCOLLATUPA JOHAN VICTOR',1),
('10020647847','02064784','LOAYZA LOPEZ MARIA ANTONIETA',1),
('10296551991','29655199','GIL LUJAN EVAN UBALDO',1),
('10082166403','08216640','NUÑEZ PALOMINO PEDRO GERMAN',1),
('10726954327','72695432','CARLOS TRINIDAD LILIANA MILAGROS',1),
('10459977185','45997718','TORRES OBANDO JEAN CARLO ORLANDO',1),
('10106668545','10666854','SANCHEZ CHAVARRIA EDUARDO ANTONIO',1),
('10075534227','07553422','LOAYZA BELLIDO CESAR FERNANDO',1),
('10294681146','29468114','AYALA QUISPE MARTIN GERMAN',1),
('10772865916','77286591','ALIAGA ROMERO KEYLA SANDY',1),
('10704888941','70488894','RAMOS HUANCCO REDY',1),
('10474885581','47488558','AROCUTIPA PINEDO ELMER ABAD',1),
('10461975050','46197505','CAHUANA TURPO FRANCISCO AMADEO',1),
('10477670283','47767028','GRANADOS GONZALES JENNY MASSIEL',1),
('10212858574','21285857','PONCE VASQUEZ ANIBAL ROBERTO',1),
('10719207371','71920737','OTINIANO DE LAMA ANNIE DELFINA',1),
('10713875185','71387518','BENITES QUINTANA CARLOS ARTURO',1),
('10242830321','24283032','TORRES ABARCA PATRICIO',1),
('10413768450','41376845','QUISPE SAYAS PALMIRA',1),
('10440497719','44049771','BUGOSEN ABI-GOSEN LAZARO CHARBEL',1),
('10474475501','47447550','VALDEZ SIVINCHA KATERIN JIMENA',1),
('10325427871','32542787','CAMPOS ECHEANDIA FEDERICO JESUS',1),
('10066746572','06674657','SAMANIEGO CHUMPITAZ JOAQUIN ALEJANDRO',1),
('10425488355','42548835','MORAN ARCAYA NORMA ANGELICA',1),
('10079640561','07964056','CASTRO ARROYO JAVIER PEDRO',1),
('10448781939','44878193','CENTENO CURIPUNA ELVIS JOSMER',1),
('10452967834','45296783','OLAYA RIVERA EDSON YOSIMAR',1),
('10734857021','73485702','ZAPANA TITO DALIA LESLY',1),
('10464386829','46438682','ALHUAY POLANCO FELIPE',1),
('10433132446','43313244','ROJAS LEVANO HILARIO NICOLAS',1),
('10078525776','07852577','PARODI LARCO LUISA MARIA',1),
('10030976725','03097672','HUANCA ALVA MARY FLOR',1),
('10329312351','32931235','PARODI SHULTZ ANA MARIA',1),
('10417678374','41767837','SANTA CRUZ JAVIER EUCLIDES ARMANDO',1),
('10079550138','07955013','MORALES UBILLUS YOLANDA ANTONIETA',1),
('10423250823','42325082','ANGULO CONTRERAS KARINA ELIZABETH',1),
('10732330319','73233031','ORTIZ MINCHAN CARLOS LEONIDAS',1),
('10090934240','09093424','PARAVE AGUERO RODA',1),
('10420071073','42007107','ARIAS VILLANUEVA WILLIAM ALEX',1),
('10769275920','76927592','MENDOZA FLORES FLOR VILMA',1),
('10088103730','08810373','VIDAL HERMOZA ANA MARIA',1),
('10082439060','08243906','FERNANDINI BARREDA RICARDO FEDERICO',1),
('10475876437','47587643','AGUILAR LEVANO HEBER LEONARDO',1),
('10082508291','08250829','HIGA NAKAMURA ISAAC',1),
('10464716268','46471626','CONDORI VALDIVIA MIGUEL ANGEL',1),
('10079412479','07941247','ZEVALLOS GIAMPIETRI BEATRIZ OFELIA',1),
('10400597541','40059754','AGUIRRE LINO MARIA KATYA',1),
('10075616860','07561686','DELGADO SAYAN CESAR ENRIQUE',1),
('10091635050','09163505','SOBREVILLA DONAYRE TOMAS GONZALO IGOR',1),
('10726859731','72685973','PELAEZ ANDRADE KATERINE ISABEL',1),
('10096730174','09673017','OSHIRO GUSUKUMA CARLOS JAVIER',1),
('10062366741','06236674','VALCARCEL ALVAREZ SONIA MERCEDES GISELA',1),
('10452295861','45229586','MOZOMBITE ROJAS GEORGINA',1),
('10715987118','71598711','JARA VERA PAULO CESAR',1),
('10071958138','07195813','SANCHEZ PAREDES SANTOS ORLANDO',1),
('10087547197','08754719','HUAMANI CHAMANA JUAN ALBERTO',1),
('10700145226','70014522','MORETO ZEÑAS PERCY AUGUSTO',1),
('10426165266','42616526','APAZA PANCCA ISABEL',1),
('10714722625','71472262','BAUTISTA BELLEZA CARLOS ALBERTO',1),
('10077744318','07774431','MEJIA ROSASCO DE ELIAS ROSALIA MIRELLA',1),
('10224536629','22453662','GONZALES SILVA MANUEL',1),
('10198166214','19816621','RIVERA FLORES DIOMEDES FILOMENO',1),
('10086026479','08602647','ALVARADO SANCHEZ CARIDAD DE JESUS',1),
('10082193605','08219360','ALZAMORA TORRES ANA MARIA',1),
('10758131489','75813148','CUIPAL CHAPPA ANDRES AVELINO',1),
('10095334089','09533408','BECERRA ARTETA DANIEL ALFREDO',1),
('10733447341','73344734','CADILLO PAJUELO EVELI KENI',1),
('10040843154','04084315','ESPINOZA ROMERO ELSA MARIA',1),
('10427347970','42734797','ARENAS GIRALDO OLGA CONCEPCION',1),
('10306455015','30645501','RIVEROS ALVAREZ QUINTIN',1),
('10801687631','80168763','GARCIA MANCHAY ELVITA',1),
('10198090978','19809097','PUENTE MORA OCTAVIO',1),
('10454427098','45442709','MERCADO TIRADO CLAUDIA MAGALY',1),
('10478305317','47830531','VENTURA CALERO MIGUEL ANGEL',1),
('10434594087','43459408','MERCADO TIRADO JOSE LUIS BENITO',1),
('10156008180','15600818','MEDINA RAMOS DE MONTERO BLANCA FLOR DEL PILAR',1),
('10764127256','76412725','PADILLA CORREA MIRTHA ROSEMARY',1),
('10198165226','19816522','DELZO PAUCAR JUDITH LUTGARDA',1),
('10462230287','46223028','MANRIQUE MEZA ERICK LUCIO',1),
('10450613555','45061355','CANDIA HUARCA VICTORIA',1),
('10087728728','08772872','REATEGUI TOMATIS MANUEL',1),
('10082246679','08224667','DANNON BRENDER LUIS',1),
('10471875100','47187510','SOLANO PUELL SIMON ARMANDO',1),
('10767496449','76749644','NATIVIDAD RETUERTO HELIDA NILDA',1),
('10445303157','44530315','TACANAHUI FLORES EDGAR',1),
('10065925350','06592535','ESPIRITU MAYAUTE GIOVANNI',1),
('10712895832','71289583','NAJERA ROJAS FLOR MEDALID',1),
('10737268999','73726899','ZUÑIGA VILLANUEVA YSRAEL DALI',1),
('10421330951','42133095','INGA LOPEZ PABLO JUNIOR',1),
('10082194733','08219473','ESCUDERO DEUSTUA JUAN EDUARDO',1),
('10076245296','07624529','MATEO ROMAN JORGE LINO',1),
('10081329007','08132900','MAYURI QUEVEDO DANTE',1),
('10736691341','73669134','GENG IBARRA MAYRA ALEJANDRA',1),
('10758643927','75864392','CCALLO ESPETIA JIMMY FRANCO',1),
('10409727161','40972716','GODOY CAÑEDO VANESSA',1),
('10070254099','07025409','ALVAREZ ANGULO ZONIA EMPERATRIZ',1),
('10106837100','10683710','GONZALES RIOS IBIY GERALDINE',1),
('10329734531','32973453','QUIÑONES GARCIA SUSY MAGALY',1),
('10464183731','46418373','ESTARES NUÑEZ PAMELA ELIZABETH',1),
('10222803395','22280339','ACEVEDO ALLENDE RICARDINA',1),
('10060775775','06077577','HIGA HIGA DE TAMASHIRO NELLY',1),
('10470334351','47033435','BARRIENTOS MAXI LENY',1),
('10081928539','08192853','VEGA VEGA JESUS EDGARDO',1),
('10716966726','71696672','CASALINO INCHAUSTEGUI MARY ADELA',1),
('10446422681','44642268','MADALENGOITIA SANDOVAL KENNY SANTIAGO',1),
('10256816704','25681670','RIVERO CASTILLO RAFAEL ENRIQUE',1),
('10464750750','46475075','SILVA SILVANO EMERSON',1),
('10046468355','04646835','CASTRO HUAÑAHUE CRISOSTOMO FELIPE',1),
('10282159771','28215977','CHAVEZ ANAYA CAYO BALDOMERO',1),
('10462968570','46296857','NINAHUANCA RODRIGUEZ FERNANDO JUAN',1),
('10248722571','24872257','QUISPE HUAYROCCACYA EPIFANIO',1),
('10717314757','71731475','CHAPMAN VILLALOBOS ANGELA GABRIELA',1),
('10760162308','76016230','CHAVEZ ROSAS MOLY BEATRIZ',1),
('10079265859','07926585','ESPINO ELGUERA MOISES JAVIER',1),
('10717778761','71777876','GUERRA MEZA DANITZA ITATI',1),
('10731006828','73100682','YACHAS TENA DEYVIN ELI',1),
('10416303202','41630320','GUTIERREZ VEGA DANTE',1),
('10730755461','73075546','VASQUEZ CHOTA JACK EDILSON',1),
('10482383543','48238354','ALE MAMANI JOSHELIN MILAGROS',1),
('10433921327','43392132','HUAYLLACCAHUA GUTIERREZ RUBEN',1),
('10076062434','07606243','MEDINA RAGGIO FERNANDO MARIO',1),
('10425657319','42565731','VENTURA LINO MICHEL',1),
('10801801540','80180154','UBALDO SANCHEZ ALEX JIMMY',1),
('10738142310','73814231','TURPO SANCHEZ EDWIN',1),
('10708799934','70879993','FLORES SALAS RODRIGO ALONSO',1),
('10310334508','31033450','FANOLA PAREDES MARIANO FAUSTINO',1),
('10291065991','29106599','POMACANCHARI FELICES JULIA',1),
('10206578233','20657823','SANCHEZ YUPANQUI ROSA RUFINA',1),
('10078368255','07836825','TELLO PALACIOS ALEJANDRO',1),
('10470478930','47047893','MOLINA AMANCIO MARILUZ',1),
('10297287619','29728761','RAMOS CABRERA MARY GEOVANNA',1),
('10775707599','77570759','LOZA TAPIA FERNANDO MARCELO',1),
('10763561670','76356167','MARIN CARBONELL BRIGHIT JACQUELINE',1),
('10078092161','07809216','SOTOMAYOR BERNOS CARLOS AUGUSTO',1),
('10106779304','10677930','DIPAZ POZO CLEMENTE',1),
('10066445165','06644516','CARPIO VALDEZ CESAR AUGUSTO',1),
('10477080931','47708093','COTRINA LOYOLA HEGUIL ANTONY',1),
('10426106464','42610646','FLORES JOCOPE DEYSI MARIBEL',1),
('10710089863','71008986','ZEVALLOS LAURA OBED ELIEZER',1),
('10222604511','22260451','ACEVEDO SAAVEDRA AMELIA ELVIRA',1),
('10093197947','09319794','VASQUEZ CAMPOS JOSE PABLO',1),
('10710292511','71029251','ALVAREZ DEL VALLE CHRISTIAN HENRRY',1),
('10464135923','46413592','FERNANDEZ ROCA CARLOS ALBERTO',1),
('10461518571','46151857','GARCIA VILLANUEVA MARIA VICTORIA',1),
('10465605389','46560538','GOLDSWORTHY MOLL HENRY JAMES',1);

INSERT INTO persona(nombre,tipo_documento,numero_documento)
SELECT nombre_completo,'DNI',dni FROM carga_clientes ORDER BY dni;

INSERT INTO cliente(id_cliente,ruc,activo)
SELECT p.id_persona,c.ruc,c.activo FROM carga_clientes c
JOIN persona p ON p.tipo_documento='DNI' AND p.numero_documento=CONVERT(c.dni USING utf8mb4) COLLATE utf8mb4_0900_ai_ci;

DROP TEMPORARY TABLE carga_clientes;
COMMIT;

-- 5. Recetas propuestas e inventario inicial de presentación
CREATE TEMPORARY TABLE mk_propuesta (
    plato VARCHAR(150) NOT NULL,
    presentacion VARCHAR(80) NOT NULL,
    ingrediente VARCHAR(100) NOT NULL,
    unidad VARCHAR(20) NOT NULL,
    cantidad DECIMAL(12,3) NOT NULL,
    PRIMARY KEY(plato,presentacion,ingrediente)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
INSERT INTO mk_propuesta VALUES
('ARROZ BLANCO','' ,'Arroz blanco','g',250),
('ARROZ BLANCO','' ,'Aceite vegetal','ml',5),
('AEROPUERTO SAM SI','' ,'Arroz blanco','g',180),
('AEROPUERTO SAM SI','' ,'Fideos (Tallarín)','g',120),
('AEROPUERTO SAM SI','' ,'Pollo (Pechuga)','g',70),
('AEROPUERTO SAM SI','' ,'Chancho Asado','g',40),
('AEROPUERTO SAM SI','' ,'Langostino pelado','g',40),
('AEROPUERTO SAM SI','' ,'Huevos','unidades',1),
('AEROPUERTO SAM SI','' ,'Cebollita china','g',20),
('AEROPUERTO SAM SI','' ,'Sillao','ml',15),
('AEROPUERTO SAM SI','' ,'Aceite vegetal','ml',10),
('CHAUFA CON VERDURAS','' ,'Arroz blanco','g',250),
('CHAUFA CON VERDURAS','' ,'Verduras mixtas','g',150),
('CHAUFA CON VERDURAS','' ,'Huevos','unidades',1),
('CHAUFA CON VERDURAS','' ,'Cebollita china','g',20),
('CHAUFA CON VERDURAS','' ,'Sillao','ml',15),
('CHAUFA CON VERDURAS','' ,'Aceite vegetal','ml',10),
('CHAUFA DE CARNE CON LECHUGA','' ,'Arroz blanco','g',250),
('CHAUFA DE CARNE CON LECHUGA','' ,'Carne de res','g',140),
('CHAUFA DE CARNE CON LECHUGA','' ,'Lechuga','g',60),
('CHAUFA DE CARNE CON LECHUGA','' ,'Huevos','unidades',1),
('CHAUFA DE CARNE CON LECHUGA','' ,'Sillao','ml',18),
('CHAUFA DE CARNE CON LECHUGA','' ,'Aceite vegetal','ml',10),
('CHAUFA DE LANGOSTINOS','' ,'Arroz blanco','g',250),
('CHAUFA DE LANGOSTINOS','' ,'Langostino pelado','g',130),
('CHAUFA DE LANGOSTINOS','' ,'Huevos','unidades',1),
('CHAUFA DE LANGOSTINOS','' ,'Cebollita china','g',20),
('CHAUFA DE LANGOSTINOS','' ,'Sillao','ml',15),
('CHAUFA DE LANGOSTINOS','' ,'Aceite vegetal','ml',10),
('CHAUFA DE PATO','' ,'Arroz blanco','g',250),
('CHAUFA DE PATO','' ,'Pato asado deshuesado','g',125),
('CHAUFA DE PATO','' ,'Huevos','unidades',1),
('CHAUFA DE PATO','' ,'Cebollita china','g',20),
('CHAUFA DE PATO','' ,'Sillao','ml',15),
('CHAUFA DE PATO','' ,'Aceite vegetal','ml',10),
('CHAUFA SAM SI','' ,'Arroz blanco','g',250),
('CHAUFA SAM SI','' ,'Pollo (Pechuga)','g',60),
('CHAUFA SAM SI','' ,'Chancho Asado','g',60),
('CHAUFA SAM SI','' ,'Langostino pelado','g',60),
('CHAUFA SAM SI','' ,'Huevos','unidades',1),
('CHAUFA SAM SI','' ,'Cebollita china','g',20),
('CHAUFA SAM SI','' ,'Sillao','ml',18),
('CHAUFA SAM SI','' ,'Aceite vegetal','ml',12),
('CARNE CON HONGOS Y VERDURAS','' ,'Carne de res','g',150),
('CARNE CON HONGOS Y VERDURAS','' ,'Champiñón','g',85),
('CARNE CON HONGOS Y VERDURAS','' ,'Verduras mixtas','g',120),
('CARNE CON HONGOS Y VERDURAS','' ,'Ajo','g',7),
('CARNE CON HONGOS Y VERDURAS','' ,'Sillao','ml',18),
('CARNE CON HONGOS Y VERDURAS','' ,'Aceite vegetal','ml',12),
('BALSAMINA CON CARNE Y TAUSI','' ,'Carne de res','g',145),
('BALSAMINA CON CARNE Y TAUSI','' ,'Balsamina','g',160),
('BALSAMINA CON CARNE Y TAUSI','' ,'Tausi','g',16),
('BALSAMINA CON CARNE Y TAUSI','' ,'Ajo','g',8),
('BALSAMINA CON CARNE Y TAUSI','' ,'Sillao','ml',14),
('BALSAMINA CON CARNE Y TAUSI','' ,'Aceite vegetal','ml',12),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Chancho Asado','g',150),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Frejolito chino','g',140),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Cebollita china','g',15),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Ajo','g',7),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Sillao','ml',15),
('CHANCHO ASADO CON FREJOLITO CHINO','' ,'Aceite vegetal','ml',12),
('CHANCHO ASADO CON TAMARINDO','' ,'Chancho Asado','g',160),
('CHANCHO ASADO CON TAMARINDO','' ,'Pulpa de tamarindo','g',35),
('CHANCHO ASADO CON TAMARINDO','' ,'Azúcar','g',12),
('CHANCHO ASADO CON TAMARINDO','' ,'Sillao','ml',12),
('CHANCHO ASADO CON TAMARINDO','' ,'Jengibre','g',5),
('CHANCHO ASADO CON TAMARINDO','' ,'Aceite vegetal','ml',7),
('CHANCHO ASADO CON VERDURAS AL AJO','' ,'Chancho Asado','g',150),
('CHANCHO ASADO CON VERDURAS AL AJO','' ,'Verduras mixtas','g',150),
('CHANCHO ASADO CON VERDURAS AL AJO','' ,'Ajo','g',12),
('CHANCHO ASADO CON VERDURAS AL AJO','' ,'Sillao','ml',14),
('CHANCHO ASADO CON VERDURAS AL AJO','' ,'Aceite vegetal','ml',12),
('CHICHARRÓN DE POLLO','' ,'Pollo (Pechuga)','g',185),
('CHICHARRÓN DE POLLO','' ,'Harina de trigo','g',45),
('CHICHARRÓN DE POLLO','' ,'Huevos','unidades',1),
('CHICHARRÓN DE POLLO','' ,'Ajo','g',6),
('CHICHARRÓN DE POLLO','' ,'Jengibre','g',5),
('CHICHARRÓN DE POLLO','' ,'Aceite vegetal','ml',30),
('CHOI SAN SALTEADO AL AJO','' ,'Choi san','g',220),
('CHOI SAN SALTEADO AL AJO','' ,'Ajo','g',11),
('CHOI SAN SALTEADO AL AJO','' ,'Sillao','ml',9),
('CHOI SAN SALTEADO AL AJO','' ,'Aceite vegetal','ml',12),
('CHOW MEIN CON CHANCHO ASADO','' ,'Fideos (Tallarín)','g',210),
('CHOW MEIN CON CHANCHO ASADO','' ,'Chancho Asado','g',120),
('CHOW MEIN CON CHANCHO ASADO','' ,'Verduras mixtas','g',130),
('CHOW MEIN CON CHANCHO ASADO','' ,'Sillao','ml',18),
('CHOW MEIN CON CHANCHO ASADO','' ,'Aceite vegetal','ml',14),
('FANSI CON LANGOSTINOS','' ,'Fideos fansi','g',180),
('FANSI CON LANGOSTINOS','' ,'Langostino pelado','g',145),
('FANSI CON LANGOSTINOS','' ,'Verduras mixtas','g',105),
('FANSI CON LANGOSTINOS','' ,'Jengibre','g',6),
('FANSI CON LANGOSTINOS','' ,'Sillao','ml',16),
('FANSI CON LANGOSTINOS','' ,'Aceite vegetal','ml',12),
('LOU MING CON CHANCHO ASADO','' ,'Fideos lou ming','g',200),
('LOU MING CON CHANCHO ASADO','' ,'Chancho Asado','g',145),
('LOU MING CON CHANCHO ASADO','' ,'Verduras mixtas','g',90),
('LOU MING CON CHANCHO ASADO','' ,'Sillao','ml',15),
('LOU MING CON CHANCHO ASADO','' ,'Aceite vegetal','ml',12),
('LOU MING CON HONGOS SALTEADO','' ,'Fideos lou ming','g',200),
('LOU MING CON HONGOS SALTEADO','' ,'Champiñón','g',145),
('LOU MING CON HONGOS SALTEADO','' ,'Verduras mixtas','g',80),
('LOU MING CON HONGOS SALTEADO','' ,'Ajo','g',7),
('LOU MING CON HONGOS SALTEADO','' ,'Sillao','ml',15),
('LOU MING CON HONGOS SALTEADO','' ,'Aceite vegetal','ml',12),
('MAPU TOFU PICANTE','' ,'Tofu firme','g',210),
('MAPU TOFU PICANTE','' ,'Carne de res','g',65),
('MAPU TOFU PICANTE','' ,'Tausi','g',14),
('MAPU TOFU PICANTE','' ,'Ají picante','g',10),
('MAPU TOFU PICANTE','' ,'Ajo','g',7),
('MAPU TOFU PICANTE','' ,'Aceite vegetal','ml',12),
('PESCADO CON TOFU','' ,'Filete de pescado','g',170),
('PESCADO CON TOFU','' ,'Tofu firme','g',145),
('PESCADO CON TOFU','' ,'Jengibre','g',8),
('PESCADO CON TOFU','' ,'Cebollita china','g',18),
('PESCADO CON TOFU','' ,'Sillao','ml',15),
('PESCADO CON TOFU','' ,'Aceite vegetal','ml',12),
('POLLO 5 SABORES','' ,'Pollo (Pechuga)','g',170),
('POLLO 5 SABORES','' ,'Verduras mixtas','g',95),
('POLLO 5 SABORES','' ,'Pulpa de tamarindo','g',24),
('POLLO 5 SABORES','' ,'Zumo de limón','ml',13),
('POLLO 5 SABORES','' ,'Azúcar','g',12),
('POLLO 5 SABORES','' ,'Ají picante','g',6),
('POLLO 5 SABORES','' ,'Sillao','ml',14),
('POLLO 5 SABORES','' ,'Aceite vegetal','ml',12),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Pollo (Pechuga)','g',165),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Verduras mixtas','g',135),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Tausi','g',15),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Ajo','g',8),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Jengibre','g',6),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Sillao','ml',14),
('POLLO EN TROZO CON TAUSI Y VERDURAS','' ,'Aceite vegetal','ml',12);

DELIMITER $$
CREATE PROCEDURE mk_cargar_recetas_propuestas()
SQL SECURITY INVOKER
BEGIN
    DECLARE v_id INT;
    DECLARE v_bloqueo INT;
    DECLARE v_fin BOOLEAN DEFAULT FALSE;
    DECLARE v_insumos INT DEFAULT 0;
    DECLARE v_recetas INT DEFAULT 0;
    DECLARE v_lineas INT DEFAULT 0;
    DECLARE propuestas CURSOR FOR
        SELECT DISTINCT p.id_platillo FROM platillo p
        JOIN mk_propuesta q ON q.plato=p.nombre AND q.presentacion=p.presentacion
        ORDER BY p.id_platillo;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin=TRUE;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    INSERT INTO insumo(nombre,unidad_medida)
    SELECT DISTINCT ingrediente,unidad FROM mk_propuesta q
    WHERE EXISTS (
        SELECT 1 FROM platillo p WHERE p.nombre=q.plato AND p.presentacion=q.presentacion
        AND NOT EXISTS(SELECT 1 FROM receta r WHERE r.id_platillo=p.id_platillo)
    )
    ORDER BY ingrediente
    ON DUPLICATE KEY UPDATE id_insumo=insumo.id_insumo;
    SET v_insumos=ROW_COUNT();
    OPEN propuestas;
    platos: LOOP
        FETCH propuestas INTO v_id;
        IF v_fin THEN LEAVE platos; END IF;
        SELECT id_platillo INTO v_bloqueo FROM platillo WHERE id_platillo=v_id FOR UPDATE;
        IF NOT EXISTS(SELECT 1 FROM receta WHERE id_platillo=v_id) THEN
            IF EXISTS(
                SELECT 1 FROM platillo p JOIN mk_propuesta q ON q.plato=p.nombre AND q.presentacion=p.presentacion
                LEFT JOIN insumo i ON i.nombre=q.ingrediente
                WHERE p.id_platillo=v_id AND (i.id_insumo IS NULL OR i.unidad_medida<>q.unidad)
            ) THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Un insumo existente usa otra unidad. Revise las unidades de las propuestas';
            END IF;
            INSERT INTO receta(id_platillo,id_insumo,cantidad_requerida)
            SELECT p.id_platillo,i.id_insumo,q.cantidad FROM platillo p
            JOIN mk_propuesta q ON q.plato=p.nombre AND q.presentacion=p.presentacion
            JOIN insumo i ON i.nombre=q.ingrediente WHERE p.id_platillo=v_id;
            SET v_lineas=v_lineas+ROW_COUNT();
            SET v_recetas=v_recetas+1;
        END IF;
    END LOOP;
    CLOSE propuestas;
    COMMIT;
    SELECT v_recetas AS recetas_nuevas,v_lineas AS lineas_nuevas,v_insumos AS insumos_nuevos;
END$$
DELIMITER ;

CALL mk_cargar_recetas_propuestas();
DROP PROCEDURE mk_cargar_recetas_propuestas;
DROP TEMPORARY TABLE mk_propuesta;

-- Existencias simuladas reservadas para 12 porciones de cada receta.
UPDATE insumo i
JOIN (
    SELECT id_insumo,SUM(cantidad_requerida * 12) AS cantidad
    FROM receta GROUP BY id_insumo
) r USING(id_insumo)
SET i.stock=GREATEST(i.stock,r.cantidad);


-- 6. Actores, ventas, atenciones, comandas y lista de espera
CREATE TEMPORARY TABLE mk_expo_personal (
    orden INT PRIMARY KEY,
    nombre VARCHAR(251) NOT NULL,
    rol VARCHAR(20) NOT NULL,
    usuario VARCHAR(100) NOT NULL UNIQUE,
    codigo VARCHAR(30) NOT NULL UNIQUE,
    id_persona INT UNIQUE,
    id_cuenta INT
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
INSERT INTO mk_expo_personal(orden,nombre,rol,usuario,codigo) VALUES
    (1, 'VILELA FARIAS FELIX', 'RECEPCIONISTA', 'expo.recepcion', 'EXP-R01'),
    (2, 'LOAYZA LOPEZ MARIA ANTONIETA', 'COCINA', 'expo.cocina', 'EXP-C01'),
    (3, 'HUANCA ALVA MARY FLOR', 'MOZO', 'expo.mozo1', 'EXP-M01'),
    (4, 'ESPINOZA ROMERO ELSA MARIA', 'MOZO', 'expo.mozo2', 'EXP-M02'),
    (5, 'NESTARES HILARIO WALTER RAUL', 'MOZO', 'expo.mozo3', 'EXP-M03');

CREATE TEMPORARY TABLE mk_expo_mesas(orden INT PRIMARY KEY,id_mesa INT NOT NULL UNIQUE);
CREATE TEMPORARY TABLE mk_expo_clientes(orden INT PRIMARY KEY,id_cliente INT NOT NULL UNIQUE);
CREATE TEMPORARY TABLE mk_expo_items(id_detalle INT PRIMARY KEY);
CREATE TEMPORARY TABLE mk_expo_consumo(id_insumo INT PRIMARY KEY,cantidad DECIMAL(18,3) NOT NULL);

DELIMITER $$
CREATE PROCEDURE mk_generar_exposicion()
SQL SECURITY INVOKER
lote: BEGIN
    DECLARE v_caja INT;
    DECLARE v_empleado_caja INT;
    DECLARE v_recepcion INT;
    DECLARE v_empleado_recepcion INT;
    DECLARE v_cocina INT;
    DECLARE v_mozo INT;
    DECLARE v_empleado_mozo INT;
    DECLARE v_ahora DATETIME DEFAULT CURRENT_TIMESTAMP;
    DECLARE v_inicio DATETIME;
    DECLARE v_confirmacion DATETIME;
    DECLARE v_estado_at DATETIME;
    DECLARE v_preparacion DATETIME;
    DECLARE v_listo DATETIME;
    DECLARE v_entrega DATETIME;
    DECLARE v_guardado DATETIME;
    DECLARE v_mesa INT;
    DECLARE v_cliente INT;
    DECLARE v_atencion INT;
    DECLARE v_pedido INT;
    DECLARE v_detalle INT;
    DECLARE v_pago INT;
    DECLARE v_plato1 INT;
    DECLARE v_plato2 INT;
    DECLARE v_plato INT;
    DECLARE v_total DECIMAL(18,2);
    DECLARE v_subtotal DECIMAL(18,2);
    DECLARE v_medio VARCHAR(10);
    DECLARE v_estado VARCHAR(15);
    DECLARE v_i INT DEFAULT 1;
    DECLARE v_j INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;

    -- Caja de demostración queda activa para historial y pendiente de contraseña.
    SELECT MIN(id_cuenta) INTO v_caja FROM cuenta_operador WHERE rol='CAJERO' AND activa=1;
    IF v_caja IS NULL THEN
        INSERT INTO persona(nombre,apellido) VALUES('Caja','de presentación');
        SET v_empleado_caja=LAST_INSERT_ID();
        INSERT INTO empleado(id_empleado,codigo_empleado,id_turno)
        VALUES(v_empleado_caja,'EXP-CA01',(SELECT MIN(id_turno) FROM turno));
        INSERT INTO cuenta_operador(id_empleado,nombre_usuario,hash_contrasena,rol,activa,requiere_cambio_clave)
        VALUES(v_empleado_caja,'expo.caja',CONCAT('EXPOSICION_PENDIENTE:',HEX(RANDOM_BYTES(32))),'CAJERO',1,1);
        SET v_caja=LAST_INSERT_ID();
        INSERT INTO evento_seguridad(id_cuenta_objetivo,tipo_evento,resultado)
        VALUES(v_caja,'ALTA_CUENTA','EXITO');
    ELSE
        SELECT id_empleado INTO v_empleado_caja FROM cuenta_operador WHERE id_cuenta=v_caja;
    END IF;

    SET v_plato1=(SELECT id_platillo FROM platillo WHERE nombre='ARROZ BLANCO' AND presentacion='' AND habilitado=1);
    SET v_plato2=(SELECT id_platillo FROM platillo WHERE nombre='CHAUFA CON VERDURAS' AND presentacion='' AND habilitado=1);
    IF v_plato1 IS NULL OR v_plato2 IS NULL
        OR NOT EXISTS(SELECT 1 FROM receta WHERE id_platillo=v_plato1)
        OR NOT EXISTS(SELECT 1 FROM receta WHERE id_platillo=v_plato2) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Faltan las recetas iniciales de la presentación';
    END IF;

    UPDATE mk_expo_personal e SET e.id_persona=(
        SELECT c.id_cliente FROM cliente c JOIN persona p ON p.id_persona=c.id_cliente
        WHERE CONCAT_WS(' ',p.nombre,p.apellido)=e.nombre AND p.tipo_documento='DNI' AND c.ruc IS NOT NULL
    );
    IF EXISTS(
        SELECT 1 FROM mk_expo_personal e LEFT JOIN cliente c ON c.id_cliente=e.id_persona
        WHERE c.id_cliente IS NULL OR c.activo=0
          OR EXISTS(SELECT 1 FROM cuenta_operador o WHERE o.id_empleado=e.id_persona OR o.nombre_usuario=e.usuario)
          OR EXISTS(SELECT 1 FROM empleado x WHERE x.id_empleado=e.id_persona OR x.codigo_empleado=e.codigo)
          OR EXISTS(SELECT 1 FROM atencion a WHERE a.id_cliente=e.id_persona AND a.estado='ABIERTA')
          OR EXISTS(SELECT 1 FROM lista_espera l WHERE l.id_cliente=e.id_persona AND l.estado='ESPERANDO')
          OR EXISTS(SELECT 1 FROM reserva_mesa r WHERE r.id_cliente=e.id_persona AND r.estado='ACTIVA')
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El personal previsto tiene cuenta, ficha laboral, visita pendiente o datos distintos. Revise la copia';
    END IF;
    IF EXISTS(SELECT 1 FROM comprobante WHERE tipo_comprobante='BOLETA' AND serie='BX32' AND numero BETWEEN 1 AND 4) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Los números de comprobante BX32 previstos para la exposición ya están en uso';
    END IF;

    INSERT INTO empleado(id_empleado,codigo_empleado,id_turno)
    SELECT id_persona,codigo,(SELECT MIN(id_turno) FROM turno) FROM mk_expo_personal ORDER BY orden;
    -- El valor aleatorio de bloqueo no es una contraseña ni un verificador aceptado.
    -- El administrador elegido después establece las temporales desde Operadores.
    INSERT INTO cuenta_operador(id_empleado,nombre_usuario,hash_contrasena,rol,activa,requiere_cambio_clave)
    SELECT id_persona,usuario,CONCAT('EXPOSICION_PENDIENTE:',HEX(RANDOM_BYTES(32))),rol,1,1
    FROM mk_expo_personal ORDER BY orden;
    UPDATE mk_expo_personal e JOIN cuenta_operador o ON o.id_empleado=e.id_persona SET e.id_cuenta=o.id_cuenta;
    INSERT INTO evento_seguridad(id_cuenta_objetivo,tipo_evento,resultado)
    SELECT id_cuenta,'ALTA_CUENTA','EXITO' FROM mk_expo_personal;
    UPDATE cliente c JOIN mk_expo_personal e ON e.id_persona=c.id_cliente SET c.activo=0;

    SELECT id_cuenta,id_persona INTO v_recepcion,v_empleado_recepcion FROM mk_expo_personal WHERE orden=1;
    SELECT id_cuenta INTO v_cocina FROM mk_expo_personal WHERE orden=2;
    INSERT INTO mk_expo_mesas
    SELECT ROW_NUMBER() OVER(ORDER BY numero_mesa),id_mesa
    FROM v_mesas WHERE estado='Disponible' AND capacidad>=2 ORDER BY numero_mesa LIMIT 7;
    INSERT INTO mk_expo_clientes
    SELECT ROW_NUMBER() OVER(ORDER BY c.id_cliente),c.id_cliente
    FROM cliente c JOIN persona p ON p.id_persona=c.id_cliente
    WHERE c.activo=1 AND p.tipo_documento='DNI' AND c.ruc IS NOT NULL
      AND NOT EXISTS(SELECT 1 FROM atencion a WHERE a.id_cliente=c.id_cliente AND a.estado='ABIERTA')
      AND NOT EXISTS(SELECT 1 FROM lista_espera l WHERE l.id_cliente=c.id_cliente AND l.estado='ESPERANDO')
      AND NOT EXISTS(SELECT 1 FROM reserva_mesa r WHERE r.id_cliente=c.id_cliente AND r.estado='ACTIVA')
    ORDER BY c.id_cliente LIMIT 9;
    IF (SELECT COUNT(*) FROM mk_expo_mesas)<7 OR (SELECT COUNT(*) FROM mk_expo_clientes)<9 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La exposición necesita 7 mesas disponibles y 9 clientes activos del padrón';
    END IF;

    WHILE v_i<=7 DO
        SELECT id_mesa INTO v_mesa FROM mk_expo_mesas WHERE orden=v_i;
        SELECT id_cliente INTO v_cliente FROM mk_expo_clientes WHERE orden=v_i;
        SELECT id_cuenta,id_persona INTO v_mozo,v_empleado_mozo
        FROM mk_expo_personal WHERE orden=3+MOD(v_i-1,3);
        SELECT id_mesa INTO v_mesa FROM mesa WHERE id_mesa=v_mesa FOR UPDATE;
        IF NOT EXISTS(SELECT 1 FROM v_mesas WHERE id_mesa=v_mesa AND estado='Disponible' AND capacidad>=2) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Una mesa prevista dejó de estar disponible';
        END IF;
        SET v_estado_at=CASE v_i
            WHEN 1 THEN TIMESTAMPADD(DAY,-2,v_ahora)
            WHEN 2 THEN TIMESTAMPADD(DAY,-1,v_ahora)
            WHEN 3 THEN GREATEST(TIMESTAMP(CURRENT_DATE),TIMESTAMPADD(MINUTE,-45,v_ahora))
            WHEN 4 THEN GREATEST(TIMESTAMP(CURRENT_DATE),TIMESTAMPADD(MINUTE,-15,v_ahora))
            ELSE v_ahora END;
        SET v_inicio=IF(v_i<=4,TIMESTAMPADD(MINUTE,-8,v_estado_at),
                       TIMESTAMPADD(MINUTE,-(24-v_i*2),v_ahora));
        SET v_confirmacion=TIMESTAMPADD(MINUTE,2,v_inicio);
        SET v_preparacion=TIMESTAMPADD(MINUTE,1,v_confirmacion);
        SET v_listo=TIMESTAMPADD(MINUTE,2,v_confirmacion);
        SET v_entrega=TIMESTAMPADD(MINUTE,3,v_confirmacion);
        INSERT INTO atencion(id_cliente,id_mesa,id_recepcionista,id_mozo,cantidad_personas,fecha_apertura)
        VALUES(v_cliente,v_mesa,v_empleado_recepcion,v_empleado_mozo,2,v_inicio);
        SET v_atencion=LAST_INSERT_ID();
        INSERT INTO pedido(id_atencion,id_empleado,fecha,estado)
        VALUES(v_atencion,v_empleado_mozo,v_confirmacion,'CONFIRMADO');
        SET v_pedido=LAST_INSERT_ID();
        INSERT INTO comanda(id_pedido,fecha_envio) VALUES(v_pedido,v_confirmacion);
        INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
        VALUES(v_recepcion,'ASIGNAR',v_inicio,v_atencion),(v_mozo,'CONFIRMAR',v_confirmacion,v_pedido);

        SET v_j=1;
        WHILE v_j<=2 DO
            SET v_plato=IF(v_j=1,v_plato1,v_plato2);
            SET v_estado=CASE
                WHEN v_i<=4 THEN 'ENTREGADO'
                WHEN v_i=5 THEN IF(v_j=1,'PENDIENTE','LISTO')
                WHEN v_i=6 THEN IF(v_j=1,'PREPARANDO','ENTREGADO')
                ELSE 'ENTREGADO' END;
            SET v_guardado=CASE v_estado
                WHEN 'ENTREGADO' THEN v_entrega WHEN 'LISTO' THEN v_listo
                WHEN 'PREPARANDO' THEN v_preparacion ELSE v_confirmacion END;
            INSERT INTO detalle_pedido(id_pedido,id_platillo,cantidad,precio_unitario,observaciones,estado_item,
                                       estacion_cocina,fecha_actualizacion)
            SELECT v_pedido,id_platillo,IF(v_j=1,1+MOD(v_i,2),1),precio,
                   CASE
                       WHEN v_i=6 AND v_j=1 THEN 'Recorrido guiado de la mesa 06'
                       ELSE CONCAT('Muestra · Atención ',v_i,' · Ítem ',v_j)
                   END,v_estado,estacion,v_guardado
            FROM platillo JOIN categoria USING(id_categoria) WHERE id_platillo=v_plato;
            SET v_detalle=LAST_INSERT_ID();
            INSERT INTO mk_expo_items VALUES(v_detalle);
            INSERT INTO consumo_insumo(id_detalle,id_insumo,cantidad)
            SELECT v_detalle,r.id_insumo,d.cantidad*r.cantidad_requerida
            FROM receta r JOIN detalle_pedido d USING(id_platillo) WHERE d.id_detalle=v_detalle;
            IF v_estado<>'PENDIENTE' THEN
                INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
                VALUES(v_cocina,'PREPARAR',v_preparacion,v_detalle);
            END IF;
            IF v_estado IN ('LISTO','ENTREGADO') THEN
                INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
                VALUES(v_cocina,'MARCAR_LISTO',v_listo,v_detalle);
            END IF;
            IF v_estado='ENTREGADO' THEN
                INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
                VALUES(v_mozo,'ENTREGAR',v_entrega,v_detalle);
            END IF;
            SET v_j=v_j+1;
        END WHILE;

        IF v_i<=4 THEN
            SELECT SUM(subtotal) INTO v_total FROM detalle_pedido WHERE id_pedido=v_pedido;
            SET v_subtotal=ROUND(v_total/1.18,2);
            SET v_medio=ELT(v_i,'EFECTIVO','TARJETA','YAPE','PLIN');
            INSERT INTO pago(id_atencion,id_cajero,monto,tipo_pago,monto_recibido,referencia_transaccion,fecha_pago)
            VALUES(v_atencion,v_empleado_caja,v_total,v_medio,IF(v_i=1,v_total+10,NULL),
                   IF(v_i=1,NULL,CONCAT('EXPO-BX32-',v_i)),v_estado_at);
            SET v_pago=LAST_INSERT_ID();
            INSERT INTO comprobante(id_pago,tipo_comprobante,serie,numero,fecha_emision,subtotal,igv)
            VALUES(v_pago,'BOLETA','BX32',v_i,v_estado_at,v_subtotal,v_total-v_subtotal);
            UPDATE atencion SET estado='CERRADA',fecha_cierre=v_estado_at WHERE id_atencion=v_atencion;
            INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
            VALUES(v_caja,'COBRAR',v_estado_at,v_pago);
        END IF;
        SET v_i=v_i+1;
    END WHILE;

    INSERT INTO mk_expo_consumo
    SELECT c.id_insumo,SUM(c.cantidad) FROM consumo_insumo c JOIN mk_expo_items i USING(id_detalle)
    GROUP BY c.id_insumo;
    IF EXISTS(
        SELECT 1 FROM insumo i JOIN mk_expo_consumo x USING(id_insumo)
        WHERE i.stock<x.cantidad
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El stock inicial no cubre los consumos de la presentación';
    END IF;
    UPDATE insumo i JOIN mk_expo_consumo x USING(id_insumo)
    SET i.stock=i.stock-x.cantidad;

    -- Se conservan dos grupos en espera para la demostración.
    SET v_i=8;
    WHILE v_i<=9 DO
        SELECT id_cliente INTO v_cliente FROM mk_expo_clientes WHERE orden=v_i;
        SET v_inicio=TIMESTAMPADD(MINUTE,-IF(v_i=8,8,4),v_ahora);
        INSERT INTO lista_espera(id_cliente,id_recepcionista,cantidad_personas,fecha_llegada)
        VALUES(v_cliente,v_empleado_recepcion,IF(v_i=8,10,9),v_inicio);
        SET v_atencion=LAST_INSERT_ID();
        INSERT INTO registro_operacion(id_cuenta,tipo_operacion,fecha_hora,id_registro_afectado)
        VALUES(v_recepcion,'REGISTRAR_ESPERA',v_inicio,v_atencion);
        SET v_i=v_i+1;
    END WHILE;

    COMMIT;

END$$
DELIMITER ;

CALL mk_generar_exposicion();
DROP PROCEDURE mk_generar_exposicion;
DROP TEMPORARY TABLE IF EXISTS mk_expo_personal,mk_expo_mesas,mk_expo_clientes,mk_expo_items,mk_expo_consumo;

-- 7. Rol MySQL y marca de instalación completa
CREATE ROLE IF NOT EXISTS 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_atenciones_abiertas TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_borradores TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_cancelaciones TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_clientes_verificacion TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_cobros TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_detalle_precuenta TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_disponibilidad_platillo TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_historial_mesa TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_historial_operador TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_insumos_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_kds TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_lista_espera TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_mesas TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_operadores TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_orientacion_espera TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_personal_sin_cuenta TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_precuenta TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_recetas_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_reservas_activas TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_turnos_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_ventas_diarias TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_ventas_por_hora TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_abrir_pedido TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_actualizar_item TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_asignar_mesa TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cambiar_clave TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cancelar_espera TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cancelar_item TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cancelar_reserva TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cerrar_sin_consumo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cobrar_atencion TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_configurar_platillo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_confirmar_pedido TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_crear_cuenta TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_desactivar_cuenta TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_descartar_borrador TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_editar_detalle TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_guardar_insumo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_habilitar_plato_cocina TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_obtener_credencial TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_reemplazar_receta TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_cliente TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_empleado TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_espera TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_evento_acceso TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_reservar_mesa TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_restablecer_clave TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_validar_sesion TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_insumo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_ajustar_stock TO 'masterk_exposicion_conexion';
-- Se continúa la serie del último comprobante de cada tipo que ya estaba en uso.
INSERT INTO serie_comprobante(tipo_comprobante,serie,siguiente)
SELECT x.tipo,x.serie,COALESCE(MAX(c.numero),0)+1
FROM (
    SELECT t.tipo,COALESCE(
        (SELECT serie FROM comprobante c WHERE c.tipo_comprobante=t.tipo
         ORDER BY fecha_emision DESC,id_comprobante DESC LIMIT 1),t.predeterminada
    ) AS serie
    FROM (SELECT 'BOLETA' AS tipo,'B001' AS predeterminada UNION ALL SELECT 'FACTURA','F001') t
) x LEFT JOIN comprobante c ON c.tipo_comprobante=x.tipo AND c.serie=x.serie
GROUP BY x.tipo,x.serie;

GRANT SELECT ON db_masterk_exposicion.v_mesas_atencion TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_categorias_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_unidades_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_series_app TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_reservar_mesa TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_asignar_mesas TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_asignar_mesa TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cobrar_atencion TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_ajustar_stock TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_insumo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_crear_platillo TO 'masterk_exposicion_conexion';
INSERT INTO mk_lotes_exposicion(codigo,ventas_cerradas,atenciones_abiertas,operadores_nuevos)
VALUES('MK_GERENCIA_32',4,3,6);
SELECT codigo,creado,ventas_cerradas,atenciones_abiertas,operadores_nuevos
FROM mk_lotes_exposicion WHERE codigo='MK_GERENCIA_32';
SET time_zone=@mk_zona_anterior;
SET @mk_zona_anterior=NULL;


-- Master Kong Final | objetos repetibles. Ejecutar con los puestos cerrados.
SET @mk_zona_anterior=@@session.time_zone;
SET time_zone='-05:00';

CREATE TABLE IF NOT EXISTS mk_version (
    codigo VARCHAR(50) PRIMARY KEY, instalada DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS plano_mesa (
    id_mesa INT PRIMARY KEY, sector VARCHAR(30) NOT NULL,
    x INT NOT NULL, y INT NOT NULL, ancho INT NOT NULL, alto INT NOT NULL,
    forma ENUM('REDONDA','RECTANGULAR') NOT NULL,
    maximo_admitido INT NOT NULL CHECK(maximo_admitido>0),
    FOREIGN KEY(id_mesa) REFERENCES mesa(id_mesa)
);
CREATE TABLE IF NOT EXISTS mesa_compatible (
    mesa_menor INT NOT NULL, mesa_mayor INT NOT NULL, habilitada BOOLEAN NOT NULL DEFAULT TRUE,
    criterio VARCHAR(180) NOT NULL, PRIMARY KEY(mesa_menor,mesa_mayor),
    CHECK(mesa_menor<mesa_mayor),
    FOREIGN KEY(mesa_menor) REFERENCES mesa(id_mesa),
    FOREIGN KEY(mesa_mayor) REFERENCES mesa(id_mesa)
);
CREATE TABLE IF NOT EXISTS espera_estimacion (
    id_estimacion BIGINT AUTO_INCREMENT PRIMARY KEY, id_espera INT NOT NULL,
    id_cuenta INT NOT NULL, minutos INT NOT NULL CHECK(minutos BETWEEN 0 AND 1440),
    fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY ix_estimacion_espera(id_espera,id_estimacion),
    FOREIGN KEY(id_espera) REFERENCES lista_espera(id_espera),
    FOREIGN KEY(id_cuenta) REFERENCES cuenta_operador(id_cuenta)
);
CREATE TABLE IF NOT EXISTS solicitud_anulacion (
    id_detalle INT PRIMARY KEY, solicitado_por INT NOT NULL,
    motivo VARCHAR(250) NOT NULL, fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY(id_detalle) REFERENCES detalle_pedido(id_detalle),
    FOREIGN KEY(solicitado_por) REFERENCES cuenta_operador(id_cuenta)
);
CREATE TABLE IF NOT EXISTS movimiento_insumo (
    id_movimiento BIGINT AUTO_INCREMENT PRIMARY KEY, id_insumo INT NOT NULL, id_cuenta INT NULL,
    fecha DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    tipo ENUM('APERTURA','ENTRADA','CONSUMO','CORRECCION','REVERSION') NOT NULL,
    referencia INT NULL, motivo VARCHAR(250) NULL, anterior DECIMAL(14,3) NOT NULL,
    posterior DECIMAL(14,3) NOT NULL,
    entrada DECIMAL(14,3) GENERATED ALWAYS AS(GREATEST(posterior-anterior,0)) STORED,
    salida DECIMAL(14,3) GENERATED ALWAYS AS(GREATEST(anterior-posterior,0)) STORED,
    FOREIGN KEY(id_insumo) REFERENCES insumo(id_insumo),
    FOREIGN KEY(id_cuenta) REFERENCES cuenta_operador(id_cuenta),
    KEY ix_movimiento_insumo_fecha(id_insumo,fecha,id_movimiento)
);
CREATE TABLE IF NOT EXISTS configuracion_kds (
    id INT PRIMARY KEY CHECK(id=1), aviso INT NOT NULL, limite INT NOT NULL,
    CHECK(aviso BETWEEN 1 AND 1439 AND limite BETWEEN aviso+1 AND 1440)
);

ALTER TABLE registro_operacion MODIFY tipo_operacion ENUM('REGISTRAR_CLIENTE','REGISTRAR_ESPERA','CANCELAR_ESPERA',
        'RESERVAR','CANCELAR_RESERVA','ASIGNAR','CERRAR_SIN_CONSUMO',
        'CONFIRMAR','DESCARTAR','PREPARAR','MARCAR_LISTO','ENTREGAR','COBRAR',
        'AJUSTAR_INSUMO','CONFIGURAR_PLATILLO','ACTUALIZAR_RECETA','ENTRADA_INSUMO','SOLICITAR_ANULACION','AUTORIZAR_ANULACION','ESTIMAR_ESPERA','EDITAR_TELEFONO','CONFIGURAR_KDS','OTORGAR_COBERTURA','REVOCAR_COBERTURA','REGISTRAR_EMPLEADO','CREAR_CUENTA','RESTABLECER_CLAVE','DESACTIVAR_CUENTA','ABRIR_PEDIDO','EDITAR_DETALLE') NOT NULL;

CREATE OR REPLACE VIEW v_plano_mesas AS
SELECT v.*,p.sector,p.x,p.y,p.ancho,p.alto,p.forma,
COALESCE(p.maximo_admitido,v.capacidad) AS maximo_admitido
FROM v_mesas v LEFT JOIN plano_mesa p USING(id_mesa);
CREATE OR REPLACE VIEW v_mesas_compatibles AS
SELECT mesa_menor,mesa_mayor FROM mesa_compatible WHERE habilitada=1;
CREATE OR REPLACE VIEW v_espera_operativa AS
SELECT v.*,e.minutos AS minutos_informados,
TIMESTAMPADD(MINUTE,e.minutos,v.fecha_llegada) AS hora_estimada,
GREATEST(0,TIMESTAMPDIFF(MINUTE,v.fecha_llegada,NOW())) AS transcurridos,
CASE WHEN e.minutos IS NULL THEN 'Sin estimación'
     WHEN NOW()>TIMESTAMPADD(MINUTE,e.minutos,v.fecha_llegada) THEN 'Plazo superado'
     ELSE 'En plazo' END AS plazo
FROM v_lista_espera v LEFT JOIN espera_estimacion e ON e.id_estimacion=(
 SELECT MAX(x.id_estimacion) FROM espera_estimacion x WHERE x.id_espera=v.id_espera);
CREATE OR REPLACE VIEW v_anulaciones_operativas AS
SELECT d.id_detalle,ma.mesas,p.id_atencion,t.nombre AS plato,d.cantidad,
COALESCE(s.motivo,c.motivo) AS motivo,sol.nombre_usuario AS solicitante,s.fecha AS solicitado,
aut.nombre_usuario AS autorizado_por,c.fecha AS autorizado,
CASE WHEN c.id_detalle IS NOT NULL THEN 'Anulado'
     WHEN d.estado_item='PENDIENTE' AND a.estado='ABIERTA' THEN 'Por autorizar'
     ELSE 'Bloqueada: preparación iniciada o atención cerrada' END AS estado,
a.id_mozo,p.id_pedido,COALESCE(c.fecha,s.fecha) AS ultima_fecha
FROM detalle_pedido d JOIN platillo t USING(id_platillo)
JOIN pedido p USING(id_pedido) JOIN atencion a USING(id_atencion)
JOIN v_mesas_atencion ma USING(id_atencion)
LEFT JOIN solicitud_anulacion s USING(id_detalle)
LEFT JOIN cancelacion_item c USING(id_detalle)
LEFT JOIN cuenta_operador sol ON sol.id_cuenta=s.solicitado_por
LEFT JOIN cuenta_operador aut ON aut.id_cuenta=c.id_cuenta
WHERE s.id_detalle IS NOT NULL OR c.id_detalle IS NOT NULL;
CREATE OR REPLACE VIEW v_kardex_app AS
SELECT m.id_movimiento,m.id_insumo,m.fecha,m.tipo,m.referencia,m.motivo,
COALESCE(o.nombre_usuario,'Apertura de datos') AS operador,m.entrada,m.salida,m.anterior,m.posterior
FROM movimiento_insumo m LEFT JOIN cuenta_operador o USING(id_cuenta);
CREATE OR REPLACE VIEW v_configuracion_kds AS
SELECT aviso,limite FROM configuracion_kds WHERE id=1;
CREATE OR REPLACE VIEW v_comensales_app AS
SELECT DATE(fecha_cierre) AS dia,SUM(cantidad_personas) AS comensales
FROM atencion WHERE estado='CERRADA' GROUP BY DATE(fecha_cierre);
CREATE OR REPLACE VIEW v_platos_vendidos AS
SELECT DATE(p.fecha_pago) AS dia,d.id_platillo,d.nombre,d.presentacion,SUM(d.cantidad) AS unidades
FROM pago p JOIN v_detalle_precuenta d USING(id_atencion)
GROUP BY DATE(p.fecha_pago),d.id_platillo,d.nombre,d.presentacion;
CREATE OR REPLACE VIEW v_ventas_cuadre AS
SELECT id_atencion,fecha_pago,tipo_pago,total,tipo_comprobante,serie,numero,referencia_transaccion
FROM v_cobros;
CREATE OR REPLACE VIEW v_titular_factura AS
SELECT c.ruc,c.razon_social,c.direccion_fiscal
FROM comprobante c WHERE c.tipo_comprobante='FACTURA' AND c.id_comprobante=(
 SELECT x.id_comprobante FROM comprobante x WHERE x.ruc=c.ruc AND x.tipo_comprobante='FACTURA'
 ORDER BY x.fecha_emision DESC,x.id_comprobante DESC LIMIT 1);
CREATE OR REPLACE VIEW v_orientacion_espera AS
SELECT e.id_espera,
 (SELECT MIN(m.numero_mesa) FROM v_plano_mesas m WHERE m.estado='Disponible' AND m.maximo_admitido>=e.cantidad_personas) AS mesa_sugerida,
 CASE WHEN EXISTS(SELECT 1 FROM v_plano_mesas m WHERE m.estado='Disponible' AND m.maximo_admitido>=e.cantidad_personas)
        OR EXISTS(SELECT 1 FROM v_mesas_compatibles c JOIN v_plano_mesas m ON m.id_mesa=c.mesa_menor
                    JOIN v_plano_mesas s ON s.id_mesa=c.mesa_mayor
                  WHERE m.estado='Disponible' AND s.estado='Disponible'
                    AND m.maximo_admitido+s.maximo_admitido>=e.cantidad_personas) THEN 0
 ELSE NULL END AS minutos_estimados
FROM lista_espera e WHERE e.estado='ESPERANDO' ;

DELIMITER $$
DROP PROCEDURE IF EXISTS sp_reservar_mesa$$
CREATE PROCEDURE sp_reservar_mesa(
    IN p_cuenta INT, IN p_mesa INT, IN p_cliente INT, IN p_personas INT, IN p_espera INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_capacidad INT;
    DECLARE v_reserva INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT capacidad INTO v_capacidad FROM mesa WHERE id_mesa=p_mesa FOR UPDATE;
    SET v_capacidad=COALESCE((SELECT maximo_admitido FROM plano_mesa WHERE id_mesa=p_mesa),v_capacidad);
    IF v_capacidad IS NULL OR p_personas IS NULL OR p_personas NOT BETWEEN 1 AND v_capacidad
        OR EXISTS (SELECT 1 FROM atencion WHERE p_mesa IN(mesa_activa,mesa_secundaria_activa))
        OR EXISTS (SELECT 1 FROM reserva_mesa WHERE mesa_reservada=p_mesa) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Mesa no disponible o no apta para el tamaño del grupo';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El cliente no está activo';
    END IF;
    CALL sp_validar_espera(p_espera,p_cliente,p_personas);
    IF EXISTS (SELECT 1 FROM reserva_mesa WHERE espera_reservada=p_espera) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo ya tiene una reserva activa';
    END IF;
    INSERT INTO reserva_mesa(id_mesa,id_cliente,id_recepcionista,id_espera,cantidad_personas)
    VALUES(p_mesa,p_cliente,v_recepcion,p_espera,p_personas);
    SET v_reserva=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'RESERVAR',v_reserva);
    COMMIT;
    SELECT v_reserva AS id_reserva;
END$$
DROP PROCEDURE IF EXISTS sp_asignar_mesas$$
CREATE PROCEDURE sp_asignar_mesas(
    IN p_cuenta INT, IN p_mesa INT, IN p_segunda INT, IN p_cliente INT, IN p_mozo INT, IN p_personas INT, IN p_espera INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_mozo INT;
    DECLARE v_capacidad INT;
    DECLARE v_primera_capacidad INT;
    DECLARE v_segunda_capacidad INT;
    DECLARE v_capacidad_menor INT;
    DECLARE v_capacidad_mayor INT;
    DECLARE v_atencion INT;
    DECLARE v_mesa_bloqueada INT;
    DECLARE v_numero_bloqueado INT;
    DECLARE v_mensaje VARCHAR(128);
    DECLARE v_reserva INT;
    DECLARE v_cliente_reserva INT;
    DECLARE v_personas_reserva INT;
    DECLARE v_espera_reserva INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    SELECT o.id_empleado INTO v_mozo FROM cuenta_operador o
    WHERE o.id_empleado=p_mozo AND o.activa=1 AND o.requiere_cambio_clave=0
      AND (o.rol='MOZO' OR (o.rol IN ('RECEPCIONISTA','CAJERO') AND EXISTS (
         SELECT 1 FROM cobertura_puesto c WHERE c.id_cuenta=o.id_cuenta AND c.puesto='MOZO'
           AND c.revocada_utc IS NULL AND c.desde_utc<=UTC_TIMESTAMP(6) AND c.hasta_utc>UTC_TIMESTAMP(6) FOR SHARE
      ))) FOR SHARE;
    IF v_mozo IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un mozo con cuenta activa';
    END IF;
    IF p_mesa IS NULL OR p_mesa=p_segunda THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Elija una o dos mesas distintas';
    END IF;
    -- La reserva y la asignación bloquean filas de mesa. Para parejas, el orden siempre es ascendente.
    SELECT capacidad INTO v_capacidad_menor FROM mesa
    WHERE id_mesa=IF(p_segunda IS NULL,p_mesa,LEAST(p_mesa,p_segunda)) FOR UPDATE;
    IF p_segunda IS NOT NULL THEN
        SELECT capacidad INTO v_capacidad_mayor FROM mesa
        WHERE id_mesa=GREATEST(p_mesa,p_segunda) FOR UPDATE;
    END IF;
    SET v_primera_capacidad=IF(p_segunda IS NULL OR p_mesa<p_segunda,v_capacidad_menor,v_capacidad_mayor);
    SET v_segunda_capacidad=IF(p_segunda IS NULL,0,IF(p_mesa<p_segunda,v_capacidad_mayor,v_capacidad_menor));
    IF v_primera_capacidad IS NULL OR v_segunda_capacidad IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Una de las mesas seleccionadas no existe. Actualice el plano';
    END IF;
    SELECT MIN(m.numero_mesa) INTO v_mesa_bloqueada FROM mesa m
    WHERE m.id_mesa IN (p_mesa,p_segunda)
      AND (EXISTS (SELECT 1 FROM atencion a WHERE m.id_mesa IN (a.mesa_activa,a.mesa_secundaria_activa))
           OR (p_segunda IS NOT NULL AND EXISTS
               (SELECT 1 FROM reserva_mesa r WHERE r.mesa_reservada=m.id_mesa)));
    IF v_mesa_bloqueada IS NOT NULL THEN
        SET v_mensaje=CONCAT('La mesa ',LPAD(v_mesa_bloqueada,2,'0'),' ya no está disponible. Elija otra');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
    END IF;
    IF p_segunda IS NOT NULL AND NOT EXISTS(
        SELECT 1 FROM mesa_compatible WHERE mesa_menor=LEAST(p_mesa,p_segunda)
            AND mesa_mayor=GREATEST(p_mesa,p_segunda) AND habilitada=1
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Estas mesas no se pueden unir en el plano. Elija una pareja compatible';
    END IF;
    SET v_capacidad=COALESCE((SELECT maximo_admitido FROM plano_mesa WHERE id_mesa=p_mesa),v_primera_capacidad)
       +COALESCE((SELECT maximo_admitido FROM plano_mesa WHERE id_mesa=p_segunda),v_segunda_capacidad);
    IF p_personas IS NULL OR p_personas NOT BETWEEN 1 AND v_capacidad THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La combinación seleccionada tiene capacidad insuficiente';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El cliente no está activo';
    END IF;
    SELECT id_reserva,id_cliente,cantidad_personas,id_espera
    INTO v_reserva,v_cliente_reserva,v_personas_reserva,v_espera_reserva
    FROM reserva_mesa WHERE mesa_reservada=p_mesa FOR UPDATE;
    IF v_reserva IS NOT NULL AND (p_segunda IS NOT NULL OR v_cliente_reserva<>p_cliente OR v_personas_reserva<>p_personas
        OR NOT (v_espera_reserva <=> p_espera)) THEN
        SELECT numero_mesa INTO v_numero_bloqueado FROM mesa WHERE id_mesa=p_mesa;
        SET v_mensaje=CONCAT('La mesa ',LPAD(v_numero_bloqueado,2,'0'),' está reservada para otro grupo');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
    END IF;
    CALL sp_validar_espera(p_espera,p_cliente,p_personas);
    IF EXISTS (SELECT 1 FROM reserva_mesa
               WHERE espera_reservada=p_espera AND id_mesa<>p_mesa) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo tiene una reserva en otra mesa';
    END IF;
    IF p_espera IS NOT NULL THEN
        UPDATE lista_espera SET estado='ATENDIDA' WHERE id_espera=p_espera;
    END IF;
    IF v_reserva IS NOT NULL THEN
        UPDATE reserva_mesa SET estado='ATENDIDA',fecha_cierre=CURRENT_TIMESTAMP WHERE id_reserva=v_reserva;
    END IF;
    INSERT INTO atencion(id_cliente,id_mesa,id_mesa_secundaria,id_recepcionista,id_mozo,id_espera,id_reserva,cantidad_personas)
    VALUES(p_cliente,p_mesa,p_segunda,v_recepcion,v_mozo,p_espera,v_reserva,p_personas);
    SET v_atencion=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'ASIGNAR',v_atencion);
    COMMIT;
    SELECT v_atencion AS id_atencion;
END$$
DROP PROCEDURE IF EXISTS sp_espera_estimar$$
CREATE PROCEDURE sp_espera_estimar(IN cuenta INT,IN espera INT,IN minutos INT)
BEGIN
    DECLARE recepcion INT;
    DECLARE estado_actual VARCHAR(15);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'RECEPCIONISTA',recepcion);
    SELECT estado INTO estado_actual FROM lista_espera WHERE id_espera=espera FOR UPDATE;
    IF COALESCE(estado_actual,'')<>'ESPERANDO' OR minutos IS NULL OR minutos NOT BETWEEN 0 AND 1440 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo debe estar en espera. Indique de 0 a 1440 minutos';
    END IF;
    INSERT INTO espera_estimacion(id_espera,id_cuenta,minutos) VALUES(espera,cuenta,minutos);
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'ESTIMAR_ESPERA',espera);
    COMMIT;
END$$
DROP PROCEDURE IF EXISTS sp_espera_registrar$$
CREATE PROCEDURE sp_espera_registrar(IN p_cuenta INT, IN p_cliente INT, IN p_personas INT,IN p_minutos INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_recepcion INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'RECEPCIONISTA',v_recepcion);
    IF p_personas IS NULL OR p_personas<1 OR NOT EXISTS (
        SELECT 1 FROM cliente WHERE id_cliente=p_cliente AND activo=1
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un cliente activo y la cantidad de personas';
    END IF;
    IF EXISTS (SELECT 1 FROM lista_espera WHERE cliente_en_espera=p_cliente) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El grupo ya está en la lista de espera';
    END IF;
    INSERT INTO lista_espera(id_cliente,id_recepcionista,cantidad_personas)
    VALUES(p_cliente,v_recepcion,p_personas);
    SET v_id=LAST_INSERT_ID();
    IF p_minutos IS NULL OR p_minutos NOT BETWEEN 0 AND 1440 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique de 0 a 1440 minutos de espera';
    END IF;
    INSERT INTO espera_estimacion(id_espera,id_cuenta,minutos) VALUES(v_id,p_cuenta,p_minutos);
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'REGISTRAR_ESPERA',v_id);
    COMMIT;
    SELECT v_id AS id_espera;
END$$
DROP PROCEDURE IF EXISTS sp_cliente_telefono$$
CREATE PROCEDURE sp_cliente_telefono(IN cuenta INT,IN cliente_id INT,IN numero VARCHAR(30))
BEGIN
    DECLARE recepcion INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'RECEPCIONISTA',recepcion);
    IF NOT EXISTS(SELECT 1 FROM cliente WHERE id_cliente=cliente_id AND activo=1) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione un cliente activo';
    END IF;
    CALL sp_validar_telefono_entrada(numero);
    UPDATE persona SET telefono=NULLIF(numero,'') WHERE id_persona=cliente_id;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'EDITAR_TELEFONO',cliente_id);
    COMMIT;
END$$
DROP PROCEDURE IF EXISTS sp_kds_umbrales$$
CREATE PROCEDURE sp_kds_umbrales(IN cuenta INT,IN aviso_min INT,IN limite_min INT)
BEGIN
    DECLARE admin_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'ADMINISTRADOR',admin_id);
    IF aviso_min IS NULL OR limite_min IS NULL OR aviso_min<1 OR limite_min<=aviso_min OR limite_min>1440 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique un aviso positivo y un límite posterior de hasta 1440 minutos';
    END IF;
    UPDATE configuracion_kds SET aviso=aviso_min,limite=limite_min WHERE id=1;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'CONFIGURAR_KDS',1);
    COMMIT;
END$$
DROP PROCEDURE IF EXISTS sp_entregar_lote$$
CREATE PROCEDURE sp_entregar_lote(IN cuenta INT,IN atencion_id INT,IN items JSON)
BEGIN
    DECLARE mozo_id INT;
    DECLARE asignado INT;
    DECLARE cantidad INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF items IS NULL OR JSON_TYPE(items)<>'ARRAY' OR JSON_LENGTH(items) NOT BETWEEN 1 AND 250 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione entre 1 y 250 platos listos de la atención';
    END IF;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'MOZO',mozo_id);
    SELECT id_mozo INTO asignado FROM atencion WHERE id_atencion=atencion_id AND estado='ABIERTA' FOR UPDATE;
    IF asignado IS NULL OR asignado<>mozo_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La atención no está abierta o no pertenece al mozo';
    END IF;
    UPDATE detalle_pedido d JOIN pedido p USING(id_pedido)
    JOIN JSON_TABLE(items,'$[*]' COLUMNS(id INT PATH '$' ERROR ON EMPTY ERROR ON ERROR)) j ON j.id=d.id_detalle
    SET d.estado_item='ENTREGADO'
    WHERE p.id_atencion=atencion_id AND p.estado='CONFIRMADO' AND d.estado_item='LISTO'
      AND NOT EXISTS(SELECT 1 FROM cancelacion_item c WHERE c.id_detalle=d.id_detalle);
    SET cantidad=ROW_COUNT();
    IF cantidad<>JSON_LENGTH(items) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Algún plato no está listo, se repitió o pertenece a otra atención. Actualice la lista';
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    SELECT cuenta,'ENTREGAR',j.id FROM JSON_TABLE(items,'$[*]' COLUMNS(id INT PATH '$')) j;
    COMMIT;
    SELECT cantidad AS entregados;
END$$
DROP PROCEDURE IF EXISTS sp_solicitar_anulacion$$
CREATE PROCEDURE sp_solicitar_anulacion(IN cuenta INT,IN detalle INT,IN razon VARCHAR(250))
BEGIN
    DECLARE mozo_id INT;
    DECLARE atencion_id INT;
    DECLARE asignado INT;
    DECLARE estado_plato VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'MOZO',mozo_id);
    SELECT p.id_atencion INTO atencion_id FROM detalle_pedido d JOIN pedido p USING(id_pedido)
    WHERE d.id_detalle=detalle AND p.estado='CONFIRMADO';
    SELECT id_mozo INTO asignado FROM atencion WHERE id_atencion=atencion_id AND estado='ABIERTA' FOR UPDATE;
    SELECT estado_item INTO estado_plato FROM detalle_pedido WHERE id_detalle=detalle FOR UPDATE;
    IF asignado IS NULL OR asignado<>mozo_id OR COALESCE(estado_plato,'')<>'PENDIENTE'
       OR EXISTS(SELECT 1 FROM cancelacion_item WHERE id_detalle=detalle) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Solo se puede solicitar la anulación de un plato pendiente de preparación de su atención';
    END IF;
    IF COALESCE(TRIM(razon),'')='' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique el motivo de la solicitud';
    END IF;
    IF EXISTS(SELECT 1 FROM solicitud_anulacion WHERE id_detalle=detalle) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ya existe una solicitud para este plato';
    END IF;
    INSERT INTO solicitud_anulacion(id_detalle,solicitado_por,motivo) VALUES(detalle,cuenta,TRIM(razon));
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'SOLICITAR_ANULACION',detalle);
    COMMIT;
END$$
DROP PROCEDURE IF EXISTS sp_movimiento_stock$$
CREATE PROCEDURE sp_movimiento_stock(IN cuenta INT,IN insumo_id INT,IN saldo_nuevo DECIMAL(14,3),
    IN variacion DECIMAL(14,3),IN clase VARCHAR(12),IN referencia_id INT,IN detalle_motivo VARCHAR(250))
BEGIN
    DECLARE saldo DECIMAL(14,3);
    DECLARE saldo_final DECIMAL(14,3);
    SELECT stock INTO saldo FROM insumo WHERE id_insumo=insumo_id FOR UPDATE;
    IF saldo IS NULL THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El insumo no existe'; END IF;
    SET saldo_final=COALESCE(saldo_nuevo,saldo+COALESCE(variacion,0));
    UPDATE insumo SET stock=saldo_final WHERE id_insumo=insumo_id;
    INSERT INTO movimiento_insumo(id_insumo,id_cuenta,tipo,referencia,motivo,anterior,posterior)
    VALUES(insumo_id,cuenta,clase,referencia_id,detalle_motivo,saldo,saldo_final);
END$$
DROP PROCEDURE IF EXISTS sp_confirmar_pedido$$
CREATE PROCEDURE sp_confirmar_pedido(IN p_cuenta INT, IN p_pedido INT)
SQL SECURITY DEFINER
confirmacion: BEGIN
    DECLARE v_atencion INT;
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_atencion_estado VARCHAR(12);
    DECLARE v_pedido_estado VARCHAR(15);
    DECLARE v_comanda INT;
    DECLARE v_mensaje VARCHAR(128);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_atencion INTO v_atencion FROM pedido WHERE id_pedido=p_pedido;
    SELECT id_mozo,estado INTO v_asignado,v_atencion_estado
    FROM atencion WHERE id_atencion=v_atencion FOR UPDATE;
    SELECT estado INTO v_pedido_estado FROM pedido WHERE id_pedido=p_pedido FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido no pertenece a una atención del mozo';
    END IF;
    IF v_pedido_estado='CONFIRMADO' THEN
        SELECT id_comanda INTO v_comanda FROM comanda WHERE id_pedido=p_pedido;
        COMMIT;
        SELECT v_comanda AS id_comanda;
        LEAVE confirmacion;
    END IF;
    IF v_atencion_estado<>'ABIERTA' OR COALESCE(v_pedido_estado,'')<>'BORRADOR'
        OR NOT EXISTS (SELECT 1 FROM detalle_pedido WHERE id_pedido=p_pedido) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido debe ser un borrador con platos y una atención abierta';
    END IF;

    IF EXISTS (
        SELECT id_platillo FROM detalle_pedido WHERE id_pedido=p_pedido
        GROUP BY id_platillo HAVING SUM(cantidad)>10
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Puedes pedir hasta 10 unidades de este platillo por pedido';
    END IF;

    -- Los cambios de receta y habilitación toman bloqueo exclusivo en el
    -- platillo. Bloquear en orden mantiene una sola versión para el consumo.
    BEGIN
        DECLARE v_fin BOOLEAN DEFAULT FALSE;
        DECLARE v_platillo INT;
        DECLARE v_nombre VARCHAR(150);
        DECLARE v_habilitado BOOLEAN;
        DECLARE cur_platillos CURSOR FOR
            SELECT DISTINCT id_platillo FROM detalle_pedido WHERE id_pedido=p_pedido ORDER BY id_platillo;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin=TRUE;
        OPEN cur_platillos;
        escanear_platillos: LOOP
            FETCH cur_platillos INTO v_platillo;
            IF v_fin THEN LEAVE escanear_platillos; END IF;
            SELECT nombre,habilitado INTO v_nombre,v_habilitado
            FROM platillo WHERE id_platillo=v_platillo FOR SHARE;
            IF v_habilitado=0 OR NOT EXISTS (SELECT 1 FROM receta WHERE id_platillo=v_platillo) THEN
                SET v_mensaje=LEFT(CONCAT(IF(v_habilitado=0,'Producto deshabilitado: ','Producto sin receta: '),
                                          v_nombre),128);
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
            END IF;
        END LOOP;
        CLOSE cur_platillos;
    END;

    -- El orden de bloqueo por insumo es común para todos los mozos.
    -- Se adquiere el bloqueo exclusivo antes de insertar el consumo y su FK.
    -- La suma cubre también los platos que comparten un ingrediente.
    BEGIN
        DECLARE v_fin BOOLEAN DEFAULT FALSE;
        DECLARE v_insumo INT;
        DECLARE v_requerido DECIMAL(24,3);
        DECLARE v_stock DECIMAL(14,3);
        DECLARE v_plato VARCHAR(150);
        DECLARE cur_insumos CURSOR FOR
            SELECT r.id_insumo,SUM(d.cantidad*r.cantidad_requerida)
            FROM detalle_pedido d JOIN receta r USING (id_platillo)
            WHERE d.id_pedido=p_pedido GROUP BY r.id_insumo ORDER BY r.id_insumo;
        DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_fin=TRUE;
        OPEN cur_insumos;
        verificar_insumos: LOOP
            FETCH cur_insumos INTO v_insumo,v_requerido;
            IF v_fin THEN LEAVE verificar_insumos; END IF;
            SELECT stock INTO v_stock FROM insumo WHERE id_insumo=v_insumo FOR UPDATE;
            IF v_stock<v_requerido THEN
                SELECT MIN(t.nombre) INTO v_plato FROM detalle_pedido d
                JOIN platillo t ON t.id_platillo=d.id_platillo
                JOIN receta r ON r.id_platillo=d.id_platillo
                WHERE d.id_pedido=p_pedido AND r.id_insumo=v_insumo;
                SET v_mensaje=LEFT(CONCAT('Stock insuficiente para: ',v_plato),128);
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
            END IF;
            CALL sp_movimiento_stock(p_cuenta,v_insumo,NULL,-v_requerido,'CONSUMO',p_pedido,NULL);
        END LOOP;
        CLOSE cur_insumos;
    END;

    INSERT INTO consumo_insumo(id_detalle,id_insumo,cantidad)
    SELECT d.id_detalle,r.id_insumo,d.cantidad*r.cantidad_requerida
    FROM detalle_pedido d JOIN receta r USING (id_platillo) WHERE d.id_pedido=p_pedido;

    UPDATE pedido SET estado='CONFIRMADO' WHERE id_pedido=p_pedido;
    INSERT INTO comanda(id_pedido) VALUES(p_pedido);
    SET v_comanda=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CONFIRMAR',p_pedido);
    COMMIT;
    SELECT v_comanda AS id_comanda;
END$$
DROP PROCEDURE IF EXISTS sp_cancelar_item$$
CREATE PROCEDURE sp_cancelar_item(IN cuenta INT, IN detalle INT, IN razon VARCHAR(250))
BEGIN
 DECLARE empleado_admin INT;
 DECLARE atencion_id INT;
 DECLARE estado_atencion VARCHAR(20);
 DECLARE estado_plato VARCHAR(20);
 DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
 SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
 START TRANSACTION;
 CALL sp_requerir_rol(cuenta,'ADMINISTRADOR',empleado_admin);
 SELECT p.id_atencion INTO atencion_id FROM detalle_pedido d JOIN pedido p USING(id_pedido)
 WHERE d.id_detalle=detalle AND p.estado='CONFIRMADO';
 SELECT estado INTO estado_atencion FROM atencion WHERE id_atencion=atencion_id FOR UPDATE;
 SELECT estado_item INTO estado_plato FROM detalle_pedido WHERE id_detalle=detalle FOR UPDATE;
 IF COALESCE(estado_atencion,'')<>'ABIERTA' OR COALESCE(estado_plato,'')<>'PENDIENTE'
 OR NOT EXISTS(SELECT 1 FROM solicitud_anulacion WHERE id_detalle=detalle) OR EXISTS(SELECT 1 FROM cancelacion_item WHERE id_detalle=detalle) THEN
 SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La anulación requiere solicitud y un plato aún pendiente de preparación';
 END IF;
 INSERT INTO cancelacion_item(id_detalle,id_cuenta,motivo)
 SELECT detalle,cuenta,motivo FROM solicitud_anulacion WHERE id_detalle=detalle;
 BEGIN
    DECLARE fin BOOLEAN DEFAULT FALSE;
    DECLARE insumo_id INT;
    DECLARE devolver DECIMAL(14,3);
    DECLARE consumos CURSOR FOR SELECT id_insumo,cantidad FROM consumo_insumo WHERE id_detalle=detalle ORDER BY id_insumo;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET fin=TRUE;
    OPEN consumos;
    recorrer: LOOP
       FETCH consumos INTO insumo_id,devolver;
       IF fin THEN LEAVE recorrer; END IF;
       CALL sp_movimiento_stock(cuenta,insumo_id,NULL,devolver,'REVERSION',detalle,'Anulación autorizada');
    END LOOP;
    CLOSE consumos;
 END;
 INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'AUTORIZAR_ANULACION',detalle);
 COMMIT;
END$$
DROP PROCEDURE IF EXISTS sp_registrar_entrada$$
CREATE PROCEDURE sp_registrar_entrada(IN cuenta INT,IN insumo_id INT,IN cantidad DECIMAL(14,3),IN razon VARCHAR(250))
BEGIN
    DECLARE admin_id INT;
    DECLARE saldo_registrado DECIMAL(14,3);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    IF cantidad IS NULL OR cantidad<=0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese una cantidad recibida mayor que cero';
    END IF;
    START TRANSACTION;
    CALL sp_requerir_rol(cuenta,'ADMINISTRADOR',admin_id);
    CALL sp_movimiento_stock(cuenta,insumo_id,NULL,cantidad,'ENTRADA',insumo_id,NULLIF(TRIM(razon),''));
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado) VALUES(cuenta,'ENTRADA_INSUMO',insumo_id);
    SELECT stock INTO saldo_registrado FROM insumo WHERE id_insumo=insumo_id;
    COMMIT;
    SELECT saldo_registrado AS saldo;
END$$
DROP PROCEDURE IF EXISTS sp_ajustar_stock$$
CREATE PROCEDURE sp_ajustar_stock(
    IN p_cuenta INT, IN p_insumo INT, IN p_existencia DECIMAL(14,3), IN p_minimo DECIMAL(14,3),IN motivo VARCHAR(250)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(p_existencia,0)<0 OR COALESCE(p_minimo,0)<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese cantidades no negativas';
    END IF;
    SELECT id_insumo INTO v_id FROM insumo WHERE id_insumo=p_insumo FOR UPDATE;
    IF v_id IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El insumo seleccionado ya no está disponible';
    END IF;
    IF COALESCE(TRIM(motivo),'')='' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique el motivo del ajuste';
    END IF;
    CALL sp_movimiento_stock(p_cuenta,v_id,p_existencia,NULL,'CORRECCION',v_id,TRIM(motivo));
    UPDATE insumo SET stock_minimo=COALESCE(p_minimo,stock_minimo) WHERE id_insumo=v_id;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_id);
    COMMIT;
    SELECT v_id AS id_insumo;
END$$
DROP PROCEDURE IF EXISTS sp_registrar_insumo$$
CREATE PROCEDURE sp_registrar_insumo(
    IN p_cuenta INT, IN p_nombre VARCHAR(100), IN p_unidad VARCHAR(20),
    IN p_existencia DECIMAL(14,3), IN p_minimo DECIMAL(14,3)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        ROLLBACK;
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El insumo ya existe. Seleccione su fila y use Ajustar stock';
    END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_nombre),'')='' OR NOT EXISTS (SELECT 1 FROM v_unidades_app WHERE unidad_medida=TRIM(p_unidad))
        OR p_existencia IS NULL OR p_existencia<0 OR COALESCE(p_minimo,0)<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ingrese nombre, unidad y cantidades no negativas';
    END IF;
    INSERT INTO insumo(nombre,unidad_medida,stock,stock_minimo)
    VALUES(TRIM(p_nombre),TRIM(p_unidad),p_existencia,COALESCE(p_minimo,0));
    SET v_id=LAST_INSERT_ID();
    INSERT INTO movimiento_insumo(id_insumo,id_cuenta,tipo,referencia,motivo,anterior,posterior)
    VALUES(v_id,p_cuenta,'APERTURA',v_id,'Alta de insumo',0,p_existencia);
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_id);
    COMMIT;
    SELECT v_id AS id_insumo;
END$$
DROP PROCEDURE IF EXISTS sp_guardar_insumo$$
CREATE PROCEDURE sp_guardar_insumo(
    IN p_cuenta INT, IN p_nombre VARCHAR(100), IN p_unidad VARCHAR(20),
    IN p_stock DECIMAL(14,3), IN p_minimo DECIMAL(14,3)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_insumo INT;
    DECLARE v_unidad VARCHAR(20);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_nombre),'')='' OR COALESCE(TRIM(p_unidad),'')=''
        OR p_stock IS NULL OR p_stock<0 OR p_minimo IS NULL OR p_minimo<0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique nombre, unidad y cantidades de inventario válidas';
    END IF;
    SELECT id_insumo,unidad_medida INTO v_insumo,v_unidad FROM insumo
    WHERE nombre=TRIM(p_nombre) FOR UPDATE;
    IF v_insumo IS NULL THEN
        INSERT INTO insumo(nombre,unidad_medida,stock,stock_minimo)
        VALUES(TRIM(p_nombre),TRIM(p_unidad),p_stock,p_minimo);
        SET v_insumo=LAST_INSERT_ID();
        INSERT INTO movimiento_insumo(id_insumo,id_cuenta,tipo,referencia,motivo,anterior,posterior)
        VALUES(v_insumo,p_cuenta,'APERTURA',v_insumo,'Alta de insumo',0,p_stock);
    ELSE
        IF v_unidad<>TRIM(p_unidad) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La unidad del insumo existente se conserva para sus recetas e historial';
        END IF;
        CALL sp_movimiento_stock(p_cuenta,v_insumo,p_stock,NULL,'CORRECCION',v_insumo,'Ajuste por catálogo');
        UPDATE insumo SET stock_minimo=p_minimo WHERE id_insumo=v_insumo;
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'AJUSTAR_INSUMO',v_insumo);
    COMMIT;
    SELECT v_insumo AS id_insumo;
END$$
DELIMITER ;

GRANT SELECT ON db_masterk_exposicion.v_plano_mesas TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_mesas_compatibles TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_espera_operativa TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_anulaciones_operativas TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_kardex_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_configuracion_kds TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_comensales_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_platos_vendidos TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_ventas_cuadre TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_titular_factura TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_orientacion_espera TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_reservar_mesa TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_asignar_mesas TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_espera_estimar TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_espera_registrar TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cliente_telefono TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_kds_umbrales TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_entregar_lote TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_solicitar_anulacion TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_confirmar_pedido TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_cancelar_item TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_entrada TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_ajustar_stock TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_insumo TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_guardar_insumo TO 'masterk_exposicion_conexion';


CREATE TABLE IF NOT EXISTS cobertura_puesto (
    id_cobertura INT AUTO_INCREMENT PRIMARY KEY,
    id_cuenta INT NOT NULL,
    puesto ENUM('RECEPCIONISTA','MOZO','CAJERO') NOT NULL,
    desde_utc DATETIME(6) NOT NULL,
    hasta_utc DATETIME(6) NOT NULL,
    otorgada_por INT NOT NULL,
    otorgada_utc DATETIME(6) NOT NULL,
    revocada_por INT NULL,
    revocada_utc DATETIME(6) NULL,
    CHECK (desde_utc<hasta_utc),
    CHECK ((revocada_por IS NULL)=(revocada_utc IS NULL)),
    KEY ix_cobertura_cuenta(id_cuenta,puesto,desde_utc,hasta_utc),
    FOREIGN KEY(id_cuenta) REFERENCES cuenta_operador(id_cuenta),
    FOREIGN KEY(otorgada_por) REFERENCES cuenta_operador(id_cuenta),
    FOREIGN KEY(revocada_por) REFERENCES cuenta_operador(id_cuenta)
);
SET @mk_audit_ddl=IF(EXISTS(
    SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='registro_operacion' AND COLUMN_NAME='puesto_activo'
),'DO 0','ALTER TABLE registro_operacion ADD COLUMN puesto_activo VARCHAR(20) NULL');
PREPARE mk_audit_stmt FROM @mk_audit_ddl;
EXECUTE mk_audit_stmt;
DEALLOCATE PREPARE mk_audit_stmt;
SET @mk_audit_ddl=NULL;

CREATE OR REPLACE VIEW v_coberturas_app AS
SELECT c.id_cobertura,u.nombre_usuario, u.rol AS habitual,c.puesto,
       TIMESTAMPADD(HOUR,-5,c.desde_utc) AS inicio,TIMESTAMPADD(HOUR,-5,c.hasta_utc) AS fin,
       CASE WHEN c.revocada_utc IS NOT NULL THEN 'Revocada'
            WHEN UTC_TIMESTAMP(6)>=c.hasta_utc THEN 'Vencida'
            WHEN UTC_TIMESTAMP(6)<c.desde_utc THEN 'Programada' ELSE 'Vigente' END AS estado,
       a.nombre_usuario AS otorgada_por,TIMESTAMPADD(HOUR,-5,c.otorgada_utc) AS otorgada_el,
       r.nombre_usuario AS revocada_por,TIMESTAMPADD(HOUR,-5,c.revocada_utc) AS revocada_el
FROM cobertura_puesto c JOIN cuenta_operador u ON u.id_cuenta=c.id_cuenta
JOIN cuenta_operador a ON a.id_cuenta=c.otorgada_por
LEFT JOIN cuenta_operador r ON r.id_cuenta=c.revocada_por;

CREATE OR REPLACE VIEW v_mozos_habilitados AS
SELECT o.id_empleado,CONCAT(o.nombre_completo,IF(o.rol='MOZO','',' · cobertura')) AS nombre_completo
FROM v_operadores o WHERE o.activa=1 AND o.requiere_cambio_clave=0
  AND (o.rol='MOZO' OR (o.rol IN ('CAJERO','RECEPCIONISTA') AND EXISTS (
      SELECT 1 FROM cobertura_puesto c WHERE c.id_cuenta=o.id_cuenta AND c.puesto='MOZO'
        AND c.revocada_utc IS NULL AND c.desde_utc<=UTC_TIMESTAMP(6) AND c.hasta_utc>UTC_TIMESTAMP(6))));

CREATE OR REPLACE VIEW v_historial_operador AS
SELECT r.id_registro,r.id_cuenta,o.nombre_usuario,o.nombre_completo,COALESCE(r.puesto_activo,o.rol) AS rol,
       r.tipo_operacion,r.id_registro_afectado,r.fecha_hora
FROM registro_operacion r JOIN v_operadores o USING(id_cuenta);

DELIMITER $$
DROP PROCEDURE IF EXISTS sp_contexto_puesto$$
CREATE PROCEDURE sp_contexto_puesto(IN p_cuenta INT,IN p_sello CHAR(64),IN p_rol VARCHAR(20),IN p_cobertura INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_empleado INT;
    SET @mk_cuenta=p_cuenta,@mk_sello=p_sello,@mk_puesto=p_rol,@mk_cobertura=p_cobertura;
    CALL sp_requerir_rol(p_cuenta,p_rol,v_empleado);
    SELECT 1;
END$$
DROP PROCEDURE IF EXISTS sp_requerir_rol$$
CREATE PROCEDURE sp_requerir_rol(IN p_cuenta INT,IN p_rol VARCHAR(20),OUT p_empleado INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_habitual VARCHAR(20);
    DECLARE v_inicio DATETIME(6);
    DECLARE v_fin DATETIME(6);
    DECLARE v_revocada DATETIME(6);
    DECLARE v_ahora DATETIME(6);
    SET p_empleado=NULL,@mk_operador_auditado=NULL,@mk_puesto_auditado=NULL;
    IF p_cuenta IS NULL OR p_rol IS NULL OR NOT (p_cuenta <=> @mk_cuenta) OR NOT (p_rol <=> @mk_puesto) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La operación no está permitida en el puesto activo';
    END IF;
    SELECT id_empleado,rol INTO p_empleado,v_habitual FROM cuenta_operador
    WHERE id_cuenta=p_cuenta AND activa=1 AND requiere_cambio_clave=0
        AND SHA2(hash_contrasena,256)=@mk_sello FOR SHARE;
    IF p_empleado IS NULL THEN
        SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='La cuenta cambió. Inicie sesión nuevamente';
    END IF;
    IF @mk_cobertura IS NOT NULL THEN
        IF v_habitual NOT IN ('MOZO','CAJERO','RECEPCIONISTA') OR v_habitual=p_rol THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='Cambió el puesto habitual. Inicie sesión nuevamente';
        END IF;
        SELECT desde_utc,hasta_utc,revocada_utc INTO v_inicio,v_fin,v_revocada
        FROM cobertura_puesto WHERE id_cobertura=@mk_cobertura AND id_cuenta=p_cuenta AND puesto=p_rol FOR SHARE;
        SET v_ahora=UTC_TIMESTAMP(6);
        IF v_revocada IS NOT NULL OR v_inicio IS NULL THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='La cobertura de este puesto fue revocada o ya no existe';
        ELSEIF v_ahora<v_inicio THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='La cobertura de este puesto todavía no ha empezado';
        ELSEIF v_ahora>=v_fin THEN
            SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='La cobertura de este puesto venció. Puede ingresar a su puesto habitual';
        END IF;
    ELSEIF v_habitual<>p_rol THEN
        SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='Este puesto requiere una cobertura vigente';
    END IF;
    SET @mk_operador_auditado=p_cuenta,@mk_puesto_auditado=p_rol;
END$$

DROP PROCEDURE IF EXISTS sp_puestos_disponibles$$
CREATE PROCEDURE sp_puestos_disponibles(IN p_cuenta INT,IN p_sello CHAR(64))
SQL SECURITY DEFINER
BEGIN
    DECLARE v_rol VARCHAR(20);
    DECLARE v_ahora DATETIME(6) DEFAULT UTC_TIMESTAMP(6);
    SELECT rol INTO v_rol FROM cuenta_operador WHERE id_cuenta=p_cuenta AND activa=1 AND requiere_cambio_clave=0
        AND SHA2(hash_contrasena,256)=p_sello;
    IF v_rol IS NULL THEN
        SIGNAL SQLSTATE '45001' SET MESSAGE_TEXT='La cuenta cambió. Inicie sesión nuevamente';
    END IF;
    SELECT v_rol AS puesto,NULL AS id_cobertura,NULL AS fin,0 AS orden
    UNION ALL
    SELECT c.puesto,c.id_cobertura,TIMESTAMPADD(HOUR,-5,c.hasta_utc),1 FROM cobertura_puesto c
    WHERE c.id_cuenta=p_cuenta AND v_rol IN ('MOZO','CAJERO','RECEPCIONISTA') AND c.puesto<>v_rol
      AND c.revocada_utc IS NULL AND c.desde_utc<=v_ahora AND c.hasta_utc>v_ahora
    ORDER BY orden,puesto;
END$$

DROP PROCEDURE IF EXISTS sp_otorgar_cobertura$$
CREATE PROCEDURE sp_otorgar_cobertura(IN p_actor INT,IN p_objetivo INT,IN p_puesto VARCHAR(20),
                                       IN p_inicio DATETIME(6),IN p_fin DATETIME(6))
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_origen VARCHAR(20);
    DECLARE v_inicio DATETIME(6);
    DECLARE v_fin DATETIME(6);
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_actor,'ADMINISTRADOR',v_admin);
    SET v_inicio=TIMESTAMPADD(HOUR,5,p_inicio),v_fin=TIMESTAMPADD(HOUR,5,p_fin);
    IF v_inicio IS NULL OR v_fin IS NULL OR v_inicio>=v_fin OR v_fin<=UTC_TIMESTAMP(6) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique un intervalo válido con un fin posterior a la hora actual del servidor';
    END IF;
    SELECT rol INTO v_origen FROM cuenta_operador WHERE id_cuenta=p_objetivo AND activa=1 FOR UPDATE;
    IF COALESCE(v_origen,'') NOT IN ('MOZO','CAJERO','RECEPCIONISTA')
            OR COALESCE(p_puesto,'') NOT IN ('MOZO','CAJERO','RECEPCIONISTA') OR v_origen=p_puesto THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Elija un operador activo y otro puesto entre Recepción, Mozo y Caja';
    END IF;
    IF EXISTS(SELECT 1 FROM cobertura_puesto c WHERE c.id_cuenta=p_objetivo AND c.puesto=p_puesto
              AND c.revocada_utc IS NULL AND c.desde_utc<v_fin AND c.hasta_utc>v_inicio) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Ya existe una cobertura que coincide en tiempo para ese puesto';
    END IF;
    INSERT INTO cobertura_puesto(id_cuenta,puesto,desde_utc,hasta_utc,otorgada_por,otorgada_utc)
    VALUES(p_objetivo,p_puesto,v_inicio,v_fin,p_actor,UTC_TIMESTAMP(6));
    SET v_id=LAST_INSERT_ID();
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_actor,'OTORGAR_COBERTURA',v_id);
    COMMIT;
    SELECT v_id AS id_cobertura;
END$$

DROP PROCEDURE IF EXISTS sp_revocar_cobertura$$
CREATE PROCEDURE sp_revocar_cobertura(IN p_actor INT,IN p_cobertura INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_actor,'ADMINISTRADOR',v_admin);
    UPDATE cobertura_puesto SET revocada_por=p_actor,revocada_utc=UTC_TIMESTAMP(6)
    WHERE id_cobertura=p_cobertura AND revocada_utc IS NULL AND hasta_utc>UTC_TIMESTAMP(6);
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Seleccione una cobertura programada o vigente';
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_actor,'REVOCAR_COBERTURA',p_cobertura);
    COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_registrar_empleado$$
CREATE PROCEDURE sp_registrar_empleado(
    IN p_cuenta INT, IN p_nombre VARCHAR(150), IN p_apellido VARCHAR(100),
    IN p_dni VARCHAR(20), IN p_codigo VARCHAR(30), IN p_turno INT
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(TRIM(p_codigo),'')='' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Indique el código del empleado';
    END IF;
    CALL sp_validar_nombres_entrada(p_nombre,p_apellido);
    CALL sp_validar_documento_entrada(p_dni,'DNI',FALSE);
    SET p_dni=NULLIF(p_dni,'');
    IF p_dni IS NOT NULL THEN
        SELECT id_persona INTO v_id FROM persona
        WHERE tipo_documento='DNI' AND numero_documento=p_dni FOR UPDATE;
    END IF;
    IF v_id IS NULL THEN
        INSERT INTO persona(nombre,apellido,tipo_documento,numero_documento)
        VALUES(TRIM(p_nombre),NULLIF(TRIM(p_apellido),''),IF(p_dni IS NULL,NULL,'DNI'),p_dni);
        SET v_id=LAST_INSERT_ID();
    END IF;
    INSERT INTO empleado(id_empleado,codigo_empleado,id_turno) VALUES(v_id,TRIM(p_codigo),p_turno);
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'REGISTRAR_EMPLEADO',v_id);
    COMMIT;
    SELECT v_id AS id_empleado;
END$$

DROP PROCEDURE IF EXISTS sp_crear_cuenta$$
CREATE PROCEDURE sp_crear_cuenta(
    IN p_cuenta INT, IN p_empleado INT, IN p_usuario VARCHAR(100),
    IN p_rol VARCHAR(20), IN p_hash VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash);
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF COALESCE(p_rol,'') NOT IN ('RECEPCIONISTA','MOZO','COCINA','CAJERO','ADMINISTRADOR') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Rol de operador no válido';
    END IF;
    INSERT INTO cuenta_operador(id_empleado,nombre_usuario,hash_contrasena,rol)
    VALUES(p_empleado,TRIM(p_usuario),p_hash,p_rol);
    SET v_id=LAST_INSERT_ID();
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,v_id,'ALTA_CUENTA','EXITO');
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'CREAR_CUENTA',v_id);
    COMMIT;
    SELECT v_id AS id_cuenta;
END$$

DROP PROCEDURE IF EXISTS sp_restablecer_clave$$
CREATE PROCEDURE sp_restablecer_clave(
    IN p_cuenta INT, IN p_objetivo INT, IN p_hash_temporal VARCHAR(255)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    CALL sp_validar_hash(p_hash_temporal);
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    UPDATE cuenta_operador SET hash_contrasena=p_hash_temporal,requiere_cambio_clave=1
    WHERE id_cuenta=p_objetivo AND activa=1 AND hash_contrasena<>CAST(p_hash_temporal AS BINARY);
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='La cuenta no está activa o debe indicar una credencial nueva';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,p_objetivo,'RESTABLECER_CLAVE','EXITO');
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'RESTABLECER_CLAVE',p_objetivo);
    COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_desactivar_cuenta$$
CREATE PROCEDURE sp_desactivar_cuenta(IN p_cuenta INT, IN p_objetivo INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_admin INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'ADMINISTRADOR',v_admin);
    IF p_cuenta=p_objetivo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Solicite a otro administrador que desactive su cuenta';
    END IF;
    UPDATE cuenta_operador SET activa=0 WHERE id_cuenta=p_objetivo AND activa=1;
    IF ROW_COUNT()<>1 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Cuenta sin cambio de estado';
    END IF;
    INSERT INTO evento_seguridad(id_cuenta_actor,id_cuenta_objetivo,tipo_evento,resultado)
    VALUES(p_cuenta,p_objetivo,'BAJA_CUENTA','EXITO');
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'DESACTIVAR_CUENTA',p_objetivo);
    COMMIT;
END$$

DROP PROCEDURE IF EXISTS sp_abrir_pedido$$
CREATE PROCEDURE sp_abrir_pedido(IN p_cuenta INT, IN p_atencion INT)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_id INT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=p_atencion AND estado='ABIERTA' FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Atención cerrada o mozo sin asignación';
    END IF;
    SELECT id_pedido INTO v_id FROM pedido WHERE atencion_con_borrador=p_atencion;
    IF v_id IS NULL THEN
        INSERT INTO pedido(id_atencion,id_empleado) VALUES(p_atencion,v_mozo);
        SET v_id=LAST_INSERT_ID();
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'ABRIR_PEDIDO',v_id);
    COMMIT;
    SELECT v_id AS id_pedido;
END$$

DROP PROCEDURE IF EXISTS sp_editar_detalle$$
CREATE PROCEDURE sp_editar_detalle(
    IN p_cuenta INT, IN p_pedido INT, IN p_detalle INT, IN p_platillo INT,
    IN p_cantidad VARCHAR(30), IN p_observaciones VARCHAR(250)
)
SQL SECURITY DEFINER
BEGIN
    DECLARE v_atencion INT;
    DECLARE v_mozo INT;
    DECLARE v_asignado INT;
    DECLARE v_estado VARCHAR(15);
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_estacion VARCHAR(10);
    DECLARE v_disponibilidad VARCHAR(20);
    DECLARE v_porciones DECIMAL(18,0);
    DECLARE v_nombre VARCHAR(240);
    DECLARE v_mensaje VARCHAR(128);
    DECLARE v_id INT;
    DECLARE v_cantidad INT;
    DECLARE v_cantidad_previa INT;
    DECLARE v_platillo_previo INT;
    DECLARE v_otros BIGINT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION BEGIN ROLLBACK; RESIGNAL; END;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    START TRANSACTION;
    CALL sp_requerir_rol(p_cuenta,'MOZO',v_mozo);
    SELECT id_atencion INTO v_atencion FROM pedido WHERE id_pedido=p_pedido;
    SELECT id_mozo INTO v_asignado FROM atencion
    WHERE id_atencion=v_atencion AND estado='ABIERTA' FOR UPDATE;
    SELECT estado INTO v_estado FROM pedido WHERE id_pedido=p_pedido FOR UPDATE;
    IF v_asignado IS NULL OR v_asignado<>v_mozo OR COALESCE(v_estado,'')<>'BORRADOR' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El pedido no se puede editar';
    END IF;
    IF p_cantidad IS NULL OR REGEXP_LIKE(p_cantidad,'[^0-9]','c')
        OR NOT REGEXP_LIKE(p_cantidad,'^([1-9]|10)$','c')
           AND NOT (p_cantidad='0' AND CHAR_LENGTH(p_cantidad)=1 AND p_detalle IS NOT NULL AND p_platillo IS NULL) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Puedes pedir hasta 10 unidades de este platillo por pedido';
    END IF;
    IF p_detalle IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM detalle_pedido WHERE id_detalle=p_detalle AND id_pedido=p_pedido
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='El detalle no pertenece al pedido';
    END IF;
    SET v_cantidad=CAST(p_cantidad AS UNSIGNED);
    IF v_cantidad=0 THEN
        DELETE FROM detalle_pedido WHERE id_detalle=p_detalle AND id_pedido=p_pedido;
    ELSE
        -- Se calcula con el pedido bloqueado y excluyendo la línea que se reemplazará.
        SELECT COALESCE(SUM(cantidad),0) INTO v_otros
        FROM detalle_pedido
        WHERE id_pedido=p_pedido AND id_platillo=p_platillo AND NOT (id_detalle <=> p_detalle);
        IF v_otros+v_cantidad>10 THEN
            SELECT id_platillo,cantidad INTO v_platillo_previo,v_cantidad_previa
            FROM detalle_pedido WHERE id_detalle=p_detalle AND id_pedido=p_pedido;
            -- Una reducción del mismo platillo ayuda a corregir un borrador anterior a este límite.
            IF NOT (v_platillo_previo <=> p_platillo) OR v_cantidad_previa IS NULL OR v_cantidad>=v_cantidad_previa THEN
                SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Puedes pedir hasta 10 unidades de este platillo por pedido';
            END IF;
        END IF;
        SELECT precio,estacion,disponibilidad,porciones_disponibles,nombre_mostrado
        INTO v_precio,v_estacion,v_disponibilidad,v_porciones,v_nombre
        FROM v_disponibilidad_platillo WHERE id_platillo=p_platillo;
        IF v_nombre IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='Producto no registrado';
        END IF;
        IF v_disponibilidad<>'DISPONIBLE' OR v_porciones<v_cantidad THEN
            SET v_mensaje=LEFT(CONCAT(
                CASE v_disponibilidad
                    WHEN 'DESHABILITADO' THEN 'Producto deshabilitado: '
                    WHEN 'SIN_RECETA' THEN 'Producto sin receta: '
                    ELSE 'Stock insuficiente para: ' END,v_nombre),128);
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT=v_mensaje;
        END IF;
        IF p_detalle IS NULL THEN
            INSERT INTO detalle_pedido(id_pedido,id_platillo,cantidad,precio_unitario,observaciones,estacion_cocina)
            VALUES(p_pedido,p_platillo,v_cantidad,v_precio,NULLIF(TRIM(p_observaciones),''),v_estacion);
            SET v_id=LAST_INSERT_ID();
        ELSE
            UPDATE detalle_pedido
            SET precio_unitario=IF(id_platillo=p_platillo,precio_unitario,v_precio),
                id_platillo=p_platillo,cantidad=v_cantidad,
                observaciones=NULLIF(TRIM(p_observaciones),''),estacion_cocina=v_estacion
            WHERE id_detalle=p_detalle AND id_pedido=p_pedido;
            SET v_id=p_detalle;
        END IF;
    END IF;
    INSERT INTO registro_operacion(id_cuenta,tipo_operacion,id_registro_afectado)
    VALUES(p_cuenta,'EDITAR_DETALLE',COALESCE(v_id,p_detalle));
    COMMIT;
    SELECT v_id AS id_detalle;
END$$

DROP TRIGGER IF EXISTS trg_registro_puesto$$
CREATE TRIGGER trg_registro_puesto BEFORE INSERT ON registro_operacion FOR EACH ROW
BEGIN
    IF NEW.id_cuenta <=> @mk_operador_auditado THEN
        SET NEW.puesto_activo=@mk_puesto_auditado;
    END IF;
END$$
DELIMITER ;

GRANT SELECT ON db_masterk_exposicion.v_coberturas_app TO 'masterk_exposicion_conexion';
GRANT SELECT ON db_masterk_exposicion.v_mozos_habilitados TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_contexto_puesto TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_puestos_disponibles TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_otorgar_cobertura TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_revocar_cobertura TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_abrir_pedido TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_editar_detalle TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_registrar_empleado TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_crear_cuenta TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_restablecer_clave TO 'masterk_exposicion_conexion';
GRANT EXECUTE ON PROCEDURE db_masterk_exposicion.sp_desactivar_cuenta TO 'masterk_exposicion_conexion';
START TRANSACTION;
INSERT IGNORE INTO mesa(numero_mesa,capacidad) VALUES(17,4),(18,10),(19,10);
UPDATE mesa SET capacidad=CASE numero_mesa WHEN 1 THEN 10 WHEN 2 THEN 10 WHEN 3 THEN 4 WHEN 4 THEN 4 WHEN 5 THEN 4 WHEN 6 THEN 4 WHEN 7 THEN 6 WHEN 8 THEN 6 WHEN 9 THEN 10 WHEN 10 THEN 6 WHEN 11 THEN 6 WHEN 12 THEN 4 WHEN 13 THEN 4 WHEN 14 THEN 4 WHEN 15 THEN 4 WHEN 16 THEN 4 WHEN 17 THEN 4 WHEN 18 THEN 10 WHEN 19 THEN 10 ELSE capacidad END
WHERE NOT EXISTS(SELECT 1 FROM mk_version WHERE codigo='MASTERK_FINAL_1');
CREATE TEMPORARY TABLE tmp_plano (
  numero INT PRIMARY KEY,sector VARCHAR(30),x INT,y INT,ancho INT,alto INT,forma VARCHAR(20),maximo INT
);
INSERT INTO tmp_plano VALUES
(1,'Norte',245,121,124,124,'REDONDA',10),
(2,'Norte',245,256,124,124,'REDONDA',10),
(3,'Norte',422,130,103,66,'RECTANGULAR',5),
(4,'Norte',550,130,103,66,'RECTANGULAR',5),
(5,'Norte',422,211,103,66,'RECTANGULAR',5),
(6,'Norte',550,211,103,66,'RECTANGULAR',5),
(7,'Norte',414,293,115,66,'RECTANGULAR',7),
(8,'Norte',543,293,115,66,'RECTANGULAR',7),
(9,'Oeste',48,409,124,124,'REDONDA',10),
(10,'Oeste',197,405,120,66,'RECTANGULAR',7),
(11,'Oeste',197,510,120,66,'RECTANGULAR',7),
(12,'Oeste',344,405,103,66,'RECTANGULAR',5),
(13,'Oeste',344,510,103,66,'RECTANGULAR',5),
(14,'Este',544,405,103,66,'RECTANGULAR',5),
(15,'Este',669,405,103,66,'RECTANGULAR',5),
(16,'Este',544,510,103,66,'RECTANGULAR',5),
(17,'Este',669,510,103,66,'RECTANGULAR',5),
(18,'Este',801,400,124,124,'REDONDA',10),
(19,'Este',801,543,124,124,'REDONDA',10);
INSERT IGNORE INTO plano_mesa(id_mesa,sector,x,y,ancho,alto,forma,maximo_admitido)
SELECT m.id_mesa,p.sector,p.x,p.y,p.ancho,p.alto,p.forma,p.maximo FROM tmp_plano p JOIN mesa m ON m.numero_mesa=p.numero;
DROP TEMPORARY TABLE tmp_plano;
-- Habilitar la propuesta de esta versión sin sobreescribir los ajustes posteriores del salón.
-- Los números visibles se resuelven a claves persistentes y se guardan en orden canónico.
UPDATE mesa_compatible SET habilitada=0 WHERE habilitada=1
  AND NOT EXISTS(SELECT 1 FROM mk_version WHERE codigo='MASTERK_COBERTURAS_1');
INSERT INTO mesa_compatible(mesa_menor,mesa_mayor,habilitada,criterio)
SELECT LEAST(a.id_mesa,b.id_mesa),GREATEST(a.id_mesa,b.id_mesa),1,
       CASE WHEN (a.numero_mesa,b.numero_mesa) IN ((1,2),(10,12),(11,13),(18,19))
            THEN 'Pareja confirmada por el equipo' ELSE 'Rectangulares vecinas del mismo bloque, sin pared ni pasillo principal' END
FROM mesa a JOIN mesa b ON (a.numero_mesa,b.numero_mesa) IN
    ((1,2),(3,4),(3,5),(4,6),(5,6),(7,8),(10,12),(11,13),(14,15),(16,17),(18,19))
WHERE NOT EXISTS(SELECT 1 FROM mk_version WHERE codigo='MASTERK_COBERTURAS_1')
ON DUPLICATE KEY UPDATE habilitada=1,criterio=VALUES(criterio);
INSERT IGNORE INTO configuracion_kds VALUES(1,8,12);
INSERT INTO movimiento_insumo(id_insumo,tipo,motivo,anterior,posterior)
SELECT i.id_insumo,'APERTURA','Saldo a la fecha de corte',0,i.stock FROM insumo i
WHERE NOT EXISTS(SELECT 1 FROM movimiento_insumo m WHERE m.id_insumo=i.id_insumo)
  AND NOT EXISTS(SELECT 1 FROM mk_version WHERE codigo='MASTERK_FINAL_1');
INSERT IGNORE INTO mk_version(codigo) VALUES('MASTERK_FINAL_1');
INSERT IGNORE INTO mk_version(codigo) VALUES('MASTERK_COBERTURAS_1');
COMMIT;
SELECT codigo,instalada FROM mk_version WHERE codigo='MASTERK_COBERTURAS_1';
SET time_zone=@mk_zona_anterior;
SET @mk_zona_anterior=NULL;

INSERT IGNORE INTO mk_version(codigo) VALUES('MASTERK_VALIDACIONES_1');
SELECT codigo,instalada FROM mk_version WHERE codigo='MASTERK_VALIDACIONES_1';
