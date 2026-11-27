package modelo;
import java.math.BigDecimal;
public class DetallePedido {
    private Platillo platillo;
    private int cantidad;
    private BigDecimal precioUnitario;
    private String observaciones,estado;
    protected DetallePedido(){}

    public DetallePedido(Platillo platillo,int cantidad,BigDecimal precio) {this(platillo,cantidad,precio,null,"PENDIENTE");}
    public void cambiarCantidad(int cantidad) {
        if(cantidad<=0)throw new IllegalArgumentException("La cantidad debe ser positiva.");
        this.cantidad=cantidad;
    }
    public void cambiarObservaciones(String texto) {observaciones=texto;}
    public DetallePedido(Platillo platillo,int cantidad,BigDecimal precio,String observaciones,String estado){
        this.platillo=platillo;this.cantidad=cantidad;this.precioUnitario=precio;this.observaciones=observaciones;this.estado=estado;
    }
    public BigDecimal calcularSubtotal(){return precioUnitario.multiply(BigDecimal.valueOf(cantidad));}
    public String descripcion(){return cantidad+" × "+platillo.nombre()+"    S/ "+calcularSubtotal();}
}
