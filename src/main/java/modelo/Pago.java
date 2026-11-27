package modelo;

import interfaz.IMetodoPago;
import java.math.BigDecimal;

public class Pago {
    private Atencion atencion;
    private BigDecimal montoPagado;
    private IMetodoPago metodo;

    protected Pago() {}

    public Pago(Atencion atencion,BigDecimal monto,IMetodoPago metodo) {
        this.atencion=atencion;
        this.montoPagado=monto;
        this.metodo=metodo;
    }

    public Atencion atencion() {return atencion;}
    public BigDecimal monto() {return montoPagado;}
    public IMetodoPago metodo() {return metodo;}
    public boolean validarMedio() {return montoPagado.signum()>0 && metodo.validarDatos(montoPagado);}
    public String obtenerDetalleDelPago() {return metodo.obtenerDetallePago();}
}
