package vista;

import controller.ControladorAdministracion;
import modelo.KardexPeriodo;
import modelo.MovimientoInsumo;

import java.awt.BorderLayout;
import java.awt.Dialog;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.GridLayout;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import javax.swing.*;
import javax.swing.table.DefaultTableCellRenderer;

final class Kardex extends JDialog {
    private static final String[] COLUMNAS={"Fecha y hora","Movimiento","Referencia","Operador","Entrada","Salida","Saldo"};
    private static final String SIN_MOVIMIENTOS="No hay movimientos en el período seleccionado";
    private static final DateTimeFormatter FECHA=DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");

    private final ControladorAdministracion admin;
    private final Object insumo;
    private final String unidad;
    private final JTextField desde=new JTextField(10);
    private final JTextField hasta=new JTextField(10);
    private final JButton consultar=Ui.button("Consultar",this::consultar);
    private final JLabel inicial=new JLabel("Saldo inicial: —");
    private final JLabel ingresos=new JLabel("Ingresos de mercadería: —");
    private final JLabel cierre=new JLabel("Saldo al cierre: —");
    private final JLabel estado=new JLabel(" ");
    private final JLabel historial=new JLabel(" ");
    private final JTextArea observacion=new JTextArea(2,40);
    private final ModeloTabla modelo=new ModeloTabla(COLUMNAS,List.of());
    private final JTable tabla=new JTable(modelo);
    private List<MovimientoInsumo> movimientos=List.of();
    private SwingWorker<?,?> lectura;

    static void abrir(Workspace w,Object insumo,String nombre,String unidad) {
        var dialogo=new Kardex(w,insumo,nombre,unidad);
        dialogo.setLocationRelativeTo(w);
        SwingUtilities.invokeLater(dialogo::consultar);
        dialogo.setVisible(true);
    }

    private Kardex(Workspace w,Object insumo,String nombre,String unidad) {
        super(SwingUtilities.getWindowAncestor(w),"Kardex de "+nombre+" · "+unidad,Dialog.ModalityType.DOCUMENT_MODAL);
        this.admin=w.control.administracion();
        this.insumo=insumo;
        this.unidad=unidad;
        setDefaultCloseOperation(DISPOSE_ON_CLOSE);
        setResizable(true);

        var hoy=admin.hoy();
        desde.setText(hoy.withDayOfMonth(1).toString());
        hasta.setText(hoy.toString());
        desde.setToolTipText("AAAA-MM-DD");
        hasta.setToolTipText("AAAA-MM-DD");

        var contenido=Ui.panel(new BorderLayout(0,10));
        contenido.setBorder(BorderFactory.createEmptyBorder(15,16,12,16));
        var encabezado=Ui.panel(new BorderLayout(0,5));
        encabezado.add(Ui.heading(getTitle(),21),BorderLayout.NORTH);
        var filtros=Ui.panel(new FlowLayout(FlowLayout.LEFT,8,0));
        agregarFiltro(filtros,"Desde",desde);
        agregarFiltro(filtros,"Hasta",hasta);
        filtros.add(consultar);
        encabezado.add(filtros,BorderLayout.SOUTH);
        contenido.add(encabezado,BorderLayout.NORTH);

        tabla.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        tabla.setRowHeight(25);
        tabla.setSelectionBackground(new java.awt.Color(0xDAE9E1));
        tabla.getTableHeader().setBackground(Ui.FOREST);
        tabla.getTableHeader().setForeground(java.awt.Color.WHITE);
        tabla.getTableHeader().setReorderingAllowed(false);
        tabla.setDefaultRenderer(Object.class,new DefaultTableCellRenderer() {
            @Override protected void setValue(Object valor) {
                super.setValue(switch(valor) {
                    case LocalDateTime fecha -> FECHA.format(fecha);
                    case BigDecimal cantidad -> decimal(cantidad);
                    case null -> "—";
                    default -> valor;
                });
                setHorizontalAlignment(valor instanceof BigDecimal?SwingConstants.RIGHT:SwingConstants.LEFT);
            }
        });
        int[] anchos={133,116,78,100,70,70,70};
        for(int i=0;i<anchos.length;i++)tabla.getColumnModel().getColumn(i).setPreferredWidth(anchos[i]);
        tabla.getSelectionModel().addListSelectionListener(e->{
            if(!e.getValueIsAdjusting())mostrarMotivo();
        });
        contenido.add(new JScrollPane(tabla),BorderLayout.CENTER);

        var pie=Ui.panel(new BorderLayout(0,6));
        var resumen=Ui.panel(new GridLayout(0,1,0,3));
        for(var etiqueta:List.of(inicial,ingresos,cierre)){
            etiqueta.setForeground(Ui.FOREST);
            resumen.add(etiqueta);
        }
        resumen.add(estado);
        resumen.add(historial);
        pie.add(resumen,BorderLayout.NORTH);
        observacion.setEditable(false);
        observacion.setLineWrap(true);
        observacion.setWrapStyleWord(true);
        observacion.setText("Selecciona un movimiento para ver su motivo u observación.");
        observacion.getAccessibleContext().setAccessibleName("Motivo u observación");
        pie.add(new JScrollPane(observacion));
        var botones=Ui.panel(new FlowLayout(FlowLayout.RIGHT,0,0));
        botones.add(Ui.button("Cerrar",this::dispose));
        pie.add(botones,BorderLayout.SOUTH);
        contenido.add(pie,BorderLayout.SOUTH);

        setContentPane(contenido);
        getRootPane().setDefaultButton(consultar);
        setMinimumSize(new Dimension(590,400));
        setSize(770,495);
    }

    private static void agregarFiltro(JPanel panel,String titulo,JTextField campo) {
        var etiqueta=new JLabel(titulo);
        etiqueta.setLabelFor(campo);
        campo.getAccessibleContext().setAccessibleName(titulo);
        panel.add(etiqueta);
        panel.add(campo);
    }

    private void consultar() {
        if(!isShowing() || lectura!=null)return;
        String inicio=desde.getText().strip(),fin=hasta.getText().strip();
        consultar.setEnabled(false);
        desde.setEnabled(false);
        hasta.setEnabled(false);
        limpiarResultados();
        estado.setText("Consultando movimientos…");
        lectura=Ui.work(()->admin.kardex(insumo,inicio,fin),datos->{
            if(isShowing())mostrar(datos);
        },error->{
            if(isShowing())estado.setText("No se pudo consultar. "+Ui.message(error));
        },()->{
            lectura=null;
            if(isShowing()){
                consultar.setEnabled(true);
                desde.setEnabled(true);
                hasta.setEnabled(true);
            }
        });
    }

    private void limpiarResultados() {
        movimientos=List.of();
        tabla.clearSelection();
        modelo.actualizar(List.of());
        inicial.setText("Saldo inicial: —");
        ingresos.setText("Ingresos de mercadería: —");
        cierre.setText("Saldo al cierre: —");
        historial.setText(" ");
        mostrarMotivo();
    }

    private void mostrar(KardexPeriodo datos) {
        movimientos=datos.movimientos();
        modelo.actualizar(movimientos.stream().map(m->new Object[]{
                m.fecha(),tipo(m.tipo()),m.referencia(),m.operador(),
                "APERTURA".equals(m.tipo())?null:m.entrada(),m.salida(),m.saldo()
        }).toList());
        inicial.setText("Saldo inicial: "+cantidad(datos.inicial()));
        ingresos.setText("Ingresos de mercadería: "+cantidad(datos.cierre()==null?null:datos.ingresos()));
        cierre.setText("Saldo al cierre: "+cantidad(datos.cierre()));
        int total=movimientos.size();
        estado.setText(switch(total){
            case 0 -> SIN_MOVIMIENTOS;
            case 1 -> "1 movimiento";
            default -> total+" movimientos";
        });
        if(datos.inicioHistorial()==null){
            historial.setText("No hay historial de saldo disponible para este insumo.");
        }else if(datos.cierre()==null){
            historial.setText("El período es anterior al inicio del historial ("+FECHA.format(datos.inicioHistorial())+").");
        }else if(datos.comienzaAntesDelHistorial()){
            historial.setText("El historial comienza el "+FECHA.format(datos.inicioHistorial())+".");
        }
    }

    private void mostrarMotivo() {
        int fila=tabla.getSelectedRow();
        if(fila<0 || fila>=movimientos.size()){
            observacion.setText("Selecciona un movimiento para ver su motivo u observación.");
            return;
        }
        var motivo=movimientos.get(fila).motivo();
        observacion.setText(motivo==null || motivo.isBlank()?"Sin motivo u observación.":motivo);
        observacion.setCaretPosition(0);
    }

    private static String tipo(String tipo) {
        return switch(tipo){
            case "APERTURA" -> "Saldo de apertura";
            case "ENTRADA" -> "Entrada";
            case "CONSUMO" -> "Consumo";
            case "CORRECCION" -> "Corrección";
            case "REVERSION" -> "Reversión";
            default -> tipo;
        };
    }

    private static String decimal(BigDecimal valor) {
        return valor.stripTrailingZeros().toPlainString().replace('.',',');
    }

    private String cantidad(BigDecimal valor) {
        return valor==null?"Sin datos":decimal(valor)+" "+unidad;
    }

    @Override public void dispose() {
        var pendiente=lectura;
        lectura=null;
        if(pendiente!=null)pendiente.cancel(true);
        super.dispose();
    }
}
