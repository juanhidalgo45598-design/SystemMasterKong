package service;

import java.math.BigDecimal;
import java.util.Objects;
import static modelo.ValidacionEntrada.*;
import java.sql.SQLException;
import modelo.*;
import repository.RepositorioPuesto;

public final class PuestoService {
    private final AccesoService acceso;
    private final AccesoService.Session sesion;
    private final RepositorioPuesto repositorio;

    public PuestoService(AccesoService acceso,AccesoService.Session sesion,RepositorioPuesto repositorio) {
        this.acceso=acceso;
        this.sesion=sesion;
        this.repositorio=repositorio;
    }

    public DatosPuesto cargar(Consulta consulta,Object... valores)throws SQLException {
        return repositorio.cargar(acceso.exigir(sesion),consulta,valores);
    }

    public TablaDatos consultar(Consulta consulta,Object... valores)throws SQLException {
        return repositorio.consultar(acceso.exigir(sesion),consulta,valores);
    }

    public Atencion consultarAtencion(long id)throws SQLException {
        return repositorio.consultarAtencion(acceso.exigir(sesion),id);
    }

    public TablaDatos[] consultarPar(Consulta primera,Object[] argsPrimera,Consulta segunda,Object[] argsSegunda)
            throws SQLException {
        return repositorio.consultarPar(acceso.exigir(sesion),primera,argsPrimera,segunda,argsSegunda);
    }

    public TablaDatos ejecutar(Operacion operacion,Object... valores)throws SQLException {
        validarEntrada(operacion,valores);
        return repositorio.ejecutar(acceso.exigir(sesion),operacion,valores);
    }

    private static void validarEntrada(Operacion operacion,Object[] valores) {
        switch(operacion) {
            case REGISTRAR_CLIENTE, REGISTRAR_EMPLEADO -> {
                NOMBRES.exigir(Objects.toString(valores[0],null),true);
                APELLIDOS.exigir(Objects.toString(valores[1],null),false);
                DNI.exigir(Objects.toString(valores[2],null),false);
                if(operacion==Operacion.REGISTRAR_CLIENTE) {
                    RUC.exigir(Objects.toString(valores[3],null),false);
                    TELEFONO.exigir(Objects.toString(valores[4],null),false);
                }
            }
            case CLIENTE_TELEFONO -> TELEFONO.exigir(Objects.toString(valores[1],null),false);
            case COBRAR_ATENCION -> {
                if("BOLETA".equals(valores[5]))DNI.exigir(Objects.toString(valores[9],null),false);
                if("FACTURA".equals(valores[5]))RUC.exigir(Objects.toString(valores[10],null),true);
                if("EFECTIVO".equals(valores[2])) {
                    BigDecimal recibido=importeEfectivo(Objects.toString(valores[3],null));
                    if(recibido.compareTo((BigDecimal)valores[1])<0)
                        throw new IllegalArgumentException("El efectivo recibido es insuficiente");
                }
            }
            case EDITAR_DETALLE -> {
                String cantidad=Objects.toString(valores[3],null);
                if(!("0".equals(cantidad) && valores[1]!=null && valores[2]==null))
                    CANTIDAD.exigir(cantidad,true);
            }
            default -> {}
        }
    }

    public TablaDatos crearPlatillo(String nombre,Object categoria,java.math.BigDecimal precio,
                                    java.util.List<IngredienteReceta> ingredientes)throws SQLException {
        return repositorio.crearPlatillo(acceso.exigir(sesion),nombre,categoria,precio,ingredientes);
    }

    public TablaDatos guardarReceta(Object plato,java.util.List<IngredienteReceta> ingredientes)throws SQLException {
        return repositorio.guardarReceta(acceso.exigir(sesion),plato,ingredientes);
    }

    public void validar()throws SQLException {
        repositorio.validar(acceso.exigir(sesion));
    }
}
