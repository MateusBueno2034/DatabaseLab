REVOKE ALL ON SCHEMA shop FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA shop FROM PUBLIC;
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA shop FROM PUBLIC;
GRANT USAGE ON SCHEMA shop TO lab_operator, lab_analyst, lab_reader;

GRANT SELECT ON shop.customer, shop.address, shop.catalog, shop.order_summary TO lab_operator;
GRANT SELECT ON shop.catalog TO lab_analyst, lab_reader;
GRANT EXECUTE ON FUNCTION shop.place_order(bigint, bigint, jsonb) TO lab_operator;
GRANT EXECUTE ON PROCEDURE shop.receive_stock(bigint, integer),
    shop.cancel_order(bigint), shop.record_payment(bigint, text, numeric, text, text),
    shop.ship_order(bigint, text), shop.confirm_delivery(bigint) TO lab_operator;
