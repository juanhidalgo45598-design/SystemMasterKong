# Master Kong Final

## Instalar o actualizar y abrir con F6

| Tu punto de partida | Archivo que debes ejecutar en MySQL Workbench |
|---|---|
| Instalación nueva o solo existe `db_masterk_v3` | **`sql/01_Base.sql`**. Crea la base de exposición `db_masterk_exposicion` con 180 clientes, 19 mesas y los datos de muestra. |
| Ya usas `db_masterk_exposicion` con coberturas de puestos | Haz una copia de seguridad y cierra todos los puestos. Ejecuta **`sql/02_Actualizar_validaciones.sql`** con la cuenta de instalación de MySQL. Después abre este proyecto en NetBeans. |

Ejecuta el archivo completo con la opción de detenerse al primer error. **`MASTERK_VALIDACIONES_1`** confirma las nuevas reglas en MySQL. La actualización solo reemplaza procedimientos y reestablece sus permisos. Conserva clientes, teléfonos históricos, pedidos, pagos, folios y saldos. Se puede volver a ejecutar con los puestos cerrados. Si tu base existente carece de `MASTERK_COBERTURAS_1`, aplica primero la migración a coberturas de tu edición anterior sobre una copia.

En NetBeans, abre la carpeta **MasterK** que contiene `pom.xml`, elige **JDK 21** y pulsa **F6 una vez**. La clase principal es `app.Main`. Usa `jdbc:mysql://localhost:3306/db_masterk_exposicion` con el puerto local que corresponda. Las cuentas MySQL y Master Kong siguen siendo distintas. Si ya tenías usuarios, puedes entrar con tus claves actuales.

## Verificar la actualización en Workbench

Usa el esquema `db_masterk_exposicion`. Ejecuta este bloque con la cuenta de instalación. Debes ver `MASTERK_COBERTURAS_1`, `MASTERK_VALIDACIONES_1` y 11 parejas habilitadas en la configuración inicial.

```sql
USE db_masterk_exposicion;
SELECT codigo, instalada FROM mk_version
WHERE codigo IN ('MASTERK_COBERTURAS_1','MASTERK_VALIDACIONES_1');
SELECT LEAST(a.numero_mesa,b.numero_mesa) AS mesa_1,
       GREATEST(a.numero_mesa,b.numero_mesa) AS mesa_2
FROM v_mesas_compatibles p
JOIN mesa a ON a.id_mesa=p.mesa_menor
JOIN mesa b ON b.id_mesa=p.mesa_mayor
ORDER BY mesa_1,mesa_2;
```

Recepción acepta un móvil opcional de nueve dígitos que empieza con 9. Caja acepta hasta S/ 1 500,00 de efectivo recibido. En Mozo, cada pedido inicial o adicional admite hasta 10 unidades por platillo, incluso si se divide en varias líneas. Si un borrador anterior sobrepasa el límite, reduce cantidades o retira líneas antes de confirmarlo.

## Asignar y revocar un puesto temporal

1. Como administrador, entra a **Operadores → Asignar puesto temporal**. Selecciona una cuenta de Recepción, Mozo o Caja, uno de los otros dos puestos y el comienzo y fin en **hora de Lima**, por ejemplo `26/11/2026 14:00:00` y `26/11/2026 16:00:00`. El fin debe quedar en el futuro al registrar la cobertura. Se rechazan intervalos superpuestos de la misma cuenta para el mismo destino.
2. En **Coberturas de puestos** revisa **Programada**, **Vigente**, **Vencida** o **Revocada**. Allí puedes revocar una cobertura programada o vigente. El registro mantiene fechas y cuentas administradoras.
3. El operador entra con su cuenta habitual. Con dos o más puestos disponibles, elige el que quiere usar en esa ventana. **Abrir otro puesto** abre otra sesión en la que puede usar esa misma cuenta y elegir otro puesto. Con un solo puesto, el acceso es directo.
4. Cada ventana aplica solo su rol activo. MySQL usa su reloj UTC para validar a la cuenta y el intervalo `[inicio, fin)`. Si una cobertura termina o se revoca, la ventana temporal muestra el motivo y vuelve al inicio al comprobar la sesión. Las otras ventanas siguen operativas. Cocina y Administración mantienen su acceso habitual.

En **Operadores → Actividad** las operaciones guardadas identifican cuenta, puesto activo y fecha, incluidos los cambios en borradores. Los registros históricos se conservan.

## Guía de demostración

1. Entra con **`expo.recepcion`**. Pulsa **Abrir otro puesto** para entrar con **`expo.mozo3`**, **`expo.cocina`** y **`expo.caja`**. Si quieres mostrar los informes, abre también tu administrador. Cambia con **Alt + Tab**. Cada ventana identifica su puesto.
2. En Recepción abre **Lista de espera**, selecciona el grupo de **10** y pulsa **Asignar mesas y mozo**. Elige **10 + 12** en el sector Oeste y a **`expo.mozo3`**. La mesa 10 admite hasta 7 comensales y la 12 hasta 5. Ambas quedan ocupadas con la misma atención. Para mostrar el rechazo, elige la **10** y comprueba que la **13** queda deshabilitada como segunda mesa.
3. En **Mozo → Mis mesas**, abre el pedido de la atención **10 y 12**. Usa **Agregar plato**, busca **Arroz blanco**, agrega una línea y confirma. Vuelve a la misma atención y confirma un adicional de **Chaufa con verduras**.
4. En Cocina, toma las dos comandas de **10 y 12** y marca los ítems **En preparación** y luego **Listo**. En **Mozo → Mis mesas**, selecciona la atención y pulsa **Entregar varios**. Marca las líneas que ya serviste.
5. En Caja, selecciona **10 y 12** y muestra **TOTAL A PAGAR**. Registra un solo cobro. Vuelve a Recepción para ver las dos mesas **Disponibles** o muestra **Administración → Ventas → Ventas de hoy**.

Si el grupo de 10 ya fue atendido, usa **Lista de espera → Registrar grupo**, elige otro cliente activo del padrón e indica **10** comensales y los minutos comunicados. También puedes repetir con **11 + 13** si están libres. Para comprobar varias opciones simultáneas con 9 comensales, selecciona **04**. Aparecerán **03** y **06** como segundas opciones si están disponibles. Pulsa una mesa marcada para quitarla. **Desmarcar mesas** conserva los datos del grupo. El filtro muestra mesas individuales y candidatas a pareja. La actualización automática corre cada cuatro segundos cuando la pantalla está disponible.

**Cerrar sesión** reutiliza esa ventana. La **X** cierra únicamente esa ventana. Los diálogos son propios del puesto. Si cambias la conexión compartida, deja abierta una sola ventana.

## Preparar las cuentas en una instalación nueva

1. **MySQL Workbench.** Conéctate con la cuenta MySQL de instalación y ejecuta completo **`sql/01_Base.sql`**, con la opción de detener la ejecución al primer error. Crea `db_masterk_exposicion` con el padrón, las recetas y el restaurante de muestra. La carga conserva 4 ventas, 3 atenciones abiertas y 6 perfiles operativos. Al final debe aparecer `MASTERK_COBERTURAS_1`.
2. **NetBeans.** Abre la carpeta **`MasterK`** que contiene `pom.xml`, selecciona **JDK 21** y pulsa **F6**. Si solicita una clase principal, elige `app.Main`. En **Conexión MySQL**, indica `jdbc:mysql://localhost:3306/db_masterk_exposicion`. Ajusta el puerto si tu MySQL usa otro.
3. **Primer administrador.** Configura temporalmente la conexión con la cuenta MySQL de instalación. Pulsa **Configurar primer administrador**. Escribe el usuario y la contraseña temporal de Master Kong que tú elijas, junto con tu nombre y código de empleado.
4. **Conexión diaria.** En Workbench crea una cuenta técnica para la aplicación. El instalador ya dejó el rol de MySQL con los permisos necesarios en el esquema de presentación. Este ejemplo genera una contraseña aleatoria para un puesto local. Guarda el resultado para ingresarlo en el cuadro de conexión.

   ```sql
   CREATE USER 'masterk_expo_app'@'localhost' IDENTIFIED BY RANDOM PASSWORD;
   GRANT 'masterk_exposicion_conexion' TO 'masterk_expo_app'@'localhost';
   SET DEFAULT ROLE 'masterk_exposicion_conexion' TO 'masterk_expo_app'@'localhost';
   ```

   Vuelve a **Conexión MySQL** y usa esa cuenta técnica. Inicia sesión con el **usuario de Master Kong** que elegiste en el paso 3 y cambia su contraseña temporal.
5. **Habilita los seis puestos antes de presentar.** Como administrador, abre **Operadores**, selecciona cada usuario de la tabla siguiente y pulsa **Restablecer clave**. Define una temporal individual. En cada puesto, entra con esa temporal, define una contraseña personal y comprueba que aparezca el menú correspondiente. Los TXT de `operadores_exposicion/` contienen solo los datos del operador.

| Puesto | Usuario de Master Kong |
|---|---|
| Recepción | `expo.recepcion` |
| Chef | `expo.cocina` |
| Mozos | `expo.mozo1`, `expo.mozo2`, `expo.mozo3` |
| Caja | `expo.caja` |

## Inventario, arquitectura y pruebas

**Ajustar stock** muestra insumo, unidad y existencia actual. Precarga el saldo y el mínimo para que puedas editar cualquiera. **Registrar insumo** permite elegir una unidad del catálogo, que también incluye las unidades usadas en la instalación. **Nuevo plato** usa las categorías existentes y permite guardar la receta en la misma operación. Si lo guardas sin ingredientes, la carta indica **Sin receta** y MySQL impide confirmar su pedido.

El croquis final define 19 mesas. Los identificadores 01–16 se conservan y se agregan 17–19. El archivo [Plano, alcance y modelo](documentacion/Modelo_Final.md) detalla las capacidades, posiciones y parejas iniciales. Las reservas siguen siendo de una sola mesa y Recepción puede recibirlas desde **Reservas**.

Caja continúa la última serie usada de cada tipo y toma el siguiente número dentro de esa serie. Si aún no hay comprobantes del tipo, usa B001 o F001. La instalación de muestra tiene boletas BX32, por lo que el primer folio nuevo es BX32-5. MySQL asigna el definitivo al confirmar. La vista previa puede variar si otra caja confirma antes. **Cancelaciones** reúne los platos cancelables y su historial. **Fecha y hora de la comanda** muestra el momento en que MySQL generó la comanda al confirmar.

Se mantienen Java 21, Swing, Maven, la ejecución F6 y la separación MVC. `app.Main` arranca Swing. `vista` delega en `controller`, que coordina `service`, `repository` y `db`. El contrato Strategy de pagos sigue en `interfaz.IMetodoPago`. Las pruebas y cifras de las ediciones anteriores quedan en [Evidencia de presentación](Evidencia_Presentacion.md).

## Cambios del gerente

- **Inventario** suma ingresos en la unidad base. **Ajustar stock** pide el motivo, incluida una corrección de mínimo. **Kardex** registra la apertura al instalar o migrar y abre una consulta por fechas con cada movimiento, operador y saldo. **Saldo de apertura** fija el punto de partida y se excluye de los ingresos de mercadería. Un pedido confirmado descuenta la receta. El cobro registra la venta.
- **Cancelaciones** presenta solicitudes de mozos y su historial. El administrador autoriza antes de que empiece la preparación. Cocina tiene **Anulaciones de hoy**. Los umbrales iniciales del KDS son 8 y 12 minutos y se cambian desde **Administración → Carta y recetas → Tiempos de cocina**.
- **Operadores → Actividad** filtra por operador, período y tipo. **Ventas** ofrece Hoy, día y período. **Cuadre por fecha** muestra hasta 500 cobros del período elegido. Acota las fechas para consultar más detalle.
- Los comensales se agrupan por fecha de cierre de la atención. Las ventas y los platos vendidos se agrupan por fecha del cobro. La razón social y la dirección se consultan en el historial de facturas por el RUC exacto.

La [matriz](Matriz_trazabilidad.xlsx), los [diagramas](documentacion/Modelo_Final.md) y la [evidencia de mesas y coberturas](Evidencia_Coberturas.md) acompañan esta entrega.
