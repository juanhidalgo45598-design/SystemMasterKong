package controller;

import java.sql.SQLException;
import java.util.List;
import modelo.Consulta;
import modelo.Opcion;
import modelo.Operacion;
import service.PuestoService;

public final class ControladorRecepcion {
    private final PuestoService servicio;

    ControladorRecepcion(PuestoService servicio) {this.servicio=servicio;}

    public List<Opcion> buscar(String termino)throws SQLException {
        return servicio.consultar(Consulta.BUSCAR_CLIENTES,termino.strip()).rows().stream()
                .map(fila->new Opcion(fila[0],fila[1].toString())).toList();
    }

    public Opcion registrar(Object[] valores)throws SQLException {
        Object id=servicio.ejecutar(Operacion.REGISTRAR_CLIENTE,valores).first();
        return new Opcion(id,(valores[0]+" "+valores[1]).strip());
    }
}
