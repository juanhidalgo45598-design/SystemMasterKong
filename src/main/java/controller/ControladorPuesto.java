package controller;

import java.sql.SQLException;
import modelo.*;
import service.PuestoService;
import service.PrecuentaService;
import service.CajaService;
import service.InformesService;

/** Controla los datos y operaciones de una estación autenticada. */
public final class ControladorPuesto {
    private final PuestoService servicio;
    private final PrecuentaService precuentas;
    private final RolOperador rol;
    private final String usuario;
    private final boolean presentacion;
    private final Runnable cerrar;
    private final ControladorRecepcion recepcion;
    private final ControladorMozo mozo;
    private final ControladorCaja caja;
    private final ControladorAdministracion administracion;

    ControladorPuesto(PuestoService servicio,RolOperador rol,String usuario,boolean presentacion,Runnable cerrar) {
        this.servicio=servicio;
        this.rol=rol;
        this.usuario=usuario;
        this.presentacion=presentacion;
        this.cerrar=cerrar;
        precuentas=new PrecuentaService(servicio);
        recepcion=new ControladorRecepcion(servicio);
        mozo=new ControladorMozo(servicio);
        caja=new ControladorCaja(new CajaService(servicio,precuentas));
        administracion=new ControladorAdministracion(servicio,new InformesService(servicio));
    }

    public RolOperador rol() {return rol;}
    public boolean esPresentacion() {return presentacion;}
    public String usuario() {return usuario;}
    public void salir() {cerrar.run();}
    public ControladorRecepcion recepcion() {return recepcion;}
    public ControladorMozo mozo() {return mozo;}
    public ControladorCaja caja() {return caja;}
    public ControladorAdministracion administracion() {return administracion;}

    public DatosPuesto cargar(Consulta consulta,Object... valores)throws SQLException {
        return servicio.cargar(consulta,valores);
    }

    public TablaDatos opciones(Consulta consulta,Object... valores)throws SQLException {
        return servicio.consultar(consulta,valores);
    }

    public String ejecutar(Operacion operacion,Object... valores)throws SQLException {
        return resultado(operacion,servicio.ejecutar(operacion,valores));
    }

    static String resultado(Operacion operacion,TablaDatos datos) {
        if(datos.rows().isEmpty())return "Operación registrada.";
        return switch(operacion) {
            case ASIGNAR_MESA, ASIGNAR_MESAS -> "Atención "+datos.first()+" asignada. Mesas actualizadas.";
            case CONFIRMAR_PEDIDO -> "Comanda "+datos.first()+" enviada a cocina.";
            case ABRIR_PEDIDO -> "Pedido "+datos.first()+" en borrador.";
            default -> "Operación registrada. N.º "+datos.first()+".";
        };
    }

    public String cuadre(String desde,String hasta)throws SQLException {
        return new InformesService(servicio).cuadre(java.time.LocalDate.parse(desde),java.time.LocalDate.parse(hasta));
    }

    public String precuenta(Object id)throws SQLException {
        return precuentas.resumir(((Number)id).longValue());
    }
}
