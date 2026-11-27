package controller;

import db.Conexion;
import java.sql.SQLException;
import java.util.prefs.Preferences;
import repository.AccesoRepositorio;
import repository.RepositorioPuesto;
import service.AccesoService;
import service.PuestoService;

public final class ControladorInicio {
    private static final String LOCAL="jdbc:mysql://localhost:3306/db_masterk_exposicion";
    // El nodo conserva las preferencias guardadas por la versión 3.2.
    private final Preferences preferencias=Preferences.userRoot().node("/kong");
    private Conexion conexion;
    private AccesoService acceso;

    public static final class Verificacion {
        private final AccesoService.Login acceso;

        private Verificacion(AccesoService.Login acceso) {this.acceso=acceso;}
        public boolean requiereCambio() {return acceso.change();}
    }

    public boolean tieneConexion() {return conexion!=null;}
    public String urlRecordada() {return preferencias.get("url",LOCAL);}
    public String usuarioRecordado() {return preferencias.get("user","");}

    public void cargarConexionDeEntorno() {
        String usuario=System.getenv("MASTERK_DB_USER");
        String clave=System.getenv("MASTERK_DB_PASSWORD");
        if(usuario!=null && clave!=null) {
            usarConexion(System.getenv().getOrDefault("MASTERK_DB_URL",urlRecordada()),usuario,clave);
        }
    }

    public void configurarConexion(String url,String usuario,String clave) {
        usarConexion(url,usuario,clave);
        preferencias.put("url",conexion.url());
        preferencias.put("user",conexion.usuario());
    }

    private void usarConexion(String url,String usuario,String clave) {
        usarConexion(new Conexion(url,usuario,clave));
    }

    private void usarConexion(Conexion configuracion) {
        conexion=configuracion;
        acceso=new AccesoService(new AccesoRepositorio(conexion));
    }

    public ControladorInicio paraOtraVentana() {
        if(conexion==null)throw new IllegalStateException("Configure la conexión MySQL antes de abrir otro puesto.");
        var otro=new ControladorInicio();
        otro.usarConexion(conexion);
        return otro;
    }

    public Verificacion verificar(String usuario,String clave)throws SQLException {
        return new Verificacion(acceso.login(usuario,clave));
    }

    public AccesoService.Entrada prepararPuestos(Verificacion verificacion,String claveNueva)throws SQLException {
        return acceso.preparar(verificacion.acceso,claveNueva);
    }

    public ControladorPuesto entrar(AccesoService.Entrada entrada,modelo.PuestoDisponible activo)throws SQLException {
        var emisor=acceso;
        var sesion=emisor.entrar(entrada,activo);
        var puesto=new PuestoService(emisor,sesion,new RepositorioPuesto(conexion));
        return new ControladorPuesto(puesto,sesion.rol(),sesion.usuario(),conexion.esPresentacion(),()->emisor.logout(sesion));
    }

    public void inicializar(String nombre,String apellido,String codigo,String turno,String usuario,String clave)
            throws SQLException {
        modelo.ValidacionEntrada.NOMBRES.exigir(nombre,true);
        modelo.ValidacionEntrada.APELLIDOS.exigir(apellido,false);
        acceso.iniciarAdministrador(nombre,apellido,codigo,turno,usuario,clave);
    }
}
