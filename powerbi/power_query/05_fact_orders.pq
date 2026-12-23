// fact_orders: Hecho cabecera: una fila por order_id (99.441). Origen vw_fact_orders_export: 34 columnas de fact_orders + 10 atributos validados (D1).
// Nombre de la consulta: fact_orders
let
    Source = Csv.Document(
        File.Contents(ExportsFolder & "\fact_orders.csv"),
        [Delimiter = ",", Columns = 44, Encoding = 65001, QuoteStyle = QuoteStyle.Csv]
    ),
    PromotedHeaders = Table.PromoteHeaders(Source, [PromoteAllScalars = true]),
    // El esquema debe coincidir exactamente con la exportación validada
    ExpectedColumns = {"order_id", "customer_id", "customer_unique_id", "purchase_date_key", "customer_zip_code_prefix", "customer_city", "customer_state", "customer_lat", "customer_lng", "order_status", "order_purchase_timestamp", "order_approved_at", "order_delivered_carrier_date", "order_delivered_customer_date", "order_estimated_delivery_date", "delivery_time_days", "estimated_delivery_time_days", "delivery_delay_days", "is_late_delivery", "delivery_outcome", "has_inconsistent_dates", "has_minor_date_inconsistency", "has_major_date_inconsistency", "has_status_inconsistency", "is_long_delivery", "is_logistically_valid", "is_in_trend_period", "rule_delivery_before_carrier", "rule_delivery_before_approval", "rule_delivery_before_purchase", "in_population_a", "in_population_g_prime", "in_population_g", "in_population_e", "items_count", "sellers_count", "is_single_seller", "shipping_scope", "distance_km", "distance_band", "distance_band_order", "review_timing", "promise_status_at_answer", "main_payment_type"},
    CheckedSchema =
        if Table.ColumnNames(PromotedHeaders) = ExpectedColumns then PromotedHeaders
        else error Error.Record("Schema", "Las columnas de fact_orders.csv no coinciden con la exportación validada"),
    // Un campo vacío del CSV es un NULL de SQLite (no evaluable): se conserva como null, nunca como 0 ni como texto vacío
    EmptyToNull = Table.TransformColumns(CheckedSchema, List.Transform(ExpectedColumns, (column) => {column, each if _ = "" then null else _})),
    // Tipos explícitos con configuración regional en-US (punto decimal, fechas ISO)
    TypedColumns = Table.TransformColumnTypes(
        EmptyToNull,
        {
            {"order_id", type text},
            {"customer_id", type text},
            {"customer_unique_id", type text},
            {"purchase_date_key", type date},
            {"customer_zip_code_prefix", type text},
            {"customer_city", type text},
            {"customer_state", type text},
            {"customer_lat", type number},
            {"customer_lng", type number},
            {"order_status", type text},
            {"order_purchase_timestamp", type datetime},
            {"order_approved_at", type datetime},
            {"order_delivered_carrier_date", type datetime},
            {"order_delivered_customer_date", type datetime},
            {"order_estimated_delivery_date", type datetime},
            {"delivery_time_days", Int64.Type},
            {"estimated_delivery_time_days", Int64.Type},
            {"delivery_delay_days", Int64.Type},
            {"is_late_delivery", Int64.Type},
            {"delivery_outcome", type text},
            {"has_inconsistent_dates", Int64.Type},
            {"has_minor_date_inconsistency", Int64.Type},
            {"has_major_date_inconsistency", Int64.Type},
            {"has_status_inconsistency", Int64.Type},
            {"is_long_delivery", Int64.Type},
            {"is_logistically_valid", Int64.Type},
            {"is_in_trend_period", Int64.Type},
            {"rule_delivery_before_carrier", Int64.Type},
            {"rule_delivery_before_approval", Int64.Type},
            {"rule_delivery_before_purchase", Int64.Type},
            {"in_population_a", Int64.Type},
            {"in_population_g_prime", Int64.Type},
            {"in_population_g", Int64.Type},
            {"in_population_e", Int64.Type},
            {"items_count", Int64.Type},
            {"sellers_count", Int64.Type},
            {"is_single_seller", Int64.Type},
            {"shipping_scope", type text},
            {"distance_km", type number},
            {"distance_band", type text},
            {"distance_band_order", Int64.Type},
            {"review_timing", type text},
            {"promise_status_at_answer", type text},
            {"main_payment_type", type text}
        },
        "en-US"
    ),
    // Columna de presentación: Grupo de estado del pedido (misma regla que q1_4)
    AddedStatusGroup = Table.AddColumn(TypedColumns, "status_group", each if [order_status] = "delivered" then "Delivered" else if List.Contains({"canceled", "unavailable"}, [order_status]) then "Canceled or unavailable" else "In progress or no delivery recorded", type text),
    // Columna de presentación: Artículos por pedido agrupados (1, 2, 3, 4+); nulo en los 775 pedidos sin artículos
    AddedItemsGroup = Table.AddColumn(AddedStatusGroup, "items_group", each if [items_count] = null then null else if [items_count] >= 4 then "4+" else Text.From([items_count]), type text)
in
    AddedItemsGroup
