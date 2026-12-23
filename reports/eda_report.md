# Informe de Exploratory Data Analysis (Fase 4)

**Proyecto:** Brazilian E-Commerce Business Performance & Customer Analytics
**Notebook:** [`notebooks/04_exploratory_data_analysis.ipynb`](../notebooks/04_exploratory_data_analysis.ipynb)
**Funciones:** [`src/eda.py`](../src/eda.py) (nuevo), [`src/data_cleaning.py`](../src/data_cleaning.py), [`src/data_loading.py`](../src/data_loading.py)
**Datos:** los 9 datasets limpios de `data/processed/` (Fase 3), sin modificar

> **Revisión tras la auditoría técnica.** Esta versión incorpora las correcciones de la auditoría de la Fase 4:
> - poblaciones logísticas explícitas (la puntualidad pasa a medirse sobre G′);
> - recompra medida en días naturales;
> - contexto del crecimiento de 2017 y de la tendencia de 2018;
> - unidades de análisis geográfico;
> - advertencias en el análisis de satisfacción.
>
> Los KPI comerciales, las uniones y la correlación de Spearman no cambian.

---

## 1. Enfoque

El EDA responde a preguntas de negocio concretas sobre rendimiento comercial, clientes, productos, geografía, pagos, logística y satisfacción. Cada análisis sigue la misma secuencia: **pregunta → metodología → análisis → resultados → interpretación**.

**Decisiones heredadas de las fases anteriores:**

| Ámbito | Criterio aplicado |
|---|---|
| Métricas comerciales (D2) | Product Revenue = `SUM(price)`, Freight Revenue = `SUM(freight_value)`, Gross Sales Value = `SUM(price + freight_value)`, solo pedidos `delivered`. `payment_value` no se usa como ventas |
| Periodo (D1) | Tendencias entre enero de 2017 y agosto de 2018. Los meses incompletos se identifican expresamente |
| Granularidad | Artículos, pagos y valoraciones se agregan por pedido antes de unirlos, con `validate` en cada unión |
| Clientes | La persona es `customer_unique_id`. La recompra es un segundo pedido **entregado** de la misma persona |
| Logística (D4, D6-D8) | Puntualidad sobre G′ y duraciones sobre E (sección 2) |
| Valoraciones | Una por pedido (`is_latest_review`), separando las respondidas antes y después de la entrega |

**Tablas analíticas temporales** (no se guardan en disco):

- `order_table`: una fila por pedido.
- `item_table`: una fila por artículo.

Antes de analizar se comprobó su granularidad y que el Gross Sales Value coincide por tres caminos independientes.

---

## 2. Poblaciones del análisis logístico

Definidas en `src/eda.py` (`build_logistics_populations`). Cada métrica excluye solo las inconsistencias que pueden afectarla (D6-D8). La puntualidad se calcula con días naturales (D4).

| Población | Definición | Tardías / entregas | Tasa | Uso |
|---|---|---:|---:|---|
| **A** | Pedidos `delivered` con fecha de entrega | 6.534 / 96.470 | 6,77 % | Referencia, sin excluir inconsistencias |
| **G′** | A sin los 84 pedidos cuya inconsistencia afecta a la fecha de entrega (entrega anterior al envío, a la aprobación o a la compra) | 6.533 / 96.386 | **6,78 %** | **Principal para la puntualidad** |
| **G** | A sin ninguna inconsistencia temporal (leve o grave) ni de estado: excluye 1.388 pedidos | 6.509 / 95.082 | 6,85 % | Sensibilidad |
| **E** | G sin las entregas de más de 60 días (`is_logistically_valid`): excluye 1.684 pedidos | 6.217 / 94.786 | 6,56 % | **Principal para las duraciones** |

**Por qué difieren:**

- **G′ frente a A:** son casi idénticas, porque las 84 inconsistencias que afectan a la fecha de entrega no alteran la medida.
- **G frente a G′ (+0,07 pp):** G excluye además 1.304 pedidos con inconsistencias en la aprobación o en la entrega al transportista. Esas fechas no intervienen en la puntualidad y casi todos esos pedidos se entregaron a tiempo.
- **E frente a G (−0,29 pp):** E elimina 292 entregas tardías reales de más de 60 días. Por eso subestima la puntualidad, pero es la base adecuada para las duraciones, porque esas entregas desplazan la media (12,32 días en E frente a 12,56 en G).
- **Lo común a las cuatro:** la mediana (10 días) y el p95 (29 días) del plazo de entrega coinciden.

---

## 3. Principales resultados

### Rendimiento comercial

| KPI (pedidos `delivered`) | Periodo completo | Periodo de tendencias |
|---|---:|---:|
| Pedidos entregados | 96.478 | 96.211 |
| Product Revenue | 13.221.498,11 BRL | 13.181.027,13 BRL |
| Freight Revenue | 2.198.275,64 BRL | 2.192.092,88 BRL |
| Gross Sales Value | 15.419.773,75 BRL | 15.373.120,01 BRL |
| Product AOV | 137,04 BRL | 137,00 BRL |
| Total AOV | 159,83 BRL | 159,79 BRL |

- **Entregas:** el 97,02 % de los pedidos se entrega. El flete supone el 14,26 % del Gross Sales Value.
- **Crecimiento interanual** (enero-agosto de 2018 frente a 2017):
  - Pedidos (todos los estados): **+135,1 %**. Pedidos entregados: +139,9 %.
  - Gross Sales Value: **+143,4 %**.
  - Total AOV: **+1,4 %**.
- **Contexto del crecimiento:** la comparación parte de la fase de arranque de la plataforma (enero-febrero de 2017 aporta solo el 11,23 % de los pedidos de enero-agosto de 2017). Entre periodos consolidados (media mensual de septiembre-diciembre de 2017 frente a enero-agosto de 2018), el crecimiento es del **+22,0 %**.
- **Tendencia de 2018: ligera caída.** Los pedidos tienen una tendencia lineal de −1,88 % al mes, y la media de mayo-agosto es un −8,18 % inferior a la de enero-abril. El Gross Sales Value cae un −3,34 % en esa misma comparación.
- **Importe por pedido:** mediana de 105,28 BRL y media de 159,83 BRL. El 90,0 % de los pedidos tiene un solo artículo. El **10 % de los pedidos de mayor importe** concentra el **38,05 % del Gross Sales Value**.

### Clientes

- **Volumen:** 96.096 personas distintas, de las que 93.358 tienen pedidos entregados.
- **Recurrencia:** el 97,0 % (90.557) compra una sola vez y el 3,0 % (2.801) repite.
  - El 29,6 % de quienes repiten lo hace el mismo día natural que la primera compra.
  - Solo el **2,11 %** (1.972 de 93.358) vuelve a comprar en otro día natural.
  - Los clientes recurrentes generan el 5,60 % de los ingresos.
- **Compatibilidad con la Fase 2:** las 2.997 personas recurrentes de la Fase 2 (3,12 % de 96.096) cuentan todos los estados del pedido. Las 2.801 de la Fase 4 cuentan solo pedidos entregados. La diferencia (196) corresponde a personas que solo repiten si se incluyen pedidos cancelados o no entregados.
- **Gasto por cliente:** mediana de 107,78 BRL. El 10 % de clientes que más gasta concentra el 38,25 % del gasto.

### Productos y categorías

- **Concentración:** hay 74 categorías con ventas y las 10 primeras generan el 62,4 % del Product Revenue.
- **Líderes:** `health_beauty` es la 1.ª en ingresos; `bed_bath_table`, la 1.ª en artículos y pedidos (3.ª en ingresos); `watches_gifts`, la 2.ª en ingresos con solo el 5,3 % de las unidades.
- **Precios** (concentración **por artículo**, con `price`): el 64,4 % de los artículos cuesta 100 BRL o menos y genera el 27,6 % de los ingresos. Los de más de 200 BRL son el 11,7 % de las unidades y generan el 43,8 %.
- **Flete:** en el artículo mediano equivale al 23 % del precio, y al 73 % en los artículos de menos de 25 BRL.
- **Precio y volumen:** la relación es muy débil (Spearman = −0,07). El 55 % de los productos se vendió una sola vez.

### Geografía

- **Clientes y vendedores:** SP concentra el 41,92 % de los clientes (personas distintas por estado) y el **59,74 % de los vendedores** (`seller_id` distintos). SP, RJ y MG suman el 62,55 % de los ingresos.
- **Envíos entre estados:** son el **63,82 % de los artículos** (64,03 % de los envíos pedido × vendedor), con un flete mediano un 52 % mayor.
- **Distancia** (aproximada, en línea recta; pedidos con un único vendedor):

  | Tramo | Flete mediano | Plazo mediano (E) | Tardías / entregas (G′) |
  |---|---:|---:|---:|
  | Menos de 50 km | 9,06 BRL | 5 días | 518 / 11.602 = 4,46 % |
  | 50-200 km | 11,93 BRL | 7 días | 597 / 12.719 = 4,69 % |
  | 200-500 km | 15,70 BRL | 10 días | 1.934 / 29.772 = 6,50 % |
  | 500-1.000 km | 17,74 BRL | 12 días | 1.830 / 25.385 = 7,21 % |
  | 1.000-2.000 km | 22,74 BRL | 15 días | 923 / 9.610 = 9,60 % |
  | Más de 2.000 km | 28,89 BRL | 18 días | 673 / 5.573 = 12,08 % |

### Pagos

- **Métodos:** la tarjeta de crédito supone el 73,92 % de los registros y el 78,34 % del importe pagado. Solo el 2,98 % de los pedidos combina varios registros de pago, la mayoría tarjeta y voucher.
- **Cuotas:** el 66,85 % de los pagos con tarjeta (51.338 de 76.793) tiene más de una cuota. El número de cuotas crece con el **importe del registro de pago** (de 1,69 a 7,80 de media). Los 2 pagos con cuotas inválidas se excluyeron solo de este análisis.

### Logística

- **Duraciones (E):** el plazo **mediano** real es de 10 días, frente a 24 prometidos (medias: 12,32 y 24,36). El 79,0 % de los pedidos llega con 7 o más días de adelanto.
- **Puntualidad (G′):** 6.533 / 96.386 = **6,78 %** de entregas tardías.
- **Picos de retrasos (G′):** intervalos de confianza al 95 % de Wilson, calculados con los recuentos exactos.

  | Periodo | Tardías / entregas | Tasa | IC 95 % |
  |---|---:|---:|---:|
  | Noviembre de 2017 | 904 / 7.288 | 12,40 % | [11,67 %; 13,18 %] |
  | Febrero de 2018 | 926 / 6.555 | 14,13 % | [13,30 %; 14,99 %] |
  | Marzo de 2018 | 1.328 / 7.003 | 18,96 % | [18,06 %; 19,90 %] |
  | Los tres picos | 3.158 / 20.846 | **15,15 %** | [14,67 %; 15,64 %] |
  | Resto de meses del periodo de tendencias | 3.372 / 75.277 | 4,48 % | [4,33 %; 4,63 %] |
  | Fuera del periodo de tendencias (2016, meses incompletos) | 3 / 263 | — | — |
  | **Total G′** | **6.533 / 96.386** | 6,78 % | — |

  La comparación se limita al periodo de tendencias (D1). La fila de 2016 solo sirve para conciliar con el total.
- **Composición de los pedidos:** la descomposición de la diferencia entre los picos y el resto (10,67 pp) atribuye al efecto composición solo entre −0,01 y −0,04 pp en cada dimensión observada:
  - estado del cliente;
  - estado del vendedor;
  - categoría;
  - número de artículos.

  Los picos se deben a más retrasos dentro de cada grupo. No se descartan factores no disponibles en el dataset (transportista, clima, cambios operativos).

- **Por estado (G′):** SP es el más rápido (mediana de 7 días en E y 4,50 % de retrasos). La peor puntualidad está en AL (85 / 397 = 21,41 %), MA (125 / 717 = 17,43 %) y RJ (1.495 / 12.347 = 12,11 %). AC, AP, RR y AM tienen menos de 150 entregas: sus tasas son poco estables.
- **Ámbito del envío:** dentro del mismo estado, el plazo mediano es de 7 días y la tasa de retrasos del 4,56 % (1.559 / 34.178); entre estados, 13 días y un 8,14 % (4.961 / 60.954).
- **Etapa más larga:** el transporte hasta el cliente, con una mediana de 7,10 días.

### Satisfacción

- **Distribución:** nota media de 4,09 y mediana de 5. El 57,77 % de las valoraciones es de 5 estrellas y el 11,52 % de 1 estrella.
- **Orden temporal:** se creó la variable temporal `is_review_answered_before_delivery`. El 70,1 % de las valoraciones de entregas tardías se respondió **antes** de la entrega.

| Grupo | Valoraciones | Nota media | % de 1 estrella |
|---|---:|---:|---:|
| Entrega puntual, respondida después de la entrega | 89.263 | 4,29 | 6,61 |
| Entrega tardía, respondida después de la entrega | 1.907 | 3,72 | 13,53 |
| Respondida antes de la entrega con el plazo ya vencido | 4.430 | 1,63 | 71,44 |
| `undelivered_overdue` | 1.032 | 2,00 | 62,02 |
| `not_shipped` | 609 | 1,46 | 80,30 |

**Cautelas:**

- El plazo vencido se determina con el día de **respuesta** (`review_answer_timestamp`), comparado con la fecha estimada.
- Las poblaciones "entregada" y `delivery_outcome` se conocen después de la valoración (**selección retrospectiva**). Solo se usan para describir los grupos.
- Los grupos de 180, 44, 8, 5 y 1 valoraciones, y los tramos de retraso de 57 y 15, son demasiado pequeños para interpretarse por sí solos.

---

## 4. Hallazgos clave

Niveles de evidencia:

- **H:** hecho observado.
- **A:** asociación, sin causalidad demostrada.
- **Hip.:** hipótesis que requiere un análisis adicional.

| # | Hallazgo | Evidencia | Implicación | Nivel |
|---|---|---|---|---|
| H1 | El crecimiento se debe al volumen de pedidos, no al importe medio, y se frena en 2018 | Pedidos +135,1 % (en buena parte por el arranque; +22,0 % entre periodos consolidados); AOV +1,4 %; 2018: −8,18 % de pedidos de enero-abril a mayo-agosto | Investigar la caída de 2018 por estado y categoría | H (causas: Hip.) |
| H2 | La temporada alta tensiona la logística y la satisfacción | Picos: 15,15 % de entregas tardías frente al 4,48 % del resto del periodo de tendencias (G′); el efecto composición es casi nulo (−0,01 a −0,04 pp de 10,67 pp); notas de 3,91, 3,83 y 3,75 | Planificar la capacidad antes de los picos | H (picos); A (satisfacción); causas: Hip. |
| H3 | La recurrencia es muy baja | El 97 % compra una vez; el 2,11 % repite otro día natural | La retención es la principal palanca por explorar | H |
| H4 | Los ingresos dependen de una minoría de pedidos y artículos de alto valor | El 10 % de pedidos de mayor importe genera el 38,05 % del Gross Sales Value; los artículos de más de 200 BRL, el 43,8 % del Product Revenue | Seguir los segmentos de mayor importe; mostrar la mediana junto al AOV | H |
| H5 | Las categorías líderes en volumen no coinciden con las líderes en ingresos | `bed_bath_table` frente a `health_beauty` y `watches_gifts` | Indicadores diferenciados por categoría | H |
| H6 | La oferta está más concentrada en SP que la demanda | 59,74 % de los vendedores frente a 41,92 % de los clientes; 63,82 % de los artículos enviados a otro estado | Atraer vendedores en el Norte y el Nordeste | H (efecto: Hip.) |
| H7 | La distancia se asocia con más flete, más plazo y más retrasos | De 9,06 a 28,89 BRL; de 5 a 18 días (E); del 4,46 % al 12,08 % (G′) | Estrategias de proximidad | A |
| H8 | Los plazos prometidos son conservadores y su calibración varía entre regiones | Medianas de 10 días reales frente a 24 prometidos; 6,78 % de entregas tardías; AL 21,41 %, MA 17,43 % y RJ 12,11 % | Recalibrar las fechas estimadas por ruta | H |
| H9 | Superar la fecha prometida sin haber recibido el pedido se asocia con la peor satisfacción | Nota de 1,63 con el plazo vencido, frente a 3,72 (tardía) y 4,29 (puntual) respondidas después | Comunicación proactiva ante retrasos | A (efecto: Hip.) |
| H10 | Los pedidos que no se completan son la peor experiencia | 2,98 % de los pedidos; notas de 1,46 a 2,00 | Controlar el stock y los pedidos atascados | H |
| H11 | Los pedidos con varios artículos o vendedores se valoran peor sin que lo explique la puntualidad registrada | Varios vendedores: 2,86 frente a 4,17 (y frente a 4,31 en entregas puntuales respondidas después); tasa de retrasos registrada del 0,95 % | Investigar entregas parciales y la fecha de entrega registrada | A (causas: Hip.) |
| H12 | El pago a plazos es la norma y crece con el importe | 66,85 % a plazos; de 1,69 a 7,80 cuotas de media por importe del registro de pago | La financiación es una palanca comercial | H |

El notebook desarrolla cada hallazgo con su interpretación y su implicación (sección 10).

---

## 5. Comprobaciones realizadas

- **Tipos de datos:** se recuperan correctamente las fechas, los códigos postales de 5 dígitos, los enteros nullable y los booleanos nullable.
- **Granularidad:** `order_table` tiene 99.441 filas (una por pedido) e `item_table` 112.650 (una por artículo). Todas las uniones se validan con `validate`. Los pagos nunca se unen con los artículos.
- **Importes:** el Gross Sales Value coincide por tres caminos (función de la Fase 3, tabla por pedido y suma por artículo).
- **Coherencia entre secciones** (9 comprobaciones automáticas): pedidos e ingresos por cliente, por categoría, por estado y por mes cuadran con los KPI de D2; el importe por método cuadra con el total pagado; el número de valoraciones analizadas coincide con los pedidos valorados.
- **Poblaciones logísticas** (9 comprobaciones automáticas):
  - A, G′, G y E tienen los recuentos esperados, con E ⊆ G ⊆ G′ ⊆ A.
  - A − G′ = 84.
  - La tasa principal es 6.533 / 96.386.
  - Las sumas mensual y por estado cuadran con su población.
  - Picos + resto + 2016 = total de G′.
  - La descomposición por composición suma exactamente la diferencia total.
  - Las duraciones se calculan sobre los 94.786 pedidos de E.
- **Conciliación de las tablas de puntualidad** (notebook, sección 8.7):

  | Tabla | Población | Tardías / entregas |
  |---|---|---:|
  | Mensual | G′ ∩ periodo de tendencias | 6.530 / 96.123 (excluye los 263 pedidos de 2016) |
  | Picos + resto + 2016 | G′ completa | 6.533 / 96.386 |
  | Por estado | G′ completa | 6.533 / 96.386 |
  | Por distancia | G′ ∩ un vendedor ∩ con distancia | 6.475 / 94.661 (excluye 1.254 pedidos con varios vendedores y 471 sin distancia) |
  | Por ámbito del envío | G′ ∩ un vendedor | 6.520 / 95.132 (excluye 1.254 pedidos con varios vendedores) |
- **Datos procesados intactos:** los 9 CSV de `data/processed/` tienen el mismo SHA-256 al principio y al final.
- **Denominadores:** cada porcentaje indica su denominador (pedidos, pedidos entregados, artículos, envíos, registros de pago, población logística o pedidos con valoración).

---

## 6. Limitaciones

- **Causalidad:** los datos son observacionales. Las relaciones son asociaciones, con posibles factores de confusión (región, categoría, vendedor).
- **Datos no disponibles:** visitas, conversión, campañas, costes, márgenes y nombres de producto. No está documentado que el dataset contenga todos los pedidos de Olist.
- **Representatividad temporal:**
  - La comparación interanual parte de la fase de arranque de 2017.
  - Solo hay una temporada alta completa (noviembre-diciembre de 2017).
  - La tendencia de 2018 se basa en 8 meses.
  - Los últimos meses podrían tener un pequeño sesgo por pedidos aún no entregados (alrededor del 1 % sin entrega registrada).
- **Métricas logísticas:** la tasa de entregas tardías depende de la holgura de las fechas estimadas. La exclusión que más la rebaja es la de las entregas largas (población E), no la de las inconsistencias temporales.
- **Valoraciones:**
  - Hay sesgo de respuesta (solo se observan quienes valoran).
  - La población se selecciona de forma retrospectiva.
  - El grupo respondido después de la entrega excluye a los clientes más insatisfechos.
- **Geografía:** distancias aproximadas en línea recta, y resultados globales dominados por SP.
- **Recurrencia:** puede estar infraestimada (unos 20 meses de datos y sin información de otros canales).

---

## 7. Preguntas para SQL y Power BI

1. Cohortes de retención por mes de primera compra.
2. Rendimiento por vendedor: retrasos, cancelaciones y valoraciones, y si siguen un patrón de Pareto.
3. Plazo, puntualidad (G′) y flete por ruta (estado del vendedor → estado del cliente).
4. Origen de la caída de 2018 por estado y categoría.
5. Pedidos con varios vendedores: entregas parciales, fecha de entrega registrada y comentarios de las valoraciones.
6. Categorías que explican el mayor Product AOV del Norte y el Nordeste.
7. Categorías, vendedores y rutas detrás de los picos logísticos (noviembre de 2017 y febrero-marzo de 2018).
8. Uso de cuotas por categoría y estado.
9. Dashboard de Power BI con:
   - los KPI de D2;
   - la puntualidad sobre G′ y las duraciones sobre E;
   - `delivery_outcome` y la satisfacción;
   - filtros por mes, estado y categoría.
