package modelo;

import java.math.BigDecimal;
import java.util.regex.Pattern;

public enum ValidacionEntrada {
    DNI(8, "[0-9]*", "El DNI debe tener 8 dígitos"),
    RUC(11, "[0-9]*", "El RUC debe tener 11 dígitos"),
    NOMBRES(150, "[\\p{L}\\p{M} '\u2019-]*", "Los nombres solo admiten letras, espacios, guiones y apóstrofos, hasta 150 caracteres"),
    APELLIDOS(100, "[\\p{L}\\p{M} '\u2019-]*", "Los apellidos solo admiten letras, espacios, guiones y apóstrofos, hasta 100 caracteres"),
    TELEFONO(9, "[0-9]*", "El teléfono debe tener 9 dígitos"),
    EFECTIVO(19, "[0-9]*([.,][0-9]{0,2})?", "Ingrese un importe sin signo y con hasta dos decimales"),
    CANTIDAD(2, "[1-9]?|10", "Puedes pedir hasta 10 unidades de este platillo por pedido");

    public static final String LIMITE_EFECTIVO = "El efectivo recibido no puede superar S/ 1 500,00";
    private static final BigDecimal MAX_EFECTIVO = new BigDecimal("1500.00");
    private static final Pattern REPETIDO = Pattern.compile("([0-9])\\1+");
    private static final Pattern DIGITO = Pattern.compile("[0-9]");
    private static final Pattern LETRA = Pattern.compile("\\p{L}");
    private final int limite;
    private final Pattern edicion;
    private final String mensaje;

    ValidacionEntrada(int limite, String edicion, String mensaje) {
        this.limite = limite;
        this.edicion = Pattern.compile(edicion);
        this.mensaje = mensaje;
    }

    public String errorEdicion(String texto) {
        if (this == EFECTIVO && edicion.matcher(texto).matches() && DIGITO.matcher(texto).find()) {
            int enteros = texto.split("[.,]", -1)[0].length();
            if (enteros > 16 || new BigDecimal(texto.replace(',', '.')).compareTo(MAX_EFECTIVO) > 0)
                return LIMITE_EFECTIVO;
        }
        if (this == TELEFONO && !texto.isEmpty() && texto.charAt(0) != '9' && edicion.matcher(texto).matches())
            return "El teléfono debe empezar con 9";
        return texto.codePointCount(0, texto.length()) <= limite && edicion.matcher(texto).matches() ? null : mensaje;
    }

    public String error(String valor, boolean obligatorio) {
        String texto = valor == null ? "" : valor;
        if (texto.isEmpty() || ((this == NOMBRES || this == APELLIDOS) && texto.isBlank())) {
            if (!obligatorio) return null;
            if (this == NOMBRES) return "Ingrese los nombres";
            return mensaje;
        }
        var error = errorEdicion(texto);
        if (error != null) return error;
        return switch (this) {
            case DNI, RUC -> {
                if (texto.length() != limite) yield mensaje;
                if (REPETIDO.matcher(texto).matches())
                    yield "El documento no puede estar compuesto por un solo dígito repetido";
                yield null;
            }
            case NOMBRES, APELLIDOS -> LETRA.matcher(texto).find() ? null : mensaje;
            case TELEFONO -> {
                if (texto.length() != limite) yield mensaje;
                if (REPETIDO.matcher(texto).matches()) yield "El teléfono no puede estar compuesto por un solo dígito repetido";
                yield null;
            }
            case EFECTIVO -> DIGITO.matcher(texto).region(texto.length() - 1, texto.length()).matches() ? null : mensaje;
            case CANTIDAD -> null;
        };
    }

    public void exigir(String valor, boolean obligatorio) {
        var error = error(valor, obligatorio);
        if (error != null) throw new IllegalArgumentException(error);
    }

    public static BigDecimal importeEfectivo(String texto) {
        EFECTIVO.exigir(texto, true);
        return new BigDecimal(texto.replace(',', '.')).setScale(2);
    }

    public static boolean efectivoRepresentable(BigDecimal importe) {
        return importe != null && importe.signum() >= 0 && importe.scale() >= 0 && importe.scale() <= 2
                && importe.compareTo(MAX_EFECTIVO) <= 0;
    }
}
