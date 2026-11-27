package modelo;

public class Empleado extends Persona {
    private String codigoEmpleado;
    private String turno;

    protected Empleado() {}
    public Empleado(DatosPersona datos,String codigo,String turno) {
        super(datos);
        codigoEmpleado=codigo;
        this.turno=turno;
    }
    public Empleado(long id,String nombre,String codigo,String turno) {
        this(new DatosPersona(id,nombre,null,null,null),codigo,turno);
    }
    public String obtenerCodigoEmpleado(){return codigoEmpleado;}
    public String obtenerTurno(){return turno;}
}
