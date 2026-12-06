# Segurança e manutenção

## Perfis

| Perfil | Acesso |
| --- | --- |
| `lab_admin` | Proprietário do schema `shop`, tabelas, views e rotinas. Mantém dados de referência e pode atualizar o agregado mensal. |
| `lab_operator` | Lê clientes, endereços, catálogo e resumo de pedidos. Executa rotinas explícitas de pedido, estoque, pagamento e entrega. |
| `lab_analyst` | Lê catálogo, linhas de vendas e receita mensal. A linha de venda contém IDs internos para agregação e omite nomes, e-mails e endereços. |
| `lab_reader` | Lê apenas o catálogo de produtos ativos. |

Os papéis são `NOLOGIN` e recebem acesso explícito ao banco e ao schema. `PUBLIC` perde privilégios de conexão e criação de temporários nesse banco, acesso ao schema `public` e execução das rotinas de `shop`. As rotinas `SECURITY DEFINER` usam o proprietário dedicado `lab_admin`, um `search_path` fixo e referências qualificadas. A função do trigger de estoque fica restrita ao proprietário. O operador usa a API SQL sem privilégios de escrita direta nas tabelas de negócio.

A criação dos perfis, aplicação de DDL e recuperação ficam sob o usuário de bootstrap configurado localmente em `.env`. A aplicação de DDL dinâmico usa `format` com `%I` para identificadores fixos de perfis. O arquivo `.env.example` deixa a senha vazia. O Compose exige uma senha local, monta apenas os diretórios operacionais e mantém o PostgreSQL sem porta publicada.

Inspecione os privilégios pela sessão local do bootstrap:

```sql
SELECT has_schema_privilege('lab_operator', 'shop', 'CREATE') AS can_create,
       has_table_privilege('lab_operator', 'shop.product', 'UPDATE') AS can_update_stock,
       has_function_privilege('lab_operator', 'shop.receive_stock(bigint,integer)', 'EXECUTE') AS can_receive;

SET ROLE lab_reader;
SELECT sku, product, list_price FROM shop.catalog ORDER BY sku LIMIT 3;
RESET ROLE;
```

O primeiro comando retorna `false`, `false` e `true`. A suíte pgTAP verifica ainda ACLs do banco e das views, a ausência de acesso do analista ao cadastro e o bloqueio de execução de pedidos para o leitor.

## Versões e procedência

| Componente | Versão validada e origem |
| --- | --- |
| PostgreSQL | 18.7, pacote PGDG `18.7-1.pgdg13+5`, imagem oficial `postgres:18.7-trixie` fixada pelo digest em `compose.yaml` e `tests/Dockerfile` |
| Debian | Trixie 13.8, da imagem PostgreSQL |
| pgTAP | 1.3.4, pacote `postgresql-18-pgtap=1.3.4-2.pgdg13+1` do PGDG, instalado exclusivamente no serviço de teste |
| TAP::Harness e Perl | 3.48 e 5.40.1, da imagem base |
| Docker e Compose | Engine 29.9.1, Desktop 4.96.0 e Compose 5.6.0 |
| Mermaid CLI | 12.2.0, usado para renderizar o SVG. A execução do banco independe de Node.js e Mermaid. |
| Trivy | 0.68.2, utilizado na análise das imagens e na busca de segredos no código |

As imagens preservam os avisos PostgreSQL e pgTAP nos arquivos `copyright` de `/usr/share/doc/postgresql-18/` e `/usr/share/doc/postgresql-18-pgtap/`. A licença MIT na raiz cobre o código e a documentação do laboratório. [Licença do PostgreSQL](https://www.postgresql.org/about/licence/) · [Projeto pgTAP](https://github.com/theory/pgtap) · [Imagem oficial](https://hub.docker.com/_/postgres)

## Auditoria de 6 de dezembro de 2026

- PostgreSQL 18.7 era a revisão mais recente da série 18 na data consultada. O registro upstream foi revisado para essa série. [Política de versões](https://www.postgresql.org/support/versioning/) · [Avisos PostgreSQL 18](https://www.postgresql.org/support/security/18/)
- A análise Trivy em Linux amd64 registrou **2 alertas críticos e 98 altos em cada imagem**. São ocorrências por pacote ou binário, com possíveis CVEs repetidos. A imagem final Trixie reduziu a contagem em relação à base Bookworm avaliada inicialmente, com 4 críticos e 123 altos. Os resultados incluem componentes transitivos do Debian e a biblioteca padrão Go do binário `gosu`.
- Os dois alertas críticos identificados na base final foram `CVE-2026-6653` em `libxml2` e `CVE-2025-68121` no binário `gosu`. A classificação do Trivy descreve o componente instalado. Os scripts do laboratório não usam dados XML nem TLS em Go, e o serviço não publica portas do banco. [Debian Security Tracker](https://security-tracker.debian.org/tracker/CVE-2026-6653) · [National Vulnerability Database](https://nvd.nist.gov/vuln/detail/CVE-2025-68121)
- O scan de severidade alta e crítica não registrou ocorrências no pacote pgTAP. A API pública de advisories de `theory/pgtap` retornou zero registros ao ser consultada. O `npm audit` da instalação temporária usada para renderizar o diagrama retornou zero registros. [Releases pgTAP](https://github.com/theory/pgtap/releases) · [Advisories pgTAP](https://github.com/theory/pgtap/security/advisories)
- A busca por segredos sobre os arquivos versionados não encontrou ocorrências. As capturas PNG são recortes renderizados das saídas reais do PostgreSQL e do TAP, com dados fictícios.

Para atualizar esta matriz, consulte novamente os avisos upstream, atualize em conjunto o digest da imagem base e o pacote de teste quando necessário e valide migrations, testes, consultas, benchmark e restauração. Em mudanças de distribuição base, use um volume limpo ou restauração lógica e revalide as collations.
