// mart_route_logistics: Mart desconectado (periodo completo): estado del vendedor × estado del cliente, pedidos con un único vendedor (408 filas).
// Nombre de la consulta: mart_route_logistics
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\mart_route_logistics.csv"),
        [Delimiter = ",", Columns = 12, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"seller_state", "customer_state", "is_same_state", "delivered_orders", "freight_revenue", "mean_order_freight", "median_order_freight", "late_orders_g_prime", "delivered_orders_g_prime", "late_rate_pct_g_prime", "orders_e", "median_delivery_days_e"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de mart_route_logistics.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"seller_state", type text},
            {"customer_state", type text},
            {"is_same_state", Int64.Type},
            {"delivered_orders", Int64.Type},
            {"freight_revenue", type number},
            {"mean_order_freight", type number},
            {"median_order_freight", type number},
            {"late_orders_g_prime", Int64.Type},
            {"delivered_orders_g_prime", Int64.Type},
            {"late_rate_pct_g_prime", type number},
            {"orders_e", Int64.Type},
            {"median_delivery_days_e", type number}
        },
        "en-US"
    ),
    // Columna de presentación: etiqueta de la ruta (estado del vendedor → estado del cliente).
    // Identifica cada fila del mart para el filtro Top N por volumen del visual 5.5; no cambia ningún valor.
    AddedRouteLabel = Table.AddColumn(TypedColumns, "route_label", each [seller_state] & " → " & [customer_state], type text)
in
    AddedRouteLabel
