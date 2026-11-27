package vista;

import modelo.Consulta;
import modelo.Operacion;
import modelo.TablaDatos;
import java.awt.*;
import java.math.BigDecimal;
import java.util.Locale;
import java.util.Objects;
import javax.swing.*;
import static vista.Workspace.*;

final class PedidoRapido {
    private PedidoRapido() {}

    static void abrir(Workspace w,Object pedido) {
        w.load(()->w.control.opciones(Consulta.PLATOS_PEDIDO),datos->{
            var producto=elegir(w,datos);
            if(producto==null)return;
            SwingUtilities.invokeLater(()->w.dialog("Agregar al borrador",a->
                    w.call(Operacion.EDITAR_DETALLE,pedido,null,producto[0],a[0],a[1]),mensaje->{
                w.goFiltered("Editar platos",pedido);
            },soloLectura("Producto",producto[1]),cantidad(1),f("Observaciones")));
        });
    }

    private static Object[] elegir(Workspace w,TablaDatos carta) {
        var panel=Ui.panel(new BorderLayout(8,8));
        var buscar=new JTextField(20);
        var filtro=new JComboBox<String>();
        filtro.addItem("Todas");
        carta.rows().stream().map(f->f[2].toString()).distinct().forEach(filtro::addItem);
        panel.add(Ui.form("Categoría",filtro,"Buscar plato",buscar),BorderLayout.NORTH);
        var tarjetas=Ui.panel(new GridLayout(0,3,8,8));
        var contenedor=Ui.panel(new BorderLayout());
        contenedor.add(tarjetas,BorderLayout.NORTH);
        var scroll=new JScrollPane(contenedor);
        scroll.setPreferredSize(new Dimension(700,365));
        scroll.getVerticalScrollBar().setUnitIncrement(24);
        panel.add(scroll);
        var seleccion=new Object[1][];
        var dialogo=new JDialog(SwingUtilities.getWindowAncestor(w),"Elegir plato",Dialog.ModalityType.DOCUMENT_MODAL);
        dialogo.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        var pie=Ui.panel(new FlowLayout(FlowLayout.RIGHT));
        pie.add(Ui.button("Cerrar",dialogo::dispose));
        panel.add(pie,BorderLayout.SOUTH);
        Runnable actualizar=()->{
            tarjetas.removeAll();
            String texto=buscar.getText().strip().toLowerCase(Locale.ROOT);
            for(var plato:carta.rows()){
                if(filtro.getSelectedIndex()>0 && !Objects.equals(filtro.getSelectedItem(),plato[2]))continue;
                if(!plato[1].toString().toLowerCase(Locale.ROOT).contains(texto))continue;
                var disponible="DISPONIBLE".equals(plato[4]);
                String estado=switch(plato[4].toString()){
                    case "SIN_RECETA" -> "Sin receta";
                    case "SIN_STOCK" -> "Sin stock";
                    case "DESHABILITADO" -> "Deshabilitado";
                    default -> "Disponible";
                };
                String nombre=plato[1].toString().replace("&","&amp;").replace("<","&lt;").replace(">","&gt;");
                var tarjeta=Ui.button("<html><center>"+nombre+"<br>S/ "+plato[3]+" · "+estado+"</center></html>",()->{
                    seleccion[0]=plato;
                    dialogo.dispose();
                });
                tarjeta.setName("plato-"+plato[0]);
                tarjeta.setPreferredSize(new Dimension(200,70));
                tarjeta.setEnabled(disponible);
                tarjetas.add(tarjeta);
            }
            if(tarjetas.getComponentCount()==0)tarjetas.add(new JLabel("Sin resultados."));
            tarjetas.revalidate();
            tarjetas.repaint();
        };
        Ui.onText(buscar,actualizar);
        filtro.addActionListener(e->actualizar.run());
        actualizar.run();
        dialogo.setContentPane(panel);
        dialogo.pack();
        dialogo.setLocationRelativeTo(w);
        try {
            dialogo.setVisible(true);
            return seleccion[0];
        } finally {
            dialogo.dispose();
            dialogo.setContentPane(new JPanel());
        }
    }

    static void entregar(Workspace w,Object atencion) {
        w.load(()->w.control.opciones(Consulta.ENTREGA_LOTE,atencion),datos->{
            if(datos.rows().isEmpty()){
                Ui.informar(w,"Entregar varios","La atención aún no tiene platos listos.");
                return;
            }
            var lista=Ui.panel(new GridLayout(0,1));
            var checks=datos.rows().stream().map(fila->{
                var caja=new JCheckBox(fila[3]+" × "+fila[1]+" "+fila[2]+" · "+Objects.toString(fila[4],""));
                lista.add(caja);
                return caja;
            }).toList();
            var scroll=new JScrollPane(lista);
            scroll.setPreferredSize(new Dimension(530,Math.min(310,30*checks.size()+12)));
            if(!Ui.accept(w,"Marcar servidos · Atención "+atencion,scroll))return;
            var ids=new java.util.ArrayList<Integer>();
            for(int i=0;i<checks.size();i++)if(checks.get(i).isSelected())ids.add(((Number)datos.rows().get(i)[0]).intValue());
            if(ids.isEmpty()){
                Ui.error(w,new IllegalArgumentException("Seleccione los platos que ya sirvió."));
                return;
            }
            SwingUtilities.invokeLater(()->w.execute("Entregar varios",()->w.control.mozo().entregar(atencion,ids),()->{}));
        });
    }

    static void subtotal(Workspace w,Object pedido) {
        w.load(()->w.control.opciones(Consulta.DETALLES_BORRADOR,pedido),datos->{
            var total=datos.rows().stream().map(f->(BigDecimal)f[6]).reduce(BigDecimal.ZERO,BigDecimal::add);
            Ui.informar(w,"Subtotal del borrador","Pedido "+pedido+" · "+datos.rows().size()+" líneas · S/ "+total);
        });
    }
}
