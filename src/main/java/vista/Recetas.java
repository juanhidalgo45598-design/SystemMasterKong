package vista;

import controller.ControladorAdministracion;
import modelo.IngredienteReceta;
import modelo.Opcion;
import modelo.TablaDatos;

import java.awt.*;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import javax.swing.*;
import javax.swing.table.DefaultTableModel;

final class Recetas {
    private record Insumo(int id,String nombre,String unidad) {
        @Override public String toString() {return nombre;}
    }

    static void nuevo(Workspace w) {
        var admin=w.control.administracion();
        w.load(admin::nuevoPlato,data->{
            var nombre=new JTextField(20);
            var categoria=new JComboBox<Opcion>();
            data[1].rows().forEach(fila->categoria.addItem(new Opcion(fila[0],fila[1].toString())));
            var precio=new JTextField(8);
            var editor=new Editor(w,admin,data[0]);
            var panel=Ui.panel(new BorderLayout(0,8));
            panel.add(Ui.form("Nombre del plato",nombre,"Categoría",categoria,"Precio (S/)",precio),BorderLayout.NORTH);
            panel.add(editor);
            panel.add(new JLabel("Puede guardar sin ingredientes. El plato quedará Sin receta."),BorderLayout.SOUTH);
            if(!Ui.accept(w,"Nuevo plato",panel))return;
            var seleccion=(Opcion)categoria.getSelectedItem();
            var ingredientes=editor.ingredientes();
            String producto=nombre.getText(),importe=precio.getText();
            SwingUtilities.invokeLater(()->w.execute("Nuevo plato",()->admin.crearPlato(producto,
                    seleccion==null?null:seleccion.id(),importe,ingredientes),()->{}));
        });
    }

    static void editar(Workspace w,Object plato) {
        var admin=w.control.administracion();
        w.load(()->admin.receta(plato),data->{
            var editor=new Editor(w,admin,data[0]);
            for(var fila:data[1].rows()) {
                var insumo=editor.insumo(((Number)fila[0]).intValue());
                editor.agregar(insumo,(BigDecimal)fila[1]);
            }
            if(!Ui.accept(w,"Editar receta por porción",editor))return;
            var ingredientes=editor.ingredientes();
            SwingUtilities.invokeLater(()->w.execute("Guardar receta",()->admin.guardarReceta(plato,ingredientes),()->{}));
        });
    }

    private static final class Editor extends JPanel {
        private final JComboBox<Insumo> selector=new JComboBox<>();
        private final DefaultTableModel model=new DefaultTableModel(new String[]{"Insumo","Unidad","Cantidad por porción"},0) {
            @Override public boolean isCellEditable(int fila,int columna) {return false;}
        };

        Editor(Workspace w,ControladorAdministracion admin,TablaDatos insumos) {
            super(new BorderLayout(0,8));
            for(var fila:insumos.rows())selector.addItem(new Insumo(((Number)fila[0]).intValue(),fila[1].toString(),fila[2].toString()));
            var cantidad=new JTextField("1",7);
            var unidad=new JLabel();
            Runnable mostrarUnidad=()->{
                var elegido=(Insumo)selector.getSelectedItem();
                unidad.setText(elegido==null?"—":elegido.unidad());
            };
            selector.addActionListener(e->mostrarUnidad.run());
            mostrarUnidad.run();
            var tabla=new JTable(model);
            var acciones=Ui.panel(new FlowLayout(FlowLayout.LEFT));
            acciones.add(Ui.button("Agregar / cambiar",()->{
                try {
                    var elegido=(Insumo)selector.getSelectedItem();
                    if(elegido==null)throw new IllegalArgumentException("Seleccione un insumo.");
                    agregar(elegido,admin.cantidadReceta(cantidad.getText()));
                } catch(IllegalArgumentException ex) {
                    Ui.error(w,ex);
                }
            }));
            acciones.add(Ui.button("Retirar",()->{
                if(tabla.getSelectedRow()>=0)model.removeRow(tabla.getSelectedRow());
            }));
            add(Ui.form("Insumo",selector,"Unidad",unidad,"Cantidad por porción",cantidad),BorderLayout.NORTH);
            var scroll=new JScrollPane(tabla);
            scroll.setPreferredSize(new Dimension(620,175));
            add(scroll);
            add(acciones,BorderLayout.SOUTH);
        }

        Insumo insumo(int id) {
            for(int i=0;i<selector.getItemCount();i++) {
                var insumo=selector.getItemAt(i);
                if(insumo.id()==id)return insumo;
            }
            throw new IllegalArgumentException("Un insumo de la receta ya no existe.");
        }

        void agregar(Insumo elegido,BigDecimal cantidad) {
            for(int i=0;i<model.getRowCount();i++) {
                if(elegido.equals(model.getValueAt(i,0))) {
                    model.setValueAt(cantidad,i,2);
                    return;
                }
            }
            model.addRow(new Object[]{elegido,elegido.unidad(),cantidad});
        }

        List<IngredienteReceta> ingredientes() {
            var ingredientes=new ArrayList<IngredienteReceta>();
            for(int i=0;i<model.getRowCount();i++) {
                var insumo=(Insumo)model.getValueAt(i,0);
                ingredientes.add(new IngredienteReceta(insumo.id(),(BigDecimal)model.getValueAt(i,2)));
            }
            return ingredientes;
        }
    }
}
