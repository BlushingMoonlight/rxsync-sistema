# Central RXSync (workflows 04 e 05)

[← Mapa](README.md)

Painel do administrador da RXSync em `rxsync.com.br/central/`: clientes, funil, dinheiro, uso, saúde do sistema,
avisos e acessos num lugar só, com edições aos poucos. Só o Jean entra. Decisões: DEC-053 a DEC-060.

- **Página:** `central/` no site (`rxsync`), sem nenhum script de terceiros (chega no PR do site).
- **n8n:** workflow **04** (`POST /webhook/central`) e workflow **05** (coleta).
- **Banco:** `sql/027_central.sql` (tabelas `central_*`, `pedidos_demonstracao`, `indicadores_dia` e as funções
  `rx_central_*`).
- **Quem grava para a Central:** 01 (falhas), 02 (avisos), 41 (pedidos de demonstração), 05 (WhatsApp, GitHub, foto
  do dia); o 03 apaga no prazo.

| Nº | Workflow | Dispara | Banco | Serviços externos |
|---|---|---|---|---|
| 04 | Sistema - Central do administrador | webhook `POST /central` (página da Central) | `rx_central`, `rx_central_preparar`, `rx_central_concluir` | Telegram (aviso de entrada, bloqueio, código de primeiro acesso, edições) |
| 05 | Sistema - Coleta da central | todo dia às 23h50 (foto); a cada 10 minutos (WhatsApp); webhook `POST /central-github` (Action) | `rx_central_foto_dia`, `rx_central_whatsapp_gravar`, `rx_central_github_gravar`, `config_segredos` (token de deploy) | Evolution API (só leitura do estado) |

## Como funciona

```mermaid
flowchart LR
  PG_C[Página central/] -->|acao + sessão no cabeçalho| W04[04 Central]
  W04 -->|Porteiro: lista fechada| F[(rx_central*<br/>funções fixas)]
  W04 -->|código de 6 dígitos| T[nó TOTP<br/>credencial TOTP Central]
  W04 -. entrada, bloqueio, edição .-> TG[Telegram]
  W01[01 Alerta de erro] -->|depois do Telegram| F
  W02[02 Notificações] -->|depois do Telegram:<br/>categoria, tipo, clínica| F
  W41[41 Formulário] -->|depois do Telegram| F
  W05[05 Coleta] -->|foto do dia, WhatsApp, GitHub| F
  GH[Action central.yml] -->|GITHUB_TOKEN só leitura| W05
  W03[03 Limpeza] -->|prazos| F
```

| Origem | Destino | O que passa |
|---|---|---|
| Página | 04 | `{acao, dados}` no corpo; a sessão no cabeçalho `x-rxsync-sessao` (nunca no endereço); `x-rxsync-origem: rxsync-site-2026`; dicas `x-rxsync-aparelho` (iPad, iPhone, Mac…) e `x-rxsync-app: sim` (aberta pela Tela de Início). |
| 04 | banco | Uma função fixa por caminho: `rx_central` (telas, edições, sair, primeiro acesso), `rx_central_preparar` e `rx_central_concluir` (entrar, confirmar o primeiro acesso, ligar uma chave). Nunca SQL montado com o pedido. |
| 04 | Telegram | O que a função devolver em `telegram`: aviso de toda entrada (DEC-059), bloqueio, código de primeiro acesso, edições, chave ligada, erro interno, banco fora. |
| 04 | página | Só `resposta` (o `telegram` nunca volta para a página). Cabeçalho `Cache-Control: no-store`. |
| 41 | Telegram e banco | O aviso de Vendas é só "📋 Novo pedido de demonstração, veja na Central › Funil"; os dados (nome, clínica, e-mail, WhatsApp, sistema, plano) ficam só em `pedidos_demonstracao` e aparecem no Funil. Se a gravação falhar, um segundo aviso sem dados diz que o pedido não foi guardado (DEC-061). |
| 01, 02, 41 | banco | **Depois** do Telegram, com "continuar se falhar": se o banco falhar, o aviso já saiu (provado no simulador, `scripts/cenarios/01_*`, `02_*` e `41_*`; o `verificar.mjs` confere a ordem). |
| 05 | Evolution | `GET /instance/connectionState/{instância}` das clínicas no ar, a cada 10 minutos (as mesmas que o 23 vigia). Só leitura; o 23 continua avisando quando cai. |
| Action `central.yml` | 05 | A cada 3 horas e depois de cada publicação ou cópia: últimas execuções das Actions, Issues abertas por prioridade (títulos só das P1) e PRs abertos. Usa o `GITHUB_TOKEN` da própria Action (só leitura) e o `DEPLOY_TOKEN` (como o aviso do 02). |

## Entrada e segurança

- **Dois fatores** (Termos, Anexo II, item 7: CONTRATO): senha + código de 6 dígitos do app Senhas (TOTP, RFC 6238,
  30 s, SHA-1, 6 dígitos).
  - Senha: bcrypt (`crypt`, pgcrypto, custo 12), mínimo 12 caracteres.
  - Código: conferido pelo **nó TOTP do 04**; o segredo fica só na **credencial "TOTP Central" do n8n** (cifrada pelo
    n8n com a chave do próprio n8n, fora do banco da RXSync e fora do repositório; DEC-054). O banco guarda o último
    intervalo aceito: o mesmo código não vale duas vezes.
  - Entre a senha e o código existe um **desafio** (sorteado no banco, vale 2 minutos, uso único): prova, no banco, que a
    senha foi conferida antes do código.
  - 10 **códigos de recuperação** (`XXXX-XXXX`), mostrados uma vez só, guardados como bcrypt; cada um vale uma vez e
    substitui o código de 6 dígitos.
- **Primeiro acesso:** "estado" diz se está liberado → "primeiro_pedir" manda um código de 8 dígitos pelo Telegram
  (10 minutos, uso único, no máximo 3 por hora) → "primeiro_senha" (código + senha nova) devolve um desafio de 30 minutos
  → a página sorteia a chave do autenticador **no próprio iPad** e mostra a chave e o link `otpauth://` → o Jean adiciona
  no app Senhas e cola a mesma chave na credencial "TOTP Central" do n8n → "primeiro_confirmar" (desafio + código)
  devolve a sessão e os 10 códigos de recuperação. Depois disso o primeiro acesso fica desligado e **não volta pela
  internet**; só um SQL novo num PR com `SELECT rx_central_reiniciar();` (sem senha nem código no arquivo) libera um
  novo primeiro acesso.
- **Sessão:** sorteada no banco (`gen_random_bytes(32)`), o banco guarda só o SHA-256; vale 8 horas no máximo e 30
  minutos sem uso. Lista de aparelhos, "encerrar" um e "Sair de todos os aparelhos" (avisa no Telegram).
- **Bloqueio** (DEC-058): 5 tentativas erradas do mesmo IP em 15 minutos bloqueiam esse IP por 15 minutos; 20 erradas
  no total em 1 hora bloqueiam todo mundo por 15 minutos. Um aviso no Telegram por bloqueio. O nó TOTP sem credencial
  não conta como tentativa errada.
- **Registro** (12 meses): entrada, entrada errada, bloqueio, saída, sessão encerrada, chave ligada ou desligada, cada
  edição (antes e depois), desfazer, erro interno. IP e aparelho resumido. Nunca senha, código, chave ou segredo.
- **O 04 não guarda execuções**, nem as com erro (passam senha e códigos). Erro inesperado no banco volta como
  "erro interno CÓDIGO" (sem o texto) e avisa no Telegram.
- **Não entra na Central** (DEC-053): conversas, nomes e telefones de pacientes, conteúdo das execuções do n8n,
  credenciais e segredos, SQL livre, apagar clínica, ligar ou desligar workflow, modo suporte, plano Enterprise e
  `cancelar_em` (só com aprovação à parte).

## Ações

Todas: `POST /webhook/central` com `{acao, dados}`; resposta `{ok, ...}`. `ok: false` traz `mensagem`; `sair: true`
manda a página para a tela de entrada; `desligada: true` + `chave` dizem que a tela ou a edição está desligada.

| Ação | Sessão | Dados | Resposta (`ok: true`) |
|---|---|---|---|
| `estado` | não | — | `primeiro_acesso`, `falta_autenticador` |
| `primeiro_pedir` | não | — | `mensagem` (o código vai só para o Telegram) |
| `primeiro_senha` | não | `codigo` (8 dígitos), `senha` | `desafio` |
| `primeiro_confirmar` | não | `desafio`, `codigo` (6) | `sessao`, `recuperacao` (10 códigos) |
| `entrar` | não | `senha` e `codigo` (6) ou `recuperacao` | `sessao` (com recuperação: `recuperacao_restam`) |
| `config` | sim | — | `chaves` (todas, com `valor`, `descricao`, `fase`, `so_por_sql`), `sessao`, `recuperacao_restam` |
| `ligar_chave` | sim | `chave`, `valor` (SIM ou NAO), `codigo` (6) | `chave`, `antes`, `depois` |
| `sair`, `sair_todos` | sim | — | `sair: true` |
| `encerrar_sessao` | sim | `id` | — |
| `inicio` | sim | — | `dados`: `pendencias`, `numeros`, `funil_30d`, `ultimos_avisos` |
| `clientes` | sim | — | `dados.clientes` |
| `cliente` | sim | `cliente_id` | `cliente` (ficha; sem token, CPF, CNPJ, chave ou segredo; `pacientes` só com a chave de agregados ligada) |
| `dinheiro` | sim | — | `dados` (mesmas regras do resumo do 31; atraso detalhado só no Telegram, porque vem do Asaas) |
| `uso` | sim | — | `dados.clinicas`, `dados.total_30d` |
| `sistema` | sim | — | `dados` (falhas, SQL aplicados, último aviso, WhatsApp, integrações, avisos de eventos; `github` só com `tela_sistema_github`) |
| `avisos` | sim | `categoria`?, `cliente_id`? | `dados.avisos` (200 últimos), `dados.por_categoria_7d` |
| `funil` | sim | — | `dados` (30 dias por dia, totais e 50 últimos pedidos de demonstração) |
| `sessoes` | sim | — | `dados.sessoes`, `dados.recuperacao_restam` |
| `funil_completo` | sim | — | `dados` (90 dias, origem e especialidade do mini teste, origem dos cadastros, conversão, tempo até o go-live, parados, onboarding vencido) |
| `registro` | sim | — | `dados.registro` (300 últimos) |
| `chaves_api` | sim | — | `dados.chaves` (com uso de 7 dias), `dados.chaves_desconhecidas_7d` |
| `agregados` | sim | — | `dados.clinicas` (contagens e médias por clínica) |
| `editar_limites` | sim | `cliente_id`, `franquia_mensagens`, `limitar_franquia`, `dono_limite_dia`, `confirmacao: "CONFIRMAR"` | `antes`, `depois`, `registro_id`, `pode_desfazer` |
| `reenviar_onboarding` | sim | `cliente_id`, `confirmacao` | `antes`, `depois` (o 21 manda o link novo em até 10 minutos) |
| `chave_api_criar` | sim | `cliente_id`, `nome`, `confirmacao` | `chave` (mostrada uma vez só), `prefixo` |
| `chave_api_revogar` | sim | `id`, `confirmacao` | `revogadas` |
| `aviso_destino_definir` | sim | `cliente_id`, `url`, `confirmacao` | `segredo` (uma vez só), `antes`, `depois` |
| `aviso_destino_desligar` | sim | `cliente_id`, `confirmacao` | — |
| `desfazer` | sim | `registro_id`, `confirmacao` | — (desfaz `editar_limites` e `chave_api_criar`) |

## Chaves de ligar e desligar (`central_config`)

| Chave | Começa | Fase | Liga pela Central? |
|---|---|---|---|
| `tela_inicio`, `tela_clientes`, `tela_dinheiro`, `tela_uso`, `tela_sistema`, `tela_avisos`, `tela_funil`, `tela_sessoes` | SIM | 1 | sim (com o código de 6 dígitos) |
| `tela_funil_completo`, `tela_sistema_github`, `tela_registro`, `tela_chaves_api` | NAO | 2 | sim (com o código) |
| `tela_agregados_pacientes` | NAO | 2 | **não**: só por SQL num PR, depois da análise jurídica (DEC-057) |
| `editar_limites`, `editar_onboarding`, `editar_chaves_api`, `editar_avisos_eventos` | NAO | 3 | sim (com o código) |
| `asaas_ambiente` | sandbox | — | não: muda no PR que sair do sandbox (#66) |

## Tipos de aviso (`central_avisos.tipo`)

O 02 reconhece o tipo pelo começo do aviso (lista fixa no nó **Resumir aviso (central)**) e tira a clínica (`CLI-...` ou
`RX-TESTE-INTERNA`). Aviso fora da lista vira `outro` (ou `painel_movimento`, na categoria painel).

| Categoria | Tipos |
|---|---|
| vendas | `cadastro_teste`, `contratacao_nova`, `mini_teste_comecou`, `mini_teste_terminou`, `pedido_demonstracao`, `pedido_demonstracao_nao_gravado` |
| clientes | `onboarding_enviado`, `onboarding_concluido`, `no_ar`, `teste_ambiente_criado`, `teste_fim_proximo`, `teste_encerrado`, `teste_virou_contrato`, `pago_na_implantacao`, `teste_parado` |
| alertas | `aviso_equipe_nao_chegou`, `franquia_100`, `franquia_80`, `integracao_agenda`, `assistente_dono_falhou`, `whatsapp_caiu`, `whatsapp_voltou`, `aviso_evento_nao_entregue`, `mini_teste_teto`, `copia_n8n_parada` |
| financeiro | `cobranca_criada`, `cobranca_faltam_dados`, `cobranca_incompleta`, `pagamento_confirmado`, `mensalidade_recebida`, `taxa_recebida`, `atraso_na_implantacao`, `pagamento_atrasado`, `pagamento_nao_identificado`, `nota_fiscal_erro`, `reativado_apos_atraso`, `valor_divergente`, `aviso_suspensao`, `suspenso`, `reativado`, `atraso_30_dias`, `contrato_encerrado`, `valor_atualizado`, `resumo_do_dia`, `troca_de_plano`, `teste_encerrado_pelo_cliente`, `pedido_cancelamento`, `cancelamento_agendado`, `cancelamento_desfeito`, `teste_quer_pagar`, `pedido_assinatura` |
| suporte | `ajuda_agenda`, `email_recebido` |
| painel | `painel_movimento` |
| sistema | `exclusao_amanha`, `exclusao_falhou`, `dados_apagados` |

## Prazos (DEC-053)

| Dado | Prazo | Quem apaga |
|---|---|---|
| `central_registro` | 12 meses | 03 (`rx_central_limpar`) |
| `central_avisos`, `central_falhas` | 90 dias | 03 |
| `pedidos_demonstracao` | 180 dias (Política v9, seção 8) | 03 |
| `indicadores_dia` | 25 meses | 03 |
| `central_sessoes` | 30 dias depois do fim (entrada e saída ficam no registro) | 03 |
| `central_desafios`, `central_primeiro_codigo` | 1 dia depois de vencer | 03 |

## Pontos de atenção

Só anotações; nada foi corrigido.

1. **Mesmo endereço do site público.** A Central fica em `rxsync.com.br`, com o Google Analytics (index, contratar,
   onboarding) e as bibliotecas de fora do `conectar.html` (#93). A sessão fica só na memória da página e no
   `sessionStorage` da aba (nunca no `localStorage`); aberta pela Tela de Início do iPad, ela fica separada do Safari.
2. **Sem cabeçalhos de segurança.** O GitHub Pages não deixa mandar cabeçalhos: a regra de segurança da página vai em
   `<meta>`, onde `frame-ancestors` não vale. A página se recusa a abrir dentro de outra, e toda edição pede "CONFIRMAR".
3. **O nome do n8n é de terceiro** (sslip.io, DEC-052): quem desviar esse DNS pode capturar uma entrada na hora em que
   ela acontece. O aviso de toda entrada no Telegram (DEC-059) mostra isso na hora.
4. **Quem tem o `DEPLOY_TOKEN` ou a `N8N_API_KEY`** já tem acesso a tudo (#95): pode rodar `rx_central_reiniciar` ou
   mudar o 04. Mesmo assim, o novo primeiro acesso só termina com o código que vai para o Telegram do Jean. A Action
   `central.yml` passa a usar o `DEPLOY_TOKEN` também.
5. **Mesma credencial do Postgres de todos os workflows.** As funções `rx_central_*` podem ser chamadas por qualquer
   workflow. Um usuário próprio do banco para a Central seria mudança de credencial (fora deste pacote).
6. **Código só do intervalo atual.** O nó TOTP calcula só o código de agora; digitado no fim dos 30 segundos, pode
   chegar já vencido: é só digitar o próximo.
7. **Regras de assinantes repetidas** (#82): a tela Dinheiro repete em SQL as regras do resumo do 31. Mudou uma,
   muda a outra.
8. **Saída do sandbox (#66):** o PR que sair do sandbox muda também `asaas_ambiente` para `producao`.

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-054](../decisoes.md#dec-054) · Entrada na Central: senha + código do app Senhas, primeiro acesso pelo Telegram
- [DEC-055](../decisoes.md#dec-055) · Avisos na Central sem o texto
- [DEC-056](../decisoes.md#dec-056) · Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho
- [DEC-057](../decisoes.md#dec-057) · Agregados de pacientes desligados até a análise jurídica
- [DEC-058](../decisoes.md#dec-058) · Bloqueio por tentativas erradas na Central
- [DEC-059](../decisoes.md#dec-059) · Aviso de toda entrada na Central no Telegram
- [DEC-060](../decisoes.md#dec-060) · Coleta da Central sem credencial nova (GitHub pela Action, WhatsApp pelo 05)
- [DEC-061](../decisoes.md#dec-061) · Pedido de demonstração: Telegram sem dados; o 41 não guarda execuções que dão certo
