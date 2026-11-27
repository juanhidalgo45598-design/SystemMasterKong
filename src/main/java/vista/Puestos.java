package vista;

import modelo.Consulta;
import modelo.Operacion;

import static vista.Workspace.*;
import static modelo.ValidacionEntrada.*;
import java.time.*;
import modelo.Cliente;
import modelo.GrupoEnEspera;

final class Puestos {
    final Workspace w;
    Puestos(Workspace workspace){w=workspace;}
    final Field cliente=pick("Cliente",Consulta.CLIENTES_OPCIONES);
    final Field mozo=pick("Mozo responsable",Consulta.MOZOS_OPCIONES);
    final Field plato=pick("Producto",Consulta.PLATOS_OPCIONES);
    final Field turno=pick("Turno",Consulta.TURNOS_OPCIONES);
    void build(){switch(w.control.rol()){
        case RECEPCIONISTA->recepcion();case MOZO->salon();case COCINA->cocina();case CAJERO->caja();case ADMINISTRADOR->admin();default->throw new IllegalArgumentException("Rol desconocido");}}
    Object id(){return w.selected(true);}
    void button(String title,Runnable action){w.action(title,action);}
    void simple(String title,Operacion proc,Field... fields){button(title,()->w.dialog(title,args->w.call(proc,args),fields));}
    void selected(String title,Operacion proc){button(title,()->{var key=id();w.dialog(title,args->w.call(proc,key));});}
    void recepcion(){
        w.page("Mesas",Consulta.MESAS,()->{
            button("Reservar mesa",()->{var m=id();w.dialog("Reservar mesa",a->w.call(Operacion.RESERVAR_MESA,m,a[0],a[1],null),cliente,value("Comensales",2));});
            button("Cerrar sin consumo",()->{
                var at=w.value("atención");
                w.dialog("Cerrar sin consumo",a->w.call(Operacion.CERRAR_SIN_CONSUMO,at),mensaje->{
                    w.desmarcarMesas();
                    Ui.report(w,"Cerrar sin consumo",mensaje);
                });
            });
        });
        w.page("Clientes",Consulta.CLIENTES,()->{
            simple("Registrar llegada de cliente nuevo",Operacion.REGISTRAR_CLIENTE,Recepcion.camposCliente());
            button("Editar teléfono",()->{
                var codigo=id();
                w.dialog("Editar teléfono",a->w.call(Operacion.CLIENTE_TELEFONO,codigo,a[0]),
                        campo("Teléfono (opcional)",TELEFONO,false,w.value("telefono")));
            });
            button("Anotar en espera",()->{var c=id();w.dialog("Registrar grupo en espera",a->w.call(Operacion.ESPERA_REGISTRAR,c,a[0],a[1]),value("Comensales",2),value("Minutos informados",15));});
        });
        w.page("Lista de espera",Consulta.ESPERA,()->{
            button("Asignar mesas y mozo",()->asignarDesdeEspera(false));
            button("Ofrecer mesa",()->asignarDesdeEspera(true));
            button("Registrar grupo",()->Recepcion.buscar(w,cliente->w.dialog("Registrar grupo en espera",
                    a->w.call(Operacion.ESPERA_REGISTRAR,cliente.id(),a[0],a[1]),value("Comensales",2),value("Minutos informados",15))));
            button("Ajustar estimación",()->{
                var grupo=id();
                var previa=w.value("minutos_informados");
                w.dialog("Ajustar estimación",a->w.call(Operacion.ESPERA_ESTIMAR,grupo,a[0]),
                        value("Minutos desde la llegada",previa==null?15:previa));
            });
            selected("Retirar de la lista",Operacion.CANCELAR_ESPERA);
        });
        w.page("Reservas",Consulta.RESERVAS,()->{
            button("Recibir grupo",()->{var c=w.value("id_cliente");var m=w.value("id_mesa");var n=w.value("cantidad_personas");var e=w.value("id_espera");w.dialog("Ocupar mesa",a->w.call(Operacion.ASIGNAR_MESA,m,c,a[0],n,e),mozo);});
            selected("Cancelar reserva",Operacion.CANCELAR_RESERVA);
        });
    }
    void asignarDesdeEspera(boolean reservar) {
        var grupo=new GrupoEnEspera(((Number)id()).longValue(),
            new Cliente(((Number)w.value("id_cliente")).longValue(),w.value("cliente").toString()),
            ((Number)w.value("comensales")).intValue(),(LocalDateTime)w.value("fecha_llegada"));
        if(reservar) {
            w.dialog("Reservar para "+grupo.cliente().getNombre(),
                    a->w.call(Operacion.RESERVAR_MESA,a[0],grupo.cliente().getIdPersona(),grupo.cantidad(),grupo.id()),Recepcion.mesasAdecuadas(grupo.cantidad()));
        } else {
            w.asignarGrupo(grupo);
        }
    }
    void salon(){
        w.page("Mis mesas",Consulta.MIS_MESAS,()->{
            button("Abrir pedido o adicional",()->{
                var at=id();
                w.dialog("Abrir pedido para atención "+at,a->w.control.mozo().abrirPedido(at),
                    pedido->w.goFiltered("Editar platos",pedido));
            });
            button("Entregar varios",()->PedidoRapido.entregar(w,id()));
            precuenta();
        });
        w.page("Pedidos en borrador",Consulta.BORRADORES,()->{
            button("Agregar plato",()->PedidoRapido.abrir(w,id()));
            button("Ver o editar ítems",()->w.goFiltered("Editar platos",id()));
            selected("Confirmar pedido",Operacion.CONFIRMAR_PEDIDO);selected("Descartar borrador",Operacion.DESCARTAR_BORRADOR);
        });
        w.page("Editar platos",Consulta.DETALLES_BORRADOR,()->{
            if(w.borradorFiltrado()!=null){
                var pedido=w.borradorFiltrado();
                button("Agregar plato",()->PedidoRapido.abrir(w,pedido));
                button("Confirmar pedido",()->w.dialog("Confirmar pedido",a->w.call(Operacion.CONFIRMAR_PEDIDO,pedido),
                        mensaje->{w.go("Historial de mesa",null);Ui.informar(w,"Confirmar pedido",mensaje);}));
            }
            button("Editar cantidad u observación",()->edit(false));button("Sustituir plato",()->edit(true));
            button("Retirar del borrador",()->{var d=id();var p=w.value("pedido");w.dialog("Retirar del borrador",a->w.call(Operacion.EDITAR_DETALLE,p,d,null,0,null));});
        });
        w.page("Entregas",Consulta.ENTREGAS,()->estado("Registrar entrega","ENTREGADO"));
        w.page("Carta",Consulta.CARTA,()->{});
        w.page("Historial de mesa",Consulta.HISTORIAL_MESA,()->button("Solicitar anulación",()->{
            var detalle=id();
            w.dialog("Solicitar anulación",a->w.call(Operacion.SOLICITAR_ANULACION,detalle,a[0]),f("Motivo obligatorio"));
        }));
    }
    void edit(boolean replace){
        var d=id();var p=w.value("pedido");var n=cantidad(w.value("cantidad"));var obs=value("Observaciones",w.value("observaciones"));
        if(replace)w.dialog("Sustituir plato",a->w.call(Operacion.EDITAR_DETALLE,p,d,a[0],a[1],a[2]),plato,n,obs);
        else w.dialog("Editar plato",a->w.control.mozo().editarDetalle(p,d,a[0],a[1]),n,obs);
    }
    void estado(String title,String estado){button(title,()->{var d=id();w.dialog(title,a->w.call(Operacion.ACTUALIZAR_ITEM,d,estado));});}
    void cocina(){
        w.page("Comandas",Consulta.COMANDAS,()->{
            button("Anulaciones de hoy",()->w.subvista("Anulaciones de hoy",Consulta.ANULACIONES_KDS,
                    ()->button("Volver a comandas",()->w.go("Comandas",null))));
        });
        w.page("Disponibilidad",Consulta.DISPONIBILIDAD,()->button("Cambiar disponibilidad",()->{var codigo=id();w.dialog("Disponibilidad de la carta",a->w.call(Operacion.HABILITAR_PLATO_COCINA,codigo,"Sí".equals(a[0])?1:0),list("Habilitado","Sí","No"));}));
    }
    void precuenta(){button("Ver precuenta",()->{var at=id();w.dialog("Precuenta · atención "+at,a->w.control.precuenta(at));});}
    void caja(){
        w.page("Cobrar atención",Consulta.PRECUENTAS,()->{
            button("Ver precuenta",()->{
                var at=id();
                w.execute("Precuenta · atención "+at,()->w.control.caja().consultarPrecuenta(at),()->{});
            });
            button("Registrar cobro",()->Cobro.abrir(w,id()));
            button("Consultar por atención",()->Cobro.recuperar(w));
        });
        w.page("Comprobantes",Consulta.COMPROBANTES,()->{
            button("Ver detalle",()->{
                var at=id();
                w.execute("Detalle del comprobante",()->w.control.caja().detalleComprobante(at),()->{});
            });
            button("Consultar por atención",()->Cobro.recuperar(w));
            button("Cuadre por fecha",()->cuadre());
        });
    }
    void admin(){
        w.page("Ventas",Consulta.VENTAS,()->{
            button("Ventas de hoy",()->w.execute("Ventas de hoy",()->w.control.administracion().ventasHoy(),()->{}));
            button("Elegir día",()->w.dialog("Ventas de un día",
                    a->w.control.administracion().ventas(a[0].toString(),a[0].toString()),value("Fecha (AAAA-MM-DD)",hoy())));
            button("Elegir periodo",()->periodo(false));
            button("Cuadre por fecha",()->cuadre());
        });
        w.page("Operadores",Consulta.OPERADORES,()->{
            simple("Registrar empleado",Operacion.REGISTRAR_EMPLEADO,campo("Nombres",NOMBRES,true,null),
                    campo("Apellidos",APELLIDOS,false,null),campo("DNI",DNI,false,null),f("Código de empleado"),turno);
            button("Crear cuenta",()->w.dialog("Crear cuenta de operador",a->w.control.administracion().crearCuenta(a[0],a[1],a[2],a[3].toString()),pick("Empleado",Consulta.EMPLEADOS_OPCIONES),f("Usuario"),list("Rol","RECEPCIONISTA","MOZO","COCINA","CAJERO","ADMINISTRADOR"),password()));
            button("Restablecer clave",()->{var k=id();w.dialog("Restablecer clave",a->w.control.administracion().restablecerClave(k,a[0].toString()),password());});selected("Desactivar",Operacion.DESACTIVAR_CUENTA);
            button("Asignar puesto temporal",this::asignarPuesto);
            button("Coberturas de puestos",()->w.go("Coberturas de puestos",null));
        });

        w.page("Coberturas de puestos",Consulta.COBERTURAS,()->{
            button("Asignar puesto temporal",this::asignarPuesto);
            selected("Revocar cobertura",Operacion.REVOCAR_COBERTURA);
        });
        w.page("Cancelaciones",Consulta.CANCELABLES,()->cancelaciones(false));
        w.page("Inventario",Consulta.INVENTARIO,this::inventario);
        w.page("Carta y recetas",Consulta.CARTA_ADMIN,()->{
            button("Precio y disponibilidad",()->{var p=id();w.dialog("Configurar plato",a->w.call(Operacion.CONFIGURAR_PLATILLO,p,a[0],"Sí".equals(a[1])?1:0),value("Precio",w.value("precio")),list("Habilitado","Sí","No"));});
            button("Editar receta",()->Recetas.editar(w,id()));
            button("Nuevo plato",()->Recetas.nuevo(w));
            button("Tiempos de cocina",()->w.load(()->w.control.opciones(Consulta.KDS_CONFIG),datos->{
                var config=datos.rows().getFirst();
                javax.swing.SwingUtilities.invokeLater(()->w.dialog("Umbrales del KDS",
                        a->w.call(Operacion.KDS_UMBRALES,a[0],a[1]),value("Aviso (minutos)",config[0]),value("Límite (minutos)",config[1])));
            }));
        });
    }
    private void asignarPuesto(){
        var formato=java.time.format.DateTimeFormatter.ofPattern("dd/MM/uuuu HH:mm:ss");
        var hora=java.time.LocalDateTime.now(java.time.ZoneId.of("America/Lima")).withNano(0);
        w.dialog("Asignar puesto temporal",a->w.control.administracion().otorgarCobertura(a[0],
                switch(a[1].toString()){
                    case "Recepción" -> modelo.RolOperador.RECEPCIONISTA;
                    case "Mozo" -> modelo.RolOperador.MOZO;
                    case "Caja" -> modelo.RolOperador.CAJERO;
                    default -> throw new IllegalArgumentException("Seleccione un puesto.");
                },a[2].toString(),a[3].toString()),
                pick("Operador",Consulta.OPERADORES_COBERTURA),list("Puesto temporal","Recepción","Mozo","Caja"),
                value("Inicio (hora de Lima)",formato.format(hora)),value("Fin (hora de Lima)",formato.format(hora.plusHours(1))));
    }

    private void cancelaciones(boolean historial) {
        w.opcionesDeVista("Pendientes de cancelación",!historial,
                ()->w.subvista("Cancelaciones",Consulta.CANCELABLES,()->cancelaciones(false)),
                "Historial de cancelaciones",
                ()->w.subvista("Cancelaciones",Consulta.CANCELADOS,()->cancelaciones(true)));
        if(!historial) {
            selectedAnulacion();
        }
    }

    private void selectedAnulacion() {
        button("Autorizar anulación",()->{
            var detalle=id();
            w.dialog("Autorizar antes de iniciar preparación",a->w.call(Operacion.CANCELAR_ITEM,detalle,null));
        });
    }

    private void cuadre() {
        w.dialog("Detalle para cuadre",a->w.control.cuadre(a[0].toString(),a[1].toString()),
                value("Desde (AAAA-MM-DD)",hoy()),value("Hasta (AAAA-MM-DD)",hoy()));
    }

    private void inventario() {
        var admin=w.control.administracion();
        button("Registrar insumo",()->w.dialog("Registrar insumo",
                a->admin.registrarInsumo(a[0].toString(),a[1].toString(),a[2].toString(),a[3].toString()),
                f("Nombre del insumo"),pick("Unidad",Consulta.UNIDADES),value("Existencia inicial","0"),f("Stock mínimo (opcional)")));
        button("Registrar entrada",()->Inventario.entrada(w,id(),w.value("Insumo"),w.value("Unidad"),w.value("Existencia actual")));
        button("Kardex",()->Kardex.abrir(w,id(),w.value("Insumo").toString(),w.value("Unidad").toString()));
        button("Ajustar stock",()->{
            int insumo=((Number)id()).intValue();
            var anterior=(java.math.BigDecimal)w.value("Existencia actual");
            var minimo=(java.math.BigDecimal)w.value("Mínimo");
            w.dialog("Ajustar stock",a->admin.ajustarStock(insumo,a[0].toString(),a[1].toString(),anterior,minimo,a[2].toString()),
                    soloLectura("Insumo",w.value("Insumo")),
                    soloLectura("Unidad",w.value("Unidad")),
                    soloLectura("Existencia actual",anterior),
                    value("Nueva existencia",anterior),value("Stock mínimo",minimo),f("Motivo de la corrección"));
        });
    }

    private LocalDate hoy(){return w.control.administracion().hoy();}
    void periodo(boolean log){
        var desde=value("Desde (AAAA-MM-DD)",hoy());
        var hasta=value("Hasta (AAAA-MM-DD)",hoy());
        w.dialog(log?"Actividad del operador":"Ventas del periodo",a->{
            return log?w.control.administracion().actividad(a[2],a[0].toString(),a[1].toString(),a[3].toString())
                      :w.control.administracion().ventas(a[0].toString(),a[1].toString());
        },log?new Field[]{desde,hasta,pick("Operador",Consulta.OPERADORES_OPCIONES),list("Operación","Todas","ASIGNAR","CONFIRMAR","PREPARAR","MARCAR_LISTO","ENTREGAR",
                    "COBRAR","REGISTRAR_CLIENTE","EDITAR_TELEFONO","REGISTRAR_ESPERA","ESTIMAR_ESPERA","CANCELAR_ESPERA",
                    "RESERVAR","CANCELAR_RESERVA","CERRAR_SIN_CONSUMO","DESCARTAR","SOLICITAR_ANULACION","AUTORIZAR_ANULACION",
                    "ENTRADA_INSUMO","AJUSTAR_INSUMO","CONFIGURAR_PLATILLO","ACTUALIZAR_RECETA","CONFIGURAR_KDS",
                    "ABRIR_PEDIDO","EDITAR_DETALLE","OTORGAR_COBERTURA","REVOCAR_COBERTURA","REGISTRAR_EMPLEADO","CREAR_CUENTA","RESTABLECER_CLAVE","DESACTIVAR_CUENTA")}
            :new Field[]{desde,hasta});
    }
}
