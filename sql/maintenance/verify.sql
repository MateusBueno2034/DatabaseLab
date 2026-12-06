\set ON_ERROR_STOP on
DO $$
BEGIN
    IF 0 < (
        SELECT count(*) FROM shop.product AS p
        LEFT JOIN (
            SELECT product_id, sum(delta) AS balance FROM shop.stock_movement GROUP BY product_id
        ) AS m USING (product_id)
        WHERE p.stock_on_hand <> coalesce(m.balance, 0)
    ) THEN
        RAISE EXCEPTION 'Saldo diverge do diário';
    END IF;

    IF 0 < (
        SELECT count(*) FROM shop.order_item AS i
        JOIN shop.sales_order AS o USING (order_id)
        LEFT JOIN shop.stock_movement AS s ON (s.order_id, s.product_id) = (i.order_id, i.product_id)
                                          AND s.kind = 'sale'
        LEFT JOIN shop.stock_movement AS r ON (r.order_id, r.product_id) = (i.order_id, i.product_id)
                                          AND r.kind = 'return'
        WHERE s.delta IS DISTINCT FROM -i.quantity
           OR (o.status = 'cancelled' AND r.delta IS DISTINCT FROM i.quantity)
           OR (o.status <> 'cancelled' AND r.movement_id IS NOT NULL)
    ) THEN
        RAISE EXCEPTION 'Movimentação incompatível com item ou estado do pedido';
    END IF;

    IF 0 < (
        SELECT count(*) FROM shop.sales_order AS o
        JOIN shop.order_summary AS s USING (order_id)
        LEFT JOIN (
            SELECT order_id, min(amount) AS min_amount, max(amount) AS max_amount,
                   count(*) FILTER (WHERE status = 'captured') AS captures
            FROM shop.payment GROUP BY order_id
        ) AS p USING (order_id)
        LEFT JOIN shop.delivery AS d ON d.order_id = o.order_id
        WHERE s.total <= 0
           OR p.min_amount <> s.total OR p.max_amount <> s.total
           OR coalesce(p.captures, 0) <> CASE WHEN o.status IN ('paid', 'shipped') THEN 1 ELSE 0 END
           OR (o.status = 'shipped') <> (d.order_id IS NOT NULL)
    ) THEN
        RAISE EXCEPTION 'Pedido, pagamento ou entrega inconsistente';
    END IF;

    IF NOT has_schema_privilege('lab_admin', 'shop', 'CREATE')
       OR NOT has_function_privilege('lab_operator', 'shop.place_order(bigint,bigint,jsonb)', 'EXECUTE')
       OR has_table_privilege('lab_operator', 'shop.product', 'UPDATE')
       OR NOT has_table_privilege('lab_analyst', 'shop.monthly_revenue', 'SELECT')
       OR has_table_privilege('lab_analyst', 'shop.customer', 'SELECT')
       OR NOT has_table_privilege('lab_reader', 'shop.catalog', 'SELECT')
       OR has_schema_privilege('lab_reader', 'public', 'USAGE')
       OR has_database_privilege('lab_reader', current_database(), 'TEMP') THEN
        RAISE EXCEPTION 'ACL de banco, schema, tabela ou rotina divergente';
    END IF;
END;
$$;
SELECT 'Saldos, vendas, pagamentos, entregas e privilégios consistentes.' AS verification;
