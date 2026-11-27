package vista;

import controller.Mensajes;
import java.util.concurrent.CancellationException;

import javax.swing.*;
import java.awt.*;
import java.util.concurrent.Callable;
import java.util.function.Consumer;

class Ui {
    static final Color FOREST=new Color(0x2C5A4F), IVORY=new Color(0xF7F3EA), WINE=new Color(0x92393D), GOLD=new Color(0xCBA260);
    static JButton button(String label,Runnable action){
        var b=new JButton(label); b.setBackground(FOREST);b.setForeground(Color.WHITE);b.setFocusPainted(false);
        b.setMargin(new Insets(8,14,8,14));b.addActionListener(e->action.run());return b;
    }
    static JLabel title(String s,int size){var l=new JLabel(s);l.setForeground(WINE);l.setFont(new Font(Font.SERIF,Font.BOLD,size));return l;}
    static JLabel heading(String s,int size){var l=new JLabel(s);l.setForeground(FOREST);l.setFont(new Font(Font.SANS_SERIF,Font.BOLD,size));return l;}
    static JPanel panel(LayoutManager lm){var p=new JPanel(lm);p.setBackground(IVORY);return p;}
    private static final java.util.Map<Integer,Icon> logos=new java.util.HashMap<>();

    static JLabel logo(int size) {
        Icon logo=logos.computeIfAbsent(size,n->new ImageIcon(new ImageIcon(Ui.class.getResource("/logo.png"))
                .getImage().getScaledInstance(n,n,Image.SCALE_SMOOTH)));
        return new JLabel(logo);
    }
    static String message(Throwable e) {return Mensajes.message(e);}
    static void error(Component c,Throwable e){
        dialogo(c,"Master Kong",new JOptionPane(message(e),JOptionPane.WARNING_MESSAGE));
    }
    static <T> SwingWorker<T,Void> work(Callable<T> job,Consumer<T> done,Consumer<Throwable> fail,Runnable end){
        var worker=new SwingWorker<T,Void>(){
            protected T doInBackground() throws Exception {return job.call();}
            protected void done(){
                try {done.accept(get());}
                catch(CancellationException ignored) {}
                catch(Exception e){fail.accept(e.getCause()==null?e:e.getCause());}
                finally {end.run();}
            }
        };
        worker.execute();
        return worker;
    }

    static void onText(JTextField input,Runnable action) {
        input.getDocument().addDocumentListener(new javax.swing.event.DocumentListener() {
            public void insertUpdate(javax.swing.event.DocumentEvent event) {action.run();}
            public void removeUpdate(javax.swing.event.DocumentEvent event) {action.run();}
            public void changedUpdate(javax.swing.event.DocumentEvent event) {action.run();}
        });
    }

    static JPanel form(Object... pairs){
        var p=panel(new GridLayout(0,2,8,8));
        p.setBorder(BorderFactory.createEmptyBorder(12,12,12,12));
        for(int i=0;i<pairs.length;i+=2){
            var label=new JLabel(pairs[i].toString());
            var field=(Component)pairs[i+1];
            label.setLabelFor(field);
            if(field instanceof JComponent jc)jc.getAccessibleContext().setAccessibleName(label.getText());
            p.add(label);
            p.add(field);
        }
        return p;
    }

    static void report(Component c,String title,String text){
        var area=new JTextArea(text);area.setEditable(false);area.setFont(new Font(Font.SANS_SERIF,Font.PLAIN,15));
        var pane=new JScrollPane(area);
        int height=(int)Math.clamp(40+text.lines().count()*24,100,400);
        pane.setPreferredSize(new Dimension(535,height));
        area.setCaretPosition(0);
        informar(c,title,pane);
    }

    static void informar(Component owner,String title,Object content) {
        dialogo(owner,title,new JOptionPane(content,JOptionPane.INFORMATION_MESSAGE));
    }

    static boolean accept(Component owner,String title,Component content){
        var pane=new JOptionPane(content,JOptionPane.PLAIN_MESSAGE,JOptionPane.OK_CANCEL_OPTION);
        return Integer.valueOf(JOptionPane.OK_OPTION).equals(dialogo(owner,title,pane));
    }

    static boolean accept(Component owner,String title,Component content,JButton confirmar) {
        var opciones=new Object[]{confirmar,UIManager.getString("OptionPane.cancelButtonText")};
        var pane=new JOptionPane(content,JOptionPane.PLAIN_MESSAGE,JOptionPane.OK_CANCEL_OPTION,null,opciones,confirmar);
        java.awt.event.ActionListener aceptar=e->pane.setValue(JOptionPane.OK_OPTION);
        confirmar.addActionListener(aceptar);
        try {
            return Integer.valueOf(JOptionPane.OK_OPTION).equals(dialogo(owner,title,pane,confirmar));
        } finally {
            confirmar.removeActionListener(aceptar);
        }
    }

    private static Object dialogo(Component owner,String title,JOptionPane pane) {
        return dialogo(owner,title,pane,null);
    }

    private static Object dialogo(Component owner,String title,JOptionPane pane,JButton confirmar) {
        var dialog=pane.createDialog(owner,title);
        dialog.setModalityType(Dialog.ModalityType.DOCUMENT_MODAL);
        dialog.setDefaultCloseOperation(WindowConstants.DISPOSE_ON_CLOSE);
        if(confirmar!=null)dialog.getRootPane().setDefaultButton(confirmar);
        try {
            dialog.setVisible(true);
            return pane.getValue();
        } finally {
            dialog.dispose();
        }
    }
}
