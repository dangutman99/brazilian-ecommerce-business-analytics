// Parámetro ExportsFolder: carpeta local de las exportaciones de la Fase 5 (data/analytics/exports), sin barra final.
// Power Query no admite rutas relativas: cada persona escribe aquí su ruta local al crear el parámetro
// (Inicio > Administrar parámetros). Ninguna consulta contiene rutas fijas: todas usan este parámetro.
// Nombre de la consulta: ExportsFolder
"C:\RUTA\LOCAL\brazilian-ecommerce-project\data\analytics\exports" meta [IsParameterQuery = true, Type = "Text", IsParameterQueryRequired = true]
