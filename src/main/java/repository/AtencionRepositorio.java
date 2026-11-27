package repository;

import modelo.*;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

final class AtencionRepositorio {
    private AtencionRepositorio() {}

    static Atencion mapear(long id,List<Object[]> rows) {
        if(rows.isEmpty())throw new IllegalArgumentException("Atención cerrada o fuera de su puesto.");
        Object[] h=rows.getFirst();
        var segunda=h[22]==null?null:new Mesa(n(h[22]),(int)n(h[23]),(int)n(h[24]),Mesa.EstadoMesa.OCUPADA);
        var cuenta=new Atencion(id,new Cliente(n(h[0]),h[1].toString()),
                new Mesa(n(h[20]),(int)n(h[6]),(int)n(h[21]),Mesa.EstadoMesa.OCUPADA),segunda,
                new Empleado(n(h[2]),h[3].toString(),h[4].toString(),h[5].toString()),
                (int)n(h[18]),(LocalDateTime)h[19],(String)h[25],(String)h[26]);
        for(var r:rows){if(r[7]==null)continue;
            var cat=new Categoria(n(r[15]),r[16].toString(),null);String nombre=r[9].toString();
            if(!r[10].toString().isBlank())nombre+=" ("+r[10]+")";
            var precio=(BigDecimal)r[11];var plato=new Platillo(n(r[8]),nombre,cat,precio,TablaDatos.esVerdadero(r[17]));
            cuenta.pedido(n(r[7])).agregarDetalle(new DetallePedido(plato,(int)n(r[12]),precio,(String)r[13],r[14].toString()));
        }
        return cuenta;
    }

    private static long n(Object valor) {return ((Number)valor).longValue();}
}
