package modelo;

import java.time.LocalDateTime;

public class GrupoEnEspera {
    public enum EstadoEspera {ESPERANDO, ATENDIDA, CANCELADA}

    private Long idEspera;
    private Cliente cliente;
    private int cantidadComensales;
    private LocalDateTime horaLlegada;
    private EstadoEspera estado;

    protected GrupoEnEspera() {}

    public GrupoEnEspera(Cliente cliente,int cantidad,LocalDateTime llegada){
        if(cantidad<=0)throw new IllegalArgumentException("Indique la cantidad de comensales.");
        this.cliente=cliente;
        cantidadComensales=cantidad;
        horaLlegada=llegada;
        estado=EstadoEspera.ESPERANDO;
    }

    public GrupoEnEspera(long id,Cliente cliente,int cantidad,LocalDateTime llegada) {
        this(cliente,cantidad,llegada);
        idEspera=id;
    }

    public long id(){return idEspera;}
    public Cliente cliente(){return cliente;}
    public int cantidad(){return cantidadComensales;}
    public LocalDateTime horaLlegada(){return horaLlegada;}
    public void marcarAtendido(){estado=EstadoEspera.ATENDIDA;}
}
