package modelo;

import java.util.Arrays;
import java.util.List;

/** Instantánea de una consulta. Quien la consume trata las filas como datos de solo lectura. */
public record TablaDatos(List<String> columns,List<Object[]> rows) {
    public TablaDatos {
        columns=List.copyOf(columns);
        rows=List.copyOf(rows);
    }

    public Object first() {
        return rows.isEmpty()?null:rows.getFirst()[0];
    }

    public boolean mismoContenido(TablaDatos otra) {
        if(otra==null || !columns.equals(otra.columns) || rows.size()!=otra.rows.size())return false;
        for(int i=0;i<rows.size();i++) {
            if(!Arrays.equals(rows.get(i),otra.rows.get(i)))return false;
        }
        return true;
    }

    public static boolean esVerdadero(Object valor) {
        return Boolean.TRUE.equals(valor) || "1".equals(String.valueOf(valor));
    }
}
