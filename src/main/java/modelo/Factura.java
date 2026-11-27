package modelo;

public class Factura extends Comprobante {
    private String ruc;
    private String razonSocial;
    private String direccionFiscal;

    protected Factura() {}

    public Factura(DatosComprobante datos,String ruc,String razonSocial,String direccion) {
        super(datos);
        this.ruc=ruc;
        this.razonSocial=razonSocial;
        this.direccionFiscal=direccion;
    }

    @Override public boolean validarDatos() {
        return datosBaseValidos() && ValidacionEntrada.RUC.error(ruc,true)==null && razonSocial!=null
                && !razonSocial.isBlank() && razonSocial.length()<=150
                && (direccionFiscal==null || direccionFiscal.length()<=250);
    }

    @Override public String tipo() {return "FACTURA";}
    @Override public String ruc() {return ruc;}
    @Override public String razon() {return razonSocial;}
    @Override public String direccion() {return direccionFiscal;}
}
