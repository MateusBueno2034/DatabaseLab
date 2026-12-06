# Modelo e regras de negócio

O schema `shop` contém 11 tabelas. O schema `lab_meta` guarda o registro técnico das migrations. O [DER vetorial](modelo.svg) indica chaves primárias (PK), estrangeiras (FK) e chaves únicas (UK).

## Dicionário de dados

| Tabela | Identificação e vínculos | Demais colunas e regras |
| --- | --- | --- |
| `customer` | `customer_id` é a PK de identidade. | `name` obrigatório, `email` único em minúsculas, `created_at` registra o cadastro. |
| `address` | `address_id` é a PK de identidade. `customer_id` referencia o cliente. O par `(customer_id, address_id)` é único para a FK do pedido. | `street`, `city`, `state` com duas letras maiúsculas e `postal_code` com oito dígitos; todos obrigatórios. |
| `category` | `category_id` é a PK de identidade. `parent_id` referencia outra categoria e é nulo nas raízes. | `name` é único entre irmãos, inclusive nas raízes. Um pai tem ID menor que o filho para impossibilitar ciclos. |
| `product` | `product_id` é a PK de identidade. `category_id` é FK. `sku` é único. | `name`, `list_price` positivo, `unit_cost` não negativo, `stock_on_hand` e `reorder_point` inteiros não negativos e `active` booleano. |
| `supplier` | `supplier_id` é a PK de identidade e `code` é único. | `name` é obrigatório. |
| `supplier_product` | `(supplier_id, product_id)` é PK composta por duas FKs. | `quoted_cost` em BRL e `lead_days` de 1 a 365. |
| `sales_order` | `order_id` é a PK de identidade. `(customer_id, address_id)` referencia o endereço do cliente. | `ordered_at` registra abertura. `status` aceita `pending`, `paid`, `shipped` e `cancelled`. |
| `order_item` | `(order_id, product_id)` é PK composta por duas FKs. | `quantity` inteira positiva, `unit_price` positivo e `unit_cost` não negativo, ambos gravados no momento da venda. |
| `payment` | `payment_id` é a PK de identidade, `order_id` é FK e `reference` é única. | `amount` positivo, `method` em `pix`, `card` ou `boleto`, `status` em `failed` ou `captured` e `recorded_at` registra a tentativa. |
| `stock_movement` | `movement_id` é a PK de identidade. `product_id` é FK. `(order_id, product_id)` referencia o item nas saídas e reposições. | `kind` em `receipt`, `sale` ou `return`. `delta` é inteiro com sinal coerente com o tipo. `moved_at` registra o movimento. |
| `delivery` | `order_id` é simultaneamente PK e FK. `tracking_code` é único. | `shipped_at` registra expedição. `delivered_at` é opcional e igual ou posterior à expedição. |

Valores unitários e tentativas de pagamento usam o domínio `shop.money_brl` sobre `numeric(12,2)`, com intervalo de 0 a 9.999.999.999,99. Preços de venda e pagamentos exigem valor positivo. Identidades usam `bigint`. Datas de eventos usam `timestamptz`. As referências restringem exclusão e a atualização de chaves referenciadas segue `NO ACTION`. Para retirar um produto de venda, altere `active` e mantenha o histórico.

## Cardinalidades e normalização

- Um cliente tem zero ou mais endereços. Cada pedido usa exatamente um par cliente/endereço. A FK composta materializa essa regra diretamente, inclusive se alguém tentar trocar o endereço por um de outro cliente. Em razão do `address_id` globalmente único já identificar o cliente, a presença de `customer_id` no pedido é uma redundância intencional em relação à 3FN para impor a regra e consultar histórico por cliente.
- A categoria tem zero ou um pai e pode ter várias filhas. Cada produto pertence a uma categoria. Fornecedores e produtos têm relação N:N em `supplier_product`. Custo cotado e prazo dependem da combinação dessas duas entidades.
- Pedidos e produtos têm relação N:N em `order_item`. A API exige de 1 a 100 itens distintos. Quantidade, preço e custo dependem do item vendido naquele pedido. Preço e custo históricos podem divergir do catálogo e são fatos do item.
- O pedido pode receber várias tentativas de pagamento. Um índice único parcial impõe no máximo uma captura. Há até uma entrega por pedido. Cada item gera uma saída e pode gerar uma reposição por cancelamento. Entradas de estoque pertencem somente ao produto.
- `product.stock_on_hand` é um saldo derivado mantido na mesma transação do diário. Ele evita somar todo o histórico a cada pedido e oferece uma linha de produto para serializar reservas. A validação de restauração reconcilia o saldo com a soma do diário.
- Os demais atributos armazenam fatos sobre as suas respectivas chaves. Os totais dos pedidos são calculados por view. A receita mensal é um agregado materializado, fora das tabelas transacionais.

## Fluxo transacional

`place_order` recebe cliente, endereço e uma lista JSON de pares `product_id` e `quantity`. Ela adquire bloqueios `FOR NO KEY UPDATE` em ordem crescente de produto, copia preço e custo para o item e grava a saída. O trigger aplica atualização atômica com predicado de saldo e rejeita alterações ou exclusões do diário. Qualquer erro reverte a operação toda. O exemplo em SQL usa um savepoint para reverter apenas o cancelamento dentro de uma transação explícita.

O pedido nasce `pending`. O registro de pagamento e o cancelamento bloqueiam a mesma linha de pedido. Uma tentativa `failed` preserva o estado pendente. Uma captura bem-sucedida de valor exatamente igual ao total altera o estado para `paid`. A expedição exige `paid`, cria a entrega e altera o estado para `shipped`. A confirmação preenche a data da entrega.

O cancelamento só inicia para um pedido pendente. Ele grava uma reposição por item em ordem de produto e muda o estado para `cancelled`. Repetir o cancelamento de um pedido já cancelado preserva seu estado e seu saldo. Uma entrada avulsa exige quantidade positiva. Os papéis operacionais usam rotinas e views para acessar o modelo. O administrador é responsável pela integridade de cargas privilegiadas.

O cadastro de endereço representa a informação de entrega no laboratório. Preservar a redação histórica de um endereço que recebeu pedidos é uma prática operacional: cadastre um novo endereço quando necessário. O banco preserva a referência ao endereço utilizado.

## Analytics

`sales_line` considera apenas pagamentos capturados e usa a data da captura. `monthly_revenue` agrega em meses UTC, com contagem de pedidos distintos. Após novas capturas, o administrador atualiza o agregado com `REFRESH MATERIALIZED VIEW CONCURRENTLY shop.monthly_revenue;`. A margem bruta é a receita menos o custo histórico dos itens. Os indicadores de fornecedores refletem as condições cotadas por SKU.
