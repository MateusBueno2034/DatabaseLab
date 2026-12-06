-- Pesquisa por fornecedor a partir do produto; a PK começa por supplier_id.
CREATE INDEX supplier_product_by_product ON shop.supplier_product (product_id);
-- Histórico recente de um cliente e busca pela FK composta do endereço.
CREATE INDEX sales_order_customer_history
    ON shop.sales_order (customer_id, ordered_at DESC, order_id DESC)
    INCLUDE (status);
CREATE INDEX sales_order_address_fk ON shop.sales_order (customer_id, address_id);
-- A fila operacional acessa apenas pedidos que ainda aguardam pagamento.
CREATE INDEX sales_order_pending_queue
    ON shop.sales_order (ordered_at DESC, order_id DESC)
    INCLUDE (customer_id) WHERE status = 'pending';
-- Anti-join do catálogo e séries temporais por produto.
CREATE INDEX stock_movement_product_time ON shop.stock_movement (product_id, moved_at);
-- Chave necessária para atualizar a visão materializada de forma concorrente.
CREATE UNIQUE INDEX monthly_revenue_by_month ON shop.monthly_revenue (month);
