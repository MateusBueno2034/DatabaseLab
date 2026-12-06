CREATE FUNCTION shop.place_order(
    p_customer_id bigint, p_address_id bigint, p_items jsonb
) RETURNS bigint
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    new_order_id bigint;
    item record;
    sold_product shop.product%ROWTYPE;
    total numeric := 0;
BEGIN
    IF p_items IS NULL OR jsonb_typeof(p_items) <> 'array' THEN
        RAISE EXCEPTION 'Informe uma lista de itens' USING ERRCODE = '22023';
    END IF;
    IF jsonb_array_length(p_items) NOT BETWEEN 1 AND 100 THEN
        RAISE EXCEPTION 'O pedido deve ter de 1 a 100 itens' USING ERRCODE = '22023';
    END IF;

    INSERT INTO shop.sales_order (customer_id, address_id)
    VALUES (p_customer_id, p_address_id)
    RETURNING order_id INTO new_order_id;

    -- Uma ordem global de bloqueios evita interbloqueios entre carrinhos.
    FOR item IN
        SELECT product_id, quantity
        FROM jsonb_to_recordset(p_items) AS line(product_id bigint, quantity integer)
        ORDER BY product_id
    LOOP
        IF item.quantity IS NULL OR item.quantity <= 0 OR item.product_id IS NULL THEN
            RAISE EXCEPTION 'Informe produto e quantidade positiva' USING ERRCODE = '22023';
        END IF;
        SELECT * INTO sold_product
        FROM shop.product
        WHERE product_id = item.product_id AND active
        FOR NO KEY UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Produto % indisponível', item.product_id USING ERRCODE = '22023';
        END IF;

        total := total + item.quantity * sold_product.list_price;
        IF total > 9999999999.99 THEN
            RAISE EXCEPTION 'Total excede o limite monetário' USING ERRCODE = '22003';
        END IF;

        INSERT INTO shop.order_item (order_id, product_id, quantity, unit_price, unit_cost)
        VALUES (new_order_id, item.product_id, item.quantity,
                sold_product.list_price, sold_product.unit_cost);
        INSERT INTO shop.stock_movement (order_id, product_id, kind, delta)
        VALUES (new_order_id, item.product_id, 'sale', -item.quantity);
    END LOOP;
    RETURN new_order_id;
END;
$$;
