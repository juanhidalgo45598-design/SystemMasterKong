package modelo;

/** Par canónico de identificadores persistentes del plano. */
public record MesaCompatible(long menor,long mayor) {
    public MesaCompatible {
        if(menor>=mayor)throw new IllegalArgumentException("Se necesitan dos mesas distintas.");
    }

    public static MesaCompatible par(long primera,long segunda) {
        return new MesaCompatible(Math.min(primera,segunda),Math.max(primera,segunda));
    }
}
