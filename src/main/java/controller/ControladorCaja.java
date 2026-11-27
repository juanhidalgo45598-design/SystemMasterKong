package controller;

import java.math.BigDecimal;
import java.sql.SQLException;
import java.util.Map;
import modelo.Atencion;
import modelo.DatosCobro;
import service.CajaService;

public final class ControladorCaja {
    public static final class Pendiente {
        private final Atencion atencion;
        private final String resumen;
        private final CajaService.Desglose desglose;
        private final CajaService.Titular titular;
        private final Map<String,CajaService.Folio> folios;

        private Pendiente(Atencion atencion,String resumen,Map<String,CajaService.Folio> folios,CajaService.Titular titular) {
            this.atencion=atencion;
            this.resumen=resumen;
            this.desglose=CajaService.desglosar(atencion.calcularCuenta());
            this.folios=folios;
            this.titular=titular;
        }

        public long id() {return atencion.id();}
        public BigDecimal total() {return desglose.total();}
        public CajaService.Desglose desglose() {return desglose;}
        public String resumen() {return resumen;}
        public String dni() {return atencion.dniCliente();}
        public String razon() {return titular.razon();}
        public String direccion() {return titular.direccion();}
        public String ruc() {return atencion.rucCliente();}
        public CajaService.Folio folio(String tipo) {
            var folio=folios.get(tipo);
            if(folio==null)throw new IllegalArgumentException("Falta configurar la serie del comprobante.");
            return folio;
        }
    }

    public static final class Preparado {
        private final CajaService.Registro registro;

        private Preparado(CajaService.Registro registro) {this.registro=registro;}
    }

    private final CajaService servicio;

    ControladorCaja(CajaService servicio) {this.servicio=servicio;}

    public Pendiente abrir(Object id)throws SQLException {
        Atencion atencion=servicio.pendiente(((Number)id).longValue());
        return new Pendiente(atencion,servicio.precuenta(atencion),servicio.folios(),servicio.titular(atencion.rucCliente()));
    }

    public String consultarPrecuenta(Object id)throws SQLException {
        return servicio.consultarPrecuenta(((Number)id).longValue());
    }

    public Preparado preparar(Pendiente pendiente,DatosCobro entrada) {
        return new Preparado(servicio.preparar(pendiente.atencion,entrada));
    }

    public String vuelto(Pendiente pendiente,String medio,String recibido) {
        return servicio.vuelto(pendiente.total(),medio,recibido);
    }

    public String registrar(Preparado preparado)throws SQLException {
        return servicio.registrar(preparado.registro);
    }

    public String detalleComprobante(Object id)throws SQLException {
        return servicio.recuperar(((Number)id).intValue());
    }

    public String recuperar(String numero)throws SQLException {
        return servicio.recuperar(Integer.parseInt(numero.strip()));
    }
}
