CREATE VIEW shop.catalog AS
SELECT p.product_id, p.sku, p.name AS product, c.name AS category,
       p.list_price, p.stock_on_hand, p.reorder_point
FROM shop.product AS p
JOIN shop.category AS c USING (category_id)
WHERE p.active;

CREATE VIEW shop.order_summary AS
SELECT o.order_id, o.customer_id, o.ordered_at, o.status,
       coalesce(sum(i.quantity * i.unit_price), 0) AS total
FROM shop.sales_order AS o
LEFT JOIN shop.order_item AS i USING (order_id)
GROUP BY o.order_id;
