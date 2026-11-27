package modelo;

import interfaz.IMetodoPago;
import java.math.BigDecimal;

public class PagoTarjeta implements IMetodoPago {
    private String referenciaExterna;

    protected PagoTarjeta() {}

    public PagoTarjeta(String referenciaExterna) {
        this.referenciaExterna=referenciaExterna;
    }

    @Override public boolean validarDatos(BigDecimal total) {
        return referenciaExterna!=null && !referenciaExterna.isBlank() && referenciaExterna.length()<=100;
    }

    @Override public String obtenerDetallePago() {return "Tarjeta · referencia "+referenciaExterna;}
    @Override public String medio() {return "TARJETA";}
    @Override public String referencia() {return referenciaExterna;}
}
