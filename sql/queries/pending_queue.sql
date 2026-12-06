-- Prioriza os 25 pedidos pendentes mais recentes, com desempate estável.
SELECT order_id, customer_id, ordered_at
FROM shop.sales_order
WHERE status = 'pending'
ORDER BY ordered_at DESC, order_id DESC
LIMIT 25;
