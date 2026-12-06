CREATE PROCEDURE shop.receive_stock(p_product_id bigint, p_quantity integer)
LANGUAGE sql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
BEGIN ATOMIC
    INSERT INTO shop.stock_movement (product_id, kind, delta)
    VALUES (p_product_id, 'receipt', p_quantity);
END;

CREATE PROCEDURE shop.cancel_order(p_order_id bigint)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    order_status text;
    item record;
BEGIN
    SELECT status INTO order_status FROM shop.sales_order
    WHERE order_id = p_order_id FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pedido inexistente' USING ERRCODE = '22023';
    END IF;
    IF order_status = 'cancelled' THEN
        RETURN;
    END IF;
    IF order_status <> 'pending' THEN
        RAISE EXCEPTION 'Somente pedidos pendentes podem ser cancelados' USING ERRCODE = '23514';
    END IF;

    FOR item IN
        SELECT product_id, quantity FROM shop.order_item
        WHERE order_id = p_order_id ORDER BY product_id
    LOOP
        INSERT INTO shop.stock_movement (order_id, product_id, kind, delta)
        VALUES (p_order_id, item.product_id, 'return', item.quantity);
    END LOOP;

    UPDATE shop.sales_order SET status = 'cancelled' WHERE order_id = p_order_id;
END;
$$;

CREATE PROCEDURE shop.record_payment(
    p_order_id bigint, p_reference text, p_amount numeric, p_method text, p_status text
)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    order_status text;
    expected_amount numeric;
BEGIN
    SELECT status INTO order_status FROM shop.sales_order
    WHERE order_id = p_order_id FOR UPDATE;

    IF order_status IS DISTINCT FROM 'pending' THEN
        RAISE EXCEPTION 'O pagamento exige um pedido pendente' USING ERRCODE = '23514';
    END IF;

    SELECT sum(quantity * unit_price) INTO expected_amount
    FROM shop.order_item WHERE order_id = p_order_id;
    IF expected_amount IS NULL OR p_amount IS DISTINCT FROM expected_amount THEN
        RAISE EXCEPTION 'O valor deve corresponder ao total do pedido' USING ERRCODE = '23514';
    END IF;

    INSERT INTO shop.payment (order_id, reference, amount, method, status)
    VALUES (p_order_id, p_reference, p_amount, p_method, p_status);

    IF p_status = 'captured' THEN
        UPDATE shop.sales_order SET status = 'paid' WHERE order_id = p_order_id;
    END IF;
END;
$$;

CREATE PROCEDURE shop.ship_order(p_order_id bigint, p_tracking_code text)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    UPDATE shop.sales_order SET status = 'shipped'
    WHERE order_id = p_order_id AND status = 'paid';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Somente pedidos pagos podem ser enviados' USING ERRCODE = '23514';
    END IF;

    INSERT INTO shop.delivery (order_id, tracking_code)
    VALUES (p_order_id, p_tracking_code);
END;
$$;

CREATE PROCEDURE shop.confirm_delivery(p_order_id bigint)
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
BEGIN
    UPDATE shop.delivery SET delivered_at = coalesce(delivered_at, now())
    WHERE order_id = p_order_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pedido sem expedição' USING ERRCODE = '23514';
    END IF;
END;
$$;
