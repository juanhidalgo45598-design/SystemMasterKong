package db;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;

/** Parámetros JDBC por puesto. La contraseña permanece en memoria. */
public final class Conexion {
    private final String url,usuario;
    private final String password;

    public Conexion(String url,String user,String password){
        if (!url.matches("jdbc:mysql://(?:[A-Za-z0-9.-]+|\\[[0-9A-Fa-f:]+\\])(?::[0-9]{1,5})?/db_masterk_(?:v3|exposicion)(?:\\?sslMode=(?:REQUIRED|VERIFY_CA|VERIFY_IDENTITY))?")) {
            throw new IllegalArgumentException("Use jdbc:mysql://servidor:3306/db_masterk_exposicion para la presentación o db_masterk_v3 para la base anterior.");
        }
        if (user.isBlank()) throw new IllegalArgumentException("Indique el usuario de MySQL.");
        this.url=url;
        this.usuario=user;
        this.password=password;
    }
    public Connection abrir() throws SQLException {
        Properties p=new Properties();
        p.setProperty("user",usuario); p.setProperty("password",password);
        p.setProperty("allowMultiQueries","false");
        p.setProperty("sslMode",url.startsWith("jdbc:mysql://localhost:") || url.startsWith("jdbc:mysql://127.0.0.1:")
                || url.startsWith("jdbc:mysql://localhost/") || url.startsWith("jdbc:mysql://127.0.0.1/")
                ? "PREFERRED" : "REQUIRED");
        p.setProperty("useServerPrepStmts","true");
        p.setProperty("connectTimeout","5000"); p.setProperty("socketTimeout","15000");
        if(esPresentacion()) {
            p.setProperty("connectionTimeZone","-05:00");
            p.setProperty("forceConnectionTimeZoneToSession","true");
        }
        return DriverManager.getConnection(url,p);
    }
    public boolean esPresentacion() {return url.contains("/db_masterk_exposicion");}
    public String url() {return url;}
    public String usuario() {return usuario;}
}
