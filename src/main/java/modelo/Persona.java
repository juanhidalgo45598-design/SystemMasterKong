
package modelo;


public class Persona {
    
    private Long idPersona;
    private String nombre;
    private String tipoDocumento;
    private String numeroDocumento;
    private String telefono;

    protected Persona() {
    }

    public Persona(DatosPersona datos) {
        idPersona=datos.id();
        nombre=datos.nombre();
        tipoDocumento=datos.tipoDocumento();
        numeroDocumento=datos.numeroDocumento();
        telefono=datos.telefono();
    }

    public boolean validarDocumento() {
        return numeroDocumento!=null && !numeroDocumento.isBlank()
                && (!"DNI".equals(tipoDocumento) || numeroDocumento.matches("[0-9]{8}"));
    }

    public void actualizarDatos(String nuevoTelefono) {
        this.telefono = nuevoTelefono;
    }

    public Long getIdPersona() {
        return idPersona;
    }

    public void setIdPersona(Long idPersona) {
        this.idPersona = idPersona;
    }

    public String getNombre() {
        return nombre;
    }

    public void setNombre(String nombre) {
        this.nombre = nombre;
    }

    public String getTipoDocumento() {
        return tipoDocumento;
    }

    public void setTipoDocumento(String tipoDocumento) {
        this.tipoDocumento = tipoDocumento;
    }

    public String getNumeroDocumento() {
        return numeroDocumento;
    }

    public void setNumeroDocumento(String numeroDocumento) {
        this.numeroDocumento = numeroDocumento;
    }

    public String getTelefono() {
        return telefono;
    }

    public void setTelefono(String telefono) {
        this.telefono = telefono;
    }
    
    

    
    
    
}
