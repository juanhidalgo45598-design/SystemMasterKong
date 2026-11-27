package modelo;

import java.util.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;

public class Atencion {
    private Long idAtencion;
    private Cliente cliente;
    private Empleado mozo;
    private Mesa mesa;
    private Mesa segundaMesa;
    private String dniCliente;
    private String rucCliente;
    private int cantidadComensales;
    private LocalDateTime fechaApertura;
    private final Map<Long,Pedido> pedidos=new LinkedHashMap<>();

    protected Atencion() {}

    public Atencion(Cliente cliente,Mesa mesa,Empleado mozo,int cantidad) {
        this.cliente=cliente;
        this.mesa=mesa;
        this.mozo=mozo;
        this.cantidadComensales=cantidad;
    }

    public Atencion(long id,Cliente cliente,Mesa mesa,Empleado mozo,int cantidad,LocalDateTime apertura) {
        this(cliente,mesa,mozo,cantidad);
        this.idAtencion=id;
        this.fechaApertura=apertura;
    }

    public Atencion(long id,Cliente cliente,Mesa mesa,Mesa segundaMesa,Empleado mozo,int cantidad,
                    LocalDateTime apertura,String dniCliente,String rucCliente) {
        this(id,cliente,mesa,mozo,cantidad,apertura);
        this.segundaMesa=segundaMesa;
        this.dniCliente=dniCliente;
        this.rucCliente=rucCliente;
    }

    public List<Mesa> mesas() {return segundaMesa==null?List.of(mesa):List.of(mesa,segundaMesa);}
    public String descripcionMesas() {
        return segundaMesa==null?"Mesa "+mesa.numero():"Mesas "+mesa.numero()+" y "+segundaMesa.numero();
    }
    public String dniCliente() {return dniCliente;}
    public String rucCliente() {return rucCliente;}

    public long id() {return idAtencion;}
    public Pedido pedido(long id){return pedidos.computeIfAbsent(id,key->new Pedido(key,this,mozo));}
    public BigDecimal calcularCuenta(){return pedidos.values().stream().map(Pedido::calcularTotal)
            .reduce(BigDecimal.ZERO.setScale(2),BigDecimal::add);}
    public Mesa mesa() {return mesa;}
    public Cliente cliente() {return cliente;}
    public Empleado mozo() {return mozo;}
    public int cantidadComensales() {return cantidadComensales;}
    public List<Pedido> pedidos() {return List.copyOf(pedidos.values());}
}
