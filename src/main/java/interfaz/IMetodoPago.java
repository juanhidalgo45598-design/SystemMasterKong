package interfaz;

import java.math.BigDecimal;

public interface IMetodoPago {
    boolean validarDatos(BigDecimal total);
    String obtenerDetallePago();
    String medio();
    default BigDecimal recibido() {return null;}
    default String referencia() {return null;}
}
