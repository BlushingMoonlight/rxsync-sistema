# Instruções para o Claude neste repositório

- O dono (Luan) trabalha só pelo iPad. Toda entrega é um **pull request** em português, com resumo do que muda e o que conferir. Nunca faça merge nem push direto na `main` (exceto os commits `[backup]` do GitHub Actions).
- Antes de editar um workflow, peça uma cópia nova do n8n: mude `.github/backup-agora` (data/hora) num commit na `main` **só se o Luan autorizar**; senão, trabalhe em cima da última cópia `[backup]` e avise.
- `n8n/`: um arquivo por workflow, no formato da cópia (`id`, `name`, `active`, `nodes`, `connections`, `settings`). Mantenha o `id` e o nome. Nunca troque credenciais (`credentials`) sem pedido.
- `sql/`: arquivos novos com o próximo número (`002_assunto.sql`). Um arquivo aplicado nunca é editado; para corrigir, crie outro. Sem `BEGIN/COMMIT` (o arquivo inteiro já roda numa transação). Evite `CREATE INDEX CONCURRENTLY`.
- Banco: Postgres. Tabelas principais: `cadastro` (antes era a planilha), `faq`, `nichos`, `agendamentos`, `grade_horarios`, `fila_espera`, `uso_mensagens`, `integracoes_agenda`, `feriados_regras`, `feriados_config`, `config_segredos`, `deploy_sql`.
- Antes de abrir o PR: `node scripts/verificar.mjs`.
- O site fica em outro repositório: `BlushingMoonlight/rxsync` (GitHub Pages).
