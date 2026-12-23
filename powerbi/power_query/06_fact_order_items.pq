// fact_order_items: Hecho de artículos: una fila por order_id + order_item_id (112.650). Única fuente de ingresos (D2).
// Nombre de la consulta: fact_order_items
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\fact_order_items.csv"),
        [Delimiter = ",", Columns = 8, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"order_id", "order_item_id", "product_id", "seller_id", "shipping_limit_date", "price", "freight_value", "is_shipping_limit_outlier"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de fact_order_items.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"order_id", type text},
            {"order_item_id", Int64.Type},
            {"product_id", type text},
            {"seller_id", type text},
            {"shipping_limit_date", type datetime},
            {"price", Currency.Type},
            {"freight_value", Currency.Type},
            {"is_shipping_limit_outlier", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
