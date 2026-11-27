package modelo;

public class Mesa {
    public enum EstadoMesa {
        DISPONIBLE("Disponible"), OCUPADA("Ocupada"), RESERVADA("Reservada");
        private final String etiqueta;
        EstadoMesa(String etiqueta) {this.etiqueta=etiqueta;}
        public String etiqueta() {return etiqueta;}
        public static EstadoMesa desde(String etiqueta) {
            return valueOf(etiqueta.toUpperCase(java.util.Locale.ROOT));
        }
    }

    private Long idMesa;
    private int numeroMesa;
    private int capacidad;
    private int maximoAdmitido;
    private EstadoMesa estado;

    protected Mesa() {}

    public Mesa(int numeroMesa, int capacidad) {
        this(null,numeroMesa,capacidad,EstadoMesa.DISPONIBLE);
    }

    public Mesa(Long id, int numeroMesa, int capacidad, EstadoMesa estado) {
        this.idMesa=id;
        this.numeroMesa=numeroMesa;
        this.capacidad=capacidad;
        this.estado=estado;
        this.maximoAdmitido=capacidad==10?10:capacidad+1;
    }

    public Mesa(Long id,int numero,int capacidad,int maximoAdmitido,EstadoMesa estado) {
        this(id,numero,capacidad,estado);
        this.maximoAdmitido=maximoAdmitido;
    }

    public Long id() {return idMesa;}
    public int numero() {return numeroMesa;}
    public int capacidad() {return capacidad;}
    public EstadoMesa estado() {return estado;}
    public int maximoAdmitido() {return maximoAdmitido;}
    public boolean admite(int cantidad) {return cantidad>0 && cantidad<=maximoAdmitido();}
    public boolean estaDisponible() {return estado==EstadoMesa.DISPONIBLE;}
}
