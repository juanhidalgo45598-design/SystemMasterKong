package vista;

import modelo.Operacion;
import modelo.TablaDatos;

import java.awt.*;
import java.util.Locale;
import javax.swing.*;

final class Kds extends JPanel {
    private static final java.time.format.DateTimeFormatter FECHA_COMANDA=
            java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");
    private final JPanel[] columnas=new JPanel[3];
    private final JLabel[] titulos=new JLabel[3];
    private final String[] estados={"Pendiente","En preparación","Listo"};
    private TablaDatos datos;
    private Workspace workspace;
    private record Reloj(JLabel etiqueta,java.time.LocalDateTime hora,int aviso,int limite) {}
    private final java.util.List<Reloj> relojes=new java.util.ArrayList<>();

    Kds() {
        super(new GridLayout(1,3,10,0));
        setBackground(Ui.IVORY);
        Color[] colores={new Color(0xE9DFD1),new Color(0xEFE5CA),new Color(0xE0EBE1)};
        for(int i=0;i<columnas.length;i++) {
            var column=new JPanel(new BorderLayout(0,8));
            column.setBackground(colores[i]);
            column.setBorder(BorderFactory.createEmptyBorder(10,10,10,10));
            titulos[i]=Ui.heading(estados[i],17);
            column.add(titulos[i],BorderLayout.NORTH);
            columnas[i]=new JPanel();
            columnas[i].setOpaque(false);
            columnas[i].setLayout(new BoxLayout(columnas[i],BoxLayout.Y_AXIS));
            var scroll=new JScrollPane(columnas[i]);
            scroll.setBorder(BorderFactory.createEmptyBorder());
            scroll.setOpaque(false);
            scroll.getViewport().setOpaque(false);
            scroll.setHorizontalScrollBarPolicy(ScrollPaneConstants.HORIZONTAL_SCROLLBAR_NEVER);
            column.add(scroll);
            add(column);
        }
    }

    void limpiar() {
        datos=null;
        relojes.clear();
        for(int i=0;i<columnas.length;i++){
            columnas[i].removeAll();
            titulos[i].setText(estados[i]);
        }
    }

    void update(TablaDatos data,Workspace w,String text) {
        datos=data;
        workspace=w;
        filtrar(text);
    }

    void filtrar(String text) {
        if(datos==null)return;
        relojes.clear();
        for(var columna:columnas) columna.removeAll();
        int[] counts=new int[columnas.length];
        String query=text.strip().toLowerCase(Locale.ROOT);
        for(var row:datos.rows()) {
            int i=switch(row[7].toString()){
                case "PENDIENTE" -> 0;
                case "PREPARANDO" -> 1;
                case "LISTO" -> 2;
                default -> -1;
            };
            if(i<0 || !java.util.Arrays.stream(row).anyMatch(x->x!=null && x.toString().toLowerCase(Locale.ROOT).contains(query))) continue;
            columnas[i].add(tarjeta(row,i));
            columnas[i].add(Box.createVerticalStrut(8));
            counts[i]++;
        }
        for(int i=0;i<columnas.length;i++) {
            titulos[i].setText(estados[i]+" · "+counts[i]);
            if(counts[i]==0)columnas[i].add(new JLabel(query.isEmpty()?"No hay platos en este estado.":"Sin coincidencias."));
            columnas[i].revalidate();
            columnas[i].repaint();
        }
        reloj();
    }

    void reloj() {
        var ahora=java.time.LocalDateTime.now(java.time.ZoneId.of("America/Lima"));
        for(var item:relojes){
            long min=Math.max(0,java.time.Duration.between(item.hora(),ahora).toMinutes());
            String estado=min>=item.limite()?"Retrasado":min>=item.aviso()?"Próximo al límite":"A tiempo";
            item.etiqueta().setText(min+" min · "+estado);
            item.etiqueta().setForeground(min>=item.limite()?Ui.WINE:min>=item.aviso()?new Color(0x7E580E):Ui.FOREST);
        }
    }

    private JPanel tarjeta(Object[] row,int columna) {
        var card=new JPanel(new BorderLayout(0,5));
        var pedido=new modelo.Pedido(((Number)row[10]).longValue(),null,null);
        var comanda=new modelo.Comanda(((Number)row[2]).longValue(),pedido,(java.time.LocalDateTime)row[9]);
        card.setName("Comanda "+comanda.id()+" · ítem "+row[0]);
        card.setBackground(Color.WHITE);
        card.setBorder(BorderFactory.createEmptyBorder(10,10,10,10));
        card.setMaximumSize(new Dimension(Integer.MAX_VALUE,195));
        var cabecera=new JPanel(new GridLayout(0,1,0,2));
        cabecera.setOpaque(false);
        cabecera.add(Ui.heading("Mesa "+row[1]+" · Comanda #"+comanda.id(),14));
        cabecera.add(new JLabel("Fecha y hora de la comanda"));
        cabecera.add(new JLabel(comanda.fechaGeneracion().format(FECHA_COMANDA)+" · Atención "+row[11]));
        var tiempo=new JLabel();
        relojes.add(new Reloj(tiempo,comanda.fechaGeneracion(),((Number)row[12]).intValue(),((Number)row[13]).intValue()));
        cabecera.add(tiempo);
        card.add(cabecera,BorderLayout.NORTH);
        card.setToolTipText("Comanda "+comanda.id()+" · pedido "+comanda.pedido().id());
        String presentacion=row[4].toString().isBlank()?"":" · "+row[4];
        var detalle=new JTextArea(row[5]+" × "+row[3]+presentacion+(row[6]==null?"":"\n"+row[6]));
        detalle.setEditable(false);
        detalle.setLineWrap(true);
        detalle.setWrapStyleWord(true);
        detalle.setRows(3);
        card.add(new JScrollPane(detalle),BorderLayout.CENTER);
        if(columna<2) {
            String label=columna==0?"Iniciar preparación":"Marcar listo";
            String estado=columna==0?"PREPARANDO":"LISTO";
            card.add(Ui.button(label,()->workspace.execute(label,
                    ()->{workspace.call(Operacion.ACTUALIZAR_ITEM,row[0],estado);return null;},()->{})),BorderLayout.SOUTH);
        } else {
            card.add(new JLabel("Para servir"),BorderLayout.SOUTH);
        }
        return card;
    }
}
