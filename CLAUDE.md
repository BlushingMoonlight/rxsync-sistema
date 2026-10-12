# Instruções para o Claude neste repositório

- O dono (Jean) trabalha só pelo iPad. Toda entrega é um **pull request** em português, com resumo do que muda e o que conferir. Nunca faça merge nem push direto na `main`, exceto o commit que muda `.github/backup-agora` (pede uma cópia nova do n8n) e os `[backup]` do GitHub Actions.
- Antes de editar um workflow, peça uma cópia nova do n8n (mude `.github/backup-agora` na `main`) e trabalhe em cima dela.
- Padrão de nomes (o `verificar.mjs` confere):
  - workflow: `NN - Área - Nome` (00–09 Sistema, 10–19 Atendimento, 20–29 Clientes, 30–39 Financeiro, 40–49 Site); o arquivo tem o mesmo nome;
  - nó: em português, começando pelo que faz ("Ler cadastro"); avisos internos: `Notificar (assunto)`; webhooks: `Webhook` ou `Webhook (assunto)`;
  - nos textos, cite workflows pelo número ("o workflow 30").
- Renomear nó exige atualizar as ligações e todas as referências `$('Nome')`. O `verificar.mjs` acusa referência quebrada.
- `n8n/`: formato da cópia (`id`, `name`, `active`, `nodes`, `connections`, `settings`). Mantenha o `id`. Nunca troque credenciais sem pedido.
- `sql/`: próximo número (`003_assunto.sql`). Um arquivo aplicado nunca é editado; para corrigir, crie outro. Sem `BEGIN/COMMIT` (o arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`.
- `sql/historico/`: estrutura do banco até a criação do repositório, idêntica à produção (conferido em 08/10/2026). Ordem e origem de cada tabela no `LEIA-ME.md`. Novos arquivos `sql/` seguem o mesmo modelo: cabeçalho (o que é, quem usa, pode rodar de novo), `IF NOT EXISTS` e um comentário por coluna.
- Banco (Postgres). Tabelas: `cadastro` (antes a planilha), `faq`, `nichos`, `agendamentos`, `grade_horarios`, `fila_espera`, `uso_mensagens`, `integracoes_agenda`, `feriados_regras`, `feriados_config`, `mini_teste`, `config_segredos`, `deploy_sql` e as temporárias da demonstração do Dr. André, `demo_*` (sql/025, workflow 42). Gravação em `cadastro`/`faq`/`nichos`: `rx_tabela_atualizar(tabela, chave, dados)` e `rx_tabela_inserir(tabela, dados)`. As antigas `rx_planilha_*` estão aposentadas e podem sair num SQL futuro.
- Guarde CPF, CNPJ e telefones só com dígitos (o apóstrofo era coisa da planilha).
- Antes de abrir o PR: `node scripts/verificar.mjs`.
- O site fica em `BlushingMoonlight/rxsync` (GitHub Pages).
