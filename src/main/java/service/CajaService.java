package service;

import interfaz.IMetodoPago;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.sql.SQLException;
import java.util.Map;
import java.util.HashMap;
import modelo.*;
import modelo.Comprobante.DatosComprobante;
import modelo.PagoDigital.BilleteraDigital;
import static modelo.ValidacionEntrada.*;

public final class CajaService {
    private static final BigDecimal FACTOR_IGV=new BigDecimal("1.18");

    public record Desglose(BigDecimal subtotal,BigDecimal igv,BigDecimal total) {
        public String lineaSubtotal() {return "Subtotal sin IGV: "+soles(subtotal);}
        public String lineaIgv() {return "IGV incluido: "+soles(igv);}
        public String resumen(String lineaTotal) {
            return lineaSubtotal()+"\n"+lineaIgv()+"\n"+lineaTotal+": "+soles(total);
        }
    }

    public static Desglose desglosar(BigDecimal total) {
        var base=total.divide(FACTOR_IGV,2,RoundingMode.HALF_UP);
        return new Desglose(base,total.subtract(base),total);
    }

    public static String soles(BigDecimal importe) {
        return "S/ "+importe.setScale(2).toPlainString().replace('.',',');
    }

    public record Folio(String serie,int numero) {}

    public record Registro(Pago pago,Comprobante comprobante) {}

    private final PuestoService puesto;
    private final PrecuentaService precuentas;

    public CajaService(PuestoService puesto,PrecuentaService precuentas) {
        this.puesto=puesto;
        this.precuentas=precuentas;
    }

    public Atencion pendiente(long id)throws SQLException {
        Atencion atencion=precuentas.cargar(id);
        if(atencion.calcularCuenta().signum()<=0)
            throw new IllegalArgumentException("La atención no tiene consumos confirmados para cobrar.");
        return atencion;
    }

    public String precuenta(Atencion atencion) {return precuentas.resumir(atencion);}

    public String consultarPrecuenta(long id)throws SQLException {
        var atencion=precuentas.cargar(id);
        return precuenta(atencion)+"\n"+desglosar(atencion.calcularCuenta()).resumen("TOTAL A PAGAR");
    }

    public Map<String,Folio> folios()throws SQLException {
        var folios=new HashMap<String,Folio>();
        for(var fila:puesto.consultar(Consulta.SERIES).rows()) {
            folios.put(fila[0].toString(),new Folio(fila[1].toString(),((Number)fila[2]).intValue()));
        }
        return Map.copyOf(folios);
    }

    public Titular titular(String ruc)throws SQLException {
        if(ruc==null || !ruc.matches("[0-9]{11}"))return new Titular("","");
        var filas=puesto.consultar(Consulta.TITULAR,ruc).rows();
        if(filas.isEmpty())return new Titular("","");
        var f=filas.getFirst();
        return new Titular(java.util.Objects.toString(f[0],""),java.util.Objects.toString(f[1],""));
    }

    public record Titular(String razon,String direccion) {}

    public String vuelto(BigDecimal total,String medio,String recibido) {
        if(!"EFECTIVO".equals(medio))return "—";
        return soles(pagoEfectivo(total,recibido).calcularVuelto(total));
    }

    public Registro preparar(Atencion atencion,DatosCobro entrada) {
        var total=atencion.calcularCuenta();
        IMetodoPago metodo=switch(entrada.medio()) {
            case "EFECTIVO" -> pagoEfectivo(total,entrada.efectivo());
            case "TARJETA" -> new PagoTarjeta(entrada.referencia().strip());
            case "YAPE","PLIN" -> new PagoDigital(entrada.referencia().strip(),BilleteraDigital.valueOf(entrada.medio()));
            default -> throw new IllegalArgumentException("Seleccione un medio de pago.");
        };
        var pago=new Pago(atencion,total,metodo);
        if(!pago.validarMedio()) {
            throw new IllegalArgumentException("EFECTIVO".equals(entrada.medio())
                    ?"Ingrese efectivo suficiente con hasta dos decimales.":"Ingrese la referencia verificada del pago.");
        }
        var desglose=desglosar(total);
        var datos=new DatosComprobante(entrada.serie(),
                Integer.parseInt(entrada.numero().strip()),desglose.subtotal(),desglose.igv());
        Comprobante documento=switch(entrada.tipo()) {
            case "BOLETA" -> {
                DNI.exigir(entrada.dni(),false);
                yield new Boleta(datos,entrada.dni());
            }
            case "FACTURA" -> {
                RUC.exigir(entrada.ruc(),true);
                if(entrada.razon().isBlank() || entrada.razon().strip().length()>150)
                    throw new IllegalArgumentException("Ingrese una razón social de hasta 150 caracteres");
                if(entrada.direccion().strip().length()>250)
                    throw new IllegalArgumentException("La dirección fiscal admite hasta 250 caracteres");
                yield new Factura(datos,entrada.ruc(),entrada.razon().strip(),entrada.direccion().strip());
            }
            default -> throw new IllegalArgumentException("Seleccione un tipo de comprobante.");
        };
        if(!documento.validarDatos())throw new IllegalArgumentException("Revise los documentos del comprobante.");
        return new Registro(pago,documento);
    }

    private static PagoEfectivo pagoEfectivo(BigDecimal total,String recibido) {
        var pago=new PagoEfectivo(importeEfectivo(recibido));
        if(!pago.validarDatos(total))throw new IllegalArgumentException("El efectivo recibido es insuficiente");
        return pago;
    }

    public String registrar(Registro registro)throws SQLException {
        var pago=registro.pago();
        var metodo=pago.metodo();
        var documento=registro.comprobante();
        var datos=documento.datos();
        var result=puesto.ejecutar(Operacion.COBRAR_ATENCION,pago.atencion().id(),pago.monto(),metodo.medio(),
                metodo.recibido(),metodo.referencia(),documento.tipo(),datos.serie(),datos.numero(),datos.igv(),
                documento.dni(),documento.ruc(),documento.razon(),documento.direccion());
        var fila=result.rows().getFirst();
        if(TablaDatos.esVerdadero(fila[6]))return recuperar(Math.toIntExact(pago.atencion().id()));
        var vuelto=(BigDecimal)fila[2];
        return "Atención "+pago.atencion().id()+" · "+fila[3]+" "+fila[4]+"-"+fila[5]
                +" registrada. "+pago.atencion().descripcionMesas()+" · Disponible.\n"+pago.obtenerDetalleDelPago()
                +(vuelto==null?"":"\nVuelto: "+soles(vuelto));
    }

    public String recuperar(int id)throws SQLException {
        if(id<=0)throw new IllegalArgumentException("Ingrese un número de atención válido.");
        var filas=puesto.consultar(Consulta.ESTADO_COBRO,id).rows();
        if(filas.isEmpty())return "No se encontró la atención "+id+".";
        var r=filas.getFirst();
        if(r[1]!=null) {
            var desglose=new Desglose((BigDecimal)r[9],(BigDecimal)r[10],(BigDecimal)r[6]);
            return "Atención "+id+" · "+r[1]+" "+r[2]+"-"+r[3]+"\nFecha "+r[4]+"\nMedio de pago: "+r[5]
                +"\n\n"+desglose.resumen("Total cobrado")
                +(r[7]==null?"":"\nVuelto: "+soles((BigDecimal)r[7]))+(r[8]==null?"":"\nReferencia "+r[8]);
        }
        if("ABIERTA".equals(r[0]))return "Atención "+id+" abierta, sin cobro registrado. Puede registrar el pago recibido.";
        return "Atención "+id+" cerrada sin cobro registrado.";
    }
}
