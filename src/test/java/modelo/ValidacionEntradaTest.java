package modelo;

import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;
import static modelo.ValidacionEntrada.*;
import static org.junit.jupiter.api.Assertions.*;

class ValidacionEntradaTest {
    @Test void validaDniConCerosInicialesYLongitudExacta() {
        assertNull(DNI.error("00112233", false));
        assertNull(DNI.error("", false));
        for (String invalido : List.of("0123456", "012345678", "00000000", "11111111", "0123456A", "0123456١"))
            assertNotNull(DNI.error(invalido, false), invalido);
    }

    @Test void validaRucRequeridoDeFactura() {
        assertNull(RUC.error("10011223345", true));
        assertNull(RUC.error("", false));
        for (String invalido : List.of("", "0123456789", "012345678901", "00000000000", "11111111111", "0123456789A"))
            assertNotNull(RUC.error(invalido, true), invalido);
    }

    @Test void validaNombresYApellidos() {
        assertNull(NOMBRES.error("María-José", true));
        assertNull(APELLIDOS.error("D'Ávila Peña", false));
        assertNotNull(NOMBRES.error("María2", true));
        assertNotNull(APELLIDOS.error("Peña7", false));
    }

    @Test void validaMovilOpcionalYPermiteEscribirPorPartes() {
        assertNull(TELEFONO.error("", false));
        assertNull(TELEFONO.error("981228344", false));
        assertNull(TELEFONO.errorEdicion("9812"));
        assertEquals("El teléfono debe empezar con 9", TELEFONO.errorEdicion("1"));
        for (String invalido : List.of("9", "9812283440", "111111111", "999999999", "98122834A"))
            assertNotNull(TELEFONO.error(invalido, false), invalido);
    }

    @Test void validaLimiteDeEfectivoYVuelto() {
        assertEquals(new BigDecimal("1499.99"), importeEfectivo("1499,99"));
        for (String valido : List.of("1500", "1500.00", "1500,00"))
            assertEquals(new BigDecimal("1500.00"), importeEfectivo(valido));
        for (String invalido : List.of("1500.01", "1500,01", "-1", "1e3", "1.00,0", "50.001"))
            assertThrows(IllegalArgumentException.class, () -> importeEfectivo(invalido), invalido);
        var total = new BigDecimal("36.70");
        assertEquals(new BigDecimal("13.30"), new PagoEfectivo(importeEfectivo("50,00")).calcularVuelto(total));
        assertFalse(new PagoEfectivo(importeEfectivo("36.69")).validarDatos(total));
    }

    @Test void validaCantidadEnteraDeLaLinea() {
        assertNull(CANTIDAD.error("1", true));
        assertNull(CANTIDAD.error("10", true));
        for (String invalido : List.of("", "0", "11", "100", "1.5", "-1"))
            assertNotNull(CANTIDAD.error(invalido, true), invalido);
    }
}
