package modelo;

import interfaz.IMetodoPago;
import java.math.BigDecimal;

public class PagoEfectivo implements IMetodoPago {
    private BigDecimal montoRecibido;

    protected PagoEfectivo() {}

    public PagoEfectivo(BigDecimal montoRecibido) {
        this.montoRecibido=montoRecibido;
    }

    @Override public boolean validarDatos(BigDecimal total) {
        return ValidacionEntrada.efectivoRepresentable(montoRecibido) && montoRecibido.compareTo(total)>=0;
    }

    @Override public String obtenerDetallePago() {return "Efectivo recibido   S/ "+montoRecibido;}
    @Override public String medio() {return "EFECTIVO";}
    @Override public BigDecimal recibido() {return montoRecibido;}
    public BigDecimal calcularVuelto(BigDecimal total) {return montoRecibido.subtract(total);}
}
