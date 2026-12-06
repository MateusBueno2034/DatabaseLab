\set ON_ERROR_STOP on
BEGIN;
LOCK TABLE shop.customer, shop.category, shop.supplier IN SHARE ROW EXCLUSIVE MODE;
DO $$
BEGIN
    IF EXISTS (SELECT FROM shop.customer) OR EXISTS (SELECT FROM shop.category)
        OR EXISTS (SELECT FROM shop.supplier) THEN
        RAISE EXCEPTION 'Carregue os dados fictícios em um banco de negócio vazio';
    END IF;
END;
$$;

INSERT INTO shop.category (category_id, name) OVERRIDING SYSTEM VALUE
VALUES (1, 'Casa'), (2, 'Tecnologia'), (3, 'Lazer');
INSERT INTO shop.category (category_id, parent_id, name) OVERRIDING SYSTEM VALUE
VALUES (4, 1, 'Organização'), (5, 2, 'Acessórios'), (6, 3, 'Jogos');
ALTER TABLE shop.category ALTER category_id RESTART WITH 7;

INSERT INTO shop.customer (customer_id, name, email, created_at) OVERRIDING SYSTEM VALUE
SELECT n, 'Pessoa Fictícia ' || n, 'cliente' || n || '@example.test',
       timestamptz '2024-12-01 00:00 UTC'
FROM generate_series(1, :customers) AS g(n);
ALTER TABLE shop.customer ALTER customer_id RESTART WITH :next_customer;

INSERT INTO shop.address (address_id, customer_id, street, city, state, postal_code)
OVERRIDING SYSTEM VALUE
SELECT n, n, 'Via Fictícia ' || n, 'Cidade Laboratório', 'GO', lpad(n::text, 8, '0')
FROM generate_series(1, :customers) AS g(n);
ALTER TABLE shop.address ALTER address_id RESTART WITH :next_customer;

INSERT INTO shop.product (
    product_id, category_id, sku, name, list_price, unit_cost, reorder_point, active
) OVERRIDING SYSTEM VALUE
SELECT n, 4 + n % 3, 'LAB-' || lpad(n::text, 5, '0'), 'Produto Fictício ' || n,
       10 + n % 101 + 0.90, 4 + n % 51 + 0.25, 5, n <> :products
FROM generate_series(1, :products) AS g(n);
ALTER TABLE shop.product ALTER product_id RESTART WITH :next_product;

INSERT INTO shop.supplier (supplier_id, code, name) OVERRIDING SYSTEM VALUE
SELECT n, 'SUP-' || n, 'Fornecedor Fictício ' || n FROM generate_series(1, 12) AS g(n);
ALTER TABLE shop.supplier ALTER supplier_id RESTART WITH 13;

INSERT INTO shop.supplier_product (supplier_id, product_id, quoted_cost, lead_days)
SELECT 1 + (p.product_id + alt.n) % 12, p.product_id,
       p.unit_cost + alt.n, 2 + (p.product_id + alt.n) % 10
FROM shop.product AS p CROSS JOIN generate_series(0, 1) AS alt(n);

-- Os últimos três SKUs ficam fora das vendas e dos recebimentos.
INSERT INTO shop.stock_movement (product_id, kind, delta, moved_at)
SELECT product_id, 'receipt', 12 * (:orders / (:products - 3) + 1),
       timestamptz '2024-12-20 00:00 UTC'
FROM shop.product WHERE product_id <= :products - 3;
INSERT INTO shop.stock_movement (product_id, kind, delta, moved_at)
VALUES (:products - 1, 'receipt', 3, timestamptz '2024-12-20 00:00 UTC');
UPDATE shop.product SET reorder_point = 6 WHERE product_id = :products - 1;

-- Importação de histórico sintético. O diário de estoque continua passando pelo trigger.
INSERT INTO shop.sales_order (order_id, customer_id, address_id, ordered_at, status)
OVERRIDING SYSTEM VALUE
SELECT n, 1 + (n - 1) % :customers, 1 + (n - 1) % :customers,
       timestamptz '2025-01-01 00:00 UTC' + (n % 730) * interval '1 day' + (n % 1440) * interval '1 minute',
       CASE WHEN n % 31 = 0 THEN 'pending' WHEN n % 19 = 0 THEN 'cancelled'
            WHEN n % 4 = 0 THEN 'paid' ELSE 'shipped' END
FROM generate_series(1, :orders) AS g(n);
ALTER TABLE shop.sales_order ALTER order_id RESTART WITH :next_order;

INSERT INTO shop.order_item (order_id, product_id, quantity, unit_price, unit_cost)
SELECT o.order_id, p.product_id, 1 + (o.order_id + slot.n) % 3, p.list_price, p.unit_cost
FROM shop.sales_order AS o
CROSS JOIN generate_series(0, 1) AS slot(n)
JOIN shop.product AS p ON p.product_id = 1 + (o.order_id + slot.n) % (:products - 3);

INSERT INTO shop.stock_movement (product_id, order_id, kind, delta, moved_at)
SELECT i.product_id, i.order_id, 'sale', -i.quantity, o.ordered_at
FROM shop.order_item AS i JOIN shop.sales_order AS o USING (order_id);
INSERT INTO shop.stock_movement (product_id, order_id, kind, delta, moved_at)
SELECT i.product_id, i.order_id, 'return', i.quantity, o.ordered_at + interval '1 hour'
FROM shop.order_item AS i JOIN shop.sales_order AS o USING (order_id)
WHERE o.status = 'cancelled';

INSERT INTO shop.payment (order_id, reference, amount, method, status, recorded_at)
SELECT o.order_id, 'PAY-' || o.order_id, sum(i.quantity * i.unit_price),
       CASE WHEN o.order_id % 2 = 0 THEN 'pix' ELSE 'card' END,
       CASE WHEN o.status = 'pending' THEN 'failed' ELSE 'captured' END,
       o.ordered_at + interval '15 minutes'
FROM shop.sales_order AS o JOIN shop.order_item AS i USING (order_id)
WHERE o.status <> 'cancelled'
GROUP BY o.order_id;

INSERT INTO shop.delivery (order_id, tracking_code, shipped_at, delivered_at)
SELECT order_id, 'SHIP-' || order_id, ordered_at + interval '1 day',
       CASE WHEN order_id % 5 <> 0 THEN ordered_at + interval '3 days' END
FROM shop.sales_order WHERE status = 'shipped';

SET LOCAL ROLE lab_admin;
REFRESH MATERIALIZED VIEW shop.monthly_revenue;
COMMIT;
ANALYZE;
