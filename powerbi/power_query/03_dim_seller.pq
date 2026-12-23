// dim_seller: Dimensión de vendedores: una fila por seller_id (3.095).
// Nombre de la consulta: dim_seller
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\dim_seller.csv"),
        [Delimiter = ",", Columns = 8, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"seller_id", "seller_zip_code_prefix", "seller_city", "seller_state", "seller_lat", "seller_lng", "was_city_corrected", "was_city_set_unknown"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de dim_seller.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"seller_id", type text},
            {"seller_zip_code_prefix", type text},
            {"seller_city", type text},
            {"seller_state", type text},
            {"seller_lat", type number},
            {"seller_lng", type number},
            {"was_city_corrected", Int64.Type},
            {"was_city_set_unknown", Int64.Type}
        },
        "en-US"
    )
in
    TypedColumns
