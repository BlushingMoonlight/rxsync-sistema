# Pente fino depois do rebranding (26/10/2026)

**Pedido do Jean:** conferir que tudo o que descreve o sistema bate com o que está no ar depois das 5 entregas do novo
front (DEC-156, plano concluído em 26/10/2026). O pedido incluía:
- o painel em `/painel/` (o `autoedicao.html` só leva para lá);
- o site e a contratação no Âncora;
- a Central clara, a demonstração e os e-mails novos;
- a identidade (ícones, prévias e `theme-color`).

**O que ficou de fora:**
- o n8n e o banco, que não foram analisados;
- o projeto do antigo cliente Enterprise (DEC-153);
- o texto da Política e dos Termos, que não foi mudado (só a lista no fim, para o Jean decidir).

**Base:**
- `rxsync-sistema` 1ccde53 (Merge do #202);
- `rxsync` 060198f (Merge do #84).

**Como foi feito:**
1. Procurei nos documentos dos dois repositórios os nomes e os lugares do painel antigo ("autoedicao", "aba …",
   "Funções da assistente", "Histórico do painel", "Empilhamento", "Agenda › Integração", "Horários › Pagamento",
   "Automática" e outros).
2. Comparei cada caminho "Área › Tela" citado com o código do painel novo (`painel/fonte/` do `rxsync`) e com o
   dicionário de nomes (`docs/mapa/painel-novo.md`, seção 2).
3. Li o que restava em cada página do mapa, no catálogo, nas decisões, no plano, no `docs/lgpd/`, nos CLAUDE.md e
   README e nos textos do site.

## Começo: o que estava velho

| # | Onde | O que estava | Gravidade |
| --- | --- | --- | --- |
| P-01 | `docs/mapa/painel.md` | A página inteira descrevia o painel antigo: o título, o diagrama com `autoedicao.html`, "as 5 abas", Grade, Pagamento, Espera, Funções da assistente, Conta sem os grupos, "sem botão de Bloquear", "o painel volta à regra antiga pelo nome do plano" (o painel novo não tem essa regra), a segurança do `autoedicao.html` e "a faixa Crie sua senha sai no PR seguinte" | alta (é a página de referência do painel) |
| P-02 | `docs/mapa/funcionalidades.md` (catálogo) | Os itens do painel não diziam onde ficam no painel novo; "Funções da assistente", "Marcar como visto", "Grade da clínica", "Agrupar pacientes (empilhamento)"; Agenda › Integração; ficha › Histórico do painel; faltavam a 404, a identidade das páginas e o visual da Central | média |
| P-03 | `docs/mapa/painel-novo.md` | Coluna "Painel de hoje" (é o painel antigo); a coluna Central do dicionário com "Fila", "empilhamento", "modo médicos" e "pré-consulta" (a Central já usa os nomes do painel); os caminhos da seção 6 sem os grupos da Conta (Pessoas, Dados e contrato, Assinatura e WhatsApp) e "Agenda › Espera"; "a aparência da Central não muda"; o tamanho de 369 KB (hoje são 372 KB); o ponto de atenção da "aba Assinatura" no e-mail (corrigido na entrega 5) | média |
| P-04 | `docs/mapa/central.md`, `central-design.md`, `README.md` do mapa | "Histórico do painel" (hoje "Acessos recentes"); contraste "na tabela acima" (tabela que virou histórico); "esqueleto com animação" (não anima mais); janela de 520 px (são 540) | baixa |
| P-05 | `docs/mapa/site.md` | A Central "com as fontes em `central/fontes/`" (a pasta saiu); o diagrama ligando o 29 à passagem, não ao painel; os testes do painel "no Chromium"; Agenda › Integração › Importar a agenda | baixa |
| P-06 | `atendimento.md`, `banco.md`, `clientes.md`, `financeiro.md`, `jornadas.md`, `planos.md` | Painel: Agenda › Integração, Horários › Pagamento, Conta › Assistente, Conta › Equipe, "aba Pacientes", `autoedicao.html` nos diagramas, os preços "no painel `autoedicao.html`", "Empilhamento de horários" | baixa |
| P-07 | `docs/decisoes.md` | A DEC-156 sem dizer que foi concluída nem as duas mudanças do caminho (piloto de 30 minutos, identidade); as decisões que ela ajusta sem a nota: DEC-097 (página da entrada), DEC-103 (lugar da chave "Agenda por médico"), DEC-117 e DEC-125 (visual) e DEC-136 (nome na Central). A DEC-068 já estava certa | média |
| P-08 | `docs/front/plano.md` | Faltava o S14 (o endereço `autoedicao.html` escrito nos e-mails) no "Fora do escopo" e a correção de fato dos testes do painel (são 11, não 9) | baixa |
| P-09 | `CLAUDE.md` e `README.md` do `rxsync-sistema` | Nenhuma linha sobre o front novo (onde fica o painel, o dicionário, o plano); "próximo SQL: o 064" (é o 065); "painel de autoedição" no workflow 24; "aba Pacientes" | média |
| P-10 | `CLAUDE.md` e `README.md` do `rxsync` | O README chamava o `autoedicao.html` de "painel do cliente" e não citava `painel/` nem `404.html`; o CLAUDE.md dizia que "algumas páginas e e-mails" usam o favicon antigo (só o app do paciente da demonstração usa), e não falava do Âncora, do `painel/fonte/`, da Central montada, dos testes no Safari nem das regras novas do `verificar_site.mjs` | média |
| P-11 | `rxsync`: FAQ da página inicial (texto e dados estruturados) | "a aba Pacientes importa a planilha" | baixa |
| P-12 | `rxsync`: `conta-excluir.html` | "Conta › Baixar meus dados" e "peça outro no painel: Conta › Plano e pagamento" (hoje Conta › Dados e contrato › Baixar meus dados e Conta › Cancelar e excluir a conta) | baixa |
| P-13 | `rxsync`: "O que mudou no painel" (Conta › Ajuda) | Faltavam a Lista de espera, o "Bloquear horário", a Conta › WhatsApp, a Equipe e os Acessos recentes (Pessoas) e o Baixar meus dados | baixa |
| P-14 | `docs/lgpd/controladora.md` (C9) | "Titulares: por enquanto, só o dono" (a equipe entra desde a DEC-115) | baixa |

**Sem nada velho:**
- `sistema.md`, `marketing.md` e `demonstracao-dados.md`;
- o resto do `docs/lgpd/` (operadora, promessas, pontos jurídicos);
- os textos da contratação, do onboarding, da conexão e do teste no site;
- o manual e o tutorial da demonstração (falam do app da clínica, não do painel);
- os textos da Central (os nomes já tinham mudado na entrega 5).

**Não é erro:** os nomes que o servidor ainda usa ficam nos documentos quando a frase fala do servidor:
- o endereço do webhook `/autoedicao`;
- o campo `token_autoedicao`;
- os caminhos citados por respostas e e-mails (Conta › Plano e pagamento, Agenda › Horários, Agenda › Documentos…).

As decisões antigas (DEC-001 a DEC-155) também não foram reescritas: são o registro do que valia na época. A situação de
cada uma diz o que mudou.

## Meio: o que foi corrigido (neste lote)

**`rxsync-sistema` (este PR):**
- `docs/mapa/painel.md` (P-01): reescrito com os nomes e os lugares do painel novo, conferidos no código. O que mudou:
  - título, diagrama e tabela de endpoints;
  - Hoje com "Precisa de você" e "Ver resultados";
  - a Agenda com as 3 visões, o ⋯ Mais e o "Bloquear horário", e Agenda › Horários com as 7 páginas;
  - Pacientes › Organizar, o Assistente em 3 grupos e a Conta em 4 grupos;
  - a segurança do painel montado;
  - os pontos de atenção 1, 3, 6 e 7 atualizados.
- `docs/mapa/funcionalidades.md` (P-02):
  - o lugar novo de cada item do painel, em negrito, no começo do "O que faz" (51 itens);
  - nomes novos: "O que ela faz", "Marcar como vista", "Horários de atendimento", "Agrupar pacientes", "Receber dos pacientes";
  - itens novos: 1.23 (404), 1.24 (identidade e prévias) e 6.65 (visual claro da Central);
  - a 1.14 e a 9.06 completadas.
- `docs/mapa/painel-novo.md` (P-03):
  - o cabeçalho diz que o rebranding foi concluído;
  - "Painel antigo" na coluna do dicionário, e a coluna da Central com os nomes de hoje;
  - os caminhos da seção 6 com os grupos da Conta;
  - o tamanho de 372 KB;
  - os pontos de atenção 3 e 9 (o 9 é novo).
- `central.md`, `central-design.md`, `README.md` do mapa, `site.md`, `atendimento.md`, `banco.md`, `clientes.md`,
  `financeiro.md`, `jornadas.md` e `planos.md` (P-04 a P-06).
- `docs/decisoes.md` (P-07):
  - DEC-156 "concluída em 26/10/2026", com os 9 PRs, as duas mudanças do caminho e as decisões que ela ajusta;
  - a nota em DEC-097, DEC-103, DEC-117, DEC-125 e DEC-136, e o índice de cada uma.
- `docs/front/plano.md` (P-08): o S14, a correção de fato 11 e a linha deste pente fino no "Andamento".
- `CLAUDE.md` e `README.md` (P-09): a linha do front novo, o próximo SQL (065), o workflow 24 e o `docs/front/plano.md` nos
  documentos.
- `docs/lgpd/controladora.md` (P-14).

**`rxsync` (PR à parte, público):**
- `README.md` e `CLAUDE.md` (P-10):
  - a lista de páginas com `painel/` e `404.html`, e o que há em `assets/`;
  - o visual (Âncora: `tokens.css`, `site.css`, o `ancora.css` da demonstração);
  - o painel e a Central montados (nunca à mão);
  - os testes no Chrome e no Safari;
  - o que o `verificar_site.mjs` confere;
  - o favicon antigo só para o app do paciente da demonstração;
  - o logo dos e-mails.

  Nada interno.
- `index.html` (P-11): "o painel, em Pacientes, importa a planilha" (na pergunta frequente e nos dados estruturados).
- `conta-excluir.html` (P-12): Conta › Dados e contrato › Baixar meus dados; Conta › Cancelar e excluir a conta.
- `painel/fonte/11_conta.js` (P-13): mais 5 linhas no "O que mudou no painel" (Lista de espera, Bloquear horário,
  WhatsApp da clínica, Pessoas e Baixar meus dados), com o atalho para cada lugar.

**Conferido:**
- `node scripts/verificar.mjs`: tudo certo (34 workflows).
- `node scripts/verificar_site.mjs`: tudo certo (39 páginas).
- Testes de tela das páginas mudadas: `painel_troca`, `painel_p1`, `painel_csp`, `conta_excluir` e `index_csp` no Chrome; `painel_troca` e `painel_p1` também no motor do Safari.

## Fim: a Política e os Termos (só a lista, sem mudança)

Nenhum documento vigente cita uma tela com nome antigo.
- **Política v19:** fala em "painel de configuração", "área Pacientes", "acessos recentes" e "Baixar meus dados". Os
  quatro existem com esses nomes no painel novo.
- **Termos v7:** usam o termo definido "Painel de Configuração" e as áreas "Resultados", "Pacientes" e "Agenda ›
  Documentos" (Anexo I). No painel novo, Documentos é uma visão da Agenda. O caminho "Agenda › Documentos" continua
  certo, e é o mesmo que o servidor cita.
- **Termos v1 a v6:** são imutáveis e não foram olhados.

Nada a decidir aqui, salvo se o Jean preferir, numa versão futura, trocar "Painel de Configuração" por "painel da
clínica" (só nome; não muda nada no serviço).

## Decisões do Jean

1. **S14, o endereço nos e-mails:** alguns e-mails ainda escrevem `rxsync.com.br/autoedicao.html`. O link funciona,
   porque a página leva ao painel novo. Trocar o texto pelo `rxsync.com.br/painel/` mexe nos workflows 23, 24 e 31 e
   num SQL novo. Fazer agora ou deixar? (Está no "Fora do escopo" do plano.)
2. **"Painel de Configuração" nos Termos e na Política:** manter (recomendado: o nome não está errado) ou trocar por
   "painel da clínica" na próxima versão dos documentos.

O que já estava no "Fora do escopo" (S1 a S13, a conta do Search Console e do Bing e as decisões de negócio) continua
igual.
