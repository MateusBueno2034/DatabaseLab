\echo '11 | Fornecedores por cobertura, prazo e melhor cotação'
-- Compara as condições de catálogo entre fornecedores do mesmo SKU.
SELECT s.code, s.name, count(sp.product_id) AS covered_skus,
       round(avg(sp.lead_days), 1) AS avg_lead_days,
       count(*) FILTER (WHERE sp.quoted_cost = (
           SELECT min(other.quoted_cost) FROM shop.supplier_product AS other
           WHERE other.product_id = sp.product_id
       )) AS lowest_quotes
FROM shop.supplier AS s LEFT JOIN shop.supplier_product AS sp USING (supplier_id)
GROUP BY s.supplier_id
ORDER BY covered_skus DESC, avg_lead_days, s.code;

\echo '12 | Árvore de categorias e produtos ativos por nível'
-- Percorre a hierarquia da raiz até cada folha e conta os SKUs diretos.
WITH RECURSIVE tree AS (
    SELECT category_id, name AS path, 0 AS depth
    FROM shop.category WHERE parent_id IS NULL
    UNION ALL
    SELECT c.category_id, t.path || ' / ' || c.name, t.depth + 1
    FROM shop.category AS c JOIN tree AS t ON c.parent_id = t.category_id
)
SELECT t.path, t.depth, count(p.product_id) AS active_skus
FROM tree AS t LEFT JOIN shop.product AS p ON p.category_id = t.category_id AND p.active
GROUP BY t.path, t.depth
ORDER BY t.path;
