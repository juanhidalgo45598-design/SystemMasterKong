package controller;

import java.math.BigDecimal;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import modelo.*;
import service.AccesoService;
import service.InformesService;
import service.PuestoService;

public final class ControladorAdministracion {
    private final PuestoService puesto;
    private final InformesService informes;

    ControladorAdministracion(PuestoService puesto,InformesService informes) {
        this.puesto=puesto;
        this.informes=informes;
    }

    public String otorgarCobertura(Object operador,RolOperador rol,String inicio,String fin)throws SQLException {
        var formato=java.time.format.DateTimeFormatter.ofPattern("dd/MM/uuuu HH:mm:ss")
                .withResolverStyle(java.time.format.ResolverStyle.STRICT);
        java.time.LocalDateTime desde,hasta;
        try {
            desde=java.time.LocalDateTime.parse(inicio.strip(),formato);
            hasta=java.time.LocalDateTime.parse(fin.strip(),formato);
        } catch(java.time.format.DateTimeParseException error) {
            throw new IllegalArgumentException("Use el formato dd/MM/aaaa HH:mm:ss, en hora de Lima.");
        }
        if(!desde.isBefore(hasta))throw new IllegalArgumentException("El fin debe ser posterior al inicio.");
        return ControladorPuesto.resultado(Operacion.OTORGAR_COBERTURA,
                puesto.ejecutar(Operacion.OTORGAR_COBERTURA,operador,rol.name(),desde,hasta));
    }

    public LocalDate hoy() {return LocalDate.now(ZoneId.of("America/Lima"));}

    public String ventasHoy()throws SQLException {
        LocalDate hoy=hoy();
        return informes.ventas(hoy,hoy);
    }

    public String ventas(String desde,String hasta)throws SQLException {
        var periodo=periodo(desde,hasta);
        return informes.ventas(periodo.desde,periodo.hasta);
    }

    public String actividad(Object operador,String desde,String hasta,String operacion)throws SQLException {
        var periodo=periodo(desde,hasta);
        return informes.actividad(operador,periodo.desde,periodo.hasta,operacion);
    }

    private record Periodo(LocalDate desde,LocalDate hasta) {}

    private static Periodo periodo(String desde,String hasta) {
        LocalDate inicio=LocalDate.parse(desde);
        LocalDate fin=LocalDate.parse(hasta);
        if(fin.isBefore(inicio))throw new IllegalArgumentException("Revise el intervalo.");
        return new Periodo(inicio,fin);
    }

    public String crearCuenta(Object empleado,Object usuario,Object rol,String clave)throws SQLException {
        var valores=puesto.ejecutar(Operacion.CREAR_CUENTA,empleado,usuario,rol,AccesoService.hash(clave));
        return ControladorPuesto.resultado(Operacion.CREAR_CUENTA,valores);
    }

    public String restablecerClave(Object operador,String clave)throws SQLException {
        var valores=puesto.ejecutar(Operacion.RESTABLECER_CLAVE,operador,AccesoService.hash(clave));
        return ControladorPuesto.resultado(Operacion.RESTABLECER_CLAVE,valores);
    }

    public TablaDatos[] receta(Object plato)throws SQLException {
        return puesto.consultarPar(Consulta.INSUMOS_OPCIONES,new Object[0],Consulta.RECETA,new Object[]{plato});
    }

    public TablaDatos[] nuevoPlato()throws SQLException {
        return puesto.consultarPar(Consulta.INSUMOS_OPCIONES,new Object[0],Consulta.CATEGORIAS,new Object[0]);
    }

    public String crearPlato(String nombre,Object categoria,String precio,List<IngredienteReceta> ingredientes)throws SQLException {
        String texto=precio.strip().replace(',','.');
        if(nombre.isBlank() || nombre.strip().length()>150 || categoria==null ||
                !texto.matches("[0-9]{1,8}(?:[.][0-9]{1,2})?") || new BigDecimal(texto).signum()<=0) {
            throw new IllegalArgumentException("Ingrese nombre, categoría y un precio positivo de hasta dos decimales.");
        }
        var datos=puesto.crearPlatillo(nombre.strip(),categoria,new BigDecimal(texto),ingredientes);
        return ControladorPuesto.resultado(Operacion.CREAR_PLATILLO,datos);
    }

    public String registrarInsumo(String nombre,String unidad,String existencia,String minimo)throws SQLException {
        var datos=puesto.ejecutar(Operacion.REGISTRAR_INSUMO,nombre.strip(),unidad.strip(),
                cantidadInventario(existencia),minimoOpcional(minimo));
        return ControladorPuesto.resultado(Operacion.REGISTRAR_INSUMO,datos);
    }

    public String ajustarStock(int insumo,String existencia,String minimo,BigDecimal anterior,BigDecimal umbral,String motivo)throws SQLException {
        var nuevoSaldo=cantidadInventario(existencia);
        var nuevoMinimo=cantidadInventario(minimo);
        var datos=puesto.ejecutar(Operacion.AJUSTAR_STOCK,insumo,
                nuevoSaldo.compareTo(anterior)==0?null:nuevoSaldo,
                nuevoMinimo.compareTo(umbral)==0?null:nuevoMinimo,motivo.strip());
        return ControladorPuesto.resultado(Operacion.AJUSTAR_STOCK,datos);
    }

    public String entrada(Object insumo,String cantidad,String motivo)throws SQLException {
        var datos=puesto.ejecutar(Operacion.REGISTRAR_ENTRADA,insumo,cantidadInventario(cantidad),motivo.strip());
        return "Saldo registrado: "+datos.first();
    }

    public KardexPeriodo kardex(Object insumo,String desde,String hasta)throws SQLException {
        var intervalo=periodo(desde,hasta);
        return informes.kardex(insumo,intervalo.desde,intervalo.hasta);
    }

    private static BigDecimal minimoOpcional(String valor) {
        return valor.isBlank()?null:cantidadInventario(valor);
    }

    private static BigDecimal cantidadInventario(String valor) {
        String texto=valor.strip().replace(',','.');
        if(!texto.matches("[0-9]{1,11}(?:[.][0-9]{1,3})?"))
            throw new IllegalArgumentException("Ingrese una cantidad no negativa, con hasta 11 enteros y 3 decimales.");
        return new BigDecimal(texto);
    }

    public BigDecimal cantidadReceta(String valor) {
        var cantidad=new BigDecimal(valor.replace(',','.'));
        if(cantidad.signum()<=0 || cantidad.scale()>3 || cantidad.compareTo(new BigDecimal("1000000000"))>=0)
            throw new IllegalArgumentException("Ingrese una cantidad positiva de hasta tres decimales.");
        return cantidad;
    }

    public String guardarReceta(Object plato,List<IngredienteReceta> ingredientes)throws SQLException {
        var datos=puesto.guardarReceta(plato,ingredientes);
        return ControladorPuesto.resultado(Operacion.REEMPLAZAR_RECETA,datos);
    }
}
