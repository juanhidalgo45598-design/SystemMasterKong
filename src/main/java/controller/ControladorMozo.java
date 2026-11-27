package controller;

import java.sql.SQLException;
import modelo.Consulta;
import modelo.Operacion;
import service.PuestoService;

public final class ControladorMozo {
    private final PuestoService servicio;

    ControladorMozo(PuestoService servicio) {this.servicio=servicio;}

    public Integer abrirPedido(Object atencion)throws SQLException {
        return ((Number)servicio.ejecutar(Operacion.ABRIR_PEDIDO,atencion).first()).intValue();
    }

    public String entregar(Object atencion,java.util.List<Integer> items)throws SQLException {
        return "Platos servidos: "+servicio.ejecutar(Operacion.ENTREGAR_LOTE,atencion,items.toString()).first();
    }

    public String editarDetalle(Object pedido,Object detalle,Object cantidad,Object observaciones)throws SQLException {
        Object plato=servicio.consultar(Consulta.PLATO_DEL_BORRADOR,detalle).first();
        var datos=servicio.ejecutar(Operacion.EDITAR_DETALLE,pedido,detalle,plato,cantidad,observaciones);
        return ControladorPuesto.resultado(Operacion.EDITAR_DETALLE,datos);
    }
}
