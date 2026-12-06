\echo '05 | Produtos mais vendidos'
-- Ordena SKUs pela quantidade capturada e mantém empates dentro do ranking.
WITH totals AS (
    SELECT product_id, sum(quantity) AS units
    FROM shop.sales_line
    GROUP BY product_id
)
SELECT p.sku, t.units, dense_rank() OVER (ORDER BY t.units DESC) AS position
FROM totals AS t JOIN shop.product AS p USING (product_id)
ORDER BY position, p.sku
LIMIT 10;

\echo '06 | Clientes com maior faturamento'
-- Destaca clientes com pelo menos três pedidos pagos e omite dados pessoais.
SELECT customer_id, count(DISTINCT order_id) AS orders, sum(gross_revenue) AS revenue
FROM shop.sales_line
GROUP BY customer_id
HAVING count(DISTINCT order_id) >= 3
ORDER BY revenue DESC, customer_id
LIMIT 10;

\echo '07 | Receita, ticket médio e evolução mensal'
-- Preenche meses sem captura antes de calcular acumulado e variação mensal.
WITH limits AS (
    SELECT min(month) AS first_month, max(month) AS last_month FROM shop.monthly_revenue
), calendar AS (
    SELECT generate_series(first_month::timestamp, last_month::timestamp, interval '1 month')::date AS month
    FROM limits
), series AS (
    SELECT c.month, coalesce(r.orders, 0) AS orders, coalesce(r.revenue, 0) AS revenue
    FROM calendar AS c LEFT JOIN shop.monthly_revenue AS r USING (month)
)
SELECT month, orders, revenue, round(revenue / nullif(orders, 0), 2) AS average_ticket,
       sum(revenue) OVER (ORDER BY month ROWS UNBOUNDED PRECEDING) AS running_revenue,
       revenue - lag(revenue) OVER (ORDER BY month) AS monthly_change
FROM series
ORDER BY month;

\echo '08 | Comparativo janeiro e fevereiro de 2025'
-- Agrega capturas em dois intervalos UTC semiabertos, incluindo períodos sem receita.
WITH periods(label, starts_at, ends_at) AS (
    VALUES ('2025-01', timestamptz '2025-01-01 00:00 UTC', timestamptz '2025-02-01 00:00 UTC'),
           ('2025-02', timestamptz '2025-02-01 00:00 UTC', timestamptz '2025-03-01 00:00 UTC')
), totals AS (
    SELECT p.label, coalesce(sum(s.gross_revenue), 0) AS revenue
    FROM periods AS p LEFT JOIN shop.sales_line AS s
        ON s.captured_at >= p.starts_at AND s.captured_at < p.ends_at
    GROUP BY p.label
)
SELECT label, revenue,
       round(100 * (revenue / nullif(lag(revenue) OVER (ORDER BY label), 0) - 1), 2) AS change_pct
FROM totals
ORDER BY label;

\echo '09 | Margem bruta por categoria'
-- Usa custo e preço registrados no item para preservar a margem histórica.
SELECT c.name AS category, sum(s.gross_revenue) AS revenue,
       sum(s.gross_revenue - s.historical_cost) AS gross_profit,
       round(100 * sum(s.gross_revenue - s.historical_cost) / nullif(sum(s.gross_revenue), 0), 2) AS margin_pct
FROM shop.sales_line AS s
JOIN shop.product AS p USING (product_id)
JOIN shop.category AS c USING (category_id)
GROUP BY c.category_id
ORDER BY gross_profit DESC, c.name;

\echo '10 | Pedidos expedidos sem confirmação de entrega'
-- Exclui do conjunto de pedidos expedidos os pedidos com entrega confirmada.
SELECT order_id FROM shop.sales_order WHERE status = 'shipped'
EXCEPT
SELECT order_id FROM shop.delivery WHERE delivered_at IS NOT NULL
ORDER BY order_id
LIMIT 25;
