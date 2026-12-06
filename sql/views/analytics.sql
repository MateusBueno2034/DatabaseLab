-- Uma linha por item de pedido com captura confirmada.
CREATE VIEW shop.sales_line AS
SELECT o.order_id, o.customer_id, i.product_id, i.quantity, p.recorded_at AS captured_at,
       i.quantity * i.unit_price AS gross_revenue,
       i.quantity * i.unit_cost AS historical_cost
FROM shop.payment AS p
JOIN shop.sales_order AS o USING (order_id)
JOIN shop.order_item AS i USING (order_id)
WHERE p.status = 'captured';

CREATE MATERIALIZED VIEW shop.monthly_revenue AS
SELECT date_trunc('month', captured_at AT TIME ZONE 'UTC')::date AS month,
       count(DISTINCT order_id) AS orders,
       sum(gross_revenue) AS revenue,
       sum(historical_cost) AS cost
FROM shop.sales_line
GROUP BY 1;
