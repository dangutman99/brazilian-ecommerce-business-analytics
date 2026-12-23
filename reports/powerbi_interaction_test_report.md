# Pruebas de interactividad del dashboard en Power BI Desktop

Resultado de ejecutar en Power BI Desktop las 11 pruebas manuales del apartado 8 de [`powerbi_dashboard_report.md`](powerbi_dashboard_report.md). Cada interacción se hizo de verdad en la ventana de Desktop, con clics, movimientos y rueda del ratón del sistema y escritura en los cuadros de búsqueda. Los valores se leyeron en los visuales ya renderizados y se comprobaron en capturas de pantalla.

**No se ha usado ninguna consulta DAX para dar por buena una prueba.**

> **Actualización del 12-12-2026.** El defecto D-1 y las observaciones 1 a 3 del apartado 4 se corrigieron en la revisión de presentación, y se volvió a verificar la parte afectada de las pruebas 3, 7, 8, 9 y 10. Detalles y validaciones en el apartado 6.3 de [`powerbi_dashboard_report.md`](powerbi_dashboard_report.md). Este informe conserva el resultado del 07-12-2026 tal como se obtuvo.

| Dato | Valor |
|---|---|
| Fecha | 07-12-2026, de 15:53 a 16:37 |
| Power BI Desktop | 2.160.1151.0 (Microsoft Store), interfaz en español, pantalla de 1920 × 1080 al 125 % |
| Sesión | La abierta en la revisión final con `open_dashboard.ps1` (PID 20624). Modelo y datos sin cambios desde la última validación completa (03-12-2026) |
| Modo | Vista de informe de Desktop (edición). El filtrado cruzado y los tooltips funcionan igual que en la vista de lectura |
| Estado inicial | Executive Overview; *Analysis Period* = "Trend window (Jan 2017 – Aug 2018)"; *Year-Month*, *Customer State* y *Category* vacíos |
| Capturas | `reports/figures/powerbi/interaction_tests/` (35 archivos PNG) |

## 1. Resumen

| # | Prueba | Resultado |
|---|---|---|
| 1 | Cambio de periodo (vaciar *Analysis Period*) | **PASS** |
| 2 | Pedidos fuera de la ventana de tendencias | **PASS** |
| 3 | Filtro por mes (2017-11) y sincronización | **PASS** |
| 4 | Filtro por estado SP (histórico) | **PASS** |
| 5 | Filtrado cruzado en Geography & Logistics (barra AL) | **PASS** |
| 6 | Filtrado cruzado en Sales & Orders (barra canceled) | **PASS** |
| 7 | Filtro de categoría (health_beauty) | **PASS** |
| 8 | Selección de vendedor en la tabla Top 15 | **PASS** |
| 9 | Tooltips | **PASS**, con un defecto de formato (D-1) |
| 10 | Expansión de la matriz de satisfacción | **PASS** |
| 11 | Independencia de los marts de periodo completo | **PASS** |

- **11 de 11 pruebas superadas.** Ninguna ha quedado NOT VERIFIED.
- **1 defecto de presentación:** el tooltip de las tarjetas KPI muestra los recuentos con punto de millares (D-1).
- **4 observaciones menores**, que no afectan a los resultados de las pruebas.
- **Proyecto intacto:** no se ha modificado ni guardado ningún archivo (apartado 6).

## 2. Cómo se automatizó

Antes de ejecutar nada se comprobó qué se podía automatizar en este equipo con lo ya instalado, sin añadir herramientas:

| Mecanismo | Uso | Resultado |
|---|---|---|
| **UI Automation de Windows** (.NET, `UIAutomationClient`) | Localizar elementos y leer lo que muestran | El lienzo del informe (WebView2) expone su árbol de accesibilidad. Se ven pestañas de página, segmentadores, opciones de los desplegables, cuadros de búsqueda, valores de las tarjetas, filas y celdas de tablas y matrices, barras y puntos de los gráficos con su posición, botones de la cabecera de los visuales y el texto de los tooltips |
| **`SendInput` de `user32`** | Clics, movimiento del cursor, rueda y teclado reales | Funciona. Power BI recibe los eventos como si los hiciera una persona |
| **`Graphics.CopyFromScreen`** (System.Drawing) | Capturas de lo que se ve en pantalla | Funciona. A diferencia del Bridge, muestra tooltips, desplegables abiertos y selecciones |
| Power BI Desktop Bridge | — | No se usó: sus capturas renderizan la página, pero no los tooltips ni los desplegables |

Cada paso sigue la misma secuencia:
1. Pone Desktop en primer plano.
2. Localiza el elemento por su nombre accesible.
3. Mueve el ratón a su centro y hace clic.
4. Espera a que el renderizado sea estable: dos lecturas idénticas de tarjetas y subtítulo, separadas 2,5 s.
5. Lee los valores y captura la pantalla.

Revisé visualmente todas las capturas citadas en este informe.

**Seguros añadidos durante la ejecución** (ver incidencias en el apartado 5):
- No se hace clic si Desktop no está en primer plano, ni si el punto no pertenece a la ventana de Desktop (`WindowFromPoint`).
- Solo se hace clic en el lienzo del informe o en la barra de pestañas. Nunca en la cinta, la barra de título ni los paneles.
- Un clic sobre un elemento no encontrado o sin rectángulo visible detiene el paso.
- Solo se escribe si el foco está en un cuadro de edición de Power BI.

**Scripts**, fuera del proyecto, en el directorio temporal de la sesión de trabajo (no se incluyen en el repositorio):
- módulo: `<directorio temporal de la sesión>\ui\PbiUi.psm1`;
- ejecutor: `<directorio temporal de la sesión>\ui\run.ps1`;
- pasos: `<directorio temporal de la sesión>\ui\s*.ps1`.

**Cómo se leen los valores.** Cada número se toma del nombre accesible que Power BI da a lo que ya ha dibujado. Por ejemplo, la tarjeta GSV se expone como "Product + freight, delivered, R$ 15,419,773.75". Es el mismo texto que oiría un lector de pantalla, y se contrasta con la captura. No es una consulta al modelo.

## 3. Resultados por prueba

### Prueba 1. Cambio de periodo

- **Interacción:** en Executive Overview, clic en el desplegable *Analysis Period* y clic en la opción marcada "Trend window (Jan 2017 – Aug 2018)" para desmarcarla. Después, clic en el desplegable para cerrarlo.
- **Resultado: PASS.** Los gráficos mensuales tienen 20 etiquetas de eje (enero de 2017 – agosto de 2018) antes y después.

| Elemento | Esperado | Obtenido |
|---|---|---|
| Segmentador | Vacío | "Todas" |
| Subtítulo | Purchase date: Sep 2016 – Oct 2018 | Purchase date: Sep 2016 – Oct 2018 |
| Gross Sales Value | R$ 15,419,773.75 | R$ 15,419,773.75 |
| Delivered Orders | 96,478 | 96,478 |
| Average Order Value | R$ 159.83 | R$ 159.83 |
| Gráficos mensuales | Solo enero de 2017 – agosto de 2018 | Eje de "Monthly Gross Sales Value" y de "Monthly On-Time Delivery Rate": de 2017-01 a 2018-08 |
| Panel Jan–Aug 2018 vs Jan–Aug 2017 | Sin cambios (143.36 %) | 143.36 % (GSV), 135.07 % (pedidos), 139.94 % (entregados); R$ 3,472,898.25 → R$ 8,451,584.77 |

Evidencias:
- [estado inicial](figures/powerbi/interaction_tests/t01_a_baseline_executive.png)
- [desplegable abierto](figures/powerbi/interaction_tests/t01_b_dropdown_open.png)
- [opción desmarcada](figures/powerbi/interaction_tests/t01_c_trend_window_unchecked.png)
- [resultado](figures/powerbi/interaction_tests/t01_d_period_cleared_executive.png)

### Prueba 2. Pedidos fuera de la ventana de tendencias

- **Interacción:** en el mismo segmentador, clic en "Outside trend window"; cierre del desplegable. Después, se volvió a seleccionar "Trend window".
- **Resultado: PASS.** El subtítulo sigue diciendo "Sep 2016 – Oct 2018" porque los meses fuera de la ventana están en esos dos extremos.

| Elemento | Esperado | Obtenido |
|---|---|---|
| Delivered Orders | 267 | 267 (GSV R$ 46,653.74, AOV R$ 174.73) |
| Gráficos mensuales | Vacíos | Vacíos: 0 barras en "Monthly Gross Sales Value" y 0 puntos en "Monthly On-Time Delivery Rate" |
| Vuelta a "Trend window" | KPI del periodo por defecto | Delivered Orders 96,211 |

Evidencias:
- [fuera de la ventana](figures/powerbi/interaction_tests/t02_outside_trend_window_executive.png)
- [ventana restaurada](figures/powerbi/interaction_tests/t02_b_trend_window_restored.png)

### Prueba 3. Filtro por mes y sincronización

- **Interacción:**
  1. Clic en el desplegable *Year-Month*.
  2. Dos pasos de rueda para desplazar la lista.
  3. Clic en 2017-11 y cierre del desplegable.
  4. Clic en la pestaña Sales & Orders.
  5. Clics en las pestañas Customer Analytics y Payments & Customer Satisfaction.
  6. Borrado con el botón "Borrar selecciones" de la cabecera del segmentador.
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| Total Orders (Sales & Orders) | 7,544 | 7,544 ("All statuses") |
| Sincronización | 2017-11 en todas las páginas | 2017-11 en *Year-Month* en las páginas 1, 2, 3 y 6 |
| Gráficos mensuales | Un solo mes | "Monthly Orders and GSV Growth" y "Monthly Average Order Value": solo 2017-11 |
| Borrado | Segmentador vacío | "Todas" |

Evidencias:
- [lista de meses](figures/powerbi/interaction_tests/t03_a_year_month_dropdown.png)
- [2017-11 seleccionado](figures/powerbi/interaction_tests/t03_b_2017-11_selected.png)
- [Sales & Orders](figures/powerbi/interaction_tests/t03_c_sales_orders_2017-11.png)
- [sincronización en Customer Analytics](figures/powerbi/interaction_tests/t03_d_customer_analytics_sync.png)

### Prueba 4. Filtro por estado SP (histórico)

- **Interacción:** con *Analysis Period* vacío:
  1. Clic en el desplegable *Customer State*.
  2. Clic en su cuadro de búsqueda y escritura de "SP" (la lista se reduce a SP).
  3. Clic en SP y cierre del desplegable.
  4. Lectura en la página 6.
  5. Clic en la pestaña de la página 5 y lectura.
  6. Borrado con "Borrar selecciones".
- **Resultado: PASS.** Además, las tablas "Top Routes by Volume (Full period)" y "Population Sensitivity (Full period…)" siguen mostrando las cifras de todo el periodo.

| Elemento | Esperado | Obtenido |
|---|---|---|
| Payment Value (página 6) | R$ 5,998,226.96 | R$ 5,998,226.96 |
| Reviews (página 6) | 41,472 | 41,472 |
| Deliveries (G′) (página 5) | 40,427 | 40,427 |
| Sincronización | SP en todas las páginas | SP en las páginas 5 y 6 |

Evidencias:
- [búsqueda](figures/powerbi/interaction_tests/t04_b_search_sp.png)
- [página 6](figures/powerbi/interaction_tests/t04_c_payments_sp.png)
- [página 5](figures/powerbi/interaction_tests/t04_d_geography_sp.png)

### Prueba 5. Filtrado cruzado en Geography & Logistics

- **Interacción:** con *Analysis Period* vacío:
  1. Clic en la barra AL de "Delay Rate by Customer State" (21.4 %).
  2. Lectura de los visuales y comparación con su estado anterior.
  3. Segundo clic en la barra para deshacer la selección.
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| KPI de la página | Filtrados a AL | Delay Rate 6.78 % → **21.41 %**; On-Time 93.22 % → 78.59 %; Deliveries (G′) 96,386 → 397 |
| Línea mensual | Filtrada a AL | Cambia: la escala pasa a 50 % y cambian los valores mensuales |
| "Top Routes by Volume (Full period)" | No cambia | Texto de todas las filas idéntico antes y después |
| "Population Sensitivity (Full period…)" | No cambia | Texto de las 4 filas idéntico antes y después |
| Deshacer | Vuelta al estado anterior | Delay Rate 6.78 %, Deliveries (G′) 96,386 |

Evidencias:
- [antes](figures/powerbi/interaction_tests/t05_a_geography_before.png)
- [AL seleccionado](figures/powerbi/interaction_tests/t05_b_geography_AL_selected.png)
- [deseleccionado](figures/powerbi/interaction_tests/t05_c_geography_AL_deselected.png)

### Prueba 6. Filtrado cruzado en Sales & Orders

- **Interacción:** con *Analysis Period* vacío:
  1. Clic en la barra canceled de "Orders by Status".
  2. Paso del ratón por la columna 2017-11 de "Monthly Orders and GSV Growth" para ver su tooltip.
  3. Segundo clic en la barra para deshacer la selección.
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| Total Orders | Pedidos cancelados | 99,441 → **625** |
| Ingresos y AOV | En blanco | Product Revenue, Freight Revenue, Product AOV, Items Sold y Delivered Share: "--" |
| Gráfico mensual | Resalta la parte cancelada | Pasa a modo resaltado: todas las columnas se atenúan. El tooltip de 2017-11 muestra "Orders (all statuses) 7,544 · **Resaltado 37**", que coincide con los 37 cancelados de noviembre de 2017 de la prueba 3 |

Sobre el gráfico mensual: la parte cancelada (unos 30 pedidos al mes en una escala de 8,000) mide menos de un píxel, así que no se distingue a simple vista. Por eso el resaltado se verificó con el tooltip.

Evidencias:
- [canceled seleccionado](figures/powerbi/interaction_tests/t06_sales_orders_canceled_selected.png)
- [tooltip con la parte resaltada](figures/powerbi/interaction_tests/t06_b_monthly_tooltip_highlight.png)

### Prueba 7. Filtro de categoría

- **Interacción:** con *Analysis Period* vacío:
  1. En la página 4, clic en el desplegable *Category*.
  2. Clic en su cuadro de búsqueda y escritura de "health".
  3. Clic en health_beauty y cierre del desplegable.
  4. Visita de las páginas 1, 2, 5 y 6.
  5. Borrado con "Borrar selecciones".
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| Product Revenue | R$ 1,233,131.72 | R$ 13,221,498.11 → **R$ 1,233,131.72** |
| Items Sold / Sellers with Sales | Cambian | 110,197 → 9,465 / 2,970 → 479 |
| Pareto | Solo health_beauty, 9.33 % | Una sola barra, health_beauty; punto "Cumulative share of all categories 9.33%" |
| "Seller Revenue Concentration (Full period)" | No cambia | Contenido accesible idéntico; curva igual en la captura |
| KPI de las páginas 1, 2, 5 y 6 | No cambian | Texto de todas las tarjetas idéntico al de referencia, tomado justo antes con el mismo estado de segmentadores. Esas páginas no tienen segmentador *Category* |

Evidencias:
- [antes](figures/powerbi/interaction_tests/t07_a_product_seller_before.png)
- [búsqueda](figures/powerbi/interaction_tests/t07_b_category_search.png)
- [health_beauty](figures/powerbi/interaction_tests/t07_c_product_seller_health_beauty.png)
- [página 6 sin cambios](figures/powerbi/interaction_tests/t07_d_payments_unaffected.png)

### Prueba 8. Selección de vendedor

- **Interacción:**
  1. En la página 4, con *Category* vacío, rueda del ratón sobre la tabla "Top 15 Sellers by Delay Rate" para volver a la primera fila (estaba desplazada).
  2. Clic en la celda del vendedor de la primera fila (54965bbe…, PR, 30.56 %).
  3. Segundo clic para deshacer la selección.
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| Dispersión | Filtrada al vendedor | 411 puntos → **1 punto** (30.56 %, nota 3.18) |
| KPI de la página | Filtrados al vendedor | Product Revenue R$ 10,351.70; Items Sold 81; Sellers with Sales 1 |
| "Revenue rank (all-time)" | Sigue en 274 | 274 |
| Deshacer | Vuelta al estado anterior | 411 puntos; Sellers with Sales 2,970 |

Evidencias:
- [antes](figures/powerbi/interaction_tests/t08_a_product_seller_before.png)
- [fila seleccionada](figures/powerbi/interaction_tests/t08_b_seller_row_selected.png)
- [deseleccionada](figures/powerbi/interaction_tests/t08_c_seller_row_deselected.png)

### Prueba 9. Tooltips

- **Interacción:** movimiento real del cursor sobre cada elemento y espera de 3 s. Con *Analysis Period* vacío.
- **Resultado: PASS.** Los tres tooltips aparecen y muestran numerador y denominador. El de la tarjeta, que el informe del dashboard señalaba como no comprobado, sí funciona, pero tiene un defecto de formato (D-1).

| Elemento | Esperado | Obtenido |
|---|---|---|
| Tarjeta On-Time Delivery Rate (página 1) | On-Time Deliveries (G′) y Deliveries (G′) | On-Time Delivery Rate 93.22 % · On-Time Deliveries (G′) **89.853** · Deliveries (G′) **96.386** (ver D-1) |
| Barra MA de "Delay Rate by Customer State" (página 5) | Deliveries (G′), Late Deliveries (G′) y mediana de días | Delay rate 17.43 % · Deliveries (G′) 717 · Late Deliveries (G′) 125 · Median Delivery Time (E) 19.0 |
| Barra boleto de "Payment Methods" (página 6) | Payment Records, Payment Value y Orders with Payments | Share of payment value 17.92 % · Payment Records 19,784 · Payment Value R$ 2,869,361.27 · Orders with Payments 19,784 |

Evidencias:
- [tarjeta](figures/powerbi/interaction_tests/t09_a_tooltip_ontime_card.png)
- [barra de estado](figures/powerbi/interaction_tests/t09_b_tooltip_state_bar.png)
- [barra de pago](figures/powerbi/interaction_tests/t09_c_tooltip_payment_bar.png)

### Prueba 10. Expansión de la matriz de satisfacción

- **Interacción:**
  1. Con *Analysis Period* vacío, paso del ratón por la matriz "Satisfaction by Delivery Outcome and Review Timing" para que aparezca su cabecera.
  2. Clic en el botón "Expandir todo un nivel en la jerarquía".
  3. Al terminar todas las pruebas, clic en "Resumir" para contraerla.
- **Resultado: PASS.**

| Elemento | Esperado | Obtenido |
|---|---|---|
| Nivel nuevo | `promise_status_at_answer` | Aparecen las filas expired_at_answer y within_promise_at_answer bajo cada resultado de entrega |
| late → answered_before_delivery → expired_at_answer | Nota media 1.63 y 4,430 valoraciones | **1.63 y 4,430** |
| Contraer | Vuelta al primer nivel | 0 filas de segundo nivel |

Evidencia: [matriz expandida](figures/powerbi/interaction_tests/t10_a_matrix_expanded.png).

### Prueba 11. Independencia de los marts de periodo completo

- **Interacción:** en Customer Analytics, tres cambios seguidos. Tras cada uno se comparó el contenido accesible de "Retention Curve (Full period)" y "Cohort Retention Matrix (Full period)" con el estado inicial. Esa comparación cubre los puntos y las etiquetas de la curva, y las 8,445 posiciones de texto de las celdas de la matriz.
  1. *Analysis Period* vacío → "Trend window".
  2. *Customer State* → búsqueda y selección de SP.
  3. Borrado de *Customer State* y clic en la barra SP de "Customers by State".
- **Resultado: PASS.**

| Cambio | Curva | Matriz | KPI de la página (control) |
|---|---|---|---|
| Analysis Period = Trend window | Sin cambios | Sin cambios | Cambian: Unique Customers 93,358 → 93,104 |
| Customer State = SP | Sin cambios | Sin cambios | Cambian: Unique Customers → 39,065; Repeat Customer Rate → 3.10 % |
| Clic en la barra SP de "Customers by State" | Sin cambios | Sin cambios | Se filtran a SP (39,065) |

En la captura de la barra seleccionada, la curva y la matriz se ven sin atenuar y con los mismos valores. Los KPI "Historical…" (3.00 %, 29.60 %) tampoco cambian, como indica su etiqueta.

Evidencias:
- [inicial](figures/powerbi/interaction_tests/t11_a_customer_analytics_base.png)
- [Trend window](figures/powerbi/interaction_tests/t11_b_period_trend_window.png)
- [SP](figures/powerbi/interaction_tests/t11_c_state_sp.png)
- [barra seleccionada](figures/powerbi/interaction_tests/t11_d_state_bar_clicked.png)

## 4. Errores encontrados

### Defecto

**D-1. Separador de millares en el tooltip de las tarjetas KPI.**
- **Qué pasa:** el tooltip de la tarjeta On-Time Delivery Rate muestra "89.853" y "96.386", con punto de millares (español). El resto del informe usa coma: las propias tarjetas ("96,478") y los tooltips de los gráficos ("19,784", "7,544").
- **Causa:** las medidas tienen el mismo formato `#,0` que Total Orders, que en el tooltip del gráfico de columnas sale con coma. Por tanto, es el visual de tarjeta el que formatea su tooltip con la configuración regional de la interfaz de Desktop (es-ES), y no con la del informe (`settings.locale = en-US`). Es la misma limitación que el texto "Todas" de los segmentadores.
- **Riesgo:** "89.853" puede leerse como 89,853 con decimales.
- **No se ha corregido**, porque esta tarea prohíbe cambiar el diseño. Opciones si quieres resolverlo:
  - usar Desktop en inglés (EE. UU.), sin cambiar nada del proyecto;
  - quitar esos campos del tooltip de las tarjetas;
  - sustituirlos por una medida de texto ya formateada.

### Observaciones menores

1. **Subtítulo con un solo mes.** Con un único mes seleccionado, el subtítulo dice "Purchase date: Nov 2017 – Nov 2017" (prueba 3). Es correcto, pero redundante.
2. **Pareto con un vendedor seleccionado.** Al seleccionar un vendedor (prueba 8), el Pareto muestra su única categoría (bed_bath_table) con "Cumulative share of all categories 100.00%". Es lo que dicta la definición aprobada: la cuota se calcula sobre todas las categorías del contexto filtrado. Pero, con un vendedor seleccionado, la etiqueta "of all categories" puede interpretarse como el total del negocio.
3. **Subfilas sin etiqueta en la matriz expandida.** Al expandir la matriz de satisfacción (prueba 10), los resultados sin estado de promesa (canceled, not_shipped, unavailable…) muestran una subfila sin etiqueta: es el valor vacío de `promise_status_at_answer`. Las cifras son correctas.
4. **Textos de Desktop en español.** Los textos que pone el propio Desktop siguen su idioma: "Todas" en los segmentadores y "Resaltado" en los tooltips de los visuales resaltados (prueba 6).

## 5. Incidencias de la automatización

Ninguna tuvo efecto sobre el informe ni sobre los archivos; lo confirma la comparación de hashes del apartado 6. Cada una dio lugar a un seguro nuevo (apartado 2).

| # | Incidencia | Efecto | Corrección |
|---|---|---|---|
| A-1 | La primera vez, Desktop no llegó a primer plano y dos clics cayeron en una ventana del navegador que estaba encima, sobre una zona vacía de la página | Ninguno: no había nada en esos puntos | Activación robusta de la ventana y comprobación de que cada punto pertenece a Desktop antes de hacer clic |
| A-2 | El borrado de *Year-Month* usó un botón "Borrar selecciones" de la barra flotante del visual, que había desaparecido al hacer clic. El clic seleccionó la tarjeta Avg Review Score en modo edición | Solo quedó seleccionada la tarjeta (marco de edición). No filtra ni cambia nada | Se usa solo el botón situado dentro del rectángulo del segmentador |
| A-3 | En la prueba 7, el cuadro de búsqueda de *Category* aún no se había renderizado. El script hizo dos clics en la coordenada (0,0) de la ventana y escribió "health" sin un campo de texto enfocado | Ninguno visible: sin diálogos, texto ni cambios. Los archivos del proyecto quedaron intactos (comprobado en ese momento con hashes) | Los clics fuera del lienzo y de la barra de pestañas se bloquean; un clic sin elemento detiene el paso; solo se escribe con el foco en un cuadro de edición; las búsquedas esperan hasta 10 s |

## 6. Protección del proyecto

- **Huella previa:** antes de la primera interacción se guardó el SHA-256 de los 15,615 archivos del proyecto.
- **Comprobación final:** al terminar se volvieron a calcular y se compararon (excluyendo solo las capturas nuevas y este informe). Resultado:
  - **15,615 de 15,615 archivos idénticos**, sin archivos nuevos ni eliminados;
  - ninguna carpeta `.pbi` de caché;
  - el marcador de `ExportsFolder` sigue en `expressions.tmdl`.
- **Restricciones respetadas:**
  - no se han modificado medidas, relaciones, definiciones de KPI, exportaciones, datos ni el diseño de las páginas;
  - no se ha regenerado el PBIP, no se ha ejecutado `git init` ni se ha generado el PBIX;
  - **no se ha guardado nada desde Desktop**: la barra de título sigue indicando "Guardado por última vez: Hoy a las 14:20", la hora de la revisión final;
  - no hubo que cerrar ni reiniciar Desktop.
- **Estado de la sesión al terminar:** se restauró el estado por defecto, todo con clics:
  - *Analysis Period* = Trend window;
  - *Year-Month*, *Customer State* y *Category* vacíos;
  - sin selecciones de filtrado cruzado;
  - la matriz contraída;
  - Executive Overview activa.

  Los KPI volvieron a los valores de referencia: GSV R$ 15,373,120.01, 96,211 pedidos entregados y AOV R$ 159.79. Captura: [estado final](figures/powerbi/interaction_tests/t00_final_state_restored.png).

## 7. Lo que no se pudo automatizar o verificar del todo

Todas las pruebas se pudieron hacer en la interfaz. Hay tres detalles que no se verificaron por la vía directa:

| Detalle | Cómo se resolvió |
|---|---|
| Resaltado de la parte cancelada en el gráfico mensual (prueba 6): menos de un píxel, no se distingue en la captura | Se verificó en la interfaz con el tooltip de la columna ("Resaltado 37") |
| Puntos de los gráficos de líneas: UI Automation solo expone el primer punto de cada serie | El cambio de la línea mensual (prueba 5) y la curva de retención (prueba 11) se comprobaron en las capturas, además de ese punto y de las etiquetas |
| Tooltips de las demás tarjetas KPI | Solo se probó la tarjeta que pide la prueba 9 (On-Time Delivery Rate). Es de esperar que las demás tarjetas formateen su tooltip igual, pero no se comprobaron una a una |

## 8. Limitaciones de la automatización

- **Depende de la interfaz instalada.** Los elementos se buscan por su nombre accesible, que sigue el idioma de Desktop: "Borrar selecciones", "Expandir todo un nivel en la jerarquía", "Buscar", "Página N de 6". Con Desktop en inglés habría que adaptar esos nombres.
- **Depende de la pantalla.** Las coordenadas salen de UI Automation en píxeles físicos (125 % de escala, 1920 × 1080, ventana maximizada). La zona de clic permitida está ajustada a esa disposición.
- **Ocupa el equipo.** Desktop debe estar en primer plano y la automatización mueve el ratón real. Si alguien usa el equipo a la vez, el paso falla o se cancela.
- **Esperas por estabilidad.** No hay un evento de "renderizado terminado"; se espera a que dos lecturas seguidas coincidan. Con poca memoria libre (unos 600 MB durante la prueba), una página lenta podría superar el tiempo máximo. No ocurrió.
- **No es una batería repetible lista para usar.** Los pasos se escribieron y ajustaron durante la ejecución. Convertirlos en un script único requeriría consolidar los seguros y las esperas, y probarlo de nuevo.
- **Modo edición.** Desktop se usó en la vista de informe, donde un clic en un visual también lo selecciona para editarlo (marco y paneles de formato). No cambia los filtros ni se guarda si no se guarda el archivo.
