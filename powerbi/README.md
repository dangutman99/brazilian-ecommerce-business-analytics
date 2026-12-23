# Power BI: proyecto del dashboard (Fase 6)

El dashboard es un proyecto de Power BI Desktop (`olist_dashboard.pbip`): el modelo semántico está en TMDL y el informe, de seis páginas, en PBIR. **Todo se genera por código** a partir de las fuentes de esta carpeta, y se abre, actualiza, valida y captura con un solo comando. No hay que copiar scripts, crear relaciones, pegar medidas ni montar visuales a mano.

| Página | Pregunta |
|---|---|
| 1. Executive Overview | How is the business performing overall? |
| 2. Sales & Orders | How do orders, revenue and order value evolve? |
| 3. Customer Analytics | Who buys, do they return, and how fast does retention decay? |
| 4. Product & Seller Performance | Which categories and sellers concentrate revenue, and which sellers under-perform? |
| 5. Geography & Logistics | Where and when does delivery performance deteriorate? |
| 6. Payments & Customer Satisfaction | How do customers pay, and how satisfied are they? |

La documentación completa de páginas, visuales, medidas, filtros y validaciones está en [`reports/powerbi_dashboard_report.md`](../reports/powerbi_dashboard_report.md). Las capturas están en `reports/figures/powerbi/`.

## Uso

**Doble clic en `open_dashboard.cmd`**, o desde la raíz del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File powerbi\tools\open_dashboard.ps1
```

El comando:
1. comprueba que las 15 exportaciones existen y son idénticas a las validadas en la Fase 5 (SHA-256);
2. relee el modelo sin conexión con el serializador de Power BI Desktop;
3. abre el proyecto en una sesión nueva de Power BI Desktop;
4. indica la carpeta local de exportaciones al parámetro `ExportsFolder` y actualiza el modelo;
5. comprueba las cargas, las relaciones R1-R7, la tabla de fechas y el estado de las medidas (106 KPI y 31 de presentación);
6. ejecuta las validaciones VAL-01 a VAL-11 y las comprobaciones de interacción INT-01 a INT-03;
7. escribe `reports/powerbi_validation_report.md` y `reports/powerbi_validation_results.csv`.

Power BI Desktop queda abierto con los datos cargados y el dashboard listo para usar. Opciones:

| Opción | Efecto |
|---|---|
| `-Screenshots` | Captura las seis páginas en `reports/figures/powerbi/` |
| `-SkipValidation` | Solo abre y actualiza |
| `-CloseWhenDone` | Cierra Power BI Desktop al terminar, sin guardar |
| `-Restart` | Si el proyecto ya está abierto, lo cierra sin guardar y lo abre de nuevo |
| `-RebuildExports` | Si faltan exportaciones, las regenera con `src/sql_database.py` (requiere `data/processed/`) |
| `-ExportsFolder <ruta>` | Usa otra carpeta de exportaciones |
| `-OpenTimeoutSeconds <s>` | Tiempo máximo de apertura de Desktop antes de reintentar (420 s por defecto) |

Para volver a capturar las páginas de una sesión ya abierta (por ejemplo, tras cambiar el diseño y regenerar):

```powershell
powershell -ExecutionPolicy Bypass -File powerbi\tools\capture_pages.ps1 -ReloadReport
```

`-ReloadReport` recarga solo el informe desde disco, sin tocar el modelo ni los datos.

## Requisitos

- **Windows y Power BI Desktop**, en versión de Microsoft Store o de instalador. Validado con la 2.160.1151.0 (Store).
- **Windows PowerShell 5.1**, incluido en Windows. Los scripts usan las bibliotecas que trae Power BI Desktop (`Microsoft.PowerBI.Tabular.dll` y `Microsoft.PowerBI.AdomdClient.dll`) y su Bridge local. No se instala nada.
- **Python 3**, solo para regenerar el proyecto con `build_pbip.py`; usa únicamente la biblioteca estándar.
- **Exportaciones de la Fase 5** en `data/analytics/exports/`. No se versionan (`*.csv` está en `.gitignore`). Tras clonar, se obtienen con los notebooks de las fases 1-5 o con `-RebuildExports` si ya existe `data/processed/`.

## Estructura

```
powerbi/
├── open_dashboard.cmd                 # Lanzador: abrir, actualizar y validar
├── olist_dashboard.pbip               # Proyecto de Power BI (generado)
├── olist_dashboard.SemanticModel/     # Modelo semántico (generado)
│   ├── definition.pbism
│   ├── definition/                    # TMDL: model, expressions, relationships, tables/ (17 tablas)
│   └── DAXQueries/                    # VAL-01 … VAL-11 e INT-01 … INT-03 (pestañas de DAX query view)
├── olist_dashboard.Report/            # Informe PBIR (generado): 6 páginas, 107 visuales
│   ├── definition.pbir
│   ├── definition/pages/              # page.json y visuals/<visual>/visual.json por página
│   └── StaticResources/RegisteredResources/olist_portfolio_theme.json
├── power_query/                       # FUENTE: 16 consultas M y el parámetro ExportsFolder
├── dax/
│   ├── measures.dax                   # FUENTE: 106 medidas KPI (102 aprobadas + 4 de la entrega 2)
│   ├── display_measures.dax           # FUENTE: 31 medidas de texto: subtítulos, notas y tooltips de tarjetas (99 Display Labels)
│   ├── validation_queries.dax         # FUENTE: validaciones VAL-01 … VAL-11
│   ├── interaction_checks.dax         # FUENTE: comprobaciones de interacción INT-01 … INT-03
│   └── measure_catalog.md             # Inventario de medidas (generado)
├── theme/olist_portfolio_theme.json   # FUENTE: tema visual
├── docs/dashboard_specification.md    # Especificación aprobada de las 6 páginas
├── model/semantic_model.md            # Documentación del modelo: 17 tablas, relaciones, propiedades
├── validation/
│   ├── expected_loads.csv             # Filas esperadas por tabla (verificadas en SQLite)
│   └── expected_exports.sha256        # Huellas de las exportaciones validadas en la Fase 5
└── tools/
    ├── build_pbip.py                  # Genera el proyecto desde las fuentes
    ├── report_pages.py                # FUENTE: las 6 páginas (visuales, filtros, formato, interacciones)
    ├── convert_model.ps1              # TMSL → TMDL con el serializador de Power BI Desktop
    ├── open_dashboard.ps1             # Abre, actualiza, valida, captura e informa
    ├── capture_pages.ps1              # Captura las páginas de una sesión abierta
    └── PbiDesktop.psm1                # Conexión con Power BI Desktop (TOM, DAX, Bridge)
```

## Cómo se modifica el proyecto

Las carpetas `olist_dashboard.*`, el `.pbip` y `measure_catalog.md` **se generan**: se cambian las fuentes y se regenera.

```powershell
python powerbi\tools\build_pbip.py
```

El generador se detiene sin escribir nada si encuentra un problema:
- un script M sin tipos `en-US`, o con columnas que no coinciden con `ExpectedColumns`;
- un número de medidas KPI distinto de 106 (102 aprobadas en la entrega 1 + 4 aprobadas en la revisión de la entrega 2), medidas de presentación que no sean de texto, nombres duplicados o referencias a medidas inexistentes;
- una medida `Tooltip X` que no formatee `[X]` con el formato de `X` y la configuración regional en-US;
- una relación con columnas inexistentes;
- un visual que usa una tabla, columna o medida que no existe en el modelo;
- errores en la validación de TOM.

Si se guarda el proyecto desde Power BI Desktop, el TMDL y el PBIR se reescriben con el formato de Desktop, que es equivalente. La próxima ejecución de `build_pbip.py` vuelve a la definición de las fuentes. Cualquier cambio que se quiera conservar debe llevarse a las fuentes; el diseño de las páginas está en `tools/report_pages.py`.

## Parámetro `ExportsFolder`

Power Query no admite rutas relativas. El valor versionado es un marcador (`C:\set-by-open_dashboard\…`). `open_dashboard.ps1` escribe la ruta real (`<repositorio>\data\analytics\exports`) en `definition/expressions.tmdl` **solo mientras Power BI Desktop abre el proyecto**, y restaura el marcador en cuanto el modelo está cargado. La sesión de Desktop trabaja con la ruta local y el archivo versionado no cambia.

Se hace así, y no modificando solo el modelo ya abierto, porque entonces las consultas de Power Query de Desktop conservan el marcador. Desktop ofrece "aplicar cambios pendientes", y aceptarlo restauraría el marcador.

Si se guarda el proyecto desde Desktop, la ruta local quedará en `definition/expressions.tmdl`. Antes de versionar, conviene regenerar con `build_pbip.py`.

## Git

Cambio en `.gitignore` (sección *Power BI*), aprobado en la Fase 6:

```
**/.pbi/localSettings.json
**/.pbi/cache.abf
```

- `cache.abf` es la copia local de los datos del modelo. Puede pesar cientos de MB y se regenera al actualizar.
- `localSettings.json` guarda la configuración de cada usuario y equipo.

Son las dos exclusiones que Power BI Desktop recomienda para los proyectos PBIP. El resto del proyecto (TMDL, PBIR, consultas DAX y tema) es texto y se versiona. La carpeta del proyecto todavía no es un repositorio Git.

## Lo que requiere intervención manual

| Acción | Por qué no se automatiza |
|---|---|
| Disponer de las exportaciones tras clonar | Los datos no se versionan. Se regeneran con el código de las fases anteriores; `-RebuildExports` cubre el último paso |
| Revisar la interactividad: clics de filtrado cruzado, tooltips al pasar el ratón, cambio de selección en los segmentadores, desplegar las filas de la matriz de satisfacción | El Bridge solo captura imágenes estáticas. Lo que el motor calcula al aplicar cada filtro sí está comprobado con INT-01 a INT-03; la lista de comprobación manual está en el informe del dashboard |
| Guardar el `.pbix` final (*Archivo > Guardar como*), cuando se pida | Microsoft no permite convertir un PBIP en PBIX por código |
| Opcional: configuración regional de Power BI Desktop en inglés (EE. UU.) | El informe fija su configuración regional en inglés (`settings.locale = en-US`), así que números y fechas salen en inglés en cualquier equipo; solo el texto "Todas"/"All" de los segmentadores sigue el idioma de Desktop |

## Limitaciones conocidas

- **Bridge en vista previa.** Power BI Desktop Bridge se usa para localizar la ventana y capturar páginas. Si Microsoft lo cambiara, la actualización y la validación DAX seguirían funcionando a través del motor local.
- **Ventana ya abierta.** El comando no reutiliza una ventana con el proyecto abierto. En pruebas, recargar el modelo por el Bridge dejó Desktop bloqueado por cuadros de error, así que se usa `-Restart` o se cierra antes. La recarga solo del informe (`capture_pages.ps1 -ReloadReport`) sí funcionó.
- **Memoria.** Con poca memoria libre, la actualización y el renderizado tardan más, y Desktop puede quedarse parado en la pantalla de inicio (ocurrió dos veces en las pruebas, con unos 100-200 MB libres). Si no termina de abrir en 7 minutos (`-OpenTimeoutSeconds`), el comando cierra esa instancia y lo reintenta una vez. En todos los casos restaura el marcador de `ExportsFolder` en `expressions.tmdl`. Conviene cerrar otras aplicaciones antes de ejecutarlo.
- **Interrupción manual.** Si se interrumpe el comando a la fuerza mientras Desktop abre, `expressions.tmdl` puede quedar con la ruta local. `python powerbi\tools\build_pbip.py` lo regenera con el marcador.
- **Marts.** No responden a los segmentadores: son tablas desconectadas de periodo completo, con "(Full period)" en el título y sin interacciones desde los demás visuales.
- **Filtros de visual y `ALLSELECTED`.** Un filtro Top N o un filtro de medida aplicado al visual entra en `ALLSELECTED`. Por eso el Pareto de categorías no usa Top N y la tabla de vendedores no muestra `Seller Revenue Rank` (ver el informe del dashboard).
