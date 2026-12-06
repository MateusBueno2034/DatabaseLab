\echo '01 | Fila de pedidos pendentes'
\ir pending_queue.sql

\echo '02 | Histórico recente do cliente 7'
\ir customer_history.sql

\echo '03 | Produtos ativos abaixo do ponto de reposição'
-- Prioriza ruptura total e separa produtos que ainda têm algumas unidades.
SELECT sku, product, stock_on_hand, reorder_point,
       CASE WHEN stock_on_hand = 0 THEN 'ruptura' ELSE 'repor' END AS priority
FROM shop.catalog
WHERE stock_on_hand <= reorder_point
ORDER BY stock_on_hand, sku;

\echo '04 | Produtos ativos sem movimentação'
-- O LEFT JOIN preserva o SKU para o qual o diário não tem registro.
SELECT c.sku, c.product
FROM shop.catalog AS c
LEFT JOIN shop.stock_movement AS m ON m.product_id = c.product_id
WHERE m.movement_id IS NULL
ORDER BY c.sku;
