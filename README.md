# DatabaseLab

**Versão 0.1.0** · Laboratório de SQL e PostgreSQL para uma operação fictícia de comércio eletrônico.

O banco acompanha o pedido da reserva de estoque à entrega. O projeto demonstra modelagem relacional, integridade transacional sob concorrência, acesso por perfil e comparação de planos de execução com dados reproduzíveis.

## Modelo relacional

![Diagrama entidade-relacionamento das 11 tabelas de negócio do DatabaseLab](docs/modelo.svg)

[Diagrama vetorial](docs/modelo.svg) · [Fonte Mermaid](docs/modelo.mmd) · [Dicionário de dados, cardinalidades e normalização](docs/modelo.md)

Pedidos usam o endereço cadastrado para o próprio cliente. Cada item registra preço e custo históricos. A reserva baixa o estoque e cada cancelamento de pedido pendente repõe exatamente a quantidade reservada. Apenas pagamentos capturados entram nos relatórios de receita.

## Tecnologias e arquitetura

- **PostgreSQL 18.7**, SQL e PL/pgSQL. O build fixa a imagem oficial Alpine por digest e aplica as atualizações assinadas do sistema.
- **Docker Compose** com rede desativada nos dois serviços e sem portas publicadas.
- **pgTAP 1.3.4** em serviço de teste com armazenamento temporário.
- **Mermaid** para o diagrama entidade-relacionamento.

| Pasta | Conteúdo |
| --- | --- |
| `sql/migrations/` | Migrations numeradas, aplicador transacional e registro em `lab_meta.migration` |
| `sql/functions/`, `sql/procedures/`, `sql/triggers/` | Operações de negócio e diário de estoque |
| `sql/views/`, `sql/indexes/`, `sql/security/` | Relatórios, índices e privilégios |
| `sql/seeds/`, `sql/queries/`, `sql/maintenance/` | Dados fictícios, catálogo e verificações de restauração |
| `tests/`, `benchmarks/`, `scripts/` | pgTAP, concorrência, planos e comandos operacionais |
| `docs/` | Modelo, segurança e capturas dos comandos executados |

A migration inicial define as 11 tabelas de `shop`. As migrations seguintes instalam os objetos SQL por inclusão de arquivos com `\ir`. Cada definição tem um único arquivo de origem. O aplicador serializa execuções no mesmo banco com um bloqueio consultivo e registra cada versão na mesma transação que aplica o DDL.

## Executar no Windows

Use Docker Desktop em modo Linux e Docker Compose. Execute os comandos a seguir na raiz do clone, pelo PowerShell.

```powershell
Copy-Item .env.example .env
# Edite .env e preencha POSTGRES_PASSWORD com uma senha local.
docker compose up -d --build --wait db
docker compose exec -T db bash /lab/scripts/migrate.sh
docker compose exec -T db bash /lab/scripts/seed.sh demo
docker compose exec -T db psql -X -U lab_bootstrap -d databaselab -f /lab/sql/queries/catalog.sql
```

Mantenha os nomes de usuário e banco do exemplo para copiar os comandos literalmente. Na primeira inicialização, o serviço cria o banco configurado no `.env`. `migrate.sh` pode ser reaplicado e aceita o nome de outro banco como argumento. A carga `demo` exige um banco de negócio vazio. Para inicializar outro ambiente sem afetar volumes existentes, use `docker compose -p databaselab-novo` em cada comando do bloco.

## Consultas e recursos do PostgreSQL

O [catálogo](sql/queries/catalog.sql) executa **12 consultas**. Ele inclui fila de pedidos, histórico de cliente, reposição, produtos sem movimento, ranking de vendas, faturamento por cliente, série mensal com ticket e acumulado, comparação entre períodos, margem bruta, entregas não confirmadas, avaliação de fornecedores e hierarquia de categorias.

| Tipo | Objetos |
| --- | --- |
| Views | `catalog`, `order_summary`, `sales_line` |
| View materializada | `monthly_revenue` |
| Funções | `place_order`, `apply_stock_movement` (função de trigger) |
| Procedures | `receive_stock`, `cancel_order`, `record_payment`, `ship_order`, `confirm_delivery` |
| Trigger | `apply_stock_movement`, disparado antes de inserir, alterar ou excluir eventos de estoque |

Para observar `SAVEPOINT` e rollback de um cancelamento na base demo, execute:

```powershell
docker compose exec -T db psql -X -U lab_bootstrap -d databaselab -f /lab/sql/queries/transaction_demo.sql
```

A tabela mostra o resultado da consulta mensal na base demo, em reais e com períodos em UTC.

| Mês | Pedidos capturados | Receita | Ticket médio |
| --- | ---: | ---: | ---: |
| Janeiro de 2025 | 29 | R$ 3.170,50 | R$ 109,33 |
| Fevereiro de 2025 | 25 | R$ 2.564,90 | R$ 102,60 |

[Captura da consulta](docs/capturas/consulta.png)

## Segurança

O administrador mantém o schema. O operador consulta dados operacionais e executa rotinas autorizadas. O analista acessa o catálogo, as linhas de venda sem nomes, e-mails ou endereços e os agregados mensais. O leitor acessa o catálogo. Os perfis são papéis `NOLOGIN`. O bootstrap local faz a configuração inicial. Consulte a matriz de permissões, a auditoria das imagens e os avisos de dependências em [Segurança e manutenção](docs/seguranca.md).

## Testes automatizados

```powershell
docker compose --profile test up -d --build --wait test-db
docker compose --profile test exec -T test-db bash /lab/scripts/test.sh
```

A execução validou **56 asserções pgTAP** em um banco descartável. Um segundo banco recebeu o teste com duas sessões independentes. Uma sessão comprou todo o saldo. A outra esperou o bloqueio, recebeu erro de estoque insuficiente e teve sua compra revertida. O saldo final foi zero e havia um único pedido gravado.

[Captura dos testes](docs/capturas/testes.png)

## Benchmark

A massa `bench` gera 12 mil clientes, 2.400 produtos, 150 mil pedidos e 300 mil itens. A amostra teve 4.838 pedidos pendentes. Use um banco dedicado porque a comparação remove índices dentro de uma transação e adquire bloqueio na tabela de pedidos.

```powershell
docker compose exec -T db createdb -U lab_bootstrap lab_benchmark
docker compose exec -T db bash /lab/scripts/migrate.sh lab_benchmark
docker compose exec -T db bash /lab/scripts/seed.sh bench lab_benchmark
docker compose exec -T db psql -X -U lab_bootstrap -d lab_benchmark -f /lab/benchmarks/compare.sql
```

| Consulta | Sem o índice (ms) | Com o índice (ms) | Blocos compartilhados em cache, sem / com |
| --- | ---: | ---: | ---: |
| Fila dos 25 pedidos pendentes mais recentes | 8,608 | 0,037 | 1.261 / 3 |
| Dez pedidos recentes do cliente 7 | 0,083 | 0,031 | 15 / 4 |

O índice parcial da fila substituiu a varredura sequencial e o sort por `Index Only Scan`. No histórico, a remoção do índice composto levou a um `Bitmap Heap Scan` com ordenação e uso do índice da FK de endereço. Os dois índices avaliados incluem todas as colunas necessárias para as respectivas consultas.

Medição de 6 de dezembro de 2026 em Docker Desktop no Windows, PostgreSQL 18.7 sobre Alpine 3.24.4, Linux amd64, 16 CPUs visíveis e 14,8 GiB de memória na VM. Após `VACUUM (ANALYZE)`, o script aquecia cada consulta, coletava cinco tempos de execução por cenário e calculava a mediana. `shared_buffers` de 128 MB, JIT e paralelismo desativados durante a comparação. As medianas de blocos lidos do disco foram zero. O `ROLLBACK` repõe os índices removidos. Tempos e planos dependem dos dados, da máquina e do cache.

[Script do benchmark](benchmarks/compare.sql) · [Captura dos planos e das medianas](docs/capturas/benchmark.png)

## Backup e restauração

O backup usa o formato custom de `pg_dump` e fica em `backups/`, pasta local ignorada pelo Git. O comando devolve o nome do arquivo gerado.

```powershell
$arquivo = docker compose exec -T db bash /lab/scripts/backup.sh
docker compose exec -T db bash /lab/scripts/restore.sh $arquivo databaselab_restaurado
docker compose exec -T db bash /lab/scripts/drill.sh
```

A restauração cria um banco novo, mantém proprietários e ACLs dos objetos, reaplica os privilégios do banco e confere saldos, pagamentos, entregas e permissões. Os ensaios executados no mesmo cluster e em um cluster novo compararam contagens e hashes das 11 tabelas, do agregado mensal e do histórico de migrations. Execute o ensaio com a base estável e o agregado atualizado. O `pg_restore` recalcula a view materializada. Logins e senhas externos ao laboratório são administrados separadamente. A migração do ambiente anterior também foi testada. Um backup Debian Trixie foi restaurado no Alpine com as mesmas 13 assinaturas de conteúdo e os privilégios esperados. [Como migrar um volume anterior](docs/seguranca.md#migração-da-imagem-debian-para-alpine)

## Limitações

- Moeda única BRL, captura integral e estoque em um único local. O modelo cobre cancelamento pré-pagamento e expedição única. Estornos, devoluções pós-entrega, tributos e frete estão fora do escopo.
- O desempenho de fornecedores mede cobertura, prazo cotado e competitividade. Compras e entregas do fornecedor ficam fora do modelo.
- A margem usa o custo histórico do item e a classificação atual do SKU. O agregado mensal precisa de atualização explícita após novas capturas.
- A auditoria final encontrou zero CVEs críticas ou altas nas imagens de execução e teste. O resultado corresponde às versões e à base de advisories da data validada.

## Licença e autor

[MIT](LICENSE) © 2026 Mateus Henrique Bueno de Carvalho.

**Mateus Henrique Bueno de Carvalho** · Estudante de Engenharia de Software na UniEVANGÉLICA.

[GitHub](https://github.com/MateusBueno2034) · [Portfólio](https://mateusbueno2034.github.io/mateus-portfolio/)
