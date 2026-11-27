package repository;

import db.Conexion;
import java.sql.SQLException;
import modelo.TablaDatos;

public final class AccesoRepositorio {
    private final Conexion conexion;

    public AccesoRepositorio(Conexion conexion) {this.conexion=conexion;}

    public TablaDatos credencial(String usuario)throws SQLException {
        try(var c=conexion.abrir()) {
            return Jdbc.llamar(c,"sp_obtener_credencial",usuario);
        }
    }

    public TablaDatos puestos(long cuenta,String sello)throws SQLException {
        try(var c=conexion.abrir()) {
            return Jdbc.llamar(c,"sp_puestos_disponibles",cuenta,sello);
        }
    }

    public void verificarPuesto(long cuenta,String sello,modelo.PuestoDisponible puesto)throws SQLException {
        try(var c=conexion.abrir()) {
            Jdbc.llamar(c,"sp_contexto_puesto",cuenta,sello,puesto.rol().name(),puesto.cobertura());
        }
    }

    public void registrarEvento(Object cuenta,String tipo,String resultado,String usuario)throws SQLException {
        try(var c=conexion.abrir()) {
            Jdbc.llamar(c,"sp_registrar_evento_acceso",cuenta,tipo,resultado,usuario);
        }
    }

    public void cambiarClave(long cuenta,String hashAnterior,String hashNuevo)throws SQLException {
        try(var c=conexion.abrir()) {
            Jdbc.llamar(c,"sp_cambiar_clave",cuenta,hashAnterior,hashNuevo);
        }
    }

    public void iniciarAdministrador(String nombre,String apellido,String codigo,String turno,String usuario,String hash)
            throws SQLException {
        try(var c=conexion.abrir()) {
            Object id=Jdbc.leer(c,"SELECT id_turno FROM v_turnos_app WHERE nombre_turno=?",turno).first();
            Jdbc.llamar(c,"sp_inicializar_admin",nombre,apellido,codigo,id,usuario,hash);
        }
    }
}
