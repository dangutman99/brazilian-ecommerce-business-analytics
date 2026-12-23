# Informe de limpieza de datos (Fase 3 y Fase 3.1)

**Proyecto:** Brazilian E-Commerce Business Performance & Customer Analytics
**Notebook:** [`notebooks/03_data_cleaning.ipynb`](../notebooks/03_data_cleaning.ipynb)
**Funciones:** [`src/data_cleaning.py`](../src/data_cleaning.py), [`src/data_quality.py`](../src/data_quality.py), [`src/data_loading.py`](../src/data_loading.py)
**Entrada:** 9 CSV originales en `data/raw/` (sin modificar)
**Salida:** 9 CSV procesados en `data/processed/` (`*_clean.csv`)

---

## 1. Resumen

La limpieza transforma los 9 datasets originales de Olist en datasets preparados para el EDA, SQL y Power BI. Se basa en la auditoría de la Fase 2 ([`notebooks/02_data_quality.ipynb`](../notebooks/02_data_quality.ipynb)) y en las decisiones de negocio aprobadas (D1-D11).

Tras una auditoría técnica de la primera versión, la **Fase 3.1** aplicó varias correcciones metodológicas (sección 2). Este informe describe la versión final.

Criterios aplicados:

1. **Los archivos originales no se modifican.** Se ha verificado con SHA-256 al principio y al final.
2. **Se corrigen los errores y se conserva la información válida.** No se ha eliminado ningún pedido, artículo, pago, valoración, cliente, producto ni vendedor.
3. **Se marca en lugar de borrar.** Los registros con incidencias se identifican con indicadores booleanos y se excluyen solo de las métricas afectadas.
4. **Solo se imputa cuando los datos permiten conocer el valor correcto.** La única imputación es la de 6 ciudades de vendedores. Los valores inválidos sin evidencia (2 pagos con 0 cuotas, 1 ciudad contradictoria) se conservan o se dejan desconocidos, y se marcan.

| Dataset | Filas antes | Filas después | Columnas antes | Columnas después |
|---|---:|---:|---:|---:|
| customers | 99.441 | 99.441 | 5 | 7 |
| geolocation | 1.000.163 | 19.015 | 5 | 6 |
| order_items | 112.650 | 112.650 | 7 | 8 |
| order_payments | 103.886 | 103.886 | 5 | 6 |
| order_reviews | 99.224 | 99.224 | 7 | 10 |
| orders | 99.441 | 99.441 | 8 | 20 |
| products | 32.951 | 32.951 | 9 | 10 |
| sellers | 3.095 | 3.095 | 4 | 6 |
| product_category_name_translation | 71 | 73 | 2 | 3 |

`geolocation` es el único dataset que reduce filas, por una agregación justificada (sección 5.2). La tabla de traducción gana 2 filas.

---

## 2. Correcciones de la Fase 3.1

| Tema | Versión anterior | Versión final | Motivo |
|---|---|---|---|
| Indicadores de entrega | `is_delayed` agrupaba en un único `True` entregas tardías, pedidos enviados sin entrega y pedidos nunca enviados. `is_late_delivery` evaluaba también 6 pedidos cancelados con fecha de entrega | `is_delayed` eliminado. Nuevo `delivery_outcome` con 7 categorías. `is_late_delivery` solo para pedidos `delivered` con fecha de entrega | Mezclaba situaciones con notas medias muy distintas (2,27, 2,00 y 1,46, según la auditoría técnica) y su nombre inducía a error |
| Pagos con 0 cuotas | Sustituidos por 1 cuota | Se conserva el 0 original y se marca con `has_invalid_installments` | Los datos no permiten conocer el número correcto de cuotas |
| Ciudades de vendedores | 7 recuperadas a partir del código postal | 6 recuperadas y 1 desconocida. Nuevos `was_city_corrected` (35 correcciones o recuperaciones) y `was_city_set_unknown` (1 valor inválido descartado) | El vendedor `ceb7b4fb9401cd378de7886317ad1b47` tiene evidencia contradictoria |
| Traducciones | 5 "erratas" corregidas; `portateis_…` → `portable_kitchen_and_food_preparers` | 4 erratas corregidas; se restaura `cds_dvds_musicals`; `portateis_…` → `small_appliances_kitchen_and_food_preparers`. Nuevo `is_manual_translation` | *musicals* no es una errata. La traducción anterior contradecía la convención del dataset |
| Inconsistencias temporales | Solo `has_inconsistent_dates` | Se añaden `has_minor_date_inconsistency` (< 24 h) y `has_major_date_inconsistency` (≥ 24 h) | Permite un análisis de sensibilidad sin modificar fechas |
| Documentación | 278 clientes sin coordenadas; afirmaciones no verificables | 279 clientes sin coordenadas. Limitaciones de las coordenadas y del orden temporal de las valoraciones | Precisión y trazabilidad |

**Afirmaciones de la versión anterior que se han corregido:**

- *"1.729 pedidos pendientes que nunca llegaron"*. Los datos solo indican que **no consta** una fecha de entrega. No se puede saber si el pedido no se entregó o si se entregó sin registrarse.
- *"`is_late_delivery` solo considera pedidos entregados"*. Antes no era cierto: el indicador evaluaba también un pedido cancelado. **Ahora sí** se aplica el filtro `order_status = delivered`, y el recuento pasa de 6.535 a 6.534.
- *"Convertir 0 cuotas en 1 es la interpretación más conservadora"*. La afirmación no estaba justificada y la imputación se ha revertido.
- *"278 clientes sin coordenadas"*. Son **279** (ver la distinción en la sección siguiente).

### Trazabilidad respecto a la auditoría de la Fase 2

La auditoría de la Fase 2 ([`notebooks/02_data_quality.ipynb`](../notebooks/02_data_quality.ipynb)) **no se ha modificado retrospectivamente**: conserva sus resultados y propuestas originales. Dos puntos de ese documento deben leerse así:

- **Decisión A8 (pagos con 0 cuotas).** La propuesta inicial de la Fase 2 era asignar 1 cuota. **La auditoría técnica de la Fase 3 la revisó** y la sustituyó por la decisión definitiva: conservar los valores originales y marcarlos con `has_invalid_installments`, porque los datos no permiten conocer el número correcto de cuotas.
- **278 frente a 279 clientes.** Son dos cifras distintas y ambas son correctas:
  - **278 clientes** tienen un código postal que **no aparece** en `geolocation`. Es la cifra de la Fase 2 (propuesta B6) y la de la integridad referencial de la sección 6.
  - **279 clientes no tienen coordenadas disponibles.** Son esos 278 más **1 cliente cuyo código postal sí existe** en `geolocation`, pero pertenece a uno de los 5 códigos postales sin coordenadas válidas (todas sus coordenadas estaban fuera de Brasil).

---

## 3. Problemas encontrados (Fase 2)

| Problema | Gravedad | Registros |
|---|---|---|
| Un merge directo de `order_items` y `order_payments` infla `payment_value` un 26,9 % | Alta | 2.961 pedidos con varios pagos |
| `geolocation` sin clave única: un merge directo multiplica las filas ×151,7 | Alta | 1.000.163 filas para 19.015 códigos postales |
| Meses con muy pocos pedidos al principio y al final del periodo | Alta | 349 pedidos |
| `customer_id` no identifica a la persona | Alta | 2.997 clientes recurrentes |
| Fechas almacenadas como texto | Alta | 8 columnas |
| Duplicados exactos en `geolocation` | Media | 261.831 filas |
| Códigos postales sin cero inicial al leerlos | Media | 24-33 % según la tabla |
| Fechas incoherentes en el ciclo del pedido | Media | 1.382 pedidos |
| Varias valoraciones por pedido | Media | 547 pedidos |
| Productos sin categoría | Media | 610 productos (1.603 artículos) |
| Estados incoherentes con las fechas | Baja | 29 pedidos |
| Nombres de ciudad mal formados o con variantes | Baja | 25 vendedores; 8.556 códigos postales |
| Coordenadas fuera de Brasil | Baja | 42 filas |
| Traducción de categorías incompleta y con erratas | Baja | 2 categorías sin traducción; 4 erratas |
| Comentarios vacíos | Baja | 29 textos |
| Pagos con 0 cuotas | Baja | 2 pagos |
| `shipping_limit_date` en 2020 | Baja | 4 artículos |
| Erratas en nombres de columna (`lenght`) | Baja | 2 columnas |

---

## 4. Decisiones de limpieza aprobadas

| # | Decisión | Aplicación |
|---|---|---|
| D1 | Tendencias entre 2017-01 y 2018-08; histórico completo para los totales | Indicador `is_in_trend_period`. No se elimina ningún pedido |
| D2 | Product Revenue = `SUM(price)`; Freight Revenue = `SUM(freight_value)`; Gross Sales Value = `SUM(price + freight_value)`; Product AOV y Total AOV sobre pedidos `delivered`. `payment_value` no se usa como ventas | `aggregate_items_by_order`, `aggregate_payments_by_order` y `compute_commercial_kpis`, con agregación previa por pedido |
| D3 | Solo `delivered` para las métricas de ventas | Se conservan todos los estados |
| D4 | Retraso = día de entrega posterior al día estimado, en días naturales | `delivery_delay_days`; `is_late_delivery` solo para pedidos `delivered`; `delivery_outcome` |
| D5 | Valoración más reciente por pedido (`review_creation_date`, luego `review_answer_timestamp`) | `is_latest_review`. Se conservan todas las valoraciones |
| D6-D8 | Marcar fechas incoherentes, estados inconsistentes y entregas de más de 60 días; excluirlos solo de las métricas logísticas | `has_inconsistent_dates` (leves y graves por separado), `has_status_inconsistency`, `is_long_delivery`, `is_logistically_valid` |
| D9 | Categorías con sufijo `_2` separadas | Sin unificar (sección 5.9) |
| D10 | `lenght` → `length` solo en los datos procesados | `product_name_length`, `product_description_length` |
| D11 | Conservar y marcar las encuestas anteriores a la compra | `is_review_before_purchase` |

---

## 5. Transformaciones aplicadas

### 5.1. Tipos de datos

| Transformación | Columnas | Resultado |
|---|---|---|
| Texto → `datetime` (formato `%Y-%m-%d %H:%M:%S`) | 5 fechas de `orders`, `shipping_limit_date`, 2 fechas de `order_reviews` | 0 valores perdidos en la conversión |
| Entero → texto de 5 dígitos (`zfill`) | `customer_zip_code_prefix`, `seller_zip_code_prefix`, `geolocation_zip_code_prefix` | Ceros iniciales restaurados: 23.995 clientes, 1.027 vendedores |
| `float64` → `Int64` (entero nullable) | 7 columnas numéricas de `products` | Se comprueba antes que no hay decimales |
| Renombrado (D10) | `product_name_lenght`, `product_description_lenght` | Solo en `products_clean` |

**Códigos postales.** El CSV original ya guarda los códigos postales como texto de 5 dígitos con el cero inicial. El cero se perdía al leerlos con Pandas como enteros. `zfill(5)` reconstruye exactamente el valor de la fuente: no hay nulos, valores no numéricos ni códigos de longitud distinta. `zfill` da formato, pero no valida que el código postal exista.

### 5.2. `geolocation`: eliminación de duplicados y agregación

1. Se eliminan los **261.831 duplicados exactos**: 1.000.163 → 738.332 puntos.
2. Se normaliza el nombre de la ciudad y se formatea el código postal.
3. Se sustituyen por nulo las **33 coordenadas fuera de Brasil** que quedan tras eliminar duplicados (42 en los datos originales).
4. Se agrega a **una fila por código postal**:
   - Latitud y longitud: **mediana** de los puntos distintos válidos.
   - Ciudad y estado: valor más frecuente (los empates se resuelven alfabéticamente).
   - `geolocation_point_count`: número de puntos usados para la mediana.

**Justificación:** `geolocation` solo se relaciona con clientes y vendedores mediante el prefijo del código postal. Sin una clave única, cualquier merge multiplica las filas. La auditoría técnica recalculó la mediana de forma independiente y coincide en todos los códigos postales.

**Resultado:** se conservan los 19.015 códigos postales. 5 de ellos solo tenían coordenadas fuera de Brasil y quedan sin coordenadas, pero con ciudad y estado.

**Limitaciones de las coordenadas:**

- **1.233 códigos postales tienen un único punto** (y 711 tienen dos). En ellos la mediana no aporta robustez y la exactitud de la coordenada no se puede verificar.
- **289 códigos postales tienen algún punto válido a más de 1° (≈ 111 km) de su mediana.** El filtro solo excluye puntos fuera del rectángulo de Brasil; los puntos erróneos dentro de él permanecen, aunque la mediana reduce su influencia.
- La mediana es adecuada para **análisis geográficos generales** (mapas por estado o ciudad), pero **las coordenadas no deben interpretarse como ubicaciones exactas**.
- **Para analizar por ciudad deben usarse `customer_city` y `seller_city`, no `geolocation_city`.** Esta última es la ciudad más frecuente del código postal y puede diferir de la ciudad informada.

### 5.3. Nombres de ciudad

`normalize_city_name` aplica estos pasos:

1. Minúsculas.
2. Corrección de entidades HTML (`%26apos%3b` → `'`).
3. Unificación de apóstrofos.
4. Eliminación de tildes.
5. Eliminación de sufijos de estado o país.
6. Eliminación de puntos y espacios sobrantes.
7. Expansión de abreviaturas (`sbc` → `sao bernardo do campo`).

Los valores que no son una ciudad pasan a nulo.

| Columna | Valores distintos antes | Después | Filas normalizadas | Valores inválidos |
|---|---:|---:|---:|---:|
| `customer_city` | 4.119 | 4.119 | 0 | 0 |
| `seller_city` | 611 | 583 | 29 | 7 |
| `geolocation_city` | 8.011 | 5.954 | 63.457 | 4 |

**Recuperación por código postal (Fase 3.1).** Una ciudad inválida se recupera con la ciudad de su código postal **solo si no hay evidencia contradictoria**. Hay evidencia contradictoria cuando el campo ciudad contiene un código postal distinto del registrado (`find_contradictory_zip_in_city`).

| seller_id | Ciudad original | Estado | Código postal | Resultado | Evidencia |
|---|---|---|---|---|---|
| `1cbd32d00d01bb8087a5eb088612fd9c` | `sp / sp` | SP | 03363 | `sao paulo` | Una única ciudad para el código postal; coincide con la de los clientes |
| `16bdc8cefd0e32a6f0824d296c5ad14a` | `sp` | SP | 12903 | `braganca paulista` | Ídem |
| `2156f2671501a81034d7d07f217609d0` | `sp` | SP | 04776 | `sao paulo` | Ídem |
| `1de62b6f2fd96227629786db492433db` | `sp` | SP | 16021 | `aracatuba` | Ídem |
| `4b5f66b7adcf57f1ecc0d3c07dd6b177` | correo electrónico | PR | 87025 | `maringa` | Ídem; 3 vendedores más con ese código postal en `maringa` |
| `0b18d63d0cd1d723567903fd34a07df2` | `sp` | SP | 05141 | `sao paulo` | Ídem |
| `ceb7b4fb9401cd378de7886317ad1b47` | `04482255` | RJ | 22790 | **Desconocida (nulo)** | El campo ciudad contiene un CEP cuyo prefijo (`04482`) no coincide con el código postal registrado y no aparece en el dataset. Evidencia contradictoria |

**Indicadores de trazabilidad** (en `customers_clean` y `sellers_clean`, excluyentes entre sí):

- **`was_city_corrected`**: la ciudad se ha **corregido o recuperado** con un valor válido. En `sellers` son **35**:
  - 29 normalizaciones de formato, sufijo o abreviatura, entre ellas las 2 abreviaturas `sbc`. Sus códigos postales (09726 y 09861) corresponden exclusivamente a São Bernardo do Campo.
  - Las 6 recuperaciones fiables por código postal.
- **`was_city_set_unknown`**: el valor original **se ha descartado por inválido** y la ciudad queda desconocida. Marca **1 vendedor** (`ceb7b4fb9401cd378de7886317ad1b47`). No se cuenta como corrección, porque no se le ha asignado ninguna ciudad.

En `customers`, ambos indicadores son 0. Las ciudades que ya estaban correctamente informadas quedan con `False` en los dos.

### 5.4. Valores nulos

**No se ha rellenado ningún nulo legítimo.**

| Columna | Decisión |
|---|---|
| `review_comment_title`, `review_comment_message` | Se conservan: son comentarios opcionales y la ausencia es informativa. Se crea `has_comment` |
| `order_approved_at`, `order_delivered_carrier_date`, `order_delivered_customer_date` | Se conservan: son coherentes con el estado del pedido |
| `product_category_name` y 3 atributos descriptivos | Se conservan: 610 productos sin ficha. En los análisis por categoría se agruparán como `unknown` |
| Dimensiones de producto | Se conservan: 2 productos. Se marcan con `has_invalid_measurements` |

**Correcciones de formato en comentarios:** 27 mensajes y 2 títulos que solo contenían espacios o saltos de línea pasan a nulo. Los saltos de línea internos (3.852 mensajes) se sustituyen por un espacio, para que la importación del CSV en Power BI y SQL no falle.

### 5.5. Valores inválidos e imputaciones

| Caso | Registros | Tratamiento | Justificación |
|---|---:|---|---|
| `payment_installments = 0` | 2 | **Se conserva el 0 original** y se marca con `has_invalid_installments` | Es un valor imposible y ambos registros son el pago nº 2 de un pedido sin pago nº 1 (pedidos `744bade1fcf9ff3f31d860ace076d422` y `1a57108394169c0b47d8f876acc9ba2d`). **No es posible conocer el número correcto de cuotas a partir de los datos disponibles** |
| Ciudad inválida del vendedor | 7 | 6 recuperadas por código postal; 1 desconocida | Sección 5.3 |

Los pagos con `has_invalid_installments = True` se excluyen **solo de los análisis del número de cuotas**. Se mantienen en los análisis de pagos e importes: su `payment_value` es válido y coincide exactamente con el importe de los artículos del pedido.

### 5.6. Duplicados

- **Eliminados:** solo los 261.831 duplicados exactos de `geolocation`.
- **Conservados por ser legítimos:**
  - 10.225 filas de `order_items` que son unidades adicionales del mismo producto (no hay columna de cantidad).
  - 814 `review_id` compartidos entre pedidos.
  - 551 valoraciones históricas de pedidos con varias valoraciones.
  - 3.345 `customer_id` adicionales de clientes recurrentes.
  - 4.446 pagos adicionales de pedidos con varios pagos.

### 5.7. Indicadores de calidad

| Dataset | Indicador | Definición | Registros True |
|---|---|---|---:|
| orders | `has_inconsistent_dates` | Incumple alguna regla de la secuencia compra → aprobación → envío → entrega | 1.382 |
| orders | `has_minor_date_inconsistency` | Todas las reglas incumplidas tienen un desfase < 24 h | 908 |
| orders | `has_major_date_inconsistency` | Alguna regla incumplida tiene un desfase ≥ 24 h | 474 |
| orders | `has_status_inconsistency` | `delivered` sin alguna fecha, o pedido no entregado con fecha de entrega | 29 |
| orders | `is_long_delivery` | `delivery_time_days > 60` | 298 |
| orders | `is_logistically_valid` | `delivered` con fecha de entrega y sin ninguna de las incidencias anteriores (criterio conservador) | 94.786 |
| orders | `is_in_trend_period` | Compra entre el 01-01-2017 y el 31-08-2018 (D1) | 99.092 |
| order_payments | `has_invalid_installments` | `payment_installments < 1` | 2 |
| customers | `was_city_corrected` | Ciudad corregida o recuperada con un valor válido | 0 |
| customers | `was_city_set_unknown` | Valor original inválido descartado; ciudad desconocida | 0 |
| sellers | `was_city_corrected` | Ciudad corregida o recuperada con un valor válido | 35 |
| sellers | `was_city_set_unknown` | Valor original inválido descartado; ciudad desconocida | 1 |
| product_category_name_translation | `is_manual_translation` | Traducción elaborada en el proyecto, no procedente de la fuente | 1 |
| order_reviews | `is_latest_review` | Valoración más reciente del pedido (D5) | 98.673 |
| order_reviews | `is_review_before_purchase` | Encuesta creada en un día anterior al de la compra (D11) | 64 |
| order_reviews | `has_comment` | Tiene título o mensaje | 42.687 |
| order_items | `is_shipping_limit_outlier` | `shipping_limit_date` posterior al 31-12-2018 | 4 |
| products | `has_invalid_measurements` | Dimensiones nulas o peso de 0 g | 6 |

**Inconsistencias temporales leves y graves (Fase 3.1):**

| Regla | Pedidos | < 24 h | ≥ 24 h |
|---|---:|---:|---:|
| Envío anterior a la aprobación | 1.359 | 901 | 458 |
| Envío anterior a la compra | 166 | 164 | 2 |
| Entrega anterior a la aprobación | 61 | 29 | 32 |
| Entrega anterior al envío | 23 | 7 | 16 |

Las inconsistencias leves pueden deberse a desfases de registro entre sistemas (por ejemplo, una aprobación de pago registrada con retraso) o a otras causas. **No se pueden confirmar con el dataset**, por lo que no se aplica ninguna tolerancia automática y ninguna fecha se modifica.

Las métricas logísticas principales mantienen el **criterio conservador**: `is_logistically_valid` excluye todas las inconsistencias, leves y graves. Para un **análisis de sensibilidad**, basta con sustituir `has_inconsistent_dates` por `has_major_date_inconsistency` en esa definición. Así se pasa de 94.786 a 95.688 pedidos válidos.

### 5.8. Feature Engineering (`orders`)

Todas las diferencias se calculan en **días naturales** (comparando solo las fechas). Por eso se cumple siempre que `delivery_delay_days = delivery_time_days − estimated_delivery_time_days`, y el notebook lo verifica.

| Variable | Definición | Nulos |
|---|---|---:|
| `delivery_time_days` | Compra → entrega al cliente | 2.965 (sin entrega) |
| `estimated_delivery_time_days` | Compra → fecha estimada | 0 |
| `delivery_delay_days` | Día de entrega − día estimado (negativo = antes de lo previsto) | 2.965 |
| `is_late_delivery` | D4: `delivery_delay_days > 0`. **Solo para pedidos `delivered` con fecha de entrega** | 2.971 (2.963 no entregados + 8 `delivered` sin fecha) |
| `delivery_outcome` | Resultado de la entrega (tabla siguiente) | 0 |

**`delivery_outcome`:**

| Categoría | Condición | Pedidos |
|---|---|---:|
| `on_time` | `delivered`, con fecha de entrega, y día de entrega ≤ día estimado | 89.936 |
| `late` | `delivered`, con fecha de entrega, y día de entrega > día estimado | 6.534 |
| `undelivered_overdue` | `shipped`, sin fecha de entrega, con la fecha estimada anterior al corte | 1.107 |
| `not_shipped` | `created`, `approved`, `invoiced` o `processing`, sin fecha de envío ni de entrega, con la fecha estimada anterior al corte | 622 |
| `canceled` | `canceled`, incluidos los 6 que tienen fecha de entrega | 625 |
| `unavailable` | `unavailable` | 609 |
| `delivered_without_date` | `delivered` sin fecha de entrega | 8 |
| *(nulo, sin clasificar)* | Cualquier otro caso, por ejemplo un pedido pendiente cuya fecha estimada aún no ha vencido | **0** |

- **Pedidos cancelados con fecha de entrega:** los 6 casos se clasifican como `canceled` y **no se evalúan como entregas tardías**. La inconsistencia se conserva en `has_status_inconsistency`.
- **Situaciones adicionales:** si un pedido no encaja en ninguna categoría, queda como nulo en lugar de forzar su clasificación. En los datos actuales no hay ninguno.
- **Fecha de corte:** `max(order_purchase_timestamp)` = 2018-10-17 17:30:18. Es un dato del propio dataset, no la fecha del sistema. El resultado no depende de esta elección, porque la fecha estimada más tardía de los pedidos pendientes es el 2018-09-18.
- **Interpretación:** `undelivered_overdue` y `not_shipped` indican que **no consta** una fecha de entrega o de envío. Según la auditoría técnica, las fechas estimadas de esos pedidos vencieron una mediana de 295 días antes del corte. No se puede saber si el pedido no se entregó o si se entregó sin registrarse.

### 5.9. Categorías de producto y traducciones

**Categorías con sufijo `_2`, separadas (D9):**

- `eletrodomesticos` (370 productos) y `eletrodomesticos_2` (90).
- `casa_conforto` (111 productos) y `casa_conforto_2` (5).

**Modificaciones de la tabla de traducción.** Las claves en portugués no se modifican y no se fusiona ninguna categoría.

| Clave (portugués) | Valor original | Valor procesado | Tipo | Evidencia |
|---|---|---|---|---|
| `casa_conforto` | `home_confort` | `home_comfort` | Errata ortográfica evidente | La misma tabla traduce `casa_conforto_2` como `home_comfort_2` |
| `construcao_ferramentas_ferramentas` | `costruction_tools_tools` | `construction_tools_tools` | Errata ortográfica evidente | Las categorías hermanas usan `construction_tools_construction`, `_lights` y `_safety` |
| `construcao_ferramentas_jardim` | `costruction_tools_garden` | `construction_tools_garden` | Errata ortográfica evidente | Ídem |
| `fashion_roupa_feminina` | `fashio_female_clothing` | `fashion_female_clothing` | Errata ortográfica evidente | Las categorías hermanas usan `fashion_male_clothing` y `fashion_childrens_clothes` |
| `cds_dvds_musicais` | `cds_dvds_musicals` | `cds_dvds_musicals` (sin cambios) | No es una errata | *musicals* es una palabra inglesa válida; la tabla ya tiene `musica` → `music` |
| `pc_gamer` | — (sin traducción) | `pc_gamer` | Se conserva la clave original como etiqueta (`is_manual_translation = False`) | No existe una traducción disponible en la fuente. **No se ha inventado ninguna traducción**: la etiqueta es la propia clave, un término que ya se usa tal cual en portugués e inglés |
| `portateis_cozinha_e_preparadores_de_alimentos` | — (sin traducción) | `small_appliances_kitchen_and_food_preparers` | **Traducción manual** (`is_manual_translation = True`) | Sigue la convención de la tabla: `eletroportateis` → `small_appliances`; `portateis_casa_forno_e_cafe` → `small_appliances_home_oven_and_coffee` |

La fila `pc_gamer` se ha añadido en el proyecto solo para que la categoría tenga correspondencia en la tabla. Como no existe una traducción disponible, se conserva la clave original como etiqueta y se mantiene `is_manual_translation = False`. Tras la corrección, los 13 productos que no tenían traducción ya tienen correspondencia.

---

## 6. Validaciones realizadas

Resultados de la ejecución completa del notebook tras la Fase 3.1:

| Validación | Resultado |
|---|---|
| Ejecución del notebook | 99 celdas ejecutadas sin errores |
| Generación de los 9 CSV procesados | Correcta (sección 8) |
| Releer los CSV con `load_processed_datasets` | Los 9 son **idénticos** (valores y tipos) a los DataFrames en memoria |
| Archivos originales | SHA-256 idéntico antes y después; huellas de los DataFrames originales sin cambios |
| Filas de negocio | No se ha perdido ningún pedido (99.441), artículo (112.650), pago (103.886), valoración (99.224), cliente (99.441), producto (32.951) ni vendedor (3.095) |
| Duplicados exactos | 0 en todos los datasets |
| Claves primarias | Las 9 son únicas y **no se ha perdido ninguna clave** original |
| Integridad referencial | 0 huérfanos en las 6 relaciones principales. Todos los productos con categoría tienen traducción. `geolocation` tiene clave única |
| Uniones | Las 9 uniones hijo → padre se validan como muchos a uno sin multiplicar filas. La vista de un pedido por fila (pedidos + artículos agregados + pagos agregados + última valoración) tiene exactamente 99.441 filas y conserva las sumas |
| Importes | Las sumas de `price`, `freight_value` y `payment_value` son idénticas antes y después |
| KPIs de D2 | Idénticos con los datos originales y con los limpios (tabla siguiente) |
| Nulos restantes | Todos justificados (el notebook se detiene si alguno no lo está) |
| Indicadores de la Fase 3.1 | 31 comprobaciones superadas. Incluyen: recuentos esperados; categorías permitidas; ningún pedido sin clasificar; `is_late_delivery` nulo fuera de `delivered`; inconsistencias leves y graves excluyentes y sumando 1.382; columna `is_delayed` eliminada; las 6 recuperaciones y las 2 abreviaturas `sbc` marcadas con `was_city_corrected`; `was_city_set_unknown` solo en el vendedor contradictorio y excluyente con `was_city_corrected`; sin nulos en los indicadores booleanos nuevos |

**KPIs comerciales de D2 (96.478 pedidos `delivered`):**

| Métrica | Valor |
|---|---:|
| Product Revenue | 13.221.498,11 BRL |
| Freight Revenue | 2.198.275,64 BRL |
| Gross Sales Value | 15.419.773,75 BRL |
| Product AOV | 137,04 BRL |
| Total AOV | 159,83 BRL |

---

## 7. Limitaciones de los datos

- **Cobertura temporal limitada en los extremos:** septiembre-diciembre de 2016 (329 pedidos, ninguno en noviembre) y septiembre-octubre de 2018 (20 pedidos, 19 cancelados). Las tendencias deben analizarse entre enero de 2017 y agosto de 2018 (D1).
- **Geolocalización aproximada:** las coordenadas representan el código postal, no la dirección (sección 5.2).
  - **279 clientes** no tienen coordenadas: 278 con un código postal que no aparece en `geolocation` y 1 cuyo código postal existe, pero no tiene coordenadas válidas.
  - Tampoco tienen coordenadas 7 vendedores ni 5 códigos postales.
  - 1.233 códigos postales dependen de un único punto.
  - 289 códigos postales tienen algún punto a más de 1° de su mediana.
- **Pedidos sin entrega registrada:** no se puede determinar si los pedidos `undelivered_overdue` y `not_shipped` no se entregaron o si se entregaron sin registrarse.
- **Cuotas desconocidas:** no es posible conocer el número correcto de cuotas de los 2 pagos con `has_invalid_installments`.
- **Productos sin categoría:** el 1,42 % de los artículos vendidos no se puede asignar a una categoría.
- **Métricas logísticas:** 4.655 pedidos (4,7 %) no son logísticamente válidos con el criterio conservador. Siguen incluidos en las métricas comerciales cuando corresponde.
- **Diferencias entre pagos y ventas:** `payment_value` incluye intereses por pago a plazos (389 pedidos no cuadran con `price + freight_value`), por lo que no se utiliza como medida de ventas.
- **Formato CSV:** no conserva los tipos de datos. Los datasets procesados deben cargarse con `load_processed_datasets`, que restaura códigos postales como texto, fechas, enteros nullable y booleanos nullable.

### Orden temporal de las valoraciones (a controlar en la Fase 4)

`review_creation_date` es la fecha de **envío** de la encuesta y `review_answer_timestamp` la de **respuesta** del cliente. Comparando la respuesta de la valoración más reciente con la entrega real:

| Pedidos entregados | Con valoración | Respondida antes de la entrega |
|---|---:|---:|
| A tiempo (`on_time`) | 89.443 | 180 (0,2 %) |
| Tarde (`late`) | 6.381 | **4.474 (70,1 %)** |

En la mayoría de las entregas tardías, el cliente valoró **mientras todavía esperaba el pedido**. Su nota refleja el incumplimiento del plazo, no la experiencia final, y el número de días de retraso aún no se conocía cuando valoró.

El análisis de la relación entre retraso y satisfacción debe controlar este orden temporal. Para ello se creará el indicador `is_review_answered_before_delivery` **al inicio de la Fase 4**. No se ha añadido a los datasets procesados en esta fase.

---

## 8. Archivos generados

| Archivo | Filas | Columnas | Tamaño |
|---|---:|---:|---:|
| `customers_clean.csv` | 99.441 | 7 | 9,4 MB |
| `geolocation_clean.csv` | 19.015 | 6 | 1,1 MB |
| `order_items_clean.csv` | 112.650 | 8 | 15,0 MB |
| `order_payments_clean.csv` | 103.886 | 6 | 6,1 MB |
| `order_reviews_clean.csv` | 99.224 | 10 | 15,0 MB |
| `orders_clean.csv` | 99.441 | 20 | 22,7 MB |
| `products_clean.csv` | 32.951 | 10 | 2,5 MB |
| `sellers_clean.csv` | 3.095 | 6 | 0,2 MB |
| `product_category_name_translation_clean.csv` | 73 | 3 | < 0,1 MB |

Formato: CSV en UTF-8 con BOM y fechas en formato `YYYY-MM-DD HH:MM:SS`. Los archivos no se suben a GitHub (`.gitignore`) y se regeneran ejecutando `notebooks/03_data_cleaning.ipynb`.
