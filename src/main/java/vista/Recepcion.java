package vista;

import modelo.Consulta;
import modelo.Opcion;

import java.awt.BorderLayout;
import java.awt.Dialog;
import java.awt.FlowLayout;
import java.util.function.Consumer;
import javax.swing.*;
import static vista.Workspace.*;
import static modelo.ValidacionEntrada.*;

final class Recepcion {
    static Field mesasAdecuadas(Object cantidad) {
        return pick("Mesa disponible",Consulta.MESAS_ELEGIBLES,cantidad);
    }

    static void buscar(Workspace w, Consumer<Opcion> onSelect) {
        if (w==null || w.isEditing()) return;
        var dialog=new JDialog(SwingUtilities.getWindowAncestor(w),"Buscar cliente",Dialog.ModalityType.DOCUMENT_MODAL);
        var input=new JTextField(30);
        input.getAccessibleContext().setAccessibleName("Nombre, DNI o RUC");
        var status=new JLabel(" ");
        var model=new DefaultListModel<Opcion>();
        var list=new JList<>(model);
        list.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        var select=Ui.button("Seleccionar cliente",()->{
            var choice=list.getSelectedValue();
            if(choice!=null){dialog.dispose();onSelect.accept(choice);}
        });
        select.setEnabled(false);
        list.addListSelectionListener(e->select.setEnabled(list.getSelectedValue()!=null));
        var view=Ui.panel(new BorderLayout(8,8));
        view.setBorder(BorderFactory.createEmptyBorder(12,12,12,12));
        var filter=Ui.panel(new BorderLayout(8,8));
        filter.add(new JLabel("Nombre, DNI o RUC"),BorderLayout.WEST);
        filter.add(input);
        view.add(filter,BorderLayout.NORTH);
        view.add(new JScrollPane(list));
        var actions=Ui.panel(new BorderLayout());
        actions.add(status);
        var botones=Ui.panel(new FlowLayout(FlowLayout.RIGHT,8,0));
        botones.add(Ui.button("Cerrar",dialog::dispose));
        botones.add(select);
        actions.add(botones,BorderLayout.EAST);
        view.add(actions,BorderLayout.SOUTH);
        var consulta=new java.util.concurrent.atomic.AtomicReference<SwingWorker<?,?>>();
        var search=new Timer(250,e->{
            String term=input.getText().strip();
            var previa=consulta.get();
            if(previa!=null)previa.cancel(true);
            consulta.set(Ui.work(()->w.control.recepcion().buscar(term),data->{
                if(!dialog.isShowing() || !term.equals(input.getText().strip()))return;
                model.clear();
                data.forEach(model::addElement);
                status.setText(model.size()+" clientes");
            },error->{if(dialog.isShowing())status.setText(Ui.message(error));},()->{}));
        });
        search.setRepeats(false);
        Ui.onText(input,()->{
            model.clear();
            status.setText("Buscando…");
            search.restart();
        });
        dialog.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        dialog.setContentPane(view);
        dialog.getRootPane().setDefaultButton(select);
        dialog.setSize(560,410);
        dialog.setLocationRelativeTo(w);
        search.start();
        try {
            dialog.setVisible(true);
        } finally {
            search.stop();
            var pendiente=consulta.getAndSet(null);
            if(pendiente!=null)pendiente.cancel(true);
            dialog.dispose();
            dialog.getRootPane().setDefaultButton(null);
            dialog.setContentPane(new JPanel());
        }
    }

    static void registrar(Workspace w, Consumer<Opcion> onSelect) {
        if (w==null || w.isEditing()) return;
        w.dialog("Registrar cliente",w.control.recepcion()::registrar,onSelect,camposCliente());
    }

    static Field[] camposCliente() {
        return new Field[]{campo("Nombres",NOMBRES,true,null),campo("Apellidos",APELLIDOS,false,null),
                campo("DNI",DNI,false,null),campo("RUC personal",RUC,false,null),
                campo("Teléfono (opcional)",TELEFONO,false,null)};
    }
}
