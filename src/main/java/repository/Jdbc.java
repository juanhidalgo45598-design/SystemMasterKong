package repository;

import java.sql.Connection;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import modelo.TablaDatos;

/** SQL de origen interno al repositorio. Los valores siempre viajan enlazados. */
final class Jdbc {
    private Jdbc() {}

    static TablaDatos leer(Connection c,String sql,Object... args) throws SQLException {
        try(var st=c.prepareStatement(sql)){
            for(int i=0;i<args.length;i++) st.setObject(i+1,args[i]);
            boolean result=st.execute();
            while(!result && st.getUpdateCount()!=-1)result=st.getMoreResults();
            List<String> columns=new ArrayList<>(); List<Object[]> rows=new ArrayList<>();
            if(result)try(var rs=st.getResultSet()){
                int n=rs.getMetaData().getColumnCount();
                for(int i=1;i<=n;i++)columns.add(rs.getMetaData().getColumnLabel(i));
                while(rs.next()){Object[] row=new Object[n];for(int i=0;i<n;i++)row[i]=rs.getObject(i+1);rows.add(row);}
            }
            return new TablaDatos(columns,rows);
        }
    }
    static TablaDatos llamar(Connection conexion,String rutina,Object... argumentos)throws SQLException {
        String lugares=String.join(",",Collections.nCopies(argumentos.length,"?"));
        return leer(conexion,"CALL "+rutina+"("+lugares+")",argumentos);
    }
}
