CREATE FUNCTION shop.apply_stock_movement() RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog, pg_temp
AS $$
DECLARE
    item_quantity integer;
BEGIN
    IF TG_OP <> 'INSERT' THEN
        RAISE EXCEPTION 'A movimentação de estoque é imutável' USING ERRCODE = '23514';
    END IF;

    IF NEW.order_id IS NOT NULL THEN
        SELECT quantity INTO item_quantity
        FROM shop.order_item
        WHERE order_id = NEW.order_id AND product_id = NEW.product_id;
        IF FOUND AND NEW.delta <> (CASE WHEN NEW.kind = 'sale'
                                      THEN -item_quantity ELSE item_quantity END) THEN
            RAISE EXCEPTION 'Movimentação diverge da quantidade do item' USING ERRCODE = '23514';
        END IF;
    END IF;

    -- UPDATE bloqueia a linha e reavalia o predicado após esperar outro escritor.
    UPDATE shop.product
    SET stock_on_hand = stock_on_hand + NEW.delta
    WHERE product_id = NEW.product_id AND stock_on_hand::bigint + NEW.delta >= 0;

    IF NOT FOUND THEN
        IF NOT EXISTS (SELECT FROM shop.product WHERE product_id = NEW.product_id) THEN
            RAISE EXCEPTION 'Produto inexistente' USING ERRCODE = '23503';
        END IF;
        RAISE EXCEPTION 'Estoque insuficiente para o produto %', NEW.product_id
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER apply_stock_movement
BEFORE INSERT OR UPDATE OR DELETE ON shop.stock_movement
FOR EACH ROW EXECUTE FUNCTION shop.apply_stock_movement();
