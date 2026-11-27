package repository;

import modelo.Consulta;
import modelo.RolOperador;

final class CatalogoConsultas {
    static final String CARTA="SELECT id_platillo AS código,nombre_mostrado AS producto,categoria,precio,disponibilidad,porciones_disponibles FROM v_disponibilidad_platillo ORDER BY disponibilidad='DISPONIBLE' DESC,producto";
    static final String COMANDAS="SELECT id_detalle,mesas AS mesa,id_comanda AS comanda,nombre AS plato,presentacion,cantidad,observaciones,estado_item AS estado,estacion_cocina AS estación,fecha_envio AS `Fecha y hora de la comanda`,id_pedido AS pedido,id_atencion AS atención,aviso,limite FROM v_kds CROSS JOIN v_configuracion_kds ";

    private CatalogoConsultas() {}

    static String sql(Consulta consulta) {
        return switch (consulta) {
            case MESAS -> "SELECT id_mesa,numero_mesa AS mesa,capacidad,estado,id_atencion AS atención, sector,x,y,ancho,alto,forma,maximo_admitido FROM v_plano_mesas ORDER BY numero_mesa";
            case CLIENTES -> "SELECT id_cliente AS código,nombre_completo AS cliente,dni,ruc,telefono FROM v_clientes_verificacion WHERE estado='ACTIVO' ORDER BY id_cliente";
            case ESPERA -> """
            SELECT id_espera,nombre_completo AS cliente,cantidad_personas AS comensales,fecha_llegada,
                   id_cliente,id_reserva,minutos_informados,hora_estimada,transcurridos,plazo,CASE WHEN o.mesa_sugerida IS NOT NULL THEN 'Hay una mesa apta'
                        WHEN o.minutos_estimados=0 THEN 'Hay una pareja apta' ELSE 'Sin combinación disponible' END AS disponibilidad
            FROM v_espera_operativa JOIN v_orientacion_espera o USING(id_espera)
            WHERE estado='ESPERANDO' ORDER BY fecha_llegada,id_espera
            """;
            case RESERVAS -> "SELECT id_reserva,numero_mesa AS mesa,nombre_completo,cantidad_personas,id_cliente,id_mesa,id_espera FROM v_reservas_activas";
            case MIS_MESAS -> "SELECT id_atencion AS atención,mesas AS mesa,cantidad_personas AS comensales,estado_servicio,fecha_apertura FROM v_atenciones_abiertas WHERE id_mozo=? ORDER BY mesa";
            case BORRADORES -> "SELECT b.id_pedido AS pedido,m.mesas AS mesa,b.id_atencion AS atención,COALESCE(SUM(b.subtotal),0) AS total FROM v_borradores b JOIN v_atenciones_abiertas m USING(id_atencion) WHERE b.id_empleado=? GROUP BY b.id_pedido,m.mesas,b.id_atencion";
            case DETALLES_BORRADOR -> "SELECT id_detalle,id_pedido AS pedido,nombre,presentacion,cantidad,observaciones,subtotal FROM v_borradores WHERE id_empleado=? AND id_detalle IS NOT NULL AND (? IS NULL OR id_pedido=?) ORDER BY pedido,id_detalle";
            case ENTREGAS -> COMANDAS+"WHERE id_mozo=? ORDER BY estado_item='LISTO' DESC,fecha_envio,id_detalle";
            case CARTA -> CARTA;
            case HISTORIAL_MESA -> "SELECT id_detalle,mesas AS Mesa,id_pedido AS Pedido,fecha AS `Fecha y hora`,nombre AS Plato,cantidad AS Cantidad,estado_item AS Estado FROM v_historial_mesa WHERE id_mozo=? ORDER BY fecha DESC,id_detalle";
            case COMANDAS -> COMANDAS+"WHERE estado_item<>'ENTREGADO' ORDER BY FIELD(estado_item,'PENDIENTE','PREPARANDO','LISTO'),fecha_envio,id_detalle";
            case DISPONIBILIDAD -> CARTA;
            case PRECUENTAS -> """
                SELECT q.id_atencion AS Atención,m.mesas AS Mesa,q.total AS `Total (S/)`,
                       q.lineas_por_entregar AS `Platos por entregar`,
                       CASE WHEN q.tiene_borrador=1 THEN 'Borrador pendiente'
                            WHEN q.lineas_por_entregar>0 THEN 'Por entregar'
                            WHEN q.total>0 THEN 'Lista para cobrar' ELSE 'Sin consumo' END AS Estado
                FROM v_precuenta q JOIN v_atenciones_abiertas m USING(id_atencion) ORDER BY Mesa
                """;
            case COMPROBANTES -> "SELECT id_atencion AS atención,fecha_pago,tipo_comprobante,serie,numero,tipo_pago,total,monto_recibido,vuelto,referencia_transaccion,ruc,razon_social FROM v_cobros ORDER BY fecha_pago DESC";
            case VENTAS -> """
                SELECT fecha AS Fecha,tipo_pago AS `Medio de pago`,atenciones_cobradas AS Ventas,
                       total_vendido AS `Total (S/)`,consumo_promedio AS `Promedio (S/)`
                FROM v_ventas_diarias WHERE fecha=CURRENT_DATE ORDER BY tipo_pago
                """;
            case OPERADORES -> "SELECT id_cuenta,nombre_usuario,nombre_completo,rol,nombre_turno,activa,requiere_cambio_clave FROM v_operadores ORDER BY nombre_completo";
            case ACTIVIDAD -> "SELECT fecha_hora,nombre_usuario,rol,tipo_operacion,id_registro_afectado FROM v_historial_operador ORDER BY fecha_hora DESC,id_registro DESC LIMIT 500";
            case CANCELABLES -> "SELECT id_detalle,mesas,id_atencion,plato,cantidad,motivo,solicitante,solicitado,estado FROM v_anulaciones_operativas WHERE estado='Por autorizar' ORDER BY solicitado";
            case CANCELADOS -> "SELECT id_detalle AS ítem,mesas,id_atencion,plato,cantidad,motivo,solicitante,solicitado,autorizado_por,autorizado,estado FROM v_anulaciones_operativas ORDER BY ultima_fecha DESC,id_detalle DESC";
            case ANULACIONES_KDS -> "SELECT mesas,id_atencion AS atención,plato,cantidad,motivo,autorizado,estado FROM v_anulaciones_operativas WHERE autorizado>=CURRENT_DATE ORDER BY autorizado DESC LIMIT 200";
            case PARES_MESAS -> "SELECT mesa_menor,mesa_mayor FROM v_mesas_compatibles ORDER BY mesa_menor,mesa_mayor";
            case ENTREGA_LOTE -> """
                SELECT id_detalle,nombre,presentacion,cantidad,observaciones
                FROM v_kds WHERE id_mozo=? AND id_atencion=? AND estado_item='LISTO' ORDER BY id_pedido,id_detalle
                """;
            case PLATOS_PEDIDO -> """
                SELECT id_platillo,nombre_mostrado,categoria,precio,disponibilidad
                FROM v_disponibilidad_platillo ORDER BY categoria,nombre_mostrado
                """;
            case KDS_CONFIG -> "SELECT aviso,limite FROM v_configuracion_kds";
            case KARDEX -> """
                WITH insumo_consultado AS (
                    SELECT id_insumo FROM v_insumos_app WHERE id_insumo=?
                ), limites AS (
                    SELECT i.id_insumo,
                           (SELECT m.posterior FROM v_kardex_app m WHERE m.id_insumo=i.id_insumo AND m.fecha<?
                            ORDER BY m.fecha DESC,m.id_movimiento DESC LIMIT 1) AS saldo_anterior,
                           (SELECT MIN(m.fecha) FROM v_kardex_app m WHERE m.id_insumo=i.id_insumo) AS inicio_historial
                    FROM insumo_consultado i
                )
                SELECT k.fecha,k.tipo,k.referencia,k.operador,k.entrada,k.salida,k.posterior,k.motivo,
                       l.saldo_anterior,l.inicio_historial
                FROM limites l LEFT JOIN v_kardex_app k
                  ON k.id_insumo=l.id_insumo AND k.fecha>=? AND k.fecha<?
                ORDER BY k.fecha,k.id_movimiento
                """;
            case COMENSALES -> "SELECT COALESCE(SUM(comensales),0) FROM v_comensales_app WHERE dia BETWEEN ? AND ?";
            case PLATOS_VENDIDOS -> """
                SELECT nombre,presentacion,SUM(unidades) FROM v_platos_vendidos WHERE dia BETWEEN ? AND ?
                GROUP BY id_platillo,nombre,presentacion ORDER BY SUM(unidades) DESC,nombre
                """;
            case CUADRE -> """
                SELECT id_atencion,fecha_pago,tipo_pago,total,tipo_comprobante,serie,numero,referencia_transaccion
                FROM v_ventas_cuadre WHERE fecha_pago>=? AND fecha_pago< ? ORDER BY fecha_pago DESC,id_atencion DESC LIMIT 501
                """;
            case TITULAR -> "SELECT razon_social,direccion_fiscal FROM v_titular_factura WHERE ruc=?";
            case INVENTARIO -> """
                SELECT id_insumo AS Código,nombre AS Insumo,unidad_medida AS Unidad,
                       stock AS `Existencia actual`,stock_minimo AS Mínimo
                FROM v_insumos_app ORDER BY nombre
                """;
            case CARTA_ADMIN -> CARTA;
            case CLIENTES_OPCIONES -> "SELECT id_cliente,CONCAT(nombre_completo,' · ',COALESCE(dni,'sin DNI')) FROM v_clientes_verificacion WHERE estado='ACTIVO' ORDER BY nombre_completo";
            case MOZOS_OPCIONES -> """
        SELECT id_empleado,nombre_completo FROM v_mozos_habilitados ORDER BY nombre_completo
        """;
            case PLATOS_OPCIONES -> "SELECT id_platillo,CONCAT(nombre_mostrado,' · S/ ',precio,' · ',disponibilidad) FROM v_disponibilidad_platillo ORDER BY disponibilidad='DISPONIBLE' DESC,nombre_mostrado";
            case TURNOS_OPCIONES -> "SELECT id_turno,nombre_turno FROM v_turnos_app ORDER BY id_turno";
            case MESAS_ELEGIBLES -> """
        SELECT id_mesa,CONCAT('Mesa ',numero_mesa,' · ',capacidad,' asientos · máx. ',maximo_admitido) FROM v_plano_mesas
        WHERE estado='Disponible' AND maximo_admitido>=? ORDER BY numero_mesa
        """;
            case BUSCAR_CLIENTES -> """
        SELECT id_cliente,nombre_completo FROM v_clientes_verificacion
        WHERE estado='ACTIVO' AND (LOCATE(?,nombre_completo)>0 OR LOCATE(?,dni)>0 OR LOCATE(?,ruc)>0)
        ORDER BY nombre_completo,id_cliente
        """;
            case EMPLEADOS_OPCIONES -> "SELECT id_empleado,empleado FROM v_personal_sin_cuenta ORDER BY empleado";
            case OPERADORES_OPCIONES -> "SELECT id_cuenta,nombre_usuario FROM v_operadores ORDER BY nombre_usuario";
            case COBERTURAS -> """
                SELECT id_cobertura,nombre_usuario AS operador,habitual,puesto,inicio,fin,estado,otorgada_por,otorgada_el,
                       revocada_por,revocada_el FROM v_coberturas_app
                ORDER BY FIELD(estado,'Vigente','Programada','Vencida','Revocada'),inicio DESC,id_cobertura DESC
                """;
            case OPERADORES_COBERTURA -> """
                SELECT id_cuenta,CONCAT(nombre_usuario,' · ',nombre_completo,' · ',rol)
                FROM v_operadores WHERE activa=1 AND rol IN ('MOZO','CAJERO','RECEPCIONISTA') ORDER BY nombre_usuario
                """;
            case INSUMOS_OPCIONES -> "SELECT id_insumo,nombre,unidad_medida FROM v_insumos_app ORDER BY nombre";
            case CATEGORIAS -> "SELECT id_categoria,nombre FROM v_categorias_app ORDER BY nombre";
            case UNIDADES -> """
                SELECT unidad_medida,CASE unidad_medida WHEN 'g' THEN 'Gramos (g)' WHEN 'ml' THEN 'Mililitros (ml)'
                    WHEN 'unidad' THEN 'Unidades' ELSE unidad_medida END FROM v_unidades_app ORDER BY unidad_medida
                """;
            case SERIES -> "SELECT tipo_comprobante,serie,siguiente FROM v_series_app ORDER BY tipo_comprobante";
            case RECETA -> "SELECT id_insumo,cantidad_requerida FROM v_recetas_app WHERE id_platillo=? ORDER BY id_insumo";
            case PLATO_DEL_BORRADOR -> "SELECT id_platillo FROM v_borradores WHERE id_detalle=? AND id_empleado=?";
            case CUENTA -> """
          SELECT a.id_cliente,cli.nombre_completo,a.id_mozo,op.nombre_completo,op.codigo_empleado,op.nombre_turno,
                 a.numero_mesa,d.id_pedido,d.id_platillo,d.nombre,d.presentacion,d.precio_unitario,d.cantidad,d.observaciones,d.estado_item,
                 t.id_categoria,t.categoria,t.habilitado,a.cantidad_personas,a.fecha_apertura,a.id_mesa,m.capacidad,
                 mesas.id_mesa_secundaria,mesas.numero_secundaria,mesas.capacidad_secundaria,cli.dni,cli.ruc
          FROM v_atenciones_abiertas a JOIN v_mesas m ON m.id_mesa=a.id_mesa JOIN v_clientes_verificacion cli USING(id_cliente)
          JOIN v_operadores op ON op.id_empleado=a.id_mozo
          JOIN v_mesas_atencion mesas ON mesas.id_atencion=a.id_atencion
          LEFT JOIN v_detalle_precuenta d ON d.id_atencion=a.id_atencion
          LEFT JOIN v_disponibilidad_platillo t ON t.id_platillo=d.id_platillo
          WHERE a.id_atencion=? AND (?='CAJERO' OR (?='MOZO' AND a.id_mozo=?)) ORDER BY d.id_pedido,d.id_detalle
          """;
            case ESTADO_COBRO -> """
            SELECT a.estado,c.tipo_comprobante,c.serie,c.numero,c.fecha_pago,c.tipo_pago,c.total,c.vuelto,
                   c.referencia_transaccion,c.subtotal,c.igv
            FROM v_precuenta a LEFT JOIN v_cobros c ON c.id_atencion=a.id_atencion
            WHERE a.id_atencion=?
            """;
            case ACTIVIDAD_PERIODO -> """
            SELECT o.nombre_usuario,o.rol,h.fecha_hora,h.tipo_operacion,h.id_registro_afectado,h.rol AS puesto_activo
            FROM v_operadores o LEFT JOIN v_historial_operador h
              ON h.id_cuenta=o.id_cuenta AND h.fecha_hora>=? AND h.fecha_hora<? AND (?='Todas' OR h.tipo_operacion=?)
            WHERE o.id_cuenta=?
            ORDER BY h.fecha_hora DESC,h.id_registro DESC
            """;
            case VENTAS_MEDIOS -> """
            SELECT tipo_pago,SUM(atenciones_cobradas),SUM(total_vendido)
            FROM v_ventas_diarias WHERE fecha BETWEEN ? AND ?
            GROUP BY tipo_pago ORDER BY tipo_pago
            """;
            case VENTAS_HORAS -> """
            SELECT hora,SUM(total_vendido) FROM v_ventas_por_hora
            WHERE fecha BETWEEN ? AND ? GROUP BY hora ORDER BY hora
            """;
        };
    }

    static boolean permitida(Consulta consulta, RolOperador rol) {
        return switch (consulta) {
            case PARES_MESAS, BUSCAR_CLIENTES, CLIENTES, CLIENTES_OPCIONES, ESPERA, MESAS, MESAS_ELEGIBLES, MOZOS_OPCIONES, RESERVAS -> rol==RolOperador.RECEPCIONISTA;
            case ENTREGA_LOTE, PLATOS_PEDIDO, BORRADORES, CARTA, DETALLES_BORRADOR, ENTREGAS, HISTORIAL_MESA, MIS_MESAS, PLATOS_OPCIONES, PLATO_DEL_BORRADOR -> rol==RolOperador.MOZO;
            case ANULACIONES_KDS, COMANDAS, DISPONIBILIDAD -> rol==RolOperador.COCINA;
            case TITULAR, COMPROBANTES, ESTADO_COBRO, PRECUENTAS, SERIES -> rol==RolOperador.CAJERO;
            case COBERTURAS, OPERADORES_COBERTURA, COMENSALES, PLATOS_VENDIDOS, KARDEX, KDS_CONFIG, ACTIVIDAD, ACTIVIDAD_PERIODO, CANCELABLES, CANCELADOS, CARTA_ADMIN, CATEGORIAS, UNIDADES, EMPLEADOS_OPCIONES, INSUMOS_OPCIONES, INVENTARIO, OPERADORES, OPERADORES_OPCIONES, RECETA, TURNOS_OPCIONES, VENTAS, VENTAS_HORAS, VENTAS_MEDIOS -> rol==RolOperador.ADMINISTRADOR;
            case CUADRE -> rol==RolOperador.CAJERO || rol==RolOperador.ADMINISTRADOR;
            case CUENTA -> rol==RolOperador.CAJERO || rol==RolOperador.MOZO;
        };
    }

    static Object[] argumentos(Consulta consulta, RolOperador rol, int empleado, Object[] valores) {
        return switch (consulta) {
            case MIS_MESAS, BORRADORES, ENTREGAS, HISTORIAL_MESA -> new Object[]{empleado};
            case DETALLES_BORRADOR -> {
                Object pedido=valores.length==0?null:valores[0];
                yield new Object[]{empleado,pedido,pedido};
            }
            case ENTREGA_LOTE -> new Object[]{empleado,valores[0]};
            case PLATO_DEL_BORRADOR -> new Object[]{valores[0],empleado};
            case BUSCAR_CLIENTES -> new Object[]{valores[0],valores[0],valores[0]};
            case CUENTA -> new Object[]{valores[0],rol.name(),rol.name(),empleado};
            default -> valores;
        };
    }
}
