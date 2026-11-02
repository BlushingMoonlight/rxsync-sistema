# Central RXSync: sistema de design "Âncora" (DEC-068)

[← Mapa](README.md) · [Central (fluxos e ações)](central.md)

Como a Central (`rxsync.com.br/central/`) se organiza, como se navega nela e de que peças ela é feita. Esta página é a
documentação do sistema de design: quem mexer na página da Central segue o que está aqui, e uma mudança de regra
entra aqui no mesmo PR. Os fluxos (ações, banco, Telegram) ficam em [central.md](central.md).

- **Página:** `central/index.html` no site, montada a partir de `central/fonte/` por `scripts/central_montar.mjs`, que
  recalcula a regra de segurança (CSP).
- **Servidor:** o mesmo workflow 04 e as funções `rx_central*`; os níveis de confirmação estão no `sql/030` (DEC-066).
- **Situação:** no ar (plano aprovado em 15/10/2026; página nova desde o `rxsync` depois do `sql/030`). Telas que entraram
  depois e seguem este sistema (N-44): Análise › **Métricas** (`tela_metricas`, DEC-146), o **assistente ao lado** (IA da
  Central, `tela_assistente`, DEC-145), Marketing › **Demonstrações** (`tela_demonstracoes`, DEC-125), a ficha ›
  **Acessos recentes** (antes "Histórico do painel") e o **Enviar conversas** (DEC-131 e DEC-136).

## Visual claro (entrega 5 do novo front, DEC-156)

Desde 26/10/2026 a Central usa o Âncora do painel (P12; cores e medidas em [`painel-novo.md`](painel-novo.md), seção 11).
A organização das seções (abaixo) não mudou. O que mudou:

- **Cores e tamanhos:** vêm do `assets/ancora/tokens.css` (o mesmo arquivo do painel), que o `central_montar.mjs` põe
  antes do estilo da Central; o `central/fonte/estilo.css` só aponta os nomes próprios da Central para os do Âncora.
  A tabela da seção 3 fica como histórico do visual de antes.
- **Claro:** menu lateral, trilho e barra de baixo brancos (fundo 2, borda), o selecionado na marca suave com a barra de
  3 px; cabeçalho sem vidro; cartão sem sombra; a marca (petróleo `#0A5148`) só no botão principal, no link, no foco e
  no selecionado; o verde só para "deu certo"; aviso de informação neutro.
- **Letra:** Inter em tudo, pesos 400 a 600, rótulos sem maiúsculas, nada abaixo de 12 px; a Figtree saiu da Central
  (a pasta `central/fontes/` foi apagada).
- **Aparência:** "Clara" (o padrão) ou "Escura"; o aparelho em modo escuro não muda a Central (sai o "Automática").
- **Movimento:** até 300 ms; o ponto do "Pensando…" do assistente não pisca (a frase e o relógio dizem o que acontece);
  o esqueleto não tem brilho.
- **Caminho no alto:** links de 44 px, e o nome da clínica encurta com "…" sem cobrir o resto.
- **Nomes do painel:** ficha › **Acessos recentes** (era "Histórico do painel"), **Agrupar pacientes** (era
  "Empilhamento") e, em Agregados, **Perguntas antes de agendar** (era "Pré-consulta").
- **Singular e plural certos**, como no painel (`pl(n, 'falha', 'falhas')`): sai o "2 falha(s)", "1 integração(ões)",
  "vez(es)"; o `verificar_site.mjs` trava se um texto da Central voltar a ter "(s)", "(es)", "(ões)" ou "(ns)".
- **Logo:** no alto do menu lateral, do trilho, da barra de cima do celular e da entrada, o ícone do logo
  (`assets/icones/rxsync-192.png`, 32 px) no lugar do quadrado "RX" (revisão do PR do site).
- **Identidade:** `theme-color` e manifest brancos, ícones de `assets/icones/` (favicon de 32 e 512, Tela de Início de
  180 e o manifest com 192 e 512).
- **Conferência:** o `verificar_site.mjs` passa as regras da P12 também no estilo da Central (peso, sombra, Figtree,
  degradê e vidro, escuro só por escolha, "Reduzir movimento", números de largura fixa) e a identidade (com o
  manifest); o `central_acoes.mjs` confere que, com o aparelho no escuro, a Central continua clara.

## 1. Seções (arquitetura de informação)

```mermaid
flowchart TB
  C[Central RXSync] --> H[Hoje]
  C --> CL[Clientes]
  C --> F[Financeiro]
  C --> S[Saúde do sistema]
  C --> A[Análise]
  C --> MK[Marketing]
  C --> AD[Administração]
  C -.->|ícone no alto, chave tela_assistente| IA[Assistente da Central<br/>ao lado ou tela cheia]
  CL --> L[Lista]
  CL --> FI[Ficha da clínica]
  FI --> F1[Visão geral] & F2[Cobrança] & F3[Plano e recursos] & F4[Cadastro] & F5[Histórico] & F6[Ações ▾]
  F4 --> DP[Dados protegidos<br/>chave própria]
  A --> A1[Crescimento] & A2[Uso e limites] & A3[Avisos] & A4[Agregados<br/>só por SQL] & A5[Métricas<br/>chave tela_metricas]
  MK --> P[Prospecção<br/>chave tela_prospeccao]
  MK --> DM[Demonstrações<br/>chave tela_demonstracoes]
  P --> P1[Campanhas] & P8[Públicos] & P2[Números<br/>QR só na tela] & P3[Leads] & P9[Conversas] & P4[Relatórios] & P5[Buscas] & P6[Regras] & P7[Custos]
  AD --> D1[Segurança<br/>Aparelhos e Registro] & D2[API Enterprise] & D3[Ajustes da Central]
```

| Seção | O que fica nela | Ação do servidor | Antes chamava |
|---|---|---|---|
| Hoje | "Precisa da sua atenção" (crítico → atenção → informação), "Agora", 4 números do mês, mensagens de 30 dias, funil de 30 dias | `inicio`, `dinheiro` | Início |
| Clientes › Lista | filtros com contagem (Todas, No ar, Em teste, Atrasadas, Implantação, Suspensas, Saíram), busca, barra de uso | `clientes` | Clientes |
| Clientes › Ficha › Visão geral | situação, caminho da clínica (aceite → pagamento → onboarding → no ar → próxima cobrança), números, alertas da clínica | `cliente` | Ficha |
| Ficha › Cobrança | foto do Asaas, pedidos ao Asaas, plano e preço, teste grátis, combinados | `cliente` (completa) | blocos da fase 4 |
| Ficha › Plano e recursos | `rx_recursos`, liberações, botões `func_*`, limites e franquia | `cliente` (completa) | blocos da fase 4 |
| Ficha › Cadastro | assistente, configurações, onboarding, links; **Dados protegidos** (CPF, CNPJ, faturamento, aceite) | `cliente`, `cliente_sensivel` | grupos e tela sensível |
| Ficha › Histórico | linha do tempo, avisos e registro desta clínica | `cliente` (completa) | linha do tempo |
| Ficha › Ações ▾ | pausar, retomar, suspender, reativar, agendar ou desfazer cancelamento, links, link novo, clínica de teste da cobrança | ações da fase 4 | blocos Situação e Links |
| Financeiro | receita, pagantes, testes, atrasos, suspensos, cancelamentos | `dinheiro` | Dinheiro |
| Saúde do sistema | falhas por workflow, WhatsApp, agendas externas, avisos de eventos, SQL, GitHub | `sistema` | Sistema |
| Análise › Crescimento | abas 30 e 90 dias, mini testes do site, pedidos de demonstração | `funil`, `funil_completo` | Funil, Funil completo |
| Análise › Uso e limites | mensagens × franquia por clínica, projeção | `uso` | Uso e limites |
| Análise › Avisos | o que passou pelo Telegram, sem o texto | `avisos` | Avisos |
| Análise › Agregados | contagens e médias (só com a chave ligada por SQL, DEC-057) | `agregados` | Agregados |
| Marketing › Prospecção | 9 abas, nesta ordem: Campanhas, Públicos, Números, Leads, Conversas, Relatórios, Buscas, Regras e Custos. Campanhas (chaves, 7 dias, atenção, árvore Campanha › Conjunto › Anúncio com interruptores e o editor de cada camada), Números (QR só na janela, nunca guardado), Leads (lista e conversa), Relatórios (± margem de erro, vencedor), Buscas, Regras, Custos. Na aba Campanhas, o cartão Sinal de vida (52 e 53, disparo parado, DEC-087). Públicos (DEC-088, `rxsync` #49: lista com o teto geral de créditos; cada público com Contatos, telefone só com os 4 últimos dígitos, e Configuração); o conjunto escolhe os públicos do fuso da entrega; Leads, Relatórios e Buscas filtram por público. Só aparece com a chave `tela_prospeccao` | `prosp_*` (ver [marketing](marketing.md#central-página-e-ações)) | — (nova, PR 3) |
| Administração › Segurança | abas Aparelhos e Registro (lista + detalhe) | `sessoes`, `registro` | Segurança |
| Administração › API (Enterprise) | chaves, uso de 7 dias, limites, criar e revogar | `chaves_api` | Chaves da API |
| Administração › Ajustes da Central | liga/desliga (num toque), o cartão Sinal de vida abaixo das chaves da prospecção (DEC-087), Aparência, Sair | `config` (com `prosp_motor`), `ligar_chave` | Chaves |

## 2. Navegação

| Tamanho | Largura | Navegação | Conteúdo |
|---|---|---|---|
| Celular | < 768 px | barra de cima (voltar, título, busca, avisos) e barra de baixo: Hoje, Clientes, Prospecção, Avisos, Mais, com contador (DEC-191) | uma coluna; a ficha abre por cima da lista |
| iPad em pé | 768–1023 px | trilho de 96 px: Hoje, Clientes, Prospecção, Demonstrações, Avisos, Financeiro e Mais (DEC-191); barra de cima com caminho e busca | uma coluna larga; janelas no centro |
| iPad deitado | 1024–1439 px | menu lateral de 256 px em grupos (Operação, Vendas, Análise, Sistema; DEC-191), recolhível para 76 px | lista + detalhe em Clientes e no Registro |
| Computador | ≥ 1440 px | o mesmo menu lateral; ⌘K abre a busca | lista + detalhe, até 1.180 px de conteúdo |

No iPad em pé e no celular, o resto fica em **Mais**, em 3 grupos (Análise, Sistema e Conta); no celular, antes deles,
o que não cabe na barra (Financeiro e Demonstrações). A árvore completa está em [central.md](central.md), seção
"Árvore" (DEC-191). Toda mudança aqui segue o [método de produto](../front/metodo.md) (DEC-192).

```mermaid
flowchart LR
  B[Busca global<br/>lupa ou ⌘K] --> CL[clínicas por nome ou CLI-…]
  B --> T[telas: cobrança, registro…]
  CL --> FI[Ficha da clínica]
  M[Caminho: Clientes › Clínica › Cobrança] --> FI
```

| Origem | Destino | O que passa |
|---|---|---|
| Busca | lista de clínicas | A ação `clientes`, lida uma vez por sessão e guardada só na memória da página. |
| Página | endereço | Só a tela, o código da clínica e a aba (`#clientes/CLI-009/cobranca`); nunca dado pessoal. |
| Barra de cima | caminho | Cada parte é um link de pelo menos 32 px; no celular, vira "voltar" + título. |

## 3. Tokens (até a entrega 5; histórico)

O visual de antes de 26/10/2026. Hoje valem as cores do Âncora (seção "Visual claro", no alto).

São 3 camadas: primitivos → semânticos → componentes. Os componentes usam só os semânticos; o modo escuro troca só os
semânticos. Contraste medido (WCAG 2.2 AA: 4,5:1 no texto, 3:1 em bordas e controles).

| Semântico | Claro | Escuro | Contraste |
|---|---|---|---|
| `--fundo` / `--superficie` | `#f2f5f7` / `#ffffff` | `#0b1220` / `#111a2c` | — |
| `--texto` | `#0f172a` | `#e8edf5` | 17:1 / 14:1 |
| `--texto-3` (fraco) | `#5b6676` | `#98a4b6` | 5,8:1 / 6,9:1 |
| `--primaria` (botão) | `#047857`, texto branco | `#10b981`, texto `#0a1020` | 5,5:1 / 6,9:1 |
| `--ok` | `#ecfdf5` / `#065f46` | `#0f2e27` / `#6ee7b7` | 7,3:1 / 9,6:1 |
| `--atencao` | `#fffbeb` / `#92400e` | `#33270a` / `#fcd34d` | 6,8:1 / 10,2:1 |
| `--perigo` | `#fff1f2` / `#9f1239`; botão `#be123c` | `#3a1220` / `#fda4af` | 7,3:1 / 8,6:1; botão 6,3:1 |
| `--info` | `#eef2ff` / `#3730a3` | `#1e2550` / `#c7d2fe` | 8,9:1 |
| `--nav` (menu lateral) | `#0a1020` / `#aab6c6` | `#070c18` / `#aab6c6` | 9,2:1 |
| `--toggle-off` | `#64748b` | `#7c8aa0` | 4,8:1 / 5,0:1 |

| Grupo | Valores |
|---|---|
| Tipografia (Figtree, no site) | título da tela 24/30 px 800 · bloco 16 px 700 · número 24 px 800 alinhado · texto 16 px 400 (1,5) · secundário 13–14 px · rótulo 11–12 px 700 maiúsculas |
| Espaço | 4 · 8 · 12 · 16 · 20 · 24 · 32 · 40 · 48 px |
| Raio | 6 · 10 (botão, campo) · 14 (cartão) · 20 (janela) · cheio |
| Sombra | 1 (cartão) · 2 (menu) · 3 (janela); no escuro, só 2 e 3 |
| Medidas | alvo de toque 44 px · barra de cima 56 · barra de baixo 64 + área segura · trilho 88 · lateral 256/76 |

## 4. Componentes

| Componente | Regra |
|---|---|
| Botão | primário (1 por área), secundário, fantasma, perigo, perigo secundário; ≥ 44 px; o texto diz o que acontece |
| Toggle | `role="switch"`, 52 × 32 px; um toque; mensagem rápida com "Desfazer"; chave "só por PR" vira etiqueta |
| Campo, seleção, área de texto | rótulo sempre visível, ajuda embaixo, erro com motivo e solução, 16 px |
| Abas | `role="tablist"`, roláveis no celular, a aba ativa no endereço |
| Cartão | cabeçalho (título + ação) e corpo; sem cartão dentro de cartão |
| Lista e tabela | linha de 60 px (iniciais, título, linha secundária, etiqueta); tabela larga rola dentro do quadro |
| Etiqueta de situação | cor + ponto + palavra (nunca só cor) |
| Aviso | atenção, perigo ou informação, com ícone e o que fazer |
| Janela | até 540 px no centro; nível 2: antes/depois + Confirmar; nível 3: + nome da clínica |
| Folha que sobe de baixo | a janela no celular: alça, botões empilhados, principal perto do polegar |
| Mensagem rápida | 6 s, com "Desfazer" quando dá, `role="status"` |
| Vazio, carregando, erro | o que vai aparecer; esqueleto com o formato do conteúdo; o que houve + "Tentar de novo" |
| Menu lateral, trilho, barra de baixo | `aria-current="page"` e contador de pendências |
| Busca | janela com campo grande; tela cheia no celular; setas e Enter |
| Indicador | rótulo, valor, variação (cor nunca é a única informação) |
| Gráfico | desenhado na página, com descrição em texto |
| Ícones | 24 ícones de traço 1,8 em grade de 24, desenhados na página; 16, 20 ou 24 px; nunca maiores que 48 px (`verificar_site.mjs` e `central_telas.mjs`) |

## 5. Interação

| Padrão | Como funciona | Servidor |
|---|---|---|
| Liga/desliga | um toque; registro, Telegram e "Desfazer" (mudar de novo) | `ligar_chave` sem CONFIRMAR (DEC-066) |
| Nível 1 | botão Salvar | nada além da sessão |
| Nível 2 | janela com antes/depois e Confirmar | `confirmacao = 'CONFIRMAR'` |
| Nível 3 | janela, antes/depois e o nome da clínica digitado; o botão só libera com o nome certo | `confirmacao_nome` (`rx_texto_busca`) |
| Desfazer | na mensagem rápida (6 s) e no Histórico, quando a ação permite | `desfazer` (nível 2) |

A lista de ações por nível está em [central.md](central.md) (Níveis de confirmação). A página lê os níveis da ação
`config` e não guarda uma cópia.

## 6. Acessibilidade, temas e movimento

- WCAG 2.2 AA: contraste medido (a tabela do Âncora, [painel-novo.md](painel-novo.md), seção 11), foco visível de 3 px, foco preso nas janelas (Esc fecha e o foco volta
  ao botão de origem), alvos de 44 px (links do caminho também, desde a entrega 5).
- Leitor de tela: landmarks, `aria-current`, `role="switch"`, `role="tablist"`, `role="alertdialog"` no nível 3,
  `role="status"` nas mensagens rápidas, gráficos com texto, título da página a cada troca de tela.
- Claro ou escuro (Ajustes › Aparência), claro como padrão; o escuro só pela escolha (desde a entrega 5 do novo front).
  A escolha é um dos três itens no `localStorage` (com a lembrança do aparelho, DEC-109, e a data do "Agora não" do
  cartão de instalar, auditoria de 01/11/2026).
- "Reduzir movimento": sem animação de folha e toggle (o esqueleto não anima desde a entrega 5); nada anima mais de 300 ms.
- Zoom de 200% sem rolagem para o lado.

## 7. Segurança da página (não muda com o redesenho)

| Regra | Como é conferida |
|---|---|
| Nenhum script, fonte ou biblioteca de fora | `verificar_site.mjs` (CSP e `src`/`href` externos) |
| CSP com sha256 do `<script>` e do `<style>` (opção A, DEC-068) | `central_csp.mjs` / `central_montar.mjs` e `verificar_site.mjs` |
| Texto do banco só por `textContent` | `verificar_site.mjs` proíbe `innerHTML =` |
| Sessão só na memória e no `sessionStorage`; nada sensível no navegador nem no endereço | `verificar_site.mjs` e o teste da página |
| Dados protegidos somem ao sair da aba e quando a Central vai para o fundo | teste da página |
| Entrada DEC-062 igual | sem mudança |

## Pontos de atenção

1. **Duas fontes de verdade evitadas, uma restante.** Os níveis vêm do servidor (`config`), mas os rótulos e a ordem
   das telas ficam só na página; uma ação nova precisa de nível no SQL (o `verificar.mjs` acusa) e de lugar na página.
2. **A busca usa a lista de clínicas da memória.** Uma clínica cadastrada depois de abrir a Central só aparece depois de
   "Atualizar".
3. **Entre os Merges** do `sql/030` e da página nova, as ações de nível 3 da página antiga são recusadas (DEC-066).
4. **Níveis da prospecção em três lugares.** O nível de cada `prosp_*` está no SQL (`sql/031`), na página (`nivelDe`,
   para pedir a confirmação certa de primeira) e no `verificar_site.mjs` do site. Se o servidor pedir um nível maior, a
   página pergunta de novo uma vez (não fica presa), mas a mudança de nível precisa ir nos três. Os níveis dos
   públicos estão nos três desde o `rxsync` #49 (`sql/036`, DEC-088).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-057](../decisoes.md#dec-057) · Agregados de pacientes desligados até a análise jurídica
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código no Telegram particular
- [DEC-066](../decisoes.md#dec-066) · Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor
- [DEC-067](../decisoes.md#dec-067) · Central: chaves padrão (telas de leitura e edições de baixo risco ligadas)
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-071](../decisoes.md#dec-071) · Números de prospecção na mesma Evolution: só o 54 usa a chave geral; IP compartilhado (risco aceito)
- [DEC-078](../decisoes.md#dec-078) · Central › Marketing: chaves desligadas e níveis (exceção à DEC-066)
- [DEC-088](../decisoes.md#dec-088) · Públicos na prospecção: a busca e os contatos saem do conjunto
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor
