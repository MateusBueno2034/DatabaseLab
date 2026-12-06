-- Recupera o estado dos dez pedidos mais recentes de um cliente fictício.
SELECT order_id, ordered_at, status
FROM shop.sales_order
WHERE customer_id = 7
ORDER BY ordered_at DESC, order_id DESC
LIMIT 10;
