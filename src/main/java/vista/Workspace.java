package vista;

import controller.ControladorPuesto;
import javax.swing.*;
import javax.swing.table.*;
import java.awt.*;
import java.util.*;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.function.*;
import modelo.*;

public final class Workspace extends JPanel {
    private record Page(String title,Consulta consulta,Runnable actions) {}
    private static final java.time.format.DateTimeFormatter FECHA_HISTORIAL=
            java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm");
    private static final java.time.format.DateTimeFormatter FECHA_CON_SEGUNDOS=
            java.time.format.DateTimeFormatter.ofPattern("dd/MM/yyyy HH:mm:ss");
    private enum TipoCampo {TEXTO, CLAVE, LISTA, OPCIONES, SOLO_LECTURA}
    record Field(String label,TipoCampo tipo,Consulta consulta,Object initial,List<String> opciones,Object[] args,
                 ValidacionEntrada regla,boolean obligatorio) {
        Field(String label,TipoCampo tipo,Consulta consulta,Object initial,List<String> opciones,Object[] args) {
            this(label,tipo,consulta,initial,opciones,args,null,false);
        }
    }

    private final MasterK frame;
    final ControladorPuesto control;
    private final JPanel nav=Ui.panel(new GridLayout(0,1,0,6));
    private final JPanel actions=Ui.panel(new FlowLayout(FlowLayout.LEFT));
    private final JPanel cards=Ui.panel(new FlowLayout(FlowLayout.LEFT));
    private final JPanel body=new JPanel(new CardLayout());
    private final JLabel heading=Ui.heading("",28);
    private final JLabel status=new JLabel(" ");
    private final JTextField search=new JTextField(16);
    private final JLabel searchLabel=new JLabel("Buscar");
    private final JTable grid=new JTable();
    private final Salon salon;
    private final Kds kds;
    private final javax.swing.Timer timer;
    private final List<Page> pages=new ArrayList<>();
    private final List<JButton> navButtons=new ArrayList<>();

    private Page page;
    private TablaDatos visible;
    private TablaDatos mozos;
    private Object filtroPedido;
    private final JLabel subtotalBorrador=new JLabel();
    Object borradorFiltrado(){return filtroPedido;}
    private Object siguienteSeleccion;
    private SwingWorker<?,?> lectura;
    private SwingWorker<?,?> trabajo;
    private boolean active=true,editing;
    private int generation;

    Workspace(MasterK frame,ControladorPuesto control) {
        super(new BorderLayout());
        this.frame=frame;
        this.control=control;
        salon=control.rol()==RolOperador.RECEPCIONISTA?new Salon(control.esPresentacion()):null;
        kds=control.rol()==RolOperador.COCINA?new Kds():null;
        add(cabecera(),BorderLayout.NORTH);
        add(navegacion(),BorderLayout.WEST);
        add(contenido());
        Ui.onText(search,this::filter);
        new Puestos(this).build();
        timer=new javax.swing.Timer(4000,e->refresh());
        show(pages.getFirst());
        timer.start();
    }

    private JPanel cabecera() {
        var top=Ui.panel(new BorderLayout());
        var brand=Ui.panel(new FlowLayout(FlowLayout.LEFT));
        brand.add(Ui.logo(42));
        brand.add(Ui.title("Master Kong",26));
        brand.add(new JLabel("  Atención en mesa"));
        top.add(brand);
        var sesion=Ui.panel(new FlowLayout(FlowLayout.RIGHT,8,5));
        sesion.add(new JLabel(control.usuario()+" · "+control.rol().puesto()));
        sesion.add(Ui.button("Abrir otro puesto",frame::abrirOtraVentana));
        top.add(sesion,BorderLayout.EAST);
        return top;
    }

    private JPanel navegacion() {
        var side=Ui.panel(new BorderLayout());
        side.setBackground(Ui.FOREST);
        nav.setBackground(Ui.FOREST);
        side.setBorder(BorderFactory.createEmptyBorder(18,10,12,10));
        side.add(nav,BorderLayout.NORTH);
        side.add(Ui.button("Cerrar sesión",()->{if(!editing)frame.login();}),BorderLayout.SOUTH);
        return side;
    }

    private JPanel contenido() {
        var main=Ui.panel(new BorderLayout(8,8));
        main.setBorder(BorderFactory.createEmptyBorder(18,18,12,18));
        var head=Ui.panel(new BorderLayout());
        head.add(heading,BorderLayout.WEST);
        var filter=Ui.panel(new FlowLayout());
        searchLabel.setLabelFor(search);
        filter.add(searchLabel);
        filter.add(search);
        filter.add(Ui.button("Actualizar",this::refresh));
        head.add(filter,BorderLayout.EAST);
        var header=Ui.panel(new BorderLayout());
        header.add(head,BorderLayout.NORTH);
        header.add(cards);
        main.add(header,BorderLayout.NORTH);

        grid.setRowHeight(30);
        grid.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        grid.setSelectionBackground(new Color(0xDAE9E1));
        grid.setSelectionForeground(Color.BLACK);
        grid.getTableHeader().setBackground(Ui.FOREST);
        grid.getTableHeader().setForeground(Color.WHITE);
        grid.setAutoResizeMode(JTable.AUTO_RESIZE_OFF);
        grid.setDefaultRenderer(Object.class,new DefaultTableCellRenderer() {
            @Override protected void setValue(Object value) {
                if(page!=null && value instanceof java.time.LocalDateTime fecha) {
                    if(page.consulta==Consulta.HISTORIAL_MESA)value=fecha.format(FECHA_HISTORIAL);
                    if(page.consulta==Consulta.ESPERA || page.consulta==Consulta.COBERTURAS || page.consulta==Consulta.MIS_MESAS)
                        value=fecha.format(FECHA_CON_SEGUNDOS);
                }
                if(page!=null && page.consulta==Consulta.COBERTURAS && value instanceof String puesto){
                    value=switch(puesto) {
                        case "RECEPCIONISTA" -> RolOperador.RECEPCIONISTA.puesto();
                        case "MOZO" -> RolOperador.MOZO.puesto();
                        case "CAJERO" -> RolOperador.CAJERO.puesto();
                        default -> value;
                    };
                }
                setToolTipText(value instanceof String texto?texto:null);
                if(value instanceof String estado) {
                    value=switch(estado) {
                        case "PENDIENTE" -> "Pendiente";
                        case "PREPARANDO" -> "En preparación";
                        case "LISTO" -> "Listo";
                        case "ENTREGADO" -> "Entregado";
                        case "SIN_RECETA" -> "Sin receta";
                        default -> value;
                    };
                }
                super.setValue(value);
            }
        });
        body.add(new JScrollPane(grid),"tabla");
        if(salon!=null)body.add(salon,"salon");
        if(kds!=null)body.add(kds,"kds");
        main.add(body);
        var foot=Ui.panel(new BorderLayout());
        foot.add(actions);
        foot.add(status,BorderLayout.SOUTH);
        main.add(foot,BorderLayout.SOUTH);
        return main;
    }

    public void stop() {
        if(!active)return;
        active=false;
        timer.stop();
        if(lectura!=null)lectura.cancel(true);
        if(trabajo!=null)trabajo.cancel(true);
        lectura=null;
        trabajo=null;
        visible=null;
        mozos=null;
        siguienteSeleccion=null;
        grid.setRowSorter(null);
        grid.setModel(new DefaultTableModel());
        if(kds!=null)kds.limpiar();
        control.salir();
    }

    boolean isEditing() {return editing || !active;}

    void go(String label,Object selection) {
        filtroPedido=null;
        siguienteSeleccion=selection;
        pages.stream().filter(p->p.title.equals(label)).findFirst().ifPresent(this::show);
    }

    void desmarcarMesas() {salon.desmarcarMesas();}

    void asignarGrupo(GrupoEnEspera grupo) {
        go("Mesas",null);
        salon.grupoEnEspera(grupo);
    }

    void goFiltered(String label,Object pedido) {
        filtroPedido=pedido;
        siguienteSeleccion=null;
        pages.stream().filter(p->p.title.equals(label)).findFirst().ifPresent(this::show);
        heading.setText(label+" · Pedido "+pedido);
        subtotalBorrador.setText("Subtotal: …");
        cards.add(subtotalBorrador);
        cards.add(Ui.button("Ver todos",()->go(label,null)));
        cards.add(Ui.button("Volver a borradores",()->go("Pedidos en borrador",pedido)));
        cards.revalidate();
        cards.repaint();
    }

    void page(String label,Consulta consulta,Runnable buttons) {
        var p=new Page(label,consulta,buttons);
        pages.add(p);
        var button=Ui.button(label,()->{if(!isEditing())go(label,null);});
        navButtons.add(button);
        nav.add(button);
    }

    void subvista(String title,Consulta consulta,Runnable actions) {
        if(!isEditing())show(new Page(title,consulta,actions));
    }

    void opcionesDeVista(String primera,boolean primeraActiva,Runnable abrirPrimera,String segunda,Runnable abrirSegunda) {
        var izquierda=Ui.button(primera,abrirPrimera);
        var derecha=Ui.button(segunda,abrirSegunda);
        izquierda.setEnabled(!primeraActiva);
        derecha.setEnabled(primeraActiva);
        cards.add(izquierda);
        cards.add(derecha);
    }

    void action(String label,Runnable task) {
        actions.add(Ui.button(label,()->{
            if(isEditing())return;
            try {task.run();} catch(RuntimeException e){Ui.error(this,e);}
        }));
    }

    private void show(Page p) {
        generation++;
        page=p;
        visible=null;
        for(int i=0;i<pages.size();i++) {
            boolean current=pages.get(i).title.equals(p.title);
            navButtons.get(i).setBackground(current?Ui.IVORY:Ui.FOREST);
            navButtons.get(i).setForeground(current?Ui.FOREST:Color.WHITE);
        }
        search.setVisible(p.consulta!=Consulta.MESAS);
        searchLabel.setVisible(search.isVisible());
        if(kds!=null)kds.limpiar();
        ((CardLayout)body.getLayout()).show(body,switch(p.consulta) {
            case MESAS -> "salon";
            case COMANDAS -> "kds";
            default -> "tabla";
        });
        heading.setText(switch(p.consulta) {
            case MESAS -> "Plano de mesas";
            case COMANDAS -> "Comandas de cocina";
            default -> p.title;
        });
        grid.setRowSorter(null);
        grid.setModel(new DefaultTableModel());
        search.setText("");
        cards.removeAll();
        actions.removeAll();
        p.actions.run();
        refresh();
        revalidate();
        repaint();
    }

    private void refresh() {
        if(isEditing() || lectura!=null)return;
        var p=page;
        int ticket=generation;
        Object[] args=p.consulta==Consulta.DETALLES_BORRADOR?new Object[]{filtroPedido}:new Object[0];
        lectura=Ui.work(()->control.cargar(p.consulta,args),
                datos->{if(active && ticket==generation)mostrar(p.consulta,datos);},
                e->{if(active && ticket==generation)falloActualizacion(e);},
                ()->{lectura=null;if(active && ticket!=generation)refresh();});
    }

    private void mostrar(Consulta consulta,DatosPuesto datos) {
        var recien=datos.tabla();
        if(!recien.mismoContenido(visible) || (consulta==Consulta.MESAS && salon.cambiaronPares(datos.pares()))) {
            var anterior=visible;
            visible=recien;
            switch(consulta) {
                case MESAS -> salon.update(recien,datos.pares(),this);
                case COMANDAS -> kds.update(recien,this,search.getText());
                default -> actualizarTabla(recien,anterior==null);
            }
        }
        if(datos.mozos()!=null && !datos.mozos().mismoContenido(mozos)) {
            mozos=datos.mozos();
            salon.mozos(mozos);
        }
        if(consulta==Consulta.COMANDAS)kds.reloj();
        if(consulta==Consulta.DETALLES_BORRADOR && filtroPedido!=null){
            var total=recien.rows().stream().map(f->(java.math.BigDecimal)f[6])
                    .reduce(java.math.BigDecimal.ZERO,java.math.BigDecimal::add);
            subtotalBorrador.setText("Subtotal: S/ "+total.toPlainString().replace('.',','));
        }
        String cantidad=recien.rows().isEmpty()?mensajeVacio(consulta):recien.rows().size()+" registros";
        status.setText("Actualizado "+java.time.LocalTime.now().withNano(0)+"   ·   "+cantidad);
    }

    private static String mensajeVacio(Consulta consulta) {
        return switch(consulta) {
            case VENTAS -> "Todavía no hay ventas registradas.";
            case MESAS -> "No hay mesas configuradas.";
            case ESPERA -> "No hay grupos en espera.";
            case COMANDAS -> "No hay comandas activas para Cocina.";
            case MIS_MESAS -> "Aún no tienes mesas asignadas.";
            case PRECUENTAS -> "No hay atenciones abiertas.";
            case COMPROBANTES -> "Todavía no hay comprobantes registrados.";
            case CANCELADOS -> "Todavía no hay cancelaciones registradas.";
            case CANCELABLES -> "No hay platos pendientes que se puedan cancelar.";
            default -> "No hay registros para mostrar.";
        };
    }

    private void actualizarTabla(TablaDatos datos,boolean nuevaPagina) {
        Object seleccion=siguienteSeleccion!=null?siguienteSeleccion:selected(false);
        var columns=datos.columns().stream().map(c->c.replace('_',' ')).toArray(String[]::new);
        if(nuevaPagina || !(grid.getModel() instanceof ModeloTabla model) || !model.mismasColumnas(columns)) {
            var modelo=new ModeloTabla(columns,datos.rows(),page.consulta==Consulta.ESPERA || page.consulta==Consulta.MIS_MESAS);
            grid.setModel(modelo);
            grid.setRowSorter(new TableRowSorter<>(modelo));
            anchos(columns,datos.rows());
        } else {
            model.actualizar(datos.rows());
        }
        visibilidadColumnas(datos);
        filter();
        if(seleccion!=null)select(seleccion);
        siguienteSeleccion=null;
    }

    private void visibilidadColumnas(TablaDatos datos) {
        if(page.consulta==Consulta.HISTORIAL_MESA) {
            anchoVisible("id detalle",false);
        } else if(page.consulta==Consulta.DETALLES_BORRADOR) {
            int variante=datos.columns().indexOf("presentacion");
            var columna=grid.getColumn("presentacion");
            columna.setIdentifier("presentacion");
            columna.setHeaderValue("Porción / variante");
            anchoVisible("presentacion",datos.rows().stream().anyMatch(fila->
                    fila[variante]!=null && !fila[variante].toString().isBlank()));
        } else if(page.consulta==Consulta.MIS_MESAS) {
            rotularColumna("fecha apertura","Fecha de apertura");
        } else if(page.consulta==Consulta.ESPERA) {
            rotularColumna("fecha llegada","Fecha de llegada");
            rotularColumna("hora estimada","Hora estimada");
            rotularColumna("disponibilidad","Disponibilidad");
            anchoVisible("id cliente",false);
            anchoVisible("id reserva",false);
        }
    }

    private void rotularColumna(String id,String titulo) {
        var columna=grid.getColumn(id);
        columna.setIdentifier(id);
        columna.setHeaderValue(titulo);
    }

    private void anchoVisible(String nombre,boolean visible) {
        var columna=grid.getColumn(nombre);
        columna.setMinWidth(visible?76:0);
        columna.setMaxWidth(visible?320:0);
        if(visible && columna.getPreferredWidth()==0)columna.setPreferredWidth(145);
    }

    private void anchos(String[] columns,List<Object[]> rows) {
        for(int i=0;i<columns.length;i++) {
            int ancho=columns[i].length()*8+24;
            for(Object[] row:rows)ancho=Math.max(ancho,String.valueOf(row[i]).length()*7+20);
            grid.getColumnModel().getColumn(i).setPreferredWidth(Math.clamp(ancho,76,320));
        }
    }

    private void falloActualizacion(Throwable e) {
        status.setText("Sin actualizar · "+Ui.message(e));
        if(e instanceof SecurityException) {
            frame.login();
            Ui.error(frame,e);
        }
    }

    private void filter() {
        if(page!=null && page.consulta==Consulta.COMANDAS)kds.filtrar(search.getText());
        if(grid.getRowSorter() instanceof TableRowSorter<?> sort) {
            String texto=search.getText();
            sort.setRowFilter(texto.isEmpty()?null:RowFilter.regexFilter("(?iu)"+java.util.regex.Pattern.quote(texto)));
        }
    }

    void select(Object key) {
        for(int i=0;i<grid.getRowCount();i++) {
            if(Objects.equals(grid.getValueAt(i,0),key)) {
                grid.setRowSelectionInterval(i,i);
                return;
            }
        }
    }

    Object selected(boolean required) {
        Object id;
        if(page.consulta==Consulta.MESAS) {
            id=salon.seleccionada();
        } else {
            int i=grid.getSelectedRow();
            id=i<0?null:grid.getValueAt(i,0);
        }
        if(id==null && required)throw new IllegalArgumentException("Seleccione una fila.");
        return id;
    }

    Object value(String col) {
        Object id=selected(true);
        if(page.consulta==Consulta.MESAS) {
            int column=visible.columns().indexOf(col);
            return visible.rows().stream().filter(fila->Objects.equals(fila[0],id)).findFirst().orElseThrow()[column];
        }
        int row=grid.convertRowIndexToModel(grid.getSelectedRow());
        return grid.getModel().getValueAt(row,grid.getColumn(col.replace('_',' ')).getModelIndex());
    }

    static Field f(String label) {return value(label,null);}
    static Field value(String label,Object val) {
        return new Field(label,TipoCampo.TEXTO,null,val,List.of(),new Object[0]);
    }
    static Field campo(String label,ValidacionEntrada regla,boolean obligatorio,Object val) {
        return new Field(label,TipoCampo.TEXTO,null,val,List.of(),new Object[0],regla,obligatorio);
    }
    static Field cantidad(Object valor) {
        return campo("Cantidad",ValidacionEntrada.CANTIDAD,true,valor);
    }
    static Field soloLectura(String label,Object val) {
        return new Field(label,TipoCampo.SOLO_LECTURA,null,val,List.of(),new Object[0]);
    }

    static Field list(String label,String... options) {
        return new Field(label,TipoCampo.LISTA,null,null,List.of(options),new Object[0]);
    }
    static Field pick(String label,Consulta consulta,Object... args) {
        return new Field(label,TipoCampo.OPCIONES,consulta,null,List.of(),args);
    }
    static Field password() {
        return new Field("Contraseña temporal",TipoCampo.CLAVE,null,null,List.of(),new Object[0]);
    }

    interface Job<T> {T run(Object[] values)throws Exception;}

    void dialog(String title,Job<String> job,Field... fields) {
        dialog(title,job,msg->{if(msg!=null)Ui.report(this,title,msg);},fields);
    }

    <T> void dialog(String title,Job<T> job,Consumer<T> success,Field... fields) {
        if(isEditing())return;
        editing=true;
        if(Arrays.stream(fields).noneMatch(f->f.tipo==TipoCampo.OPCIONES)) {
            mostrarDialogo(title,job,success,fields,Map.of());
            return;
        }
        trabajo=Ui.work(()->opciones(fields),opts->{
            if(active)mostrarDialogo(title,job,success,fields,opts);
        },e->{mostrarError(e);finalizarTrabajo();},()->{});
    }

    private Map<Field,List<Opcion>> opciones(Field[] fields)throws Exception {
        var resultado=new HashMap<Field,List<Opcion>>();
        for(Field field:fields) {
            if(field.tipo==TipoCampo.OPCIONES) {
                var tabla=control.opciones(field.consulta,field.args);
                if(tabla.rows().isEmpty())throw new IllegalArgumentException("No hay opciones disponibles para "+field.label+".");
                resultado.put(field,tabla.rows().stream().map(r->new Opcion(r[0],r[1].toString())).toList());
            }
        }
        return resultado;
    }

    private <T> void mostrarDialogo(String title,Job<T> job,Consumer<T> success,Field[] fields,Map<Field,List<Opcion>> opciones) {
        var pares=new ArrayList<Object>();
        var capturas=new ArrayList<Supplier<Object>>();
        var camposValidados=new ArrayList<CampoValidado>();
        for(Field field:fields) {
            pares.add(field.label);
            if(field.tipo==TipoCampo.SOLO_LECTURA) {
                pares.add(new JLabel(Objects.toString(field.initial,"")));
            } else if(field.tipo==TipoCampo.LISTA || field.tipo==TipoCampo.OPCIONES) {
                var box=new JComboBox<Object>();
                if(field.tipo==TipoCampo.OPCIONES)opciones.get(field).forEach(box::addItem);
                else field.opciones.forEach(box::addItem);
                box.setMaximumRowCount(16);
                pares.add(box);
                capturas.add(()->box.getSelectedItem() instanceof Opcion opcion?opcion.id():box.getSelectedItem());
            } else {
                String inicial=Objects.toString(field.initial,"");
                JTextField input;
                if(field.regla!=null) {
                    var validado=new CampoValidado(inicial,24,field.regla,field.obligatorio);
                    camposValidados.add(validado);
                    input=validado;
                } else {
                    input=field.tipo==TipoCampo.CLAVE?new JPasswordField(24):new JTextField(24);
                    input.setText(inicial);
                }
                pares.add(field.regla==ValidacionEntrada.CANTIDAD?selectorCantidad((CampoValidado)input,inicial):input);
                capturas.add(()->input instanceof JPasswordField clave?new String(clave.getPassword()):input.getText().trim());
            }
        }
        Component form=fields.length==0?new JLabel("¿Confirmar esta operación?"):Ui.form(pares.toArray());
        aceptarFormulario(title,job,success,capturas,camposValidados,form);
    }

    private static JComboBox<String> selectorCantidad(CampoValidado input,String inicial) {
        var opciones=java.util.stream.IntStream.rangeClosed(1,10).mapToObj(Integer::toString).toArray(String[]::new);
        var combo=new JComboBox<>(opciones);
        combo.setEditable(true);
        combo.setEditor(new javax.swing.plaf.basic.BasicComboBoxEditor() {{editor=input;}});
        input.getAccessibleContext().setAccessibleName("Cantidad");
        combo.setSelectedItem(inicial);
        return combo;
    }

    private <T> void aceptarFormulario(String title,Job<T> job,Consumer<T> success,List<Supplier<Object>> capturas,
                                       List<CampoValidado> camposValidados,Component form) {
        while(Ui.accept(this,title,form)) {
            try {
                camposValidados.forEach(CampoValidado::exigir);
            } catch(IllegalArgumentException e) {
                Ui.error(this,e);
                continue;
            }
            Object[] args=capturas.stream().map(Supplier::get).toArray();
            if(camposValidados.isEmpty()) {
                ejecutarTrabajo(()->job.run(args),success);
            } else {
                trabajo=Ui.work(()->job.run(args),resultado->{if(active)success.accept(resultado);},e->{
                    mostrarError(e);
                    if(active && (e instanceof IllegalArgumentException
                            || (e instanceof java.sql.SQLException sql && "45000".equals(sql.getSQLState())))) {
                        SwingUtilities.invokeLater(()->{
                            if(active) {
                                editing=true;
                                aceptarFormulario(title,job,success,capturas,camposValidados,form);
                            }
                        });
                    }
                },this::finalizarTrabajo);
            }
            return;
        }
        finalizarTrabajo();
    }

    <T> void load(Callable<T> job,Consumer<T> done) {
        if(isEditing())return;
        editing=true;
        ejecutarTrabajo(job,done);
    }

    void execute(String title,Callable<String> job,Runnable success) {
        load(job,msg->{
            success.run();
            if(msg!=null)Ui.report(this,title,msg);
        });
    }

    private <T> void ejecutarTrabajo(Callable<T> job,Consumer<T> success) {
        trabajo=Ui.work(job,resultado->{if(active)success.accept(resultado);},this::mostrarError,this::finalizarTrabajo);
    }

    private void mostrarError(Throwable e) {
        if(!active)return;
        if(e instanceof SecurityException){
            frame.login();
            Ui.error(frame,e);
        }else Ui.error(this,e);
    }

    private void finalizarTrabajo() {
        trabajo=null;
        editing=false;
        refresh();
    }

    String call(Operacion operacion,Object... args)throws Exception {
        return control.ejecutar(operacion,args);
    }
}
