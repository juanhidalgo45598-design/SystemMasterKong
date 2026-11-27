package service;

import java.sql.SQLException;
import modelo.Atencion;

public final class PrecuentaService {
    private final PuestoService puesto;

    public PrecuentaService(PuestoService puesto) {this.puesto=puesto;}

    public Atencion cargar(long id)throws SQLException {
        return puesto.consultarAtencion(id);
    }

    public String resumir(long id)throws SQLException {
        var atencion=cargar(id);
        return resumir(atencion)+"\nTOTAL A PAGAR: S/ "+atencion.calcularCuenta().toPlainString().replace('.',',');
    }

    public String resumir(Atencion atencion) {
        StringBuilder texto=new StringBuilder(atencion.descripcionMesas()+" · "+atencion.cantidadComensales()+" comensales\n"
                +atencion.cliente().getNombre()+"\nMozo: "+atencion.mozo().getNombre()+"\n");
        for(var pedido:atencion.pedidos()) {
            texto.append("\nPedido ").append(pedido.id()).append('\n');
            for(var detalle:pedido.detalles())texto.append(detalle.descripcion()).append('\n');
        }
        return texto.toString();
    }
}
