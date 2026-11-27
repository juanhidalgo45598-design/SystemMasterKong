package controller;

public final class Mensajes {
    private Mensajes() {}

    public static String message(Throwable e) {
        if(e instanceof java.sql.SQLException s && !"45000".equals(s.getSQLState())){
            if (s.getSQLState()!=null && s.getSQLState().startsWith("08"))
                return "Conexión interrumpida. Consulte el registro antes de repetir la operación.";
            return switch (s.getErrorCode()) {
                case 1062 -> "Ya existe un registro con esos datos.";
                case 1264, 1366, 1406, 3819 -> "Revise el formato y los límites de los datos ingresados.";
                case 1205, 1213 -> "Operación no confirmada por concurrencia. Consulte el estado y vuelva a intentar.";
                default -> "MySQL rechazó la operación ("+s.getErrorCode()+"). Revise conexión, permisos y scripts.";
            };
        }
        if (e instanceof NumberFormatException) return "Ingrese un número válido.";
        if (e instanceof java.time.format.DateTimeParseException) return "Use el formato de fecha AAAA-MM-DD.";
        return e.getMessage()==null?"No se pudo completar la operación.":e.getMessage();
    }
}
