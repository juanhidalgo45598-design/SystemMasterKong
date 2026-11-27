package vista;

import controller.ControladorInicio;
import controller.ControladorPuesto;

import javax.swing.*;
import java.awt.*;


public final class MasterK extends JFrame {
    private static final String INICIO="Master Kong — Inicio de sesión";
    private final ControladorInicio control;
    private final Object grupoVentanas;
    private boolean busy;
    private Workspace desk;
    public MasterK(ControladorInicio control) {
        this(control,new Object());
    }

    private MasterK(ControladorInicio control,Object grupoVentanas) {
        super(INICIO);
        setDefaultCloseOperation(DISPOSE_ON_CLOSE);
        setSize(1140,745);
        setMinimumSize(new Dimension(920,610));
        setLocationRelativeTo(null);
        this.control=control;
        this.grupoVentanas=grupoVentanas;
        try {
            if(!control.tieneConexion())control.cargarConexionDeEntorno();
        } catch (IllegalArgumentException e) {
            Ui.error(this,e);
        }
        addWindowListener(new java.awt.event.WindowAdapter() {
            @Override public void windowClosing(java.awt.event.WindowEvent e) {cerrarPuesto();}
            @Override public void windowClosed(java.awt.event.WindowEvent e) {
                cerrarPuesto();
                getRootPane().setDefaultButton(null);
                setContentPane(new JPanel());
            }
        });
        login();
    }

    private boolean connect(){
        return control.tieneConexion() || configureConnection();
    }

    private boolean configureConnection(){
        for(var ventana:Window.getWindows()) {
            if(ventana instanceof MasterK otro && otro!=this && otro.isDisplayable() &&
                    otro.grupoVentanas==grupoVentanas) {
                Ui.error(this,new IllegalStateException("Cierre las otras ventanas de Master Kong para cambiar la conexión común."));
                return false;
            }
        }
        var endpoint=new JTextField(control.urlRecordada(),30);
        var user=new JTextField(control.usuarioRecordado());
        var key=new JPasswordField();
        if(!Ui.accept(this,"Conexión del puesto a MySQL",Ui.form("Dirección JDBC",endpoint,"Usuario MySQL",user,"Contraseña MySQL",key)))return false;
        try {
            control.configurarConexion(endpoint.getText().trim(),user.getText().trim(),new String(key.getPassword()));
            return true;
        } catch (IllegalArgumentException e) {
            Ui.error(this,e);
            return false;
        }
    }

    private void cerrarPuesto() {
        if(desk==null)return;
        var anterior=desk;
        desk=null;
        anterior.stop();
    }

    void abrirOtraVentana() {
        var ventana=new MasterK(control.paraOtraVentana(),grupoVentanas);
        ventana.setVisible(true);
    }

    void login(){
        cerrarPuesto();
        setTitle(INICIO);
        var bg=Ui.panel(new GridBagLayout());bg.setBackground(Ui.FOREST);
        var card=Ui.panel(new GridLayout(0,1,4,5));card.setPreferredSize(new Dimension(386,460));
        card.setBorder(BorderFactory.createEmptyBorder(16,32,20,32));
        var name=new JTextField();var password=new JPasswordField();
        name.getAccessibleContext().setAccessibleName("Usuario del operador");
        password.getAccessibleContext().setAccessibleName("Contraseña");
        var enter=Ui.button("Iniciar sesión",()->{
            if(busy||!connect())return;
            busy=true;
            String usuario=name.getText().trim(),secret=new String(password.getPassword());
            password.setText("");
            Ui.work(()->control.verificar(usuario,secret),auth->{
                if(!isDisplayable())return;
                if(auth.requiereCambio()){
                    var k=new JPasswordField();var again=new JPasswordField();
                    if(!Ui.accept(this,"Defina su contraseña personal",Ui.form("Nueva contraseña",k,"Repetir",again))){
                        busy=false;
                        return;
                    }
                    String next=new String(k.getPassword());
                    if(!next.equals(new String(again.getPassword())) || next.isBlank()){
                        busy=false;
                        Ui.error(this,new IllegalArgumentException("Repita la nueva contraseña."));
                        return;
                    }
                    prepararPuestos(auth,next);
                } else {
                    prepararPuestos(auth,null);
                }
            },e->{busy=false;errorSiAbierta(e);},()->{});
        });
        card.add(Ui.logo(46));var brand=Ui.title("Master Kong",30);brand.setHorizontalAlignment(0);card.add(brand);
        card.add(new JLabel("Atención en mesa",0));card.add(Ui.heading("Iniciar sesión",19));card.add(new JLabel("Usuario del operador"));card.add(name);card.add(new JLabel("Contraseña"));card.add(password);card.add(enter);
        card.add(Ui.button("Conexión MySQL",()->{if(!busy)configureConnection();}));
        card.add(Ui.button("Configurar primer administrador",()->{if(!busy&&connect())bootstrap();}));
        bg.add(card);setContentPane(bg);getRootPane().setDefaultButton(enter);revalidate();repaint();
    }
    private void prepararPuestos(ControladorInicio.Verificacion auth,String claveNueva) {
        Ui.work(()->control.prepararPuestos(auth,claveNueva),entrada->{
            if(!isDisplayable())return;
            var puestos=entrada.puestos();
            var activo=puestos.getFirst();
            if(puestos.size()>1) {
                var selector=new JComboBox<>(puestos.toArray(modelo.PuestoDisponible[]::new));
                if(!Ui.accept(this,"Elegir puesto",Ui.form("Puesto activo",selector))){
                    busy=false;
                    return;
                }
                activo=(modelo.PuestoDisponible)selector.getSelectedItem();
            }
            if(!isDisplayable())return;
            final var seleccionado=activo;
            Ui.work(()->control.entrar(entrada,seleccionado),this::open,this::errorSiAbierta,()->busy=false);
        },e->{busy=false;errorSiAbierta(e);},()->{});
    }

    void bootstrap(){
        var n=new CampoValidado("",20,modelo.ValidacionEntrada.NOMBRES,true);
        var a=new CampoValidado("",20,modelo.ValidacionEntrada.APELLIDOS,false);
        var code=new JTextField();var user=new JTextField();var key=new JPasswordField();
        var shift=new JComboBox<>(new String[]{"Mañana","Tarde","Noche"});
        var form=Ui.form("Nombre",n,"Apellido",a,"Código de empleado",code,"Turno",shift,"Usuario",user,"Contraseña temporal",key);
        while(true) {
            if(!Ui.accept(this,"Primera cuenta · instalación",form))return;
            try {
                n.exigir();
                a.exigir();
                break;
            } catch(IllegalArgumentException e) {
                Ui.error(this,e);
            }
        }
        String secret=new String(key.getPassword());String[] values={n.getText().trim(),a.getText().trim(),code.getText().trim(),user.getText().trim()};
        if(values[0].isEmpty()||values[2].isEmpty()){Ui.error(this,new Exception("Complete nombre y código."));return;}
        String turno=(String)shift.getSelectedItem();busy=true;
        Ui.work(()->{control.inicializar(values[0],values[1],values[2],turno,values[3],secret);return null;},r->{
            if(isDisplayable())Ui.informar(this,"Master Kong","Cuenta creada. Inicie sesión.");
        },this::errorSiAbierta,()->busy=false);
    }

    private void errorSiAbierta(Throwable error) {
        if(isDisplayable())Ui.error(this,error);
    }

    private void open(ControladorPuesto puesto) {
        if(!isDisplayable()) {
            puesto.salir();
            return;
        }
        desk=new Workspace(this,puesto);
        setTitle("Master Kong — "+puesto.rol().puesto());
        setContentPane(desk);
        getRootPane().setDefaultButton(null);
        revalidate();
        repaint();
    }
}
