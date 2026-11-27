package modelo;

/** Campos capturados en el formulario antes de construir el pago y el comprobante. */
public record DatosCobro(String medio,String efectivo,String referencia,String tipo,
                         String serie,String numero,String dni,String ruc,String razon,String direccion) {
    @Override public String toString() {return "DatosCobro["+medio+", "+tipo+"]";}
}
