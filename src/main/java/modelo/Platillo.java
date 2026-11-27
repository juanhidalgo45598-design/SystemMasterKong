package modelo;
import java.math.BigDecimal;
public class Platillo {
    private long idPlatillo;
    private String nombre;
    private Categoria categoria;
    private BigDecimal precio;
    private boolean habilitado;
    protected Platillo(){}

    public Platillo(String nombre,BigDecimal precio,Categoria categoria) {this(0,nombre,categoria,precio,true);}
    public Platillo(long id,String nombre,Categoria categoria,BigDecimal precio,boolean habilitado){
        this.idPlatillo=id;this.nombre=nombre;this.categoria=categoria;this.precio=precio;this.habilitado=habilitado;
    }
    public String nombre(){return nombre;}
    public boolean verificarDisponibilidad(int cantidad,int porciones){return habilitado&&cantidad>0&&cantidad<=porciones;}
}
