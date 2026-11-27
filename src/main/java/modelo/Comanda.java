package modelo;

import java.time.LocalDateTime;

public class Comanda {
    private Long idComanda;
    private Pedido pedido;
    private LocalDateTime fechaGeneracion;

    protected Comanda() {}

    public Comanda(Pedido pedido,LocalDateTime fecha) {
        this.pedido=pedido;
        this.fechaGeneracion=fecha;
    }

    public Comanda(long id,Pedido pedido,LocalDateTime fecha) {
        this(pedido,fecha);
        this.idComanda=id;
    }

    public long id() {return idComanda;}
    public Pedido pedido() {return pedido;}
    public LocalDateTime fechaGeneracion() {return fechaGeneracion;}
}
