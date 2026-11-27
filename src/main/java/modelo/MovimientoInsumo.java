package modelo;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public record MovimientoInsumo(LocalDateTime fecha,String tipo,Object referencia,String operador,
                                BigDecimal entrada,BigDecimal salida,BigDecimal saldo,String motivo) {}
