# Segurança e manutenção

## Perfis e isolamento

| Perfil | Acesso |
| --- | --- |
| `lab_admin` | Mantém o schema `shop`, os dados de referência e a view materializada. |
| `lab_operator` | Lê dados operacionais e executa as rotinas autorizadas de pedido, estoque, pagamento e entrega. |
| `lab_analyst` | Lê catálogo, linhas de venda com IDs internos e agregados mensais. |
| `lab_reader` | Lê somente o catálogo de produtos ativos. |

Os perfis são `NOLOGIN`. `PUBLIC` perde os privilégios de conexão e criação de temporários no banco do laboratório, acesso ao schema `public` e execução das rotinas de `shop`. As rotinas `SECURITY DEFINER` usam o proprietário dedicado `lab_admin`, um `search_path` fixo e referências qualificadas. O operador usa a API SQL sem escrita direta nas tabelas.

Os dois serviços usam `network_mode: none`, sem porta publicada, e `no-new-privileges`. O health check usa apenas o loopback do próprio contêiner. O servidor roda como `postgres`. Os comandos locais usam `docker compose exec`. Scripts e SQL entram por montagens somente leitura. O contexto de build inclui apenas o Dockerfile. O bootstrap usa a senha do `.env`, ignorado pelo Git. A imagem de teste usa armazenamento temporário e contém pgTAP e TAP::Harness. O serviço de execução usa a imagem sem esses componentes.

## Auditoria de 6 de dezembro de 2026

A comparação usou Trivy **0.77.0** e a mesma base de vulnerabilidades em Linux amd64. As contagens são ocorrências por pacote ou binário. A mesma CVE pode aparecer em mais de um pacote. O [inventário CSV](cves-imagens-originais.csv) lista cada achado crítico ou alto das duas imagens oficiais originais, com versão instalada, versão corrigida quando informada pelo Trivy e referência. Os scans finais das duas imagens construídas foram executados sem filtros de severidade, listas de ignorados ou supressão de avisos sem correção.

| Variante avaliada | SO · críticos / altos | Auxiliares · críticos / altos | Resultado |
| --- | ---: | ---: | --- |
| Docker Official Image `postgres:18.7-trixie` | 1 / 73 | 1 / 25 | Suporta pgTAP via PGDG. O scanner indicou versões corrigidas para 8 ocorrências do SO e 26 do binário auxiliar. |
| Docker Official Image `postgres:18.7-alpine3.24` | 0 / 14 | 1 / 25 | Imagem original menor. Todas as ocorrências da imagem tinham correção indicada. pgTAP requer instalação separada. |
| Docker Hardened Images para PostgreSQL 18 | — | — | O catálogo oferece Alpine 3.24 e Debian 13. O registry retornou HTTP 401 na tentativa de acesso anônimo e a imagem ficou sem medição local. |
| DatabaseLab `runtime`, Alpine corrigido | 0 / 0 | 0 / 0 | Imagem final de execução. |
| DatabaseLab `test`, Alpine corrigido | 0 / 0 | 0 / 0 | Imagem final de teste com pgTAP. |

O tamanho local reportado pelo Docker foi de aproximadamente 670 MB para Trixie, 433 MB para Alpine original e 448 MB para a imagem final de execução. A variante escolhida usa Alpine 3.24.4 e a imagem oficial PostgreSQL fixada por digest. [Docker Official Image](https://hub.docker.com/_/postgres) · [Catálogo DHI](https://hub.docker.com/hardened-images/catalog/dhi/postgres/images) · [Suporte Alpine](https://www.alpinelinux.org/releases/) · [Trivy 0.77.0](https://github.com/aquasecurity/trivy/releases/tag/v0.77.0)

### PostgreSQL

O servidor, o `psql`, o `pg_dump` e o `pg_restore` estão na versão **18.7**, a revisão mais recente da série 18 na data consultada. O PostgreSQL compilado da imagem oficial Alpine fica em `/usr/local`, fora do inventário de pacotes APK. A verificação desse componente usou a versão executada e os avisos do fornecedor. A revisão 18.7 inclui as correções de segurança publicadas para a série até a data consultada, inclusive `CVE-2026-116318` em `pg_dump` e `CVE-2026-116314` em `pg_restore`, diretamente relevantes aos scripts do laboratório. [Avisos PostgreSQL 18](https://www.postgresql.org/support/security/18/) · [Notas da 18.7](https://www.postgresql.org/docs/release/18.7/)

### Sistema operacional e ferramentas auxiliares

| Componente | Achados na comparação e avaliação local | Correção aplicada |
| --- | --- | --- |
| `libxml2` | A base Debian apontou o crítico `CVE-2026-6653` sem correção indicada na distribuição. XML está fora dos fluxos do laboratório, mas a biblioteca integra a imagem. O Alpine original apresentou sete CVEs altas de XML, incluindo `CVE-2026-11979`, `CVE-2026-86138`, `CVE-2026-86139`, `CVE-2026-86140`, `CVE-2026-86142`, `CVE-2026-86143` e `CVE-2026-86144`. | Mudança para Alpine e atualização de `2.13.9-r2` para `2.13.9-r5`. |
| OpenSSL | `CVE-2026-107494` e `CVE-2026-124709` atingiam `libssl3` e `libcrypto3` no Alpine original. A pilha QUIC indicada pelos avisos está fora do fluxo PostgreSQL do laboratório. As bibliotecas continuam sendo dependências do PostgreSQL. | Atualização de `3.5.9-r0` para `3.5.10-r0`. |
| BusyBox e `ssl_client` | `CVE-2026-140044` aparecia em três pacotes. O shell e utilitários do BusyBox são usados pelos scripts locais. | Atualização de `1.37.0-r31` para `1.37.0-r32`. |
| Utilitários e bibliotecas do Debian | Os demais achados do Debian, incluindo util-linux, GnuPG, systemd, Perl e dependências, estão no CSV com os estados do scanner. A imagem Alpine final não inclui os pacotes Debian identificados. | Substituição da distribuição base do runtime e do teste. O estágio Debian fornece apenas os arquivos da extensão pgTAP e sua licença. |
| `gosu` e biblioteca padrão Go | `CVE-2025-68121` crítica e 25 ocorrências altas identificadas no binário original. Ele só era chamado para trocar de usuário na inicialização. As funções de TLS e HTTP da biblioteca Go ficam fora desse caminho de execução. | Remoção do binário do sistema de arquivos final e substituição por `su-exec 0.3-r0` do Alpine. |
| pgTAP, Perl e TAP::Harness | pgTAP usa SQL e fica no alvo de testes. Nenhum achado crítico ou alto foi identificado nesse alvo final. Os advisories públicos do repositório pgTAP foram consultados separadamente. | pgTAP `1.3.4-2.pgdg13+1` do PGDG, Perl `5.42.3-r0` e TAP::Harness `3.52-r0` do Alpine, somente em testes. |

[Debian Security Tracker · CVE-2026-6653](https://security-tracker.debian.org/tracker/CVE-2026-6653) · [Alpine SecDB](https://secdb.alpinelinux.org/) · [Advisories pgTAP](https://github.com/theory/pgtap/security/advisories)

### Risco residual e condições de uso

A auditoria final identificou **zero CVEs críticas ou altas** em cada imagem executada. Os relatórios também retornaram zero ocorrências nas demais severidades. Não há itens críticos ou altos a aceitar como exceção nesta validação. A análise é pontual. Rebuilds usam pacotes atualizados do repositório assinado do Alpine e podem produzir um conjunto diferente de versões. Backups são insumos confiáveis e ficam fora do Git, assim como a senha local. Quem controla o Docker tem acesso administrativo ao ambiente e às montagens.

Para revalidar, reconstrua os alvos com `docker compose -p databaselab --profile test build --no-cache`. Salve as imagens com `docker image save` e analise os arquivos com `trivy image --input <imagem.tar> --scanners vuln`, usando a base atual do scanner e sem exclusões. Mantenha as verificações upstream para o PostgreSQL e o pgTAP.

## Privacidade e licenças

A busca por segredos considera os arquivos versionados. A auditoria confirmou que `.env`, cópias de backup e dados da execução ficam fora do Git. As cargas e as capturas usam dados sintéticos, com e-mails sob `example.test`. A Release distribui o código e a documentação MIT pelo GitHub. As imagens são construídas localmente a partir de origens oficiais.

A licença do código do DatabaseLab é [MIT](../LICENSE). PostgreSQL e pgTAP usam a licença PostgreSQL. O Dockerfile preserva o aviso do pacote pgTAP na imagem de teste. Os metadados dos pacotes Alpine identificam, entre outros, `su-exec` e `libxml2` como MIT, OpenSSL como Apache-2.0 e BusyBox como GPL-2.0-only. A distribuição das dependências continua regida pelas licenças de seus projetos. [Licença PostgreSQL](https://www.postgresql.org/about/licence/) · [pgTAP](https://github.com/theory/pgtap) · [Alpine Packages](https://pkgs.alpinelinux.org/packages)

## Migração da imagem Debian para Alpine

A imagem Alpine inicializa o volume `pgdata_alpine`. Para preservar os dados existentes, mantenha o volume anterior e transfira o conteúdo por backup lógico. No exemplo PowerShell, substitua `databaselab` após `-p` caso o ambiente anterior use outro nome de projeto.

```powershell
$composeAnterior = [IO.Path]::GetTempFileName()
git show 74c3acd:compose.yaml | Set-Content -Encoding UTF8 $composeAnterior
docker compose --project-directory . -p databaselab -f $composeAnterior up -d --wait db
$arquivo = docker compose --project-directory . -p databaselab -f $composeAnterior exec -T db bash /lab/scripts/backup.sh
docker compose --project-directory . -p databaselab -f $composeAnterior stop db
docker compose -p databaselab up -d --build --wait db
docker compose -p databaselab exec -T db bash /lab/scripts/restore.sh $arquivo databaselab_restaurado
Remove-Item -LiteralPath $composeAnterior
```

O script restaura para um banco novo e verifica os saldos, pedidos, pagamentos, entregas e ACLs. Use o nome `databaselab_restaurado` nos comandos destinados à cópia recuperada.
