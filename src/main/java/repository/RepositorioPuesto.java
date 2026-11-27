package repository;

import db.Conexion;
import java.sql.Connection;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.Locale;
import modelo.*;

public final class RepositorioPuesto {
    /** Credencial interna de una sesión. Su representación jamás incluye el sello. */
    public record Acceso(int cuenta,int empleado,RolOperador rol,String usuario,String sello,Integer cobertura) {
        @Override public String toString() {return "Acceso["+rol+"]";}
    }

    private final Conexion conexion;

    public RepositorioPuesto(Conexion conexion) {this.conexion=conexion;}

    public DatosPuesto cargar(Acceso acceso,Consulta consulta,Object... valores)throws SQLException {
        try(var c=conexion.abrir()) {
            validar(c,acceso);
            TablaDatos datos=leer(c,acceso,consulta,valores);
            TablaDatos mozos=consulta==Consulta.MESAS?leer(c,acceso,Consulta.MOZOS_OPCIONES):null;
            TablaDatos pares=consulta==Consulta.MESAS?leer(c,acceso,Consulta.PARES_MESAS):null;
            return new DatosPuesto(datos,mozos,pares);
        }
    }

    public TablaDatos consultar(Acceso acceso,Consulta consulta,Object... valores)throws SQLException {
        try(var c=conexion.abrir()) {
            validar(c,acceso);
            return leer(c,acceso,consulta,valores);
        }
    }

    public Atencion consultarAtencion(Acceso acceso,long id)throws SQLException {
        return AtencionRepositorio.mapear(id,consultar(acceso,Consulta.CUENTA,id).rows());
    }

    public TablaDatos[] consultarPar(Acceso acceso,Consulta primera,Object[] argsPrimera,Consulta segunda,Object[] argsSegunda)
            throws SQLException {
        try(var c=conexion.abrir()) {
            validar(c,acceso);
            return new TablaDatos[]{leer(c,acceso,primera,argsPrimera),leer(c,acceso,segunda,argsSegunda)};
        }
    }

    public void validar(Acceso acceso)throws SQLException {
        try(var c=conexion.abrir()) {validar(c,acceso);}
    }

    private static void validar(Connection c,Acceso acceso)throws SQLException {
        try {
            Jdbc.llamar(c,"sp_contexto_puesto",acceso.cuenta,acceso.sello,acceso.rol.name(),acceso.cobertura);
        } catch(SQLException e) {
            if("45001".equals(e.getSQLState()))throw new SecurityException(e.getMessage(),e);
            throw e;
        }
    }

    private static TablaDatos leer(Connection c,Acceso acceso,Consulta consulta,Object... valores)throws SQLException {
        if(!CatalogoConsultas.permitida(consulta,acceso.rol))
            throw new SecurityException("El puesto no tiene permiso para esta consulta.");
        return Jdbc.leer(c,CatalogoConsultas.sql(consulta),
                CatalogoConsultas.argumentos(consulta,acceso.rol,acceso.empleado,valores));
    }

    public TablaDatos ejecutar(Acceso acceso,Operacion operacion,Object... valores)throws SQLException {
        String rutina="sp_"+operacion.name().toLowerCase(Locale.ROOT);
        try(var c=conexion.abrir()) {
            validar(c,acceso);
            if(acceso.rol!=rolDe(operacion,valores)) {
                Jdbc.llamar(c,"sp_registrar_evento_acceso",acceso.cuenta,"ACCESO_RESTRINGIDO","RECHAZO",acceso.usuario);
                throw new SecurityException("El puesto no tiene permiso para esta operación.");
            }
            Object[] argumentos=new Object[valores.length+1];
            argumentos[0]=acceso.cuenta;
            System.arraycopy(valores,0,argumentos,1,valores.length);
            return Jdbc.llamar(c,rutina,argumentos);
        } catch(SQLException e) {
            if(operacion==Operacion.ASIGNAR_MESA || operacion==Operacion.ASIGNAR_MESAS || operacion==Operacion.CONFIRMAR_PEDIDO || operacion==Operacion.COBRAR_ATENCION) {
                System.getLogger("MasterK").log(System.Logger.Level.WARNING,
                        "JDBC/MySQL · "+rutina+" · "+OffsetDateTime.now()+" · SQLState "+e.getSQLState()+" · código "+e.getErrorCode());
            }
            if("45001".equals(e.getSQLState()))throw new SecurityException(e.getMessage(),e);
            throw e;
        }
    }

    public TablaDatos guardarReceta(Acceso acceso,Object plato,java.util.List<IngredienteReceta> ingredientes)throws SQLException {
        return ejecutar(acceso,Operacion.REEMPLAZAR_RECETA,plato,jsonReceta(ingredientes));
    }

    public TablaDatos crearPlatillo(Acceso acceso,String nombre,Object categoria,java.math.BigDecimal precio,
                                    java.util.List<IngredienteReceta> ingredientes)throws SQLException {
        return ejecutar(acceso,Operacion.CREAR_PLATILLO,nombre,categoria,precio,jsonReceta(ingredientes));
    }

    private static String jsonReceta(java.util.List<IngredienteReceta> ingredientes) {
        var json=new java.util.StringJoiner(",","[","]");
        for(var ingrediente:ingredientes) {
            json.add("{\"id_insumo\":"+ingrediente.idInsumo()+",\"cantidad\":"+ingrediente.cantidad().toPlainString()+"}");
        }
        return json.toString();
    }

    private static RolOperador rolDe(Operacion operacion,Object[] valores) {
        return switch(operacion) {
            case ASIGNAR_MESA, ASIGNAR_MESAS, CANCELAR_ESPERA, CANCELAR_RESERVA, CERRAR_SIN_CONSUMO,
                 REGISTRAR_CLIENTE, REGISTRAR_ESPERA, RESERVAR_MESA, ESPERA_REGISTRAR, ESPERA_ESTIMAR, CLIENTE_TELEFONO -> RolOperador.RECEPCIONISTA;
            case ABRIR_PEDIDO, CONFIRMAR_PEDIDO, DESCARTAR_BORRADOR, EDITAR_DETALLE, ENTREGAR_LOTE, SOLICITAR_ANULACION -> RolOperador.MOZO;
            case ACTUALIZAR_ITEM -> "ENTREGADO".equals(valores[1])?RolOperador.MOZO:RolOperador.COCINA;
            case HABILITAR_PLATO_COCINA -> RolOperador.COCINA;
            case COBRAR_ATENCION -> RolOperador.CAJERO;
            case CANCELAR_ITEM, CONFIGURAR_PLATILLO, CREAR_PLATILLO, CREAR_CUENTA, DESACTIVAR_CUENTA,
                 GUARDAR_INSUMO, REGISTRAR_INSUMO, AJUSTAR_STOCK, REEMPLAZAR_RECETA, REGISTRAR_EMPLEADO, RESTABLECER_CLAVE, REGISTRAR_ENTRADA, KDS_UMBRALES, OTORGAR_COBERTURA, REVOCAR_COBERTURA -> RolOperador.ADMINISTRADOR;
        };
    }
}
