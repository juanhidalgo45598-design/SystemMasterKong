package modelo;

import interfaz.IMetodoPago;
import java.math.BigDecimal;

public class PagoDigital implements IMetodoPago {
    public enum BilleteraDigital {YAPE, PLIN}
    private String numeroOperacion;
    private BilleteraDigital aplicativo;

    protected PagoDigital() {}

    public PagoDigital(String numeroOperacion,BilleteraDigital aplicativo) {
        this.numeroOperacion=numeroOperacion;
        this.aplicativo=aplicativo;
    }

    @Override public boolean validarDatos(BigDecimal total) {
        return aplicativo!=null && numeroOperacion!=null && !numeroOperacion.isBlank() && numeroOperacion.length()<=100;
    }

    @Override public String obtenerDetallePago() {return aplicativo+" · referencia "+numeroOperacion;}
    @Override public String medio() {return aplicativo.name();}
    @Override public String referencia() {return numeroOperacion;}
}
