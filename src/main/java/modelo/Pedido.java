package modelo;

import java.util.*;
import java.math.BigDecimal;

public class Pedido {
    private Long idPedido;
    private Atencion atencion;
    private Empleado mozo;
    private final List<DetallePedido> detalles=new ArrayList<>();

    protected Pedido() {}
    public Pedido(Atencion atencion,Empleado mozo){this.atencion=atencion;this.mozo=mozo;}
    public Pedido(long id,Atencion atencion,Empleado mozo){this(atencion,mozo);idPedido=id;}
    public void agregarDetalle(DetallePedido detalle){detalles.add(Objects.requireNonNull(detalle));}
    public void retirarDetalle(DetallePedido detalle){detalles.remove(detalle);}
    public void sustituirDetalle(DetallePedido actual,DetallePedido nuevo){
        int index=detalles.indexOf(actual);
        if(index<0)throw new IllegalArgumentException("El ítem no pertenece al pedido.");
        detalles.set(index,Objects.requireNonNull(nuevo));
    }
    public BigDecimal calcularTotal(){return detalles.stream().map(DetallePedido::calcularSubtotal)
            .reduce(BigDecimal.ZERO.setScale(2),BigDecimal::add);}
    public List<DetallePedido> detalles(){return List.copyOf(detalles);}
    public long id(){return idPedido;}
}
