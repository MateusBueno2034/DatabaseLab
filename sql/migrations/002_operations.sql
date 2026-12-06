\ir ../security/roles.sql
ALTER SCHEMA shop OWNER TO lab_admin;
-- As tabelas e o domínio foram criados pelo bootstrap na migration 001.
ALTER DOMAIN shop.money_brl OWNER TO lab_admin;
ALTER TABLE shop.customer OWNER TO lab_admin;
ALTER TABLE shop.address OWNER TO lab_admin;
ALTER TABLE shop.category OWNER TO lab_admin;
ALTER TABLE shop.product OWNER TO lab_admin;
ALTER TABLE shop.supplier OWNER TO lab_admin;
ALTER TABLE shop.supplier_product OWNER TO lab_admin;
ALTER TABLE shop.sales_order OWNER TO lab_admin;
ALTER TABLE shop.order_item OWNER TO lab_admin;
ALTER TABLE shop.payment OWNER TO lab_admin;
ALTER TABLE shop.stock_movement OWNER TO lab_admin;
ALTER TABLE shop.delivery OWNER TO lab_admin;

SET LOCAL ROLE lab_admin;
ALTER DEFAULT PRIVILEGES REVOKE EXECUTE ON ROUTINES FROM PUBLIC;
\ir ../triggers/stock_ledger.sql
\ir ../functions/order_operations.sql
\ir ../procedures/order_operations.sql
\ir ../views/operations.sql
\ir ../security/grants.sql
RESET ROLE;
\ir ../security/database.sql
