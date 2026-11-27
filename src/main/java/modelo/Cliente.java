package modelo;

public class Cliente extends Persona {
    protected Cliente() {}
    public Cliente(DatosPersona datos) {super(datos);}
    public Cliente(long id,String nombre) {this(new DatosPersona(id,nombre,null,null,null));}
}
