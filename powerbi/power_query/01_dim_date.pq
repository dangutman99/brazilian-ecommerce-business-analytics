// dim_date: Dimensión de fechas: un día natural (800 filas, 2016-09-04 a 2018-11-12). Se marca como tabla de fechas por date_key.
// Nombre de la consulta: dim_date
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\dim_date.csv"),
        [Delimiter = ",", Columns = 10, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"date_key", "year", "quarter", "month", "year_month", "day", "day_of_week", "day_name", "is_weekend", "is_in_trend_period"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de dim_date.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"date_key", type date},
            {"year", Int64.Type},
            {"quarter", Int64.Type},
            {"month", Int64.Type},
            {"year_month", type text},
            {"day", Int64.Type},
            {"day_of_week", Int64.Type},
            {"day_name", type text},
            {"is_weekend", Int64.Type},
            {"is_in_trend_period", Int64.Type}
        },
        "en-US"
    ),
    // Columna de presentación: Etiqueta del periodo de tendencias (D1) para el segmentador de periodo
    AddedAnalysisPeriod = Table.AddColumn(TypedColumns, "analysis_period", each if [is_in_trend_period] = 1 then "Trend window (Jan 2017 – Aug 2018)" else "Outside trend window", type text)
in
    AddedAnalysisPeriod
