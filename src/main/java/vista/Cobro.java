package vista;

import controller.ControladorCaja;
import modelo.DatosCobro;
import service.CajaService;
import static modelo.ValidacionEntrada.*;

import java.awt.*;
import javax.swing.*;

final class Cobro {
    static void abrir(Workspace w,Object id) {
        var caja=w.control.caja();
        w.load(()->caja.abrir(id),pendiente->{
            var preparado=formulario(w,caja,pendiente);
            if(preparado!=null)SwingUtilities.invokeLater(()->w.execute("Registrar cobro",
                    ()->caja.registrar(preparado),()->{}));
        });
    }

    private static ControladorCaja.Preparado formulario(Workspace w,ControladorCaja caja,ControladorCaja.Pendiente pendiente) {
        var total=pendiente.total();
        var efectivo=new CampoValidado(total.toPlainString().replace('.',','),19,EFECTIVO,true);
        var referencia=new JTextField(16);
        var dni=new CampoValidado(pendiente.dni(),10,DNI,false);
        var ruc=new CampoValidado(pendiente.ruc(),12,RUC,true);
        var razon=new JTextField(pendiente.razon(),16);
        var direccion=new JTextField(pendiente.direccion(),16);
        var serie=new JTextField(7);
        var numero=new JTextField(8);
        serie.setEditable(false);
        numero.setEditable(false);
        var vuelto=new JLabel();
        var aviso=new JLabel(" ");
        aviso.setForeground(Ui.WINE);
        var confirmar=new JButton(UIManager.getString("OptionPane.okButtonText"));
        var medio=new JComboBox<>(new String[]{"EFECTIVO","TARJETA","YAPE","PLIN"});
        var tipo=new JComboBox<>(new String[]{"BOLETA","FACTURA"});
        var resumen=new JTextArea(pendiente.resumen(),16,30);
        resumen.setEditable(false);
        resumen.setLineWrap(true);
        resumen.setWrapStyleWord(true);
        var izquierda=Ui.panel(new BorderLayout(0,8));
        izquierda.add(Ui.heading("Precuenta · atención "+pendiente.id(),18),BorderLayout.NORTH);
        izquierda.add(new JScrollPane(resumen));
        var importes=Ui.panel(new GridLayout(0,1,0,4));
        importes.add(new JLabel(pendiente.desglose().lineaSubtotal()));
        importes.add(new JLabel(pendiente.desglose().lineaIgv()));
        importes.add(Ui.heading("TOTAL A PAGAR: "+CajaService.soles(total),20));
        izquierda.add(importes,BorderLayout.SOUTH);
        var panel=new JPanel(new BorderLayout(12,12));
        panel.setBackground(Ui.IVORY);
        panel.add(izquierda);
        var form=Ui.form("Medio de pago",medio,"Efectivo recibido",efectivo,"Vuelto",vuelto,"Referencia verificada",referencia,
                "Tipo de comprobante",tipo,"Serie",serie,"Próximo número (referencial)",numero,"DNI (opcional)",dni,
                "RUC",ruc,"Razón social",razon,"Dirección fiscal",direccion);
        panel.add(form,BorderLayout.EAST);
        panel.add(aviso,BorderLayout.SOUTH);
        Runnable mostrarVuelto=()->{
            String pago=(String)medio.getSelectedItem();
            String error="EFECTIVO".equals(pago)?efectivo.error():null;
            String resultado="";
            if(error==null) {
                try {
                    resultado=caja.vuelto(pendiente,pago,efectivo.getText());
                } catch(IllegalArgumentException e) {
                    error=e.getMessage();
                }
            }
            vuelto.setText(resultado);
            aviso.setText(error==null?" ":(efectivo.isEnabled() && efectivo.rechazoEdicion()?"Valor rechazado. ":"")+error);
            confirmar.setEnabled(error==null);
        };
        Runnable actualizar=()->{
            boolean enEfectivo="EFECTIVO".equals(medio.getSelectedItem());
            efectivo.setEnabled(enEfectivo);
            referencia.setEnabled(!enEfectivo);
            var seleccionado=(String)tipo.getSelectedItem();
            var folio=pendiente.folio(seleccionado);
            serie.setText(folio.serie());
            numero.setText(Integer.toString(folio.numero()));
            boolean factura="FACTURA".equals(seleccionado);
            dni.setEnabled(!factura);
            ruc.setEnabled(factura);razon.setEnabled(factura);direccion.setEnabled(factura);
            mostrarVuelto.run();
        };
        medio.addActionListener(e->actualizar.run());
        tipo.addActionListener(e->actualizar.run());
        Ui.onText(efectivo,mostrarVuelto);
        efectivo.addPropertyChangeListener("edicionRechazada",e->mostrarVuelto.run());
        Ui.onText(ruc,()->{
            if(!ruc.getText().equals(pendiente.ruc()) &&
                    razon.getText().equals(pendiente.razon()) && direccion.getText().equals(pendiente.direccion())){
                razon.setText("");
                direccion.setText("");
            }
        });
        actualizar.run();
        while (Ui.accept(w,"Registrar pago y cerrar mesa",panel,confirmar)) {
            try {
                if("EFECTIVO".equals(medio.getSelectedItem()))efectivo.exigir();
                if("FACTURA".equals(tipo.getSelectedItem()))ruc.exigir();
                else dni.exigir();
                var campos=new DatosCobro((String)medio.getSelectedItem(),efectivo.getText(),referencia.getText(),
                        (String)tipo.getSelectedItem(),serie.getText(),numero.getText(),dni.getText(),ruc.getText(),
                        razon.getText(),direccion.getText());
                return caja.preparar(pendiente,campos);
            } catch (IllegalArgumentException e) {
                Ui.error(w,e);
            }
        }
        return null;
    }

    static void recuperar(Workspace w) {
        w.dialog("Consultar cobro por atención",args->w.control.caja().recuperar(args[0].toString()),
                Workspace.f("Número de atención"));
    }
}
