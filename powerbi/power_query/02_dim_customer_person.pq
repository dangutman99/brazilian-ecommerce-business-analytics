// dim_customer_person: Dimensión de personas: una fila por customer_unique_id (96.096). Atributos de recurrencia y cohorte históricos.
// Nombre de la consulta: dim_customer_person
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\dim_customer_person.csv"),
        [Delimiter = ",", Columns = 11, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"customer_unique_id", "customer_records", "delivered_orders", "has_delivered_order", "first_delivered_purchase_date", "cohort_month", "is_repeat_customer", "days_to_second_purchase", "is_same_day_repeat", "is_other_day_repeat", "has_multiple_customer_locations"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de dim_customer_person.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"customer_unique_id", type text},
            {"customer_records", Int64.Type},
            {"delivered_orders", Int64.Type},
            {"has_delivered_order", Int64.Type},
            {"first_delivered_purchase_date", type date},
            {"cohort_month", type text},
            {"is_repeat_customer", Int64.Type},
            {"days_to_second_purchase", Int64.Type},
            {"is_same_day_repeat", Int64.Type},
            {"is_other_day_repeat", Int64.Type},
            {"has_multiple_customer_locations", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
