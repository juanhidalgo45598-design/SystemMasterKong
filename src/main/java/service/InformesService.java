package service;

import modelo.Consulta;
import modelo.MovimientoInsumo;
import modelo.KardexPeriodo;
import java.time.LocalDateTime;
import java.util.ArrayList;

import modelo.RolOperador;
import java.sql.SQLException;
import java.time.LocalDate;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.LinkedHashMap;

public final class InformesService {
    private final PuestoService puesto;

    public InformesService(PuestoService puesto) {this.puesto=puesto;}

    private static final java.util.Map<String,String> TIPOS=java.util.Map.of(
        "ASIGNAR","Mesas asignadas",
        "CONFIRMAR","Pedidos confirmados",
        "PREPARAR","Ítems iniciados en cocina",
        "MARCAR_LISTO","Ítems marcados como listos",
        "ENTREGAR","Ítems entregados",
        "COBRAR","Cobros registrados"
    );

    public String actividad(Object cuenta,LocalDate desde,LocalDate hasta,String operacion)throws SQLException{
        var datos=puesto.consultar(Consulta.ACTIVIDAD_PERIODO,desde,hasta.plusDays(1),operacion,operacion,cuenta).rows();
        if(datos.isEmpty())throw new IllegalArgumentException("Seleccione una cuenta de operador.");
        var perfil=datos.getFirst();
        var rol=RolOperador.valueOf(perfil[1].toString());
        var conteos=new LinkedHashMap<String,Integer>();
        for(String tipo:switch(rol){
            case RECEPCIONISTA -> new String[]{"ASIGNAR"};
            case MOZO -> new String[]{"CONFIRMAR","ENTREGAR"};
            case COCINA -> new String[]{"PREPARAR","MARCAR_LISTO"};
            case CAJERO -> new String[]{"COBRAR"};
            case ADMINISTRADOR -> new String[0];
        }) if("Todas".equals(operacion) || tipo.equals(operacion))conteos.put(tipo,0);
        var historial=new StringBuilder();
        for(var row:datos) {
            if(row[3]==null)continue;
            String tipo=row[3].toString();
            conteos.merge(tipo,1,Integer::sum);
            historial.append(row[2]).append("   ").append(RolOperador.valueOf(row[5].toString()).puesto())
                .append("   ").append(TIPOS.getOrDefault(tipo,tipo))
                .append("   #").append(row[4]).append('\n');
        }
        var out=new StringBuilder(perfil[0]+" · "+rol.puesto()+"\n"+desde+" al "+hasta+"\n\n");
        out.append("Operaciones por tipo\n");
        conteos.forEach((tipo,n)->out.append(TIPOS.getOrDefault(tipo,tipo)).append("   ").append(n).append('\n'));
        out.append("Total de operaciones   ").append(conteos.values().stream().mapToInt(Integer::intValue).sum());
        out.append("\n\nHistorial de operaciones\n").append(historial.isEmpty()?"Sin operaciones registradas.":historial);
        return out.toString();
    }

    public KardexPeriodo kardex(Object insumo,LocalDate desde,LocalDate hasta)throws SQLException {
        var filas=puesto.consultar(Consulta.KARDEX,insumo,desde,desde,hasta.plusDays(1)).rows();
        if(filas.isEmpty())throw new IllegalArgumentException("El insumo ya no está disponible.");
        var cabecera=filas.getFirst();
        var inicial=(BigDecimal)cabecera[8];
        var inicioHistorial=(LocalDateTime)cabecera[9];
        var ingresos=BigDecimal.ZERO;
        var movimientos=new ArrayList<MovimientoInsumo>();
        for(var fila:filas){
            if(fila[0]==null)continue;
            var m=new MovimientoInsumo((LocalDateTime)fila[0],fila[1].toString(),fila[2],fila[3].toString(),
                    (BigDecimal)fila[4],(BigDecimal)fila[5],(BigDecimal)fila[6],(String)fila[7]);
            if("ENTRADA".equals(m.tipo()))ingresos=ingresos.add(m.entrada());
            movimientos.add(m);
        }
        if(inicial==null && !movimientos.isEmpty() && "APERTURA".equals(movimientos.getFirst().tipo())){
            inicial=movimientos.getFirst().saldo();
        }
        var cierre=movimientos.isEmpty()?inicial:movimientos.getLast().saldo();
        return new KardexPeriodo(inicial,cierre,ingresos,inicioHistorial,
                inicioHistorial!=null && desde.isBefore(inicioHistorial.toLocalDate()),movimientos);
    }

    public String cuadre(LocalDate desde,LocalDate hasta)throws SQLException {
        if(hasta.isBefore(desde))throw new IllegalArgumentException("Revise el intervalo.");
        var filas=puesto.consultar(Consulta.CUADRE,desde,hasta.plusDays(1)).rows();
        if(filas.isEmpty())return "No hay cobros en ese período.";
        var out=new StringBuilder(desde+" al "+hasta+" · Cobros por fecha de pago\n\n");
        for(var f:filas.stream().limit(500).toList()){
            out.append("%s · Atención %s · %s %s-%s · %s · S/ %s%s%n".formatted(f[1],f[0],f[4],f[5],f[6],
                    f[2],f[3],f[7]==null?"":" · Ref. "+f[7]));
        }
        if(filas.size()>500)out.append("\nSe muestran los 500 más recientes. Acote las fechas para ver más detalle.");
        return out.toString();
    }

    public String ventas(LocalDate desde,LocalDate hasta)throws SQLException {
        Object[] rango={desde,hasta};
        var resultados=puesto.consultarPar(Consulta.VENTAS_MEDIOS,rango,Consulta.COMENSALES,rango);
        long personas=((Number)resultados[1].first()).longValue();
        int atenciones=0;
        var total=BigDecimal.ZERO.setScale(2);
        var medios=new LinkedHashMap<String,String>();
        for(String medio:new String[]{"EFECTIVO","TARJETA","YAPE","PLIN"})medios.put(medio,"0 atenciones · S/ 0.00");
        for(var row:resultados[0].rows()) {
            atenciones+=((Number)row[1]).intValue();
            total=total.add((BigDecimal)row[2]);
            medios.put(row[0].toString(),row[1]+" atenciones · S/ "+row[2]);
        }
        var out=new StringBuilder("""
                %s al %s

                Total cobrado: S/ %s
                Atenciones cobradas: %d
                Comensales atendidos: %d
                Consumo por comensal: %s
                Consumo por atención cobrada: %s

                Las ventas se fechan por el pago. Los comensales se cuentan al cerrar la atención.
                El kardex registra el consumo cuando se confirma el pedido.

                Medios de pago
                """.formatted(desde,hasta,total,atenciones,personas,cociente(total,personas),cociente(total,atenciones)));
        medios.forEach((nombre,valor)->out.append(nombre).append(" · ").append(valor).append('\n'));
        out.append("\nPlatos vendidos por fecha de pago\n");
        var platos=puesto.consultar(Consulta.PLATOS_VENDIDOS,rango).rows();
        for(var fila:platos)out.append(fila[0]).append(fila[1].toString().isBlank()?"":" ("+fila[1]+")")
                .append(" · ").append(fila[2]).append('\n');
        if(platos.isEmpty())out.append("Sin datos.");
        return out.toString();
    }

    private static String cociente(BigDecimal total,long cantidad){
        return cantidad==0?"Sin datos":"S/ "+total.divide(BigDecimal.valueOf(cantidad),2,RoundingMode.HALF_UP);
    }
}
