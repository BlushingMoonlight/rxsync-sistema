# Estrutura do banco até a criação deste repositório

Todos os arquivos seguem o mesmo modelo: cabeçalho com o que é, quem usa e se pode rodar de novo; `CREATE TABLE IF NOT EXISTS` com um comentário por coluna; índices e regras logo abaixo.

Eles **não rodam sozinhos** (a publicação só roda a pasta `sql/`). Servem de registro e de instalação: rodando os arquivos nesta ordem num Postgres vazio, e depois `instalacao/preparar_banco.sql` e os arquivos de `sql/` em ordem, sai um banco **idêntico** ao de produção. Isso foi conferido em 08/10/2026, comparando tabela por tabela, coluna por coluna, índices e regras com o banco real.

| Ordem | Arquivo | O que cria |
|---|---|---|
| 01 | `01_agendamentos.sql` | `agendamentos` (tabela original) |
| 02 | `02_grade_horarios.sql` | `grade_horarios` (tabela original) |
| 03 | `03_fila_espera.sql` | `fila_espera` (tabela original) |
| 04 | `04_uso_mensagens.sql` | `uso_mensagens` |
| 05 | `05_assistente_dono.sql` | coluna `dono` em `uso_mensagens` |
| 06 | `06_documentos_recebidos.sql` | `documentos_recebidos` |
| 07 | `07_pesquisa_satisfacao.sql` | colunas `pesquisa_*` em `agendamentos` |
| 08 | `08_mini_teste.sql` | `mini_teste` |
| 09 | `09_integracao_agenda.sql` | `integracoes_agenda`, `config_segredos` e colunas `externo_*` / `origem_externa` em `agendamentos` |
| 10 | `10_feriados.sql` | `feriados_regras` (com as regras), `feriados_config`, funções `pascoa` e `feriado_nome` |
| 11 | `11_cadastro_faq_nichos.sql` | `cadastro`, `faq`, `nichos` e as primeiras funções de gravação |

Depois deles: `instalacao/preparar_banco.sql` (`deploy_sql`, token e `rx_aplicar_sql`) e `sql/001_…`, `sql/002_…` em diante.

**Atenção aos cabeçalhos:** o "Usada pelos workflows…" de cada arquivo daqui conta só quem usava a tabela em 08/10/2026 (por exemplo, a `uso_mensagens` também é gravada pelo 14 e pelo 28; a `agendamentos` também é lida pelo 03, pelo 14 e pelo 26). Como arquivo aplicado não se edita, a lista atual de quem lê e quem grava cada tabela fica no [mapa do banco](../../docs/mapa/banco.md), seção 8.

## De onde vem cada tabela

| Tabela | Arquivos |
|---|---|
| `agendamentos` | 01, 07, 09 |
| `grade_horarios` | 02 |
| `fila_espera` | 03 |
| `uso_mensagens` | 04, 05 |
| `documentos_recebidos` | 06 |
| `mini_teste` | 08 |
| `integracoes_agenda`, `config_segredos` | 09 (e `config_segredos` também em `instalacao/preparar_banco.sql`) |
| `feriados_regras`, `feriados_config` | 10 |
| `cadastro`, `faq`, `nichos` | 11 (funções novas em `sql/002`) |
| `deploy_sql` | `instalacao/preparar_banco.sql` |

Daqui para a frente, toda mudança do banco, em qualquer tabela, entra em `sql/` com número (`003_...`, `004_...`).
