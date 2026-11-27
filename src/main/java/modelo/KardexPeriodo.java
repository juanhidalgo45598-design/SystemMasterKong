package modelo;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

public record KardexPeriodo(BigDecimal inicial, BigDecimal cierre, BigDecimal ingresos,
                            LocalDateTime inicioHistorial, boolean comienzaAntesDelHistorial,
                            List<MovimientoInsumo> movimientos) {
    public KardexPeriodo {
        movimientos=List.copyOf(movimientos);
    }
}
