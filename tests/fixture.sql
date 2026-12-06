INSERT INTO shop.customer (name, email) VALUES
    ('Cliente Teste A', 'a@example.test'), ('Cliente Teste B', 'b@example.test');
INSERT INTO shop.address (customer_id, street, city, state, postal_code) VALUES
    (1, 'Rua Fictícia A', 'Cidade Teste', 'GO', '00000001'),
    (2, 'Rua Fictícia B', 'Cidade Teste', 'GO', '00000002');
INSERT INTO shop.category (name) VALUES ('Raiz');
INSERT INTO shop.product (category_id, sku, name, list_price, unit_cost) VALUES
    (1, 'LAB-A', 'Produto A', 10, 6), (1, 'LAB-B', 'Produto B', 8, 3);
CALL shop.receive_stock(1, 5);
