package modelo;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;

public record PuestoDisponible(RolOperador rol,Integer cobertura,LocalDateTime fin) {
    private static final DateTimeFormatter FECHA=DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");

    @Override public String toString() {
        return rol.puesto()+(cobertura==null?" · habitual":" · cobertura hasta "+FECHA.format(fin));
    }
}
