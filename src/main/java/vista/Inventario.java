package vista;

import java.math.BigDecimal;
import javax.swing.*;

final class Inventario {
    private Inventario() {}

    static void entrada(Workspace w,Object id,Object nombre,Object unidad,Object saldo) {
        var cantidad=new JTextField(10);
        var motivo=new JTextField(20);
        var previsto=new JLabel("—");
        var panel=Ui.form("Insumo",new JLabel(nombre.toString()),"Unidad base",new JLabel(unidad.toString()),
                "Saldo actual",new JLabel(saldo.toString()),"Cantidad recibida",cantidad,
                "Saldo previsto",previsto,"Referencia o motivo",motivo);
        Ui.onText(cantidad,()->{
            try {
                var recibido=new BigDecimal(cantidad.getText().trim().replace(',','.'));
                previsto.setText(recibido.signum()>0?((BigDecimal)saldo).add(recibido).toPlainString():"—");
            } catch(NumberFormatException e) {
                previsto.setText("—");
            }
        });
        if(Ui.accept(w,"Registrar entrada",panel)){
            String recibido=cantidad.getText(),referencia=motivo.getText();
            w.execute("Registrar entrada",()->w.control.administracion().entrada(id,recibido,referencia),()->{});
        }
    }
}
