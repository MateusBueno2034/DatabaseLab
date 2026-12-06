BEGIN;
SET search_path = tap, pg_catalog;
SELECT plan(56);

\ir fixture.sql

SELECT has_table('shop', 'product', 'Tabela de produtos existe');
SELECT has_pk('shop', 'order_item', 'Itens têm chave primária');
SELECT is((SELECT stock_on_hand FROM shop.product WHERE product_id = 1), 5, 'Entrada soma estoque');
SELECT is((SELECT count(*) FROM shop.catalog), 2::bigint, 'Catálogo exibe produtos ativos');
SELECT throws_ok($$INSERT INTO shop.product (category_id, sku, name, list_price, unit_cost)
    VALUES (1, 'LAB-A', 'Duplicado', 10, 0)$$, '23505', NULL, 'SKU único');
SELECT throws_ok($$INSERT INTO shop.product (category_id, sku, name, list_price, unit_cost)
    VALUES (999, 'LAB-C', 'Órfão', 10, 0)$$, '23503', NULL, 'Categoria deve existir');
SELECT throws_ok($$INSERT INTO shop.product (category_id, sku, name, list_price, unit_cost)
    VALUES (1, 'LAB-C', 'Inválido', 'NaN', 0)$$, '23514', NULL, 'Domínio rejeita NaN');
SELECT throws_ok($$INSERT INTO shop.product (category_id, sku, name, list_price, unit_cost)
    VALUES (1, 'LAB-C', 'Inválido', -10, 0)$$, '23514', NULL, 'Domínio rejeita preço negativo');
SELECT throws_ok($$UPDATE shop.product SET stock_on_hand = -1$$,
    '23514', NULL, 'Saldo negativo é bloqueado por restrição');
SELECT throws_ok($$UPDATE shop.stock_movement SET delta = 10$$,
    '23514', NULL, 'Livro de estoque rejeita alteração');
SELECT throws_ok($$DELETE FROM shop.stock_movement$$,
    '23514', NULL, 'Livro de estoque rejeita exclusão');
SELECT throws_ok($$CALL shop.receive_stock(1, 0)$$,
    '23514', NULL, 'Entrada de quantidade zero rejeitada');
SELECT throws_ok($$CALL shop.receive_stock(999, 1)$$,
    '23503', NULL, 'Entrada para produto inexistente rejeitada');
SELECT throws_ok($$SELECT shop.place_order(1, 2, '[{"product_id":1,"quantity":1}]')$$,
    '23503', NULL, 'Pedido exige endereço do próprio cliente');
SELECT throws_ok($$SELECT shop.place_order(1, 1, '[]')$$,
    '22023', NULL, 'Pedido sem itens rejeitado');
SELECT throws_ok($$SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":0}]')$$,
    '22023', NULL, 'Quantidade zero rejeitada no pedido');
SELECT throws_ok($$SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":1},{"product_id":1,"quantity":1}]')$$,
    '23505', NULL, 'Produto duplicado no carrinho rejeitado');
SELECT throws_ok($$SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":2},{"product_id":2,"quantity":1}]')$$,
    '23514', NULL, 'Segundo item sem estoque invalida pedido inteiro');
SELECT is((SELECT count(*) FROM shop.sales_order), 0::bigint, 'Falha reverte pedido');
SELECT is((SELECT stock_on_hand FROM shop.product WHERE product_id = 1), 5, 'Falha reverte reserva anterior');

SAVEPOINT before_order;
SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":2}]') AS discarded_id \gset
ROLLBACK TO before_order;
SELECT is((SELECT stock_on_hand FROM shop.product WHERE product_id = 1), 5, 'Savepoint reverte movimento');

SET LOCAL ROLE lab_operator;
SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":2}]') AS cancelled_id \gset
RESET ROLE;
SELECT is((SELECT stock_on_hand FROM shop.product WHERE product_id = 1), 3, 'Operador reservou duas unidades');
SELECT is((SELECT total FROM shop.order_summary WHERE order_id = :cancelled_id),
    20.00::numeric, 'View totaliza os itens');
UPDATE shop.product SET list_price = 11, unit_cost = 7 WHERE product_id = 1;
SELECT is((SELECT unit_price::numeric FROM shop.order_item WHERE order_id = :cancelled_id),
    10.00::numeric, 'Preço histórico preservado');
SELECT is((SELECT unit_cost::numeric FROM shop.order_item WHERE order_id = :cancelled_id),
    6.00::numeric, 'Custo histórico preservado');
CALL shop.cancel_order(:cancelled_id);
CALL shop.cancel_order(:cancelled_id);
SELECT is((SELECT stock_on_hand FROM shop.product WHERE product_id = 1), 5, 'Cancelamento repõe estoque uma vez');
SELECT is((SELECT status FROM shop.sales_order WHERE order_id = :cancelled_id),
    'cancelled', 'Cancelamento atualiza o estado');
SELECT throws_ok(format('CALL shop.record_payment(%s,%L,20,%L,%L)', :cancelled_id, 'TEST-X', 'pix', 'captured'),
    '23514', NULL, 'Pedido cancelado rejeita pagamento');

SELECT shop.place_order(1, 1, '[{"product_id":1,"quantity":1}]') AS paid_id \gset
SELECT throws_ok(format('CALL shop.ship_order(%s,%L)', :paid_id, 'TEST-S'),
    '23514', NULL, 'Envio exige pagamento');
SELECT throws_ok(format('CALL shop.record_payment(%s,%L,10.99,%L,%L)', :paid_id, 'TEST-X', 'pix', 'captured'),
    '23514', NULL, 'Pagamento exige valor exato');
SELECT throws_ok(format('CALL shop.record_payment(%s,%L,11,%L,%L)', :paid_id, 'TEST-X', 'pix', 'invalid'),
    '23514', NULL, 'Pagamento exige estado válido');
CALL shop.record_payment(:paid_id, 'TEST-F', 11, 'card', 'failed');
SELECT is((SELECT status FROM shop.sales_order WHERE order_id = :paid_id), 'pending', 'Falha permite nova tentativa');
CALL shop.record_payment(:paid_id, 'TEST-P', 11, 'pix', 'captured');
SELECT is((SELECT status FROM shop.sales_order WHERE order_id = :paid_id), 'paid', 'Captura confirma o pedido');
SELECT throws_ok(format('CALL shop.record_payment(%s,%L,11,%L,%L)', :paid_id, 'TEST-P2', 'pix', 'captured'),
    '23514', NULL, 'Segunda captura rejeitada');
SELECT throws_ok(format('CALL shop.cancel_order(%s)', :paid_id), '23514', NULL, 'Pedido pago não pode ser cancelado');
CALL shop.ship_order(:paid_id, 'TEST-S');
CALL shop.confirm_delivery(:paid_id);
SELECT ok((SELECT delivered_at IS NOT NULL FROM shop.delivery WHERE order_id = :paid_id), 'Entrega confirmada');
SELECT is((SELECT status FROM shop.sales_order WHERE order_id = :paid_id), 'shipped', 'Expedição atualiza pedido');

SELECT ok(has_table_privilege('lab_admin', 'shop.product', 'UPDATE'), 'Administrador controla tabelas');
SELECT ok(has_schema_privilege('lab_admin', 'shop', 'CREATE'), 'Administrador mantém o schema');
SELECT ok(has_function_privilege('lab_operator', 'shop.cancel_order(bigint)', 'EXECUTE'), 'Operador pode cancelar');
SELECT ok(NOT has_function_privilege('lab_operator', 'shop.apply_stock_movement()', 'EXECUTE'), 'Trigger é interna');
SELECT ok(NOT has_table_privilege('lab_operator', 'shop.product', 'UPDATE'), 'Operador não pode alterar saldo');
SELECT ok(NOT has_table_privilege('lab_operator', 'shop.payment', 'INSERT'), 'Operador não pode contornar o fluxo de pagamento');
SELECT ok(has_table_privilege('lab_analyst', 'shop.catalog', 'SELECT'), 'Analista lê catálogo');
SELECT ok(NOT has_table_privilege('lab_analyst', 'shop.customer', 'SELECT'), 'Analista não lê dados pessoais');
SELECT ok(has_table_privilege('lab_reader', 'shop.catalog', 'SELECT'), 'Leitor lê catálogo');
SELECT ok(NOT has_function_privilege('lab_reader', 'shop.place_order(bigint,bigint,jsonb)', 'EXECUTE'), 'Leitor não executa pedidos');
SELECT ok(NOT has_schema_privilege('lab_reader', 'public', 'USAGE'), 'Leitor sem acesso ao schema public');
SELECT ok(NOT has_schema_privilege('lab_operator', 'shop', 'CREATE'), 'Operador não pode criar objetos no schema');
SELECT ok(NOT has_database_privilege('lab_reader', current_database(), 'TEMP'), 'Leitor não cria objetos temporários');

REFRESH MATERIALIZED VIEW shop.monthly_revenue;
SELECT is((SELECT count(*) FROM shop.sales_line), 1::bigint, 'Analytics inclui só a captura');
SELECT is((SELECT sum(revenue) FROM shop.monthly_revenue), 11.00::numeric, 'Resumo mensal reflete captura');
SELECT is((SELECT sum(orders) FROM shop.monthly_revenue), 1::numeric, 'Resumo conta pedidos distintos');
SELECT ok(has_table_privilege('lab_analyst', 'shop.sales_line', 'SELECT'), 'Analista lê fatos sem nome ou email');
SELECT ok(has_table_privilege('lab_analyst', 'shop.monthly_revenue', 'SELECT'), 'Analista lê agregado mensal');
SELECT ok(NOT has_table_privilege('lab_reader', 'shop.sales_line', 'SELECT'), 'Leitor sem acesso aos fatos');

SELECT * FROM finish();
ROLLBACK;
