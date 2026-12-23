# Conclusiones y recomendaciones de negocio (Fase 7)

**Proyecto:** Brazilian E-Commerce Business Performance & Customer Analytics (Olist)

| Elemento | Valor |
|---|---|
| Fuentes | [Informe del EDA](eda_report.md) (Fase 4), [informe SQL](sql_analysis_report.md) (Fase 5), [informe del dashboard](powerbi_dashboard_report.md) y [validación de Power BI](powerbi_validation_report.md) (Fase 6), y las 15 exportaciones validadas en la Fase 5 (`data/analytics/exports/`) |
| Verificación | [`src/insights_check.py`](../src/insights_check.py) recalcula desde las exportaciones las cifras de este informe (todas salvo el efecto composición, tomado de la Fase 4): **392/392 coinciden** |
| Análisis nuevos | Desglose de la caída de 2018 por estado y categoría; plazo real frente a prometido por estado y ruta; reparto de las valoraciones de 1 estrella (cifras derivadas) |

**Cómo leer este informe:**
- **Niveles de evidencia** (los de la Fase 4): **H** = hecho observado; **A** = asociación, sin causalidad demostrada; **Hip.** = hipótesis que requiere validación.
- **[Derivada]** marca las cifras calculadas en esta fase a partir de las exportaciones. Son reproducibles con el script de verificación.
- Importes en BRL. Formato numérico español: 15.419.773,75.

---

## 1. Resumen ejecutivo

**Qué está pasando**

1. **El negocio ha crecido captando clientes nuevos, no subiendo el ticket ni la recompra, y en 2018 ese crecimiento se ha detenido.**
   - Enero-agosto de 2018 frente a 2017: pedidos +135,07 % y Gross Sales Value (GSV) +143,36 %, pero Total AOV solo +1,4 %. Entre periodos ya consolidados, el crecimiento de los pedidos es del +22,0 %.
   - De enero-abril a mayo-agosto de 2018, los pedidos caen un −8,18 % y el GSV un −3,34 %.
   - Por estados, la caída es amplia: 23 de los 27 pierden pedidos, y entre los que tienen volumen suficiente solo SP crece. Por categorías, se concentra en informática, deportes, electrónica y `cool_stuff`.
2. **Los ingresos dependen de pocos vendedores, categorías y pedidos.**
   - 297 vendedores (el 10 %) generan el 67,11 % del Product Revenue.
   - 18 categorías alcanzan el 80 %.
   - El 10 % de pedidos de mayor importe aporta el 38,05 % del GSV.
3. **Casi no hay retención.** Solo el 2,11 % de los clientes vuelve a comprar otro día, y la retención al mes siguiente es del 0,48 %.
4. **La logística es holgada de media pero falla en picos, en distancias largas y en una cola de pedidos.**
   - Plazo mediano de 10 días frente a 24 prometidos.
   - En la temporada alta los retrasos suben al 15,15 %, frente al 4,48 % del resto.
   - SP → RJ, la segunda ruta por volumen y por número de retrasos, tiene un 14,26 % de retrasos.
5. **Las peores valoraciones se concentran en pedidos tardíos o no completados.** Esos pedidos reciben el 9,35 % de las valoraciones, pero acumulan el 47,9 % de las de 1 estrella [Derivada]. Es una asociación retrospectiva, no un efecto medido. La otra mitad de las valoraciones de 1 estrella procede de entregas puntuales, por causas que el dataset no permite identificar.

**Qué priorizar**

| # | Acción | Por qué |
|---|---|---|
| 1 | Aviso proactivo y nueva fecha estimada antes de que venza el plazo | Las valoraciones emitidas con el plazo ya vencido (4,49 % del total) suman el 27,8 % de las de 1 estrella |
| 2 | Diagnosticar la caída de 2018 en las cuatro categorías que la concentran, a nivel de vendedor | Esas categorías suman el 107,9 % de la caída neta de pedidos; la causa es desconocida |
| 3 | Plan de capacidad para la temporada alta (noviembre y febrero-marzo) | En los picos los retrasos pasan del 4,48 % al 15,15 %, sin que lo explique la mezcla de pedidos |
| 4 | Seguimiento de pedidos atascados y alertas de vendedores con más retraso | Los pedidos no completados suman el 17,7 % de las valoraciones de 1 estrella; el peor vendedor elegible llega al 30,56 % de retrasos |
| 5 | Piloto de segunda compra para clientes nuevos | La retención parte de casi cero (0,48 % al mes siguiente) |

---

## 2. Alcance y metodología

- **Base:** las conclusiones de las fases 4-6, con sus definiciones aprobadas. No se ha modificado ningún resultado aprobado: el script los recalcula solo para verificar que el informe los cita correctamente.
  - Ingresos: solo pedidos `delivered`, sin usar `payment_value` (D2).
  - Puntualidad sobre la población **G′** y duraciones sobre **E**.
  - Persona = `customer_unique_id`; valoración = la más reciente de cada pedido.
  - Métricas de vendedor, ruta y distancia: solo pedidos con un único vendedor.
- **Periodos:** histórico completo (septiembre de 2016 – octubre de 2018) y periodo de tendencias (enero de 2017 – agosto de 2018).
- **Análisis nuevos de la Fase 7** (en `src/insights_check.py`, solo lectura de las exportaciones):
  1. desglose de la variación de enero-abril a mayo-agosto de 2018 por estado del cliente y por categoría (apartado 3.1);
  2. diferencia entre la entrega real y la fecha prometida por estado y ruta (apartado 3.4);
  3. reparto de las valoraciones de 1 estrella por resultado de la entrega (apartado 3.5).
- **Fuera de alcance:**
  - combinaciones de estado y categoría, otros periodos y análisis por vendedor de la caída de 2018 (queda como pregunta abierta);
  - estimaciones de ROI o de beneficio, porque el dataset no tiene costes, márgenes ni conversión.

---

## 3. Hallazgos

### 3.1 Ventas y crecimiento

**H1. El crecimiento procede del volumen de pedidos, y buena parte se debe al arranque de la plataforma** (H)
- **Interanual, enero-agosto de 2018 frente a 2017:**
  - pedidos: de 22.968 a 53.991 (+135,07 %);
  - GSV: de 3.472.898,25 a 8.451.584,77 BRL (+143,36 %);
  - pedidos entregados: +139,94 %;
  - Total AOV: +1,4 %.
- **Efecto arranque:** enero-febrero de 2017 aporta solo el 11,23 % de los pedidos de enero-agosto de 2017. Entre periodos consolidados (media mensual de septiembre-diciembre de 2017 frente a enero-agosto de 2018), el crecimiento es del +22,0 %.
- **Implicación:** el +143 % no es una tasa de crecimiento repetible, y el ticket medio no ha sido una palanca.
- Dashboard: *Executive Overview* (panel interanual) y *Sales & Orders*.

**H2. En 2018 la actividad cae, con un patrón amplio por estados y concentrado por categorías** (H; causa: Hip.)
- **Evolución de 2018:** la tendencia lineal de los pedidos es de −1,88 % al mes.
  - Pedidos (todos los estados): de 28.147 en enero-abril a 25.844 en mayo-agosto (−8,18 %).
  - GSV: de 4.297.533,04 a 4.154.051,73 BRL (−3,34 %).
- **Un sesgo descartado:** los pedidos aún no entregados no explican la caída del GSV. Son el 2,57 % de enero-abril y el 1,88 % de mayo-agosto: una proporción menor en el periodo final, no mayor.

**Desglose por estado del cliente** (pedidos de todos los estados; GSV de pedidos entregados). Contribución = variación del segmento / variación total; positiva = explica la caída, negativa = la compensa.

| Estado | Pedidos ene-abr → may-ago | Variación | Contribución a la caída de pedidos | Variación del GSV (BRL) | Contribución a la caída del GSV |
|---|---|---:|---:|---:|---:|
| RJ | 3.556 → 3.011 | −15,33 % | 23,66 % | −52.281,81 | 36,4 % |
| MG | 3.332 → 2.845 | −14,62 % | 21,15 % | −54.494,10 | 38,0 % |
| RS | 1.508 → 1.272 | −15,65 % | 10,25 % | −21.782,18 | 15,2 % |
| SC | 1.069 → 836 | −21,80 % | 10,12 % | −20.730,39 | 14,4 % |
| PR | 1.483 → 1.272 | −14,23 % | 9,16 % | −33.866,05 | 23,6 % |
| **SP** | 11.851 → 12.010 | **+1,34 %** | **−6,90 %** | **+44.437,74** | **−31,0 %** |

- RJ, MG, RS, SC y PR explican el **74,3 %** de la caída de pedidos.
- **SP**, con el 42,10 % de los pedidos de enero-abril, crece ligeramente y compensa casi un tercio de la caída del GSV. Es el único de los estados con 300 o más pedidos en enero-abril que crece; DF queda prácticamente estable (−0,49 %).
- **Otros estados que compensan GSV:** ES (+12.225,00 BRL), DF (+11.511,57 BRL) y PB (+21.257,35 BRL, +76,06 %). PB tiene solo 136 pedidos en enero-abril, por debajo del volumen mínimo de 300, así que su variación porcentual no se interpreta.
- **Amplitud:** 23 de los 27 estados pierden pedidos. Los porcentajes de los estados con menos de 300 pedidos en enero-abril (por ejemplo, MA −32,08 % o AL −32,79 %) se basan en muestras pequeñas.

**Desglose por categoría.** El GSV se reparte por artículo y es aditivo. Los pedidos son pedidos distintos con al menos un artículo de la categoría. Un pedido con varias categorías cuenta en cada una (194 pedidos en enero-abril y 250 en mayo-agosto), así que las contribuciones de pedidos se calculan sobre la caída de los pedidos con artículos (28.036 → 25.738) y no suman exactamente 100 %.

| Categoría | Variación de pedidos | Contribución (pedidos) | Variación del GSV (BRL) | Contribución (GSV) |
|---|---:|---:|---:|---:|
| `computers_accessories` | −973 (−38,72 %) | 42,34 % | −170.045,65 | 118,5 % |
| `sports_leisure` | −692 (−29,14 %) | 30,11 % | −112.168,33 | 78,2 % |
| `electronics` | −413 (−38,60 %) | 17,97 % | −15.015,70 | 10,5 % |
| `cool_stuff` | −401 (−44,16 %) | 17,45 % | −62.719,85 | 43,7 % |
| `unknown` (sin categoría) | −363 | 15,80 % | −51.903,35 | 36,2 % |
| `office_furniture` | −186 | 8,09 % | −45.581,10 | 31,8 % |
| `telephony` | −359 | 15,62 % | **+32.175,62** | −22,4 % |
| **`health_beauty`** | **+550** | −23,93 % | **+109.167,42** | −76,1 % |
| **`housewares`** | **+577** | −25,11 % | **+108.348,82** | −75,5 % |
| **`watches_gifts`** | **+407** | −17,71 % | **+57.405,22** | −40,0 % |

- **Concentración:** cuatro categorías (`computers_accessories`, `sports_leisure`, `electronics` y `cool_stuff`) suman el **107,9 %** de la caída neta de pedidos. Solo `computers_accessories` pierde más GSV (−170.045,65 BRL) que la caída neta total (−143.481,31 BRL).
- **Compensación:** `health_beauty`, `housewares` y `watches_gifts` crecen. `telephony` pierde pedidos pero gana GSV, así que aumenta su GSV por pedido.

**Conclusión.** La caída es **geográficamente amplia** (todos los estados con volumen suficiente salvo SP) y **concentrada por categorías**. Es compatible con varias explicaciones, y estos datos no permiten distinguir entre ellas:
- salida o pérdida de actividad de vendedores relevantes en esas categorías;
- cambios de surtido o de precios;
- competencia;
- estacionalidad de esas categorías. Solo hay un año comparable, así que no se puede evaluar.

**No hay una explicación suficientemente sólida.** El siguiente paso es el análisis por vendedor dentro de esas cuatro categorías (apartado 8).

**H3. Los ingresos dependen de una minoría de pedidos y artículos de alto valor** (H)
- **Pedidos:** el 10 % de mayor importe (9.648 pedidos entregados) aporta 5.867.310,65 de 15.419.773,75 BRL de GSV, el 38,05 %. La mediana por pedido es de 105,28 BRL, frente a un Total AOV de 159,83 BRL.
- **Artículos:** los de más de 200 BRL son el 11,7 % de las unidades y generan el 43,8 % del Product Revenue.
- **Implicación:** el AOV medio oculta la distribución real, y el segmento de alto valor necesita un seguimiento propio.

### 3.2 Concentración de categorías y vendedores

**H4. Pocas categorías concentran los ingresos, y las líderes en volumen no son las líderes en valor** (H)
- **Concentración:** de 74 categorías con ventas, las 10 primeras suman 8.254.334,23 de 13.221.498,11 BRL de Product Revenue (el 62,43 %) y las 20 primeras 11.114.648,87 BRL (el 84,06 %). Con 18 categorías se alcanza el 80 %.
- **Volumen frente a valor:**
  - `bed_bath_table` es la 1.ª por unidades y la 3.ª por ingresos;
  - `watches_gifts` es la 2.ª por ingresos con el 5,3 % de las unidades.
- Dashboard: *Product & Seller Performance* (Pareto).

**H5. Alta dependencia de un núcleo de vendedores** (H)
- **Concentración:** de los 2.970 vendedores con ventas entregadas, 297 (el 10 %) generan 8.873.076,37 de 13.221.498,11 BRL de Product Revenue (el 67,11 %), y 533 (el 17,95 %) alcanzan el 80 %. Hay 3.095 vendedores registrados.
- **Puntualidad:** 415 vendedores tienen 50 o más pedidos de G′ con un único vendedor. El peor tiene un 30,56 % de retrasos (22 de 72).
- **Riesgo:** perder vendedores del núcleo tendría un impacto desproporcionado.

### 3.3 Clientes

**H6. La recompra y la retención son casi inexistentes** (H)
- **Recurrencia:** de 93.358 personas con pedidos entregados, 90.557 compran una vez y 2.801 (el 3,00 %) repiten.
  - De los recurrentes, el 29,60 % hace su segundo pedido el mismo día natural.
  - Solo 1.972 personas (el 2,11 %) vuelven en otro día. La mediana hasta la segunda compra es de 29 días.
- **Retención por cohortes:**
  - mes siguiente: 0,48 % (420 / 86.950);
  - a los 12 meses: 0,17 % (36 / 21.401).
- **Valor del recurrente:** genera el 5,60 % de los ingresos, con un gasto mediano de 225,55 BRL frente a 105,38 BRL en compra única.
- **Implicación:** el crecimiento depende por completo de captar clientes. Con una retención tan baja, una mejora pequeña en términos absolutos sería grande en términos relativos.
- Dashboard: *Customer Analytics*.

### 3.4 Geografía, rutas, transporte y puntualidad

**H7. La oferta está más concentrada en SP que la demanda** (H; efecto: Hip.)
- **SP concentra:**
  - el 59,74 % de los vendedores registrados (1.849 de 3.095);
  - el 41,92 % de los clientes (40.302 de 96.136, suma de personas por estado);
  - el 37,42 % del GSV.
- **Envíos entre estados:** el 63,82 % de los artículos entregados (70.331 de 110.197).

**H8. Los envíos entre estados y de larga distancia se asocian con más flete, más plazo y más retrasos** (A)

| Ámbito (pedidos con un único vendedor) | Flete medio por pedido | Retrasos en G′ |
|---|---:|---:|
| Entre estados | 26,55 BRL (60.964 pedidos) | 4.961 / 60.954 = 8,14 % |
| Mismo estado | 15,19 BRL (34.239 pedidos) | 1.559 / 34.178 = 4,56 % |

- **Por distancia:** los retrasos pasan del 4,46 % (518 / 11.602, menos de 50 km) al 12,08 % (673 / 5.573, más de 2.000 km), y el plazo mediano en E de 5 a 18 días.
- **Cautela:** pueden intervenir el transportista, el producto o la región, que no están en el dataset.
- Dashboard: *Geography & Logistics*.

**H9. Los plazos prometidos son holgados en todos los estados; los retrasos están en la cola, no en la mediana** (H)

Diferencia = entrega real − fecha prometida, en días (negativa = llega antes). Población E para plazos y G′ para retrasos.

| Destino | Retrasos (G′) | Plazo real mediano | Plazo prometido mediano | Diferencia mediana | Percentil 90 de la diferencia |
|---|---:|---:|---:|---:|---:|
| AL | 85 / 397 = 21,41 % | 22 | 32 | −10 | **+6,0** |
| MA | 125 / 717 = 17,43 % | 19 | 31 | −11 | **+5,2** |
| CE | 176 / 1.278 = 13,77 % | 18 | 32 | −13 | **+4,0** |
| BA | 396 / 3.256 = 12,16 % | 17 | 30 | −12 | **+2,0** |
| RJ | 1.495 / 12.347 = 12,11 % | 12 | 25 | −13 | **+2,0** |
| SP | 1.819 / 40.427 = 4,50 % | 7 | 19 | −11 | −3,0 |
| Ruta SP → RJ | 1.147 / 8.046 = 14,26 % | 13 | 25 | −12 | **+5,0** |
| Ruta SP → BA | 297 / 2.278 = 13,04 % | 18 | 30 | −12 | **+3,0** |
| Ruta SP → SP | 1.424 / 30.260 = 4,71 % | 7 | 18 | −10 | −2,0 |

- **Holgura generalizada:** en los 27 estados la entrega mediana llega antes de la fecha prometida, con entre 10 y 22 días de adelanto. En conjunto, la mediana es de 10 días reales frente a 24 prometidos, y el 79,0 % llega con 7 o más días de adelanto.
- **Dónde están los retrasos:** en 10 estados, el 10 % de pedidos más lentos llega después de la fecha prometida. Entre ellos están los 9 estados con mayor tasa de retraso de los que tienen 150 o más entregas en G′.
- **Conclusión:** los datos **no respaldan** acortar ni alargar los plazos a partir de la mediana. Acortarlos en las rutas lentas aumentaría los retrasos de la cola. El problema observado es la **variabilidad** del plazo en ciertas rutas, no su nivel medio (Hip. sobre la causa).
- **SP → RJ** combina volumen alto (8.048 pedidos entregados, la 2.ª ruta) y retrasos altos: es la 2.ª ruta por número de entregas tardías, después de SP → SP.

**H10. La puntualidad se deteriora en picos concretos, y no por un cambio en la mezcla de pedidos** (H; causa: Hip.)
- **Global:** retrasos del 6,78 % (6.533 / 96.386 en G′). La sensibilidad a la población es pequeña: 6,77 % en A, 6,85 % en G y 6,56 % en E.
- **Picos:** en noviembre de 2017, febrero de 2018 y marzo de 2018, 3.158 / 20.846 = **15,15 %**, frente a 3.372 / 75.277 = 4,48 % en el resto del periodo de tendencias.
- **Composición:** el efecto de la mezcla de pedidos es casi nulo, entre −0,01 y −0,04 pp de los 10,67 pp de diferencia (Fase 4). Los retrasos suben dentro de los grupos (estado del cliente, estado del vendedor, categoría y número de artículos), lo que apunta a la capacidad de transporte. No hay datos de transportistas para confirmarlo.

### 3.5 Satisfacción y experiencia logística

**H11. Las valoraciones de 1 estrella se concentran en pedidos tardíos o no completados** (A; asociación retrospectiva)

| Grupo de valoraciones (la más reciente de cada pedido) | Valoraciones | % de las 98.673 | Nota media | 1 estrella | % de las 11.366 de 1 estrella |
|---|---:|---:|---:|---:|---:|
| Respondida antes de recibir el pedido, con el plazo ya vencido | 4.430 | 4,49 % | 1,63 | 3.165 (71,44 % del grupo) | **27,8 %** [Derivada] |
| Pedido no completado, sin entrega registrada (`undelivered_overdue`, `not_shipped`, `unavailable`, `canceled`) | 2.835 | 2,87 % | — | 2.008 | **17,7 %** [Derivada] |
| Entrega tardía, valorada después | 1.907 | 1,93 % | 3,72 | 258 | 2,3 % [Derivada] |
| **Cualquier resultado distinto de puntual** | **9.222** | **9,35 %** | — | **5.444** | **47,9 %** [Derivada] |
| Entrega puntual, valorada después | 89.263 | 90,46 % | 4,29 | 5.896 | **51,9 %** [Derivada] |

Notas medias de los pedidos no completados (Fase 4): `undelivered_overdue` 2,00 (1.032 valoraciones) y `not_shipped` 1,46 (609).

**Cómo interpretar las cifras derivadas:**
- **Qué describen:** dónde están hoy las valoraciones de 1 estrella. No miden cuántas se evitarían mejorando la logística ni demuestran que el retraso las cause.
- **Por qué es retrospectivo:** el resultado de la entrega se conoce después de la valoración (selección retrospectiva), y solo se observa a quien valora.
- **Lo que la logística no explica:** más de la mitad (el 51,9 %) de las valoraciones de 1 estrella procede de entregas puntuales. Sus causas (producto, descripción, vendedor) no son observables en el dataset.
- **Reproducción:** las cifras se obtienen con `src/insights_check.py`, sección 6, a partir de `fact_reviews` (`is_latest_review = 1`) y `fact_orders` (`delivery_outcome`, `review_timing`, `promise_status_at_answer`).

**H12. Los pedidos con varios vendedores se valoran mucho peor, y la puntualidad no lo explica** (A; causa: Hip.)
- **Diferencia de nota:** 2,86 en los pedidos con varios vendedores frente a 4,21 en los de un vendedor y un artículo.
- **Se mantiene en entregas puntuales** valoradas después: 2,86 frente a 4,31.
- **Alcance limitado:** son 1.275 pedidos entregados, y su tasa de retraso registrada es baja.
- **Hipótesis:** entregas parciales que la fecha de entrega registrada no refleja.

### 3.6 Coste de transporte y pagos

**H13. El flete pesa mucho en los artículos baratos** (H)
- **En el GSV:** el flete es el 14,26 % del GSV.
- **Ratio flete / precio** (mediana): 0,73 en los artículos de hasta 25 BRL y 0,03 en los de más de 1.000 BRL.
- **Flete mayor que el precio:** en 4.008 de los 110.197 artículos entregados (el 3,64 %).
- **Lo que no se puede medir:** el efecto sobre la conversión, porque no hay datos de visitas ni de carritos.

**H14. La tarjeta de crédito y el pago a plazos son la norma** (H)
- **Tarjeta de crédito:** el 73,92 % de los registros de pago (76.795 de 103.886) y el 78,34 % del importe pagado.
- **Plazos:** el 66,85 % de los pagos con tarjeta (51.338 de 76.793 con cuotas válidas), con una mediana de 3 cuotas.
- **Un solo pago:** el 97,02 % de los pedidos tiene un único registro de pago.
- **Límite del dato:** los pagos no se pueden atribuir a productos ni a vendedores, así que no permiten recomendaciones de financiación por categoría.

---

## 4. Problemas, riesgos y oportunidades

| Tipo | Síntesis | Hallazgos |
|---|---|---|
| Problema | Caída de 2018 concentrada en cuatro categorías y en todos los estados con volumen suficiente salvo SP (las variaciones de los estados con menos de 300 pedidos no se interpretan), sin causa identificada | H2 |
| Problema | Insatisfacción concentrada en pedidos con el plazo vencido y en pedidos no completados | H11 |
| Problema | Retrasos en temporada alta y en la cola de rutas largas o hacia el Nordeste y RJ | H8, H9, H10 |
| Riesgo | Dependencia de 297 vendedores, 18 categorías y del 10 % de pedidos de mayor importe | H3, H4, H5 |
| Riesgo | Pedidos con varios vendedores con mala experiencia no explicada | H12 |
| Oportunidad | Retención: partir de casi cero hace que cualquier mejora pese | H6 |
| Oportunidad | Categorías en crecimiento (`health_beauty`, `housewares`, `watches_gifts`) | H2, H4 |
| Oportunidad | Coste del flete en artículos baratos | H13 |

---

## 5. Recomendaciones priorizadas

**Criterios de prioridad:**
- impacto potencial respaldado por las cifras;
- esfuerzo estimado (cualitativo);
- nivel de evidencia.

**Valores de partida.** Cada KPI tiene un valor de partida calculado en este proyecto. La mayoría se pueden seguir en el dashboard. No se estiman ROI ni beneficios: el dataset no tiene costes, márgenes ni conversión.

| # | Recomendación | Hallazgos | KPI y valor de partida | Datos necesarios para medir el impacto | Impacto / esfuerzo / evidencia | Prioridad |
|---|---|---|---|---|---|---|
| R1 | **Aviso proactivo y nueva fecha estimada** cuando un pedido está a punto de superar su plazo sin entregarse. Piloto con grupo de control | H10, H11 | Valoraciones emitidas con el plazo vencido: 4.430 (4,49 %), nota 1,63; 27,8 % de las de 1 estrella | Registro de avisos enviados y prueba A/B: la asociación actual es retrospectiva | Alto / bajo-medio / A | **1** |
| R2 | **Diagnóstico de la caída de 2018 por vendedor** en `computers_accessories`, `sports_leisure`, `electronics` y `cool_stuff`, y por qué crecen las categorías que compensan | H2, H5 | Pedidos de mayo-agosto frente a enero-abril de 2018: −8,18 %; esas cuatro categorías suman el 107,9 % | Altas y bajas de vendedores, surtido y precios por periodo | Alto / bajo / H (la causa es Hip.) | **1** |
| R3 | **Plan de capacidad para la temporada alta** (noviembre; febrero-marzo), con seguimiento semanal de la tasa de retraso y del percentil 90 por ruta | H10 | Retrasos en picos: 15,15 %, frente a 4,48 % | Datos de transportistas y capacidad, para atribuir la causa | Alto / medio / H (la causa es Hip.) | **1** |
| R4 | **Seguimiento diario de pedidos atascados** (`not_shipped`, `unavailable`, `undelivered_overdue`) con escalado al vendedor | H11 | Pedidos no completados: 2.963 / 99.441 = 2,98 %; 17,7 % de las valoraciones de 1 estrella | Motivo de cancelación e indisponibilidad (no registrado) | Medio / bajo / H | **2** |
| R5 | **Gestión del rendimiento de vendedores:** alertas para los de mayor retraso (con intervalo de Wilson) y gestión de cuentas clave para los 297 principales | H5 | 415 vendedores elegibles; peor tasa: 30,56 % (22 / 72); el 10 % superior genera el 67,11 % de los ingresos | Ninguno adicional para el seguimiento; para el impacto, la evolución tras la intervención | Medio / bajo / H | **2** |
| R6 | **Investigar la variabilidad del plazo de entrega** por transportista y por tramo en las rutas con cola de retrasos (SP → RJ, SP → BA, Nordeste), contrastando los resultados con información de los transportistas. Hipótesis: el problema es la variabilidad, no el nivel medio del plazo. **Con la evidencia disponible no se recomienda cambiar las fechas prometidas** | H8, H9 | SP → RJ: 14,26 %, percentil 90 de +5 días; 10 estados con el percentil 90 después de la fecha prometida | Transportista y eventos de seguimiento del envío | Medio-alto / medio / Hip. | **2** |
| R7 | **Piloto de segunda compra** para clientes nuevos, centrado en los primeros 30 días (la mediana de recompra es de 29) | H6 | Retención del mes siguiente: 0,48 % (420 / 86.950); recompra en otro día: 2,11 % | Campañas, contactos y coste por cliente; grupo de control | Medio-alto / medio / H (el efecto es Hip.) | **2** |
| R8 | **Diagnóstico de los pedidos con varios vendedores** (entregas parciales), antes de cambiar el proceso | H12 | Nota de 2,86 frente a 4,21; 1.275 pedidos entregados | Fechas de entrega por vendedor dentro del pedido y texto de las valoraciones | Medio en el segmento / bajo / A | **3** |
| R9 | **Probar un umbral de envío gratuito o la agrupación** de artículos baratos | H13 | Flete / precio: 0,73 en artículos de hasta 25 BRL; 3,64 % de artículos con más flete que precio | Conversión y abandono de carrito, coste real del envío | Incierto / medio / H (el efecto es Hip.) | **3** |
| R10 | **Línea piloto de captación de vendedores en el Norte y el Nordeste**, en categorías con mucha demanda interestatal, para evaluar si la proximidad reduce flete y retrasos | H7, H8 | Vendedores en SP: 59,74 %; artículos entre estados: 63,82 %; retrasos entre estados: 8,14 % frente a 4,56 % | Coste de captación, demanda local por categoría y resultados del piloto frente a un control | Potencialmente alto / alto / **Hip.** | **3** |

**Sin recomendación sobre los pagos** (H14): mantener la oferta de plazos. Los datos no permiten atribuir efectos de la financiación.

**Matriz de priorización:**

| | Esfuerzo bajo | Esfuerzo medio-alto |
|---|---|---|
| **Impacto alto** | R1, R2 (actuar ya) | R3 (planificar ya); R10 (piloto a largo plazo) |
| **Impacto medio** | R4, R5, R8 (mejoras rápidas) | R6 (investigación); R7, R9 (validar antes de escalar) |

---

## 6. Hoja de ruta

| Horizonte | Acciones | Hito de seguimiento |
|---|---|---|
| **0-3 meses** | R1 (piloto de avisos), R2 (diagnóstico de 2018), R4 (pedidos atascados), R5 (alertas de vendedores), preparación de R3 antes de noviembre | Diagnóstico de 2018 presentado; piloto de avisos en marcha con grupo de control |
| **3-6 meses** | R3 en la temporada alta, R6 (validación con datos de transportistas), R7 (piloto de segunda compra), R8 | Retrasos en picos frente al 15,15 %; retención del mes siguiente frente al 0,48 % |
| **6-12 meses** | Escalar lo que funcione en R1 y R7; cerrar la investigación de R6 con datos de transportistas; R9 (prueba de flete); R10 (piloto de vendedores) | Comparación de los KPI de la sección 5 con su valor de partida y repetición del análisis de la temporada alta |

---

## 7. Limitaciones y riesgos de interpretación

- **Causalidad.** Los datos son observacionales. Distancia, rutas, varios vendedores y satisfacción son asociaciones con posibles factores de confusión (región, categoría, vendedor, transportista).
- **Satisfacción:**
  - selección retrospectiva: el resultado de la entrega se conoce después de valorar;
  - solo se observa a quien valora;
  - las cifras derivadas describen la distribución actual, no reducciones potenciales.
- **Base temporal:**
  - el crecimiento interanual parte del arranque de 2017;
  - solo hay una temporada alta completa;
  - 2018 se apoya en 8 meses, y el desglose compara dos cuatrimestres sin un año anterior comparable para descartar estacionalidad.
- **Desglose de 2018:**
  - los porcentajes de estados y categorías con menos de 300 pedidos en enero-abril no se interpretan;
  - por categoría, los pedidos con varias categorías cuentan en cada una;
  - `unknown` agrupa los 610 productos sin categoría en el dataset original.
- **Recurrencia:** unos 20 meses de datos, un solo canal y la persona definida por `customer_unique_id`. La retención real puede estar infraestimada.
- **Plazos:** la diferencia por estado y ruta usa la población E, que excluye las entregas de más de 60 días. La cola real es algo más larga.
- **Datos ausentes:** costes, márgenes, visitas, conversión, campañas, transportistas y motivos de cancelación. Ninguna recomendación tiene un impacto económico cuantificable con este dataset.
- **Representatividad:** no consta que el dataset contenga todos los pedidos de Olist, y los resultados globales están dominados por SP.

---

## 8. Preguntas abiertas y próximos análisis

1. **Caída de 2018:** ¿se explica por la salida o la menor actividad de vendedores concretos en `computers_accessories`, `sports_leisure`, `electronics` y `cool_stuff`? Requiere un análisis por vendedor, fuera del alcance acordado.
2. **Estacionalidad:** ¿la caída de mayo-agosto es estacional? Requiere más de un año comparable.
3. **Picos logísticos:** ¿qué transportistas y tramos los explican? Requiere datos de transporte.
4. **Pedidos con varios vendedores:** ¿hay entregas parciales? Requiere fechas por vendedor y el texto de las valoraciones.
5. **Insatisfacción con entrega puntual:** ¿qué causa las valoraciones de 1 estrella de pedidos puntuales? Requiere un análisis de texto de los comentarios, no incluido en el proyecto.
6. **Otras preguntas abiertas de la Fase 4:** ¿el Product AOV más alto del Norte y el Nordeste se explica por la categoría? ¿Cómo varía el uso de cuotas por categoría y estado?

---

## 9. Trazabilidad de las cifras

`python src/insights_check.py` recalcula desde las exportaciones las 392 cifras de este informe y muestra el resultado de cada una. Con `--details` imprime además las tablas completas de los análisis nuevos.

| Sección del informe | Fuente original | Sección del script |
|---|---|---|
| 3.1 H1-H3 | EDA §3; SQL §5.1; dashboard §6.1 | 1. Ventas y crecimiento |
| 3.1 Desglose de 2018 | Nuevo (Fase 7) | 8. Desglose ene-abr → may-ago 2018 |
| 3.2 H4-H5 | SQL §5.3, §5.4 y §12.2 | 2. Categorías y vendedores |
| 3.3 H6 | EDA §3; SQL §5.2 y §12.1 | 3. Clientes |
| 3.4 H7-H8 | EDA §3; SQL §5.4, §12.3 y §12.4 | 4. Geografía, rutas y logística |
| 3.4 H9 (plazos por estado y ruta) | Nuevo (Fase 7), sobre las poblaciones E y G′ | 5. Puntualidad y plazos |
| 3.4 H10 | EDA §2-3; SQL §5.5 | 5. Puntualidad y plazos |
| 3.5 H11-H12 | EDA §3; SQL §5.6; reparto de 1 estrella nuevo (Fase 7) | 6. Satisfacción |
| 3.6 H13-H14 | EDA §3; SQL §5.3 y §5.5 | 7. Flete y pagos |

**Cifras citadas sin recalcular:** el efecto composición de los picos (entre −0,01 y −0,04 pp), que procede de la descomposición del EDA (Fase 4, §3). Las demás cifras se recalculan.

**Discrepancias detectadas al verificar.** Ninguna afecta a las conclusiones de las fases anteriores.

- **Artículos de 100 BRL o menos.** El EDA publica el 64,4 % de las unidades. El valor exacto es 64,34 %: el EDA sumó los porcentajes de tres tramos ya redondeados (12,25 + 22,72 + 29,38). Este informe no usa esa cifra.
- **Recompra "en otro día".** La definición aprobada clasifica a cada persona por la fecha de su **segundo** pedido entregado: 1.972 personas, el 2,11 %. Con otra definición, haber comprado en algún otro día, serían 2.015 (2,16 %): 43 personas hicieron su segundo pedido el mismo día y volvieron más tarde. Este informe mantiene la definición aprobada.
