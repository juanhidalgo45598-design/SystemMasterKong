package vista;

import modelo.Operacion;
import modelo.Opcion;
import modelo.TablaDatos;

import java.awt.*;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.swing.*;
import javax.swing.border.EmptyBorder;
import modelo.Mesa;
import modelo.MesaCompatible;
import modelo.GrupoEnEspera;

final class Salon extends JPanel {
    private final Plano plano=new Plano();
    private final Map<Object,Posicion> posiciones=new LinkedHashMap<>();
    private final Map<Object,BotonMesa> botones=new LinkedHashMap<>();
    private TablaDatos pares;
    private java.util.Set<MesaCompatible> uniones=java.util.Set.of();
    private record Posicion(Rectangle rect,boolean redonda,String sector) {}
    private final JLabel seleccion=new JLabel("Seleccione una mesa");
    private final JLabel resumen=new JLabel(" ");
    private final JLabel clienteNombre=new JLabel("Seleccione un cliente");
    private final JCheckBox soloAdecuadas=new JCheckBox("Solo mesas que admiten al grupo");
    private final JSpinner comensales=new JSpinner(new SpinnerNumberModel(2,1,999,1));
    private final JComboBox<Opcion> mozos=new JComboBox<>();
    private final JPanel lateral=Ui.panel(new GridLayout(0,1,5,9));
    private final Map<Object,Mesa> mesas=new LinkedHashMap<>();
    private Opcion cliente;
    private Object mesaElegida;
    private Object segundaMesa;
    private Long espera;
    private final Map<Object,Object> atenciones=new LinkedHashMap<>();
    private Workspace w;

    Salon(boolean presentacion){
        super(new BorderLayout(16,16));setBackground(Ui.IVORY);
        soloAdecuadas.setSelected(!presentacion);
        var left=Ui.panel(new BorderLayout(5,10));
        var header=Ui.panel(new BorderLayout());
        header.add(Ui.heading("Salón principal",19),BorderLayout.WEST);
        header.add(soloAdecuadas,BorderLayout.EAST);
        soloAdecuadas.setOpaque(false);
        left.add(header,BorderLayout.NORTH);
        var scroll=new JScrollPane(plano);
        scroll.setBorder(BorderFactory.createEmptyBorder());
        left.add(scroll);
        var pie=Ui.panel(new BorderLayout(0,3));
        pie.add(resumen,BorderLayout.NORTH);
        pie.add(new JLabel("Verde: disponible · Vino: ocupada · Dorado: reservada · Azul: seleccionada o compatible"));
        left.add(pie,BorderLayout.SOUTH);
        plano.setBorder(new EmptyBorder(6,0,6,8));
        add(left);
        var cab=new JPanel(new BorderLayout());
        cab.setBackground(Color.WHITE);
        cab.setBorder(new EmptyBorder(14,14,14,14));
        cab.setPreferredSize(new Dimension(285,420));
        lateral.setBackground(Color.WHITE);
        lateral.add(Ui.heading("Asignar mesa y mozo",21));
        lateral.add(seleccion);
        lateral.add(new JLabel("Cliente"));
        lateral.add(clienteNombre);
        lateral.add(Ui.button("Buscar cliente",()->Recepcion.buscar(w,this::elegirCliente)));
        lateral.add(Ui.button("Nuevo cliente",()->Recepcion.registrar(w,this::elegirCliente)));
        lateral.add(new JLabel("Cantidad de comensales"));
        lateral.add(comensales);
        lateral.add(new JLabel("Mozo responsable"));
        lateral.add(mozos);
        lateral.add(Ui.button("Confirmar asignación",this::asignar));
        lateral.add(Ui.button("Desmarcar mesas",this::desmarcarMesas));
        lateral.add(Ui.button("Limpiar selección",this::limpiar));
        lateral.add(Ui.button("Registrar en lista de espera",this::esperar));
        lateral.add(Ui.button("Abrir lista de espera",()->w.go("Lista de espera",null)));
        cab.add(lateral,BorderLayout.NORTH);
        var right=new JScrollPane(cab);
        right.setBorder(BorderFactory.createEmptyBorder());
        right.setHorizontalScrollBarPolicy(ScrollPaneConstants.HORIZONTAL_SCROLLBAR_NEVER);
        right.setPreferredSize(new Dimension(310,420));
        add(right,BorderLayout.EAST);
        comensales.addChangeListener(e->dibujar());
        soloAdecuadas.addActionListener(e->dibujar());
    }

    boolean cambiaronPares(TablaDatos nuevos) {return !nuevos.mismoContenido(pares);}

    void update(TablaDatos data,TablaDatos nuevos,Workspace workspace){
        w=workspace;
        pares=nuevos;
        uniones=nuevos.rows().stream().map(fila->MesaCompatible.par(((Number)fila[0]).longValue(),
                ((Number)fila[1]).longValue())).collect(java.util.stream.Collectors.toUnmodifiableSet());
        mesas.clear();
        posiciones.clear();
        atenciones.clear();
        for(var row:data.rows()) {
            var mesa=new Mesa(((Number)row[0]).longValue(),((Number)row[1]).intValue(),
                    ((Number)row[2]).intValue(),((Number)row[11]).intValue(),Mesa.EstadoMesa.desde(row[3].toString()));
            if(row[5]==null)continue;
            mesas.put(row[0],mesa);
            posiciones.put(row[0],new Posicion(new Rectangle(((Number)row[6]).intValue(),((Number)row[7]).intValue()-96,
                    ((Number)row[8]).intValue(),((Number)row[9]).intValue()),"REDONDA".equals(row[10]),row[5].toString()));
            if(row[4]!=null)atenciones.put(row[0],row[4]);
        }
        dibujar();
    }

    void mozos(TablaDatos data) {
        var anterior=(Opcion)mozos.getSelectedItem();
        var model=new DefaultComboBoxModel<Opcion>();
        for (Object[] row:data.rows()) model.addElement(new Opcion(row[0],row[1].toString()));
        mozos.setModel(model);
        if (anterior!=null) {
            for(int i=0;i<model.getSize();i++) {
                if(anterior.id().equals(model.getElementAt(i).id())) mozos.setSelectedIndex(i);
            }
        }
    }

    private void elegirCliente(Opcion choice) {
        espera=null;
        comensales.setEnabled(true);
        cliente=choice;
        clienteNombre.setText(choice.label());
        clienteNombre.setToolTipText(choice.label());
    }

    void grupoEnEspera(GrupoEnEspera grupo) {
        mesaElegida=null;
        segundaMesa=null;
        elegirCliente(new Opcion(grupo.cliente().getIdPersona(),grupo.cliente().getNombre()));
        espera=grupo.id();
        comensales.setValue(grupo.cantidad());
        comensales.setEnabled(false);
        soloAdecuadas.setSelected(true);
        dibujar();
    }

    Object seleccionada() {return mesaElegida;}

    void desmarcarMesas() {
        mesaElegida=null;
        segundaMesa=null;
        dibujar();
    }

    private int cantidad() {return (int)comensales.getValue();}

    private void dibujar(){
        for(var it=botones.entrySet().iterator();it.hasNext();){
            var entrada=it.next();
            if(!mesas.containsKey(entrada.getKey())){
                plano.remove(entrada.getValue());
                it.remove();
            }
        }
        var actual=mesas.get(mesaElegida);
        int elegibles=0;
        int disponibles=0;
        int ocupadas=0;
        int reservadas=0;
        for(var entrada:mesas.entrySet()){
            var mesa=entrada.getValue();
            switch(mesa.estado()) {
                case DISPONIBLE -> disponibles++;
                case OCUPADA -> ocupadas++;
                case RESERVADA -> reservadas++;
            }
            boolean marcada=entrada.getKey().equals(mesaElegida) || entrada.getKey().equals(segundaMesa);
            boolean apta=adecuada(mesa);
            if(apta)elegibles++;
            var posicion=posiciones.get(entrada.getKey());
            boolean candidata=segundaMesa==null && !marcada && esSegundaApta(entrada.getKey());
            String estado=marcada && mesa.estaDisponible()?"Seleccionada":mesa.estado().etiqueta();
            var boton=botones.computeIfAbsent(entrada.getKey(),id->{
                var nuevo=new BotonMesa();
                nuevo.addActionListener(e->seleccionar(id));
                plano.add(nuevo);
                return nuevo;
            });
            boton.setText("<html><center>Mesa %02d<br>%d asientos<br>%s</center></html>".formatted(
                    mesa.numero(),mesa.capacidad(),estado));
            boton.setName("mesa-"+mesa.numero());
            boton.redonda=posicion.redonda();
            boton.destacada=candidata;
            boton.marcada=marcada;
            boton.setForeground(mesa.estado()==Mesa.EstadoMesa.RESERVADA?Color.BLACK:Color.WHITE);
            boton.putClientProperty("posicion",posicion.rect());
            boolean eligiendoPareja=disponible(mesaElegida) || segundaMesa!=null;
            boton.setEnabled(!eligiendoPareja || marcada || candidata);
            boton.setVisible(!soloAdecuadas.isSelected() || apta || marcada);
            boton.setToolTipText(posicion.sector()+" · "+mesa.estado().etiqueta()+" · Máximo "+mesa.maximoAdmitido()+
                    (candidata?" · Compatible con la primera mesa":"")+
                    (atenciones.containsKey(entrada.getKey())?" · Atención "+atenciones.get(entrada.getKey()):""));
            boton.setBackground(switch(mesa.estado()){
                case OCUPADA -> Ui.WINE;
                case RESERVADA -> Ui.GOLD;
                case DISPONIBLE -> Ui.FOREST;
            });
            if(marcada && mesa.estaDisponible())boton.setBackground(new Color(0x275B78));
        }
        actual=mesas.get(mesaElegida);
        var otra=mesas.get(segundaMesa);
        String texto=actual==null?"Seleccione una o dos mesas":"Mesa %02d".formatted(actual.numero());
        if(otra!=null)texto+=" + Mesa %02d".formatted(otra.numero());
        if(actual!=null && actual.estaDisponible()) {
            texto+="<br>"+cantidad()+" comensales · máximo "+maximoSeleccionado();
            if(otra!=null && cantidad()>maximoSeleccionado())texto+="<br>La pareja elegida no alcanza.";
        }
        if(segundaMesa==null && disponible(mesaElegida)) {
            var opciones=mesas.entrySet().stream().filter(e->esSegundaApta(e.getKey()))
                    .map(e->"%02d".formatted(e.getValue().numero()))
                    .collect(java.util.stream.Collectors.joining(", "));
            if(!opciones.isEmpty())texto+="<br>Segundas mesas disponibles: "+opciones;
            else if(cantidad()>maximoSeleccionado())texto+="<br>No hay una segunda mesa apta.";
        } else if(otra!=null) {
            texto+="<br>Pulse una mesa seleccionada para quitarla.";
        }
        if(otra!=null && (!otra.estaDisponible() || !disponible(mesaElegida))) {
            texto+="<br>La mesa %02d ya no está disponible.".formatted(!otra.estaDisponible()?otra.numero():actual.numero());
        }
        if(atenciones.containsKey(mesaElegida))texto+=" · Atención "+atenciones.get(mesaElegida);
        seleccion.setText("<html>"+texto+"</html>");
        String estados="%d libres · %d ocupadas · %d reservadas".formatted(disponibles,ocupadas,reservadas);
        resumen.setText(soloAdecuadas.isSelected()
                ?estados+" · "+elegibles+" para "+cantidad()+" comensales."
                :estados);
        plano.revalidate();plano.repaint();
    }

    private void seleccionar(Object key) {
        if(w==null || w.isEditing())return;
        if(key.equals(mesaElegida)) {
            mesaElegida=segundaMesa;
            segundaMesa=null;
        } else if(key.equals(segundaMesa)) {
            segundaMesa=null;
        } else if(!disponible(mesaElegida)) {
            mesaElegida=key;
        } else if(segundaMesa==null) {
            if(!esSegundaApta(key))return;
            segundaMesa=key;
        } else {
            Ui.error(this,new IllegalArgumentException("Puede elegir hasta dos mesas. Pulse una seleccionada para quitarla."));
        }
        dibujar();
    }

    private boolean adecuada(Mesa mesa) {
        return mesa.estaDisponible() && (mesa.admite(cantidad()) ||
                mesas.values().stream().anyMatch(otra->parejaApta(mesa,otra)));
    }

    private boolean esSegundaApta(Object clave) {
        return parejaApta(mesas.get(mesaElegida),mesas.get(clave));
    }

    private boolean parejaApta(Mesa primera,Mesa otra) {
        return primera!=null && otra!=null && primera.estaDisponible() && otra.estaDisponible()
                && compatible(primera.id(),otra.id())
                && primera.maximoAdmitido()+otra.maximoAdmitido()>=cantidad();
    }

    private boolean compatible(Object primera,Object segunda) {
        if(primera==null || segunda==null)return false;
        long a=((Number)primera).longValue(),b=((Number)segunda).longValue();
        return a!=b && uniones.contains(MesaCompatible.par(a,b));
    }

    private boolean disponible(Object id) {
        return mesas.containsKey(id) && mesas.get(id).estaDisponible();
    }

    private int maximoSeleccionado() {
        return (disponible(mesaElegida)?mesas.get(mesaElegida).maximoAdmitido():0)
                +(disponible(segundaMesa)?mesas.get(segundaMesa).maximoAdmitido():0);
    }

    private void asignar() {
        if (w==null || w.isEditing()) return;
        var mozo=(Opcion)mozos.getSelectedItem();
        if (cliente==null || mozo==null || mesaElegida==null) {
            Ui.error(this,new IllegalArgumentException("Seleccione cliente, una o dos mesas y un mozo."));
            return;
        }
        if(!disponible(mesaElegida) || (segundaMesa!=null && !disponible(segundaMesa))) {
            var bloqueada=mesas.get(!disponible(mesaElegida)?mesaElegida:segundaMesa);
            String nombre=bloqueada==null?"Una mesa":"La mesa %02d".formatted(bloqueada.numero());
            Ui.error(this,new IllegalArgumentException(nombre+" ya no está disponible. Elija otra."));
            return;
        }
        if(segundaMesa!=null && !compatible(mesaElegida,segundaMesa)){
            Ui.error(this,new IllegalArgumentException("La pareja dejó de estar autorizada. Quite la segunda mesa y elija otra."));
            return;
        }
        if(cantidad()>maximoSeleccionado()) {
            Ui.error(this,new IllegalArgumentException("Seleccionó espacio para "+maximoSeleccionado()+
                    " de "+cantidad()+" personas. Elija otra combinación o deje al grupo en lista de espera."));
            return;
        }
        var clienteId=cliente.id();
        var mesaId=mesaElegida;
        int grupo=cantidad();
        var otra=segundaMesa;
        var esperaId=espera;
        w.execute("Asignar mesas",()->w.call(Operacion.ASIGNAR_MESAS,mesaId,otra,clienteId,mozo.id(),grupo,esperaId),()->{
            soloAdecuadas.setSelected(false);
            limpiar();
        });
    }

    private void esperar() {
        if (w==null || w.isEditing()) return;
        if(espera!=null) {
            limpiar();
            w.go("Lista de espera",null);
            return;
        }
        if (cliente==null) {
            Ui.error(this,new IllegalArgumentException("Seleccione el cliente de referencia del grupo."));
            return;
        }
        var clienteId=cliente.id();
        int grupo=cantidad();
        w.dialog("Registrar grupo en espera",a->w.call(Operacion.ESPERA_REGISTRAR,clienteId,grupo,a[0]),resultado->{
            limpiar();
            w.go("Lista de espera",null);
            Ui.informar(w,"Lista de espera",resultado);
        },Workspace.value("Minutos informados",15));
    }

    private static final class BotonMesa extends JButton {
        private boolean redonda;
        private boolean destacada;
        private boolean marcada;

        BotonMesa() {
            setMargin(new Insets(0,0,0,0));
            setContentAreaFilled(false);
            setBorderPainted(false);
        }

        @Override protected void paintComponent(Graphics g) {
            var dibujo=(Graphics2D)g.create();
            dibujo.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
            dibujo.setColor(getBackground());
            if(redonda)dibujo.fillOval(2,2,getWidth()-4,getHeight()-4);
            else dibujo.fillRoundRect(2,2,getWidth()-4,getHeight()-4,12,12);
            if(destacada || marcada || hasFocus()) {
                dibujo.setColor(marcada?Color.WHITE:new Color(0x77C4E1));
                dibujo.setStroke(new BasicStroke(3));
                if(redonda)dibujo.drawOval(4,4,getWidth()-8,getHeight()-8);
                else dibujo.drawRoundRect(4,4,getWidth()-8,getHeight()-8,10,10);
            }
            dibujo.dispose();
            super.paintComponent(g);
        }
    }

    private static final class Plano extends JPanel implements Scrollable {
        private static final int ANCHO=960, ALTO=595;
        private static final int[][] MUROS={
                {222,13,700,13},{222,13,222,278},{700,13,700,278},{222,278,450,278},{450,278,450,297},
                {700,278,523,278},{523,278,523,297},{30,297,450,297},{30,297,30,490},{30,490,456,490},
                {178,297,178,335},{178,448,178,490},{523,297,946,297},{946,297,946,582},
                {523,490,790,490},{790,297,790,343},{790,426,790,582},{790,582,946,582}};
        Plano(){super(null);setBackground(Ui.IVORY);}
        @Override public Dimension getPreferredSize(){return new Dimension(710,443);}
        @Override public Dimension getPreferredScrollableViewportSize(){return getPreferredSize();}
        @Override public boolean getScrollableTracksViewportWidth(){return getParent()!=null && getParent().getWidth()>=710;}
        @Override public boolean getScrollableTracksViewportHeight(){return getParent()!=null && getParent().getHeight()>=443;}
        @Override public int getScrollableUnitIncrement(Rectangle v,int eje,int signo){return 24;}
        @Override public int getScrollableBlockIncrement(Rectangle v,int eje,int signo){return eje==SwingConstants.VERTICAL?v.height-24:v.width-24;}
        private double escala(){return Math.min(getWidth()/(double)ANCHO,getHeight()/(double)ALTO);}
        private int px(double v){return (int)Math.round(v*escala());}
        private int ox(){return (getWidth()-px(ANCHO))/2;}
        private int oy(){return (getHeight()-px(ALTO))/2;}
        @Override public void doLayout(){
            for(var c:getComponents()){
                var boton=(JComponent)c;
                var r=(Rectangle)boton.getClientProperty("posicion");
                boton.setBounds(ox()+px(r.x),oy()+px(r.y),px(r.width),px(r.height));
                boton.setFont(boton.getFont().deriveFont(Font.BOLD,escala()<0.83?10f:13f));
            }
        }
        @Override protected void paintComponent(Graphics graphics){
            super.paintComponent(graphics);
            var g=(Graphics2D)graphics.create();
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,RenderingHints.VALUE_ANTIALIAS_ON);
            g.translate(ox(),oy());
            g.scale(escala(),escala());
            g.setColor(new Color(0x50544E));
            g.setStroke(new BasicStroke(2));
            for(var muro:MUROS)g.drawLine(muro[0],muro[1],muro[2],muro[3]);
            g.drawString("Norte",375,28);
            g.drawString("Oeste",42,311);
            g.drawString("Este",533,307);
            g.dispose();
        }
    }

    private void limpiar() {
        cliente=null;
        clienteNombre.setText("Seleccione un cliente");
        clienteNombre.setToolTipText(null);
        mesaElegida=null;
        segundaMesa=null;
        espera=null;
        comensales.setEnabled(true);
        dibujar();
    }
}
