package vista;

import java.util.Arrays;
import java.util.List;
import javax.swing.table.AbstractTableModel;

final class ModeloTabla extends AbstractTableModel {
    private final String[] columnas;
    private List<Object[]> filas;
    private final boolean cronologico;

    ModeloTabla(String[] columnas,List<Object[]> filas) {
        this(columnas,filas,false);
    }

    ModeloTabla(String[] columnas,List<Object[]> filas,boolean cronologico) {
        this.cronologico=cronologico;
        this.columnas=columnas;
        this.filas=filas;
    }

    boolean mismasColumnas(String[] nombres) {return Arrays.equals(columnas,nombres);}

    void actualizar(List<Object[]> nuevas) {
        filas=nuevas;
        fireTableDataChanged();
    }

    @Override public Class<?> getColumnClass(int col) {
        if(cronologico && (columnas[col].equals("fecha llegada") || columnas[col].equals("hora estimada")
                || columnas[col].equals("fecha apertura")))
            return java.time.LocalDateTime.class;
        return Object.class;
    }

    @Override public int getColumnCount() {return columnas.length;}
    @Override public int getRowCount() {return filas.size();}
    @Override public String getColumnName(int col) {return columnas[col];}
    @Override public Object getValueAt(int fila,int col) {return filas.get(fila)[col];}
}
