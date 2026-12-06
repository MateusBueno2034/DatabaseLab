SET LOCAL ROLE lab_admin;
\ir ../views/analytics.sql
\ir ../indexes/analytics.sql
GRANT SELECT ON shop.sales_line, shop.monthly_revenue TO lab_analyst;
RESET ROLE;
