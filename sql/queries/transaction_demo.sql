\set ON_ERROR_STOP on
-- Execute após carregar a base demo. As alterações são descartadas no final.
BEGIN;
SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":1}]') AS example_order \gset
SAVEPOINT before_cancel;
CALL shop.cancel_order(:example_order);
SELECT status FROM shop.sales_order WHERE order_id = :example_order;
ROLLBACK TO before_cancel;
SELECT status FROM shop.sales_order WHERE order_id = :example_order;
ROLLBACK;
