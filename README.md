# RXSync — sistema

Tudo o que roda por trás da RXSync: os workflows do n8n e as mudanças do banco (Postgres).
O site fica no repositório `rxsync` (público, por causa do GitHub Pages).

## Como funciona

| Pasta | O que tem | O que acontece quando muda na `main` |
|---|---|---|
| `n8n/` | um arquivo por workflow | o workflow é atualizado no n8n e religado |
| `sql/` | mudanças do banco, numeradas (`001_assunto.sql`) | cada arquivo roda **uma vez**, em ordem, inteiro ou nada |
| `sql/historico/` | SQL que já foram rodados à mão antes deste repositório | nada (só registro) |
| `instalacao/` | o que foi configurado uma única vez | nada |

Ordem da publicação: primeiro o SQL, depois os workflows. Se o SQL falhar, nada é publicado.

**Todo dia às 6h** o GitHub copia os workflows do n8n para a pasta `n8n/` (commits `[backup]`).
Assim, o que for mudado direto na tela do n8n também fica guardado aqui.

## No dia a dia

1. O Claude abre um **pull request** com as mudanças e a explicação.
2. O GitHub confere os arquivos (✓ verde no pull request).
3. Você revisa e clica em **Merge**.
4. Em 1 ou 2 minutos está no ar. O resultado aparece na aba **Actions**.

Para desfazer: no pull request, botão **Revert**, e depois Merge do pull request de reversão.

## Regras

- Não renomeie workflows no n8n sem renomear o arquivo aqui (a publicação procura pelo id e pelo nome).
- Um SQL já aplicado não roda de novo. Para mudar o banco outra vez, crie um arquivo novo com o próximo número.
- Não deixe dois workflows com o mesmo nome no n8n.
