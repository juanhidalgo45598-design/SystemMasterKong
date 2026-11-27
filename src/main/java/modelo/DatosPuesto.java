package modelo;

public record DatosPuesto(TablaDatos tabla,TablaDatos mozos,TablaDatos pares) {
    public DatosPuesto(TablaDatos tabla,TablaDatos mozos) {this(tabla,mozos,null);}
}
