package modelo;

public class CuentaOperador {
    private Long idCuenta;
    private Empleado empleado;
    private String nombreUsuario;
    private RolOperador rol;
    private String hashContrasena;
    private boolean activa;

    protected CuentaOperador() {}

    public CuentaOperador(Empleado empleado, String usuario, RolOperador rol, String hash) {
        this.empleado = empleado;
        this.nombreUsuario = usuario;
        this.rol = rol;
        this.hashContrasena = hash;
        this.activa = true;
    }

    public CuentaOperador(long id, Empleado empleado, String usuario, RolOperador rol, String hash) {
        this(empleado, usuario, rol, hash);
        this.idCuenta = id;
    }

    public long id() {
        return idCuenta;
    }

    public Empleado empleado() {
        return empleado;
    }

    public void desactivar() {
        activa = false;
    }

    public boolean estaActiva() {
        return activa;
    }

    public RolOperador rol() {
        return rol;
    }

    public String nombreUsuario() {
        return nombreUsuario;
    }

}
