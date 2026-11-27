package vista;

import modelo.ValidacionEntrada;
import javax.swing.JTextField;
import javax.swing.text.AbstractDocument;
import javax.swing.text.AttributeSet;
import javax.swing.text.BadLocationException;
import javax.swing.text.DocumentFilter;

final class CampoValidado extends JTextField {
    private final ValidacionEntrada regla;
    private final boolean obligatorio;
    private String edicionRechazada;

    CampoValidado(String inicial, int columnas, ValidacionEntrada regla, boolean obligatorio) {
        super(inicial, columnas);
        this.regla = regla;
        this.obligatorio = obligatorio;
        ((AbstractDocument) getDocument()).setDocumentFilter(new DocumentFilter() {
            @Override public void insertString(FilterBypass fb, int offset, String texto, AttributeSet attrs)
                    throws BadLocationException {
                replace(fb, offset, 0, texto, attrs);
            }

            @Override public void remove(FilterBypass fb, int offset, int largo) throws BadLocationException {
                replace(fb, offset, largo, "", null);
            }

            @Override public void replace(FilterBypass fb, int offset, int largo, String texto, AttributeSet attrs)
                    throws BadLocationException {
                String original = getText();
                String entrada = texto == null ? "" : texto;
                String resultado = original.substring(0, offset) + entrada + original.substring(offset + largo);
                String anterior = edicionRechazada;
                edicionRechazada = regla.errorEdicion(resultado);
                setToolTipText(edicionRechazada);
                // También se puede borrar texto de un valor histórico que todavía incumpla la regla.
                if (edicionRechazada == null
                        || (entrada.isEmpty() && largo > 0 && regla.errorEdicion(original) != null)) {
                    edicionRechazada = null;
                    setToolTipText(null);
                    fb.replace(offset, largo, entrada, attrs);
                } else {
                    getToolkit().beep();
                }
                firePropertyChange("edicionRechazada", anterior, edicionRechazada);
            }
        });
    }

    String error() {
        return edicionRechazada == null ? regla.error(getText(), obligatorio) : edicionRechazada;
    }

    boolean rechazoEdicion() {return edicionRechazada != null;}

    void exigir() {
        var error = error();
        if (error != null) throw new IllegalArgumentException(error);
    }
}
