
package modelo;

import java.math.BigDecimal;
public class Insumo {
    
    private Long idInsumo;
    private String nombre;
    private String unidadMedida; // Ej: "kg", "litros", "unidades"
    private BigDecimal stockActual;
    private BigDecimal stockMinimo;

    protected Insumo() {
    }

    public Insumo(String nombre,String unidad,BigDecimal stock,BigDecimal minimo) {this(null,nombre,unidad,stock,minimo);}
    public boolean hayStock(BigDecimal cantidad) {
        return cantidad.signum()>=0 && stockActual.compareTo(cantidad)>=0;
    }

    public void descontar(BigDecimal cantidad) {
        if(!hayStock(cantidad))throw new IllegalArgumentException("Stock insuficiente.");
        stockActual=stockActual.subtract(cantidad);
    }


    public Insumo(Long idInsumo, String nombre, String unidadMedida, BigDecimal stockActual, BigDecimal stockMinimo) {
        this.idInsumo = idInsumo;
        this.nombre = nombre;
        this.unidadMedida = unidadMedida;
        this.stockActual = stockActual;
        this.stockMinimo = stockMinimo;
    }
    
    public boolean verificarStockBajo() {
        return this.stockActual != null && this.stockMinimo != null && this.stockActual.compareTo(this.stockMinimo) <= 0;
    }

    public Long getIdInsumo() {
        return idInsumo;
    }

    public void setIdInsumo(Long idInsumo) {
        this.idInsumo = idInsumo;
    }

    public String getNombre() {
        return nombre;
    }

    public void setNombre(String nombre) {
        this.nombre = nombre;
    }

    public String getUnidadMedida() {
        return unidadMedida;
    }

    public void setUnidadMedida(String unidadMedida) {
        this.unidadMedida = unidadMedida;
    }

    public BigDecimal getStockActual() {
        return stockActual;
    }

    public void setStockActual(BigDecimal stockActual) {
        this.stockActual = stockActual;
    }

    public BigDecimal getStockMinimo() {
        return stockMinimo;
    }

    public void setStockMinimo(BigDecimal stockMinimo) {
        this.stockMinimo = stockMinimo;
    }
    
    
}
