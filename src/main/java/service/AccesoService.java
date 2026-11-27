package service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.sql.SQLException;
import java.util.HexFormat;
import java.util.concurrent.atomic.AtomicReference;
import modelo.CuentaOperador;
import modelo.Empleado;
import modelo.RolOperador;
import modelo.TablaDatos;
import modelo.PuestoDisponible;
import java.time.LocalDateTime;
import java.util.List;
import org.mindrot.jbcrypt.BCrypt;
import repository.AccesoRepositorio;
import repository.RepositorioPuesto;

/** Autenticación de operadores y vigencia de la sesión local. */
public final class AccesoService {
    private final AccesoRepositorio repositorio;
    private final AtomicReference<Session> session = new AtomicReference<>();

    public AccesoService(AccesoRepositorio repositorio) {this.repositorio=repositorio;}

    public static String hash(String secret){
        if(secret.isBlank()||secret.getBytes(java.nio.charset.StandardCharsets.UTF_8).length>72)
            throw new IllegalArgumentException("Indique una clave de hasta 72 bytes.");
        return BCrypt.hashpw(secret,BCrypt.gensalt(12));
    }
    public static final class Session {
        private final CuentaOperador cuenta;
        private final String sello;
        private final PuestoDisponible puesto;

        private Session(CuentaOperador cuenta,String sello,PuestoDisponible puesto) {
            this.cuenta=cuenta;
            this.sello=sello;
            this.puesto=puesto;
        }

        public int cuenta() {return Math.toIntExact(cuenta.id());}
        public int empleado() {return Math.toIntExact(cuenta.empleado().getIdPersona());}
        public String usuario() {return cuenta.nombreUsuario();}
        public RolOperador rol() {return puesto.rol();}
        RepositorioPuesto.Acceso acceso() {return new RepositorioPuesto.Acceso(cuenta(),empleado(),rol(),usuario(),sello,puesto.cobertura());}
    }

    public static final class Login {
        private final AccesoService emisor;
        private final CuentaOperador cuenta;
        private final String hash;
        private final boolean cambio;

        private Login(AccesoService emisor,CuentaOperador cuenta,String hash,boolean cambio) {
            this.emisor=emisor;
            this.cuenta=cuenta;
            this.hash=hash;
            this.cambio=cambio;
        }

        public boolean change() {return cambio;}
    }
    public Login login(String username,String secret)throws SQLException{
        if (!username.matches("[A-Za-z0-9._-]{3,100}")) {
            repositorio.registrarEvento(null,"LOGIN","RECHAZO",null);
            throw new IllegalArgumentException("Usuario o contraseña incorrectos, o cuenta inactiva.");
        }
        var data=repositorio.credencial(username);
        Object[] row=data.rows().isEmpty()?null:data.rows().getFirst();
        boolean ok=false;
        if (row!=null && TablaDatos.esVerdadero(row[5]) && secret.getBytes(StandardCharsets.UTF_8).length<=72) {
            String hash=row[3].toString();
            if (hash.matches("[$]2[aby][$][0-9]{2}[$][./A-Za-z0-9]{53}")) {
                try {
                    ok=BCrypt.checkpw(secret,"$2a$"+hash.substring(4));
                } catch (IllegalArgumentException ignored) {
                    // Un verificador de una instalación anterior puede estar mal formado.
                }
            }
        }
        repositorio.registrarEvento(row==null?null:row[0],"LOGIN",ok?"EXITO":"RECHAZO",username);
        if(!ok)throw new IllegalArgumentException("Usuario o contraseña incorrectos, o cuenta inactiva.");
        var cuenta = new CuentaOperador(((Number)row[0]).longValue(),new Empleado(((Number)row[1]).longValue(),"",null,null),
                row[2].toString(),RolOperador.valueOf(row[4].toString()),row[3].toString());
        return new Login(this,cuenta,row[3].toString(),TablaDatos.esVerdadero(row[6]));
    }

    public static final class Entrada {
        private final AccesoService emisor;
        private final CuentaOperador cuenta;
        private final String sello;
        private final List<PuestoDisponible> puestos;

        private Entrada(AccesoService emisor,CuentaOperador cuenta,String sello,List<PuestoDisponible> puestos) {
            this.emisor=emisor;
            this.cuenta=cuenta;
            this.sello=sello;
            this.puestos=puestos;
        }

        public List<PuestoDisponible> puestos() {return puestos;}
    }

    public Entrada preparar(Login login,String newPassword)throws SQLException {
        if(login==null || login.emisor!=this)
            throw new SecurityException("Verifique la cuenta para iniciar sesión.");
        String hash=login.hash;
        if (login.change()) {
            if (newPassword == null) throw new SecurityException("Cambie la contraseña temporal.");
            if (BCrypt.checkpw(newPassword,"$2a$"+hash.substring(4))) {
                throw new IllegalArgumentException("Use una contraseña distinta de la temporal.");
            }
            String next = hash(newPassword);
            repositorio.cambiarClave(login.cuenta.id(),hash,next);
            hash = next;
        }
        String sello=sello(hash);
        var puestos= repositorio.puestos(login.cuenta.id(),sello).rows().stream()
                .map(f->new PuestoDisponible(RolOperador.valueOf(f[0].toString()),
                       f[1]==null?null:((Number)f[1]).intValue(),(LocalDateTime)f[2])).toList();
        return new Entrada(this,login.cuenta,sello,puestos);
    }

    public Session entrar(Entrada entrada,PuestoDisponible puesto)throws SQLException {
        if(entrada.emisor!=this || !entrada.puestos.contains(puesto))
            throw new SecurityException("Elija uno de los puestos disponibles al iniciar sesión.");
        repositorio.verificarPuesto(entrada.cuenta.id(),entrada.sello,puesto);
        var authenticated=new Session(entrada.cuenta,entrada.sello,puesto);
        session.set(authenticated);
        return authenticated;
    }

    private static String sello(String hash) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(hash.getBytes(StandardCharsets.UTF_8)));
        } catch(java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    public void logout(Session s) {
        session.compareAndSet(s,null);
    }

    RepositorioPuesto.Acceso exigir(Session s) {
        if(s==null || session.get()!=s)throw new SecurityException("Inicie sesión para continuar.");
        return s.acceso();
    }

    public void iniciarAdministrador(String nombre,String apellido,String codigo,String turno,String usuario,String clave)
            throws SQLException {
        repositorio.iniciarAdministrador(nombre,apellido,codigo,turno,usuario,hash(clave));
    }
}
