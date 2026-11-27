package modelo;

import java.math.BigDecimal;

public abstract class Comprobante {
    public record DatosComprobante(String serie,int numero,BigDecimal subtotal,BigDecimal igv) {
        public BigDecimal total() {return subtotal.add(igv);}
    }

    private DatosComprobante datos;

    protected Comprobante() {}

    public Comprobante(DatosComprobante datos) {this.datos=datos;}
    public DatosComprobante datos() {return datos;}
    protected boolean datosBaseValidos() {
        return datos!=null && !datos.serie().isBlank() && datos.serie().length()<=12 && datos.numero()>0;
    }

    public abstract boolean validarDatos();
    public abstract String tipo();
    public String dni() {return null;}
    public String ruc() {return null;}
    public String razon() {return null;}
    public String direccion() {return null;}
}
