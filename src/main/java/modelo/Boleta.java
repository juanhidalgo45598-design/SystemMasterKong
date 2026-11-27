package modelo;

public class Boleta extends Comprobante {
    private String dniCliente;

    protected Boleta() {}

    public Boleta(DatosComprobante datos,String dniCliente) {
        super(datos);
        this.dniCliente=dniCliente;
    }

    @Override public boolean validarDatos() {
        return datosBaseValidos() && ValidacionEntrada.DNI.error(dniCliente,false)==null;
    }

    @Override public String tipo() {return "BOLETA";}
    @Override public String dni() {return dniCliente;}
}
