package app;

import controller.ControladorInicio;
import javax.swing.SwingUtilities;
import vista.MasterK;

public final class Main {
    private Main() {}

    public static void main(String[] args) {
        SwingUtilities.invokeLater(()->new MasterK(new ControladorInicio()).setVisible(true));
    }
}
