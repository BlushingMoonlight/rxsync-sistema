# RXSync: plano do novo front (documento único)

<!-- caminhos-antigos: começo (documento histórico: guarda os caminhos da época em que foi escrito; não são conferidos, DEC-208) -->

Versão 7, final, de 25/10/2026. **Concluído em 26/10/2026** (as 5 entregas; ver "Andamento"). Este arquivo junta todas as abas e subabas do documento "RXSync: plano do novo front" e é a única coisa necessária para o rebranding.

**Claude Code: comece pela seção "Roteiro para o Claude Code (comece aqui)", logo no início da parte "Plano", e siga as 5 entregas na ordem (9 PRs, número fechado, nenhuma Issue nova).** Na entrega 1, guarde este arquivo como `docs/front/plano.md` no `rxsync-sistema`; daí em diante ele é a fonte única e é atualizado no próprio repositório. **(Guardado na entrega 1, em 25/10/2026; a decisão é a DEC-156 e o mapa é o `docs/mapa/painel-novo.md`.)**

Os diagramas do documento original aparecem aqui como "[embedded content: …]"; o texto ao redor de cada um diz o que ele mostra.

Partes, nesta ordem: Plano · Pente fino · Jornadas · Telas · Ações do painel · P12 (regras de design) · P13 (organização das telas) · P1 a P11 (pesquisas) · Pesquisas (os prompts, só como registro).

## Andamento

Uma entrega por sessão do Claude Code, nesta ordem. A sessão marca a entrega aqui, dentro do PR do `rxsync-sistema`.

- [x] **Entrega 1 · Documentos** (PR 1, `rxsync-sistema`): este arquivo, o [`docs/mapa/painel-novo.md`](../mapa/painel-novo.md), a [DEC-156](../decisoes.md#dec-156) e as correções do mapa (`painel.md`, `jornadas.md`, `central-design.md`, `site.md`, `funcionalidades.md` e o README do mapa). Feita em 25/10/2026 (PR #198).
- [x] **Entrega 2 · Painel novo** (PR 2 no `rxsync` + PR 3 do mapa aqui). Primeiro commit em cinza; a cor só depois do "aprovado" do Jean no PR. Feita em 26/10/2026 (rxsync#81 e #199).
  - [x] painel inteiro em `/painel/` (montado de `painel/fonte/`), o arquivo único `assets/ancora/tokens.css`, os 9 testes `painel_*` com seletores novos, o `painel_acessibilidade.mjs` (regras da P1 em 42 telas), tudo também no Safari, e o limite de tamanho no `verificar_site.mjs` (rxsync#81 e #199, abertos em 26/10/2026; fotos em `docs/front/fotos/`)
  - [x] esqueleto em cinza aprovado pelo Jean (26/10/2026), com 7 ajustes no mesmo PR: Agenda com uma fileira de controles no celular, números do Hoje sem "(Chatwoot)", valor embaixo do título no celular, lista de 360 px ao lado da consulta, singular e plural certos, sem rótulo solto acima dos botões de cancelar, e Conta e Assistente com assuntos à esquerda no iPad deitado e no computador
  - [x] cor e marca (P12): sai o `00_cinza.css`; fotos novas em `docs/front/fotos/`
- [x] **Entrega 3 · Piloto e troca** (PR 4 no `rxsync` + PR 5 do mapa: rxsync#82 e #200). Feita em 26/10/2026. **Decisão do Jean (26/10/2026): o piloto foi feito no mesmo dia, em 30 minutos, na clínica de teste, sem as 1 a 2 semanas de uso; nada foi estranhado.** O risco fica aceito: voltar atrás continua sendo reverter o PR 4.
  - [x] piloto (30 minutos, 26/10/2026), sem ajustes pedidos
  - [x] a troca: o `autoedicao.html` vira a página mínima que leva para `/painel/`, com o mesmo `?t=` e o mesmo `#`; os links do site vão direto para `/painel/`
  - [x] "O que mudou no painel" (Conta › Ajuda e a busca): onde ficou cada coisa (risco "a equipe se perder na troca")
  - [x] entrega 3: identidade do painel: favicon nos tamanhos certos, `theme-color` branco e um manifest próprio ("RXSync", ícone e cores do Âncora) para "Adicionar à Tela de Início"; o `verificar_site.mjs` trava sem favicon ou sem `theme-color`
- [x] **Entrega 4 · Parte pública** (PR 6 no `rxsync` + PR 7 do mapa: rxsync#83 e #201). Feita em 26/10/2026.
  - [x] site no Âncora: página inicial, privacidade e Termos v7 (o texto dos documentos não muda), com `assets/ancora/site.css` ligando as páginas aos tokens
  - [x] entrada e saída no molde F: contratar (Plano › Quem vamos atender › Faturamento › Termos › Confira suas respostas › concluído) e onboarding (7 etapas, a última é Confira suas respostas); conectar, teste e excluir a conta no mesmo visual
  - [x] SEO da P8 sem conta nova: título, descrição, preços, perguntas e dados estruturados já estavam como a P8 pede (conferido); a verificação no Search Console e no Bing precisa da conta do Jean (em "Fora do escopo", "Precisa de uma conta do Jean")
  - [x] entrega 4: identidade das páginas públicas (lista em "Identidade em todas as páginas", logo abaixo), com a 404 nova, a `og-rxsync.png` refeita e o teste `site_identidade.mjs`
- [x] **Entrega 5 · Parte interna e e-mails** (PR 8 no `rxsync` + PR 9 aqui: rxsync#84 e #202; a cópia nova do n8n foi pedida antes, em 26/10/2026, e veio igual à do repositório). Feita em 26/10/2026.
  - [x] Central no visual claro do Âncora: as cores e os tamanhos do `assets/ancora/tokens.css`, menu lateral, trilho e barra de baixo claros, Inter até 600 (sai a Figtree), cartão sem sombra, "Clara ou Escura" com a clara de padrão, caminho com links de 44 px; mesmos nomes do painel (Acessos recentes, Agrupar pacientes, Perguntas antes de agendar); as seções não mudam ([`central-design.md`](../mapa/central-design.md))
  - [x] demonstração por link: a entrada, a central da demo, o escopo e o manual com o `demo/clinica/comum/ancora.css` (branco, neutro, faixa do alto clara, escuro só pelo botão); a cor da clínica continua sendo o acento, porque a demonstração mostra a marca dela; o app do paciente não muda
  - [x] os e-mails no visual da P12 (onda 6): os do n8n (20 a 25, 30 e 31) no próprio workflow e os do banco (04 e 29) pela moldura do `sql/064`; só visual e texto (o e-mail do 23 deixa de citar a "aba Assinatura", S7); os links continuam no `autoedicao.html`, que leva ao `/painel/`; o `verificar.mjs` confere todo e-mail
  - [x] entrega 5: identidade da Central (`theme-color` e manifest brancos), da demonstração (ícones, `theme-color` e a `previa.png` refeita) e o logo dos e-mails (`assets/email/rxsync-email.png`); o `verificar_site.mjs` e o `site_identidade.mjs` conferem

**Pente fino depois do rebranding (26/10/2026):** documentos, mapa, catálogo, decisões e os textos do site conferidos com o que está no ar; relatório em [`docs/auditorias/2026-10-26-pente-fino-rebranding.md`](../auditorias/2026-10-26-pente-fino-rebranding.md).

**Plano concluído em 26/10/2026.** As 5 entregas e os 9 PRs estão feitos. O que sobra está em "Fora do escopo", logo abaixo: não é pendência, são coisas que precisam de servidor, de uma conta do Jean ou de uma decisão de negócio.

### Identidade em todas as páginas

Faltou no plano e entrou em 26/10/2026, a pedido do Jean. O logo não muda; muda como ele aparece na aba, na Tela de Início e na prévia de um link.

| Entrega | O que entra |
| --- | --- |
| 3 | O painel com favicon nos tamanhos certos, `theme-color` branco e um manifest próprio (nome "RXSync", ícone e cores do Âncora) para "Adicionar à Tela de Início", como a Central. |
| 4 | Todas as páginas públicas (`index`, `contratar`, `onboarding`, `conectar`, `teste`, `conta-excluir`, `privacidade` e os Termos v1 a v7) com favicon, apple-touch-icon e `theme-color` branco; prévia de compartilhamento (`og:title`, `og:description`, `og:image` e `twitter`) em todas elas; a imagem `og-rxsync.png` refeita no visual novo (1200×630, fundo branco, logo, frase principal, sem degradê nem verde do WhatsApp); o favicon gerado do logo em 32, 180 e 512 px com nome certo; uma página 404 no visual novo. |
| 5 | A Central com `theme-color` e o manifest em branco; a prévia da demonstração refeita no mesmo estilo; o logo dos e-mails no padrão. |
| Todas | O `verificar_site.mjs` trava se alguma página ficar sem favicon ou sem `theme-color`, ou se uma página pública ficar sem a prévia (cada entrega acrescenta as páginas dela à conferência). |

## Fora do escopo

Não é pendência nem Issue: são coisas que precisam de servidor (n8n, banco) ou de uma decisão de negócio, e o Jean decidiu deixá-las fora do rebranding (25/10/2026). O que aparecer no meio de uma entrega e não couber nela entra aqui, no PR da entrega.

**Precisa de servidor** (da aba "Ações do painel" e da aba "Pente fino"):

| # | O quê | De onde | Como o painel novo fica sem isso |
| --- | --- | --- | --- |
| S1 | ~~Saber, ao abrir o painel, se a assistente está "Atendendo só no teste" (modo teste)~~ **Feito no PR E de 27/10/2026** (DEC-171) | Ações do painel; P2 | a faixa aparece depois de tocar em "Testar" e some ao recarregar, como hoje; "Testar" continua com confirmação de nível 2 |
| S2 | ~~FAQ editável pelo painel (decisão 10)~~ **No lote 2 da #203** (`sql/076`) | P2; Jornadas, passo 1.5 | o lugar fica reservado em Assistente › O que ela sabe, com a frase "Para mudar as perguntas frequentes, fale com a RXSync" |
| S3 | ~~"Precisam de você" no painel: o paciente que pediu uma pessoa ou teve urgência~~ **Feito no PR E de 27/10/2026** (`sql/067`, DEC-171); da P4, o chamado que sai sozinho quando a equipe responde e a hora em que a assistente volta entraram no `sql/074` (#203, lote 1); o segundo aviso e o botão "Devolver para a IA" ficaram nas "Ideias para depois" da #89 | P4; Jornadas, dia a dia | o aviso continua só no WhatsApp de avisos; Hoje mostra o que o servidor já manda (não pagas, não vistas, documentos) |
| S4 | ~~Chegou e faltou (presença registrada pela equipe) e o motivo do cancelamento~~ **No lote 2 da #203** (`sql/075`; libera a taxa de faltas em Resultados) | P3, P4, P5 | a consulta tem só "confirmada" (o paciente respondeu ao lembrete), "cancelada", "vista" e "paga" |
| S5 | ~~Linha do tempo da conversa na consulta~~ **No lote 2 da #203** (`sql/077`; só leitura, lida no Chatwoot na hora) | P4 | "Abrir no WhatsApp" na consulta |
| S6 | ~~"Inteligência artificial" dito na apresentação e um texto fixo de emergência~~ **Não será feito** (decisão do Jean, 26/10/2026, DEC-157) | P9 | os campos "Primeira mensagem" e "Resposta de urgência" continuam do jeito que a clínica escreve; o prompt do 10 continua dizendo, na primeira resposta, que é "atendimento automatizado e não uma pessoa" |
| S7 | ~~A resposta do workflow 23 ao site cita a "aba Assinatura", que não existe (é Conta › Plano e pagamento)~~ **Feito no PR B de 27/10/2026** | Jornadas, passo 1.8 | o e-mail do 23 foi corrigido na entrega 5, junto com o visual; a resposta que o 23 manda ao site fica como está |
| S8 | ~~Os avisos do Telegram dos workflows 40 e 41 citam "Central › Funil" (hoje Análise › Crescimento)~~ **Feito no PR B de 27/10/2026** | Jornadas, jornada 4 | a Central mostra os pedidos e os mini testes em Análise › Crescimento |
| S9 | ~~O "Pedir ajuda para configurar" chega só no Telegram; mostrar o pedido na ficha da clínica na Central~~ **Feito no lote 1 do fechamento da #203** (#215, `sql/071`, `pedido_ajuda_agenda`) | Jornadas, jornada 4 | o botão continua no fim de Agenda › Horários, com o mesmo `salvar` |
| S10 | ~~Desmarcar "visto"~~ **Feito no PR D de 27/10/2026** (`sql/066`, DEC-170) | Ações do painel (34) | abrir a consulta marca como vista, sem desfazer (decisão 8) |
| S11 | ~~Cartões com "Confirmar" no chat do assistente de gestão e o workflow 13 dizer o que mudou~~ **No lote 2 da #203** (workflow 13: `confirmar`, `mudou` e `areas` na resposta) | Ações do painel; O chat com a IA | a confirmação continua sendo responder "sim"; depois, a tela recarrega a agenda |
| S12 | ~~Juntar as duas chaves de feriados (`func_feriados` e o "Não atender" de Feriados) numa coluna só~~ **Feito no lote 1 do fechamento da #203** (#215, `sql/072`) | Ações do painel (58) | a tela mostra um controle só, que grava as duas (decisão 7) |
| S13 | ~~Desfazer o cancelamento de uma consulta~~ **Feito no PR D de 27/10/2026** (`sql/066`, DEC-170) | Ações do painel | "Cancelar" é nível 2, com o aviso de que a vaga vai para a lista de espera |
| S14 | ~~O endereço escrito em alguns e-mails ainda é `rxsync.com.br/autoedicao.html` (o link funciona: a página leva ao `/painel/`)~~ **Feito no PR B de 27/10/2026** (`sql/065`) | Pente fino de 26/10/2026 | o e-mail leva ao painel novo pela passagem; trocar o texto pelo `rxsync.com.br/painel/` muda os workflows 23, 24 e 31 e as funções de e-mail do banco (`sql/042`, `051`, `059` e `060`), com SQL novo |

**Depois (opcional), por ser recurso novo** (regra "Rebranding, não recurso novo"): a busca por ações e campos (a lupa do painel novo acha telas, pacientes e as consultas carregadas, sem os 74 campos nem as ações), o "próximo horário livre", as estimativas de horas poupadas e de receita em Resultados e o arrastar para remarcar (decisão 9).

**Precisa de uma conta do Jean** (entrega 4): a verificação do site no Google Search Console e no Bing Webmaster Tools (P8, ação 1). Quando o Jean criar as contas e mandar o arquivo ou o código de verificação, ele entra no site, fora dos 9 PRs do rebranding.

~~**Decisões de negócio adiadas**~~ **Todas decididas em 26/10/2026, logo abaixo** (aba "Pente fino", "Projetos que ficam fora do redesenho"): a prospecção (não ligar com mensagem fria; decidir o caminho "o médico escreve primeiro", P10); a API oficial do WhatsApp (retomar a DEC-029 com os custos da P10); a jornada do teste grátis (QR no dia 0, resumo diário, pagamento no dia 5) e o que o teste libera (P5); a taxa de implantação de R$ 999 (P6); o advogado (depoimentos de médicos, documento de governança da IA, contrato de operador LGPD, política de devolução, legítimo interesse da prospecção; P9 e P10); e, do pacote de SEO da P8, só o que precisa de conta nova (Search Console e afins), porque o resto entra na entrega 4.

**Decididas pelo Jean em 26/10/2026** (registradas em 27/10/2026; detalhe na #203, seção 4):
- prospecção: a RXSync manda a primeira mensagem, como foi construída; o Jean liga as chaves pela Central (DEC-163);
- API oficial do WhatsApp: não; a DEC-029 fica (DEC-162);
- jornada do teste grátis: QR no dia 0, resumo diário e pagamento no dia 5, e o teste libera tudo do Gestão (DEC-166) (feito no PR F de 27/10/2026, `sql/068`);
- taxa de implantação de R$ 999: mantida e explicada no site (DEC-164); "Mais escolhido": fica "Recomendado" (DEC-165);
- o advogado: sem advogado por enquanto; cada ponto decidido pelo caminho mais cuidadoso que o código já cumpre, para
  rever com um advogado no futuro (DEC-167; `docs/lgpd/pontos-juridicos.md`). Os depoimentos continuam escondidos;
- o S6 (acima) não será feito (DEC-157).

## Correções de fato (o código vale, regra 5)

Conferido no código na entrega 1 (`rxsync` 2393d79 e `rxsync-sistema` 08ca5f8). O texto abaixo das abas foi ajustado onde dizia outra coisa; a lista fica aqui para a revisão.

1. **Estados da conta:** no banco (`cadastro.status`) os nomes são `Lead sem aceite`, `Aceite registrado`, `Pago`, `Em teste`, `Aguardando dados`, `Em implantação`, `Ativo`, `Teste encerrado`, `Suspenso`, `Cancelado` e `Dados apagados`. O "Teste acabou" da aba Jornadas é o `Teste encerrado`, e a "Implantação" é `Em implantação` (a Central mostra "Implantação" no filtro). As transições foram conferidas nos workflows 25, 30 e 31 e no `clientes.md`.
2. **Filtros da Agenda:** no painel de hoje são Todos, Novos, Próximos, Passados, Cancelados e "Não pagas" (masculino, porque são "agendamentos").
3. **"Funções da assistente"** inclui a "Agenda por médico" (`func_medicos`, desde a DEC-103); só o "Agrupar pacientes" (`func_empilhamento`) fica fora, em Agenda › Horários (o `painel.md` dizia que os dois ficavam fora).
4. **Páginas do site:** são 9 páginas e 7 versões dos Termos (v1 a v7), 16 no total; o README do mapa dizia 13 com v1 a v6.
5. **Os 7 e-mails que levam ao `autoedicao.html`** (nenhum leva mais o `?t=`, DEC-097): "Sua assistente está no ar" (23), "Como entrar no painel da sua assistente" (24), "Senha do painel criada" e o convite da equipe (29), "Como entrar no Painel RXSync" e "Acessos ao Painel RXSync encerrados" (Central) e "Cancelamento concluído" (31). Lista completa dos e-mails no `painel-novo.md`, seção 4.
6. **Os 74 campos e as 120 ações** conferem com o `autoedicao.html` (o `CAMPOS` tem 74 itens em 13 grupos; cada ação do servidor da tabela "Ações do painel" é chamada pela página).
7. **Tamanho do painel novo (entrega 2):** 369 KB (102 KB comprimido), em 15 arquivos de fonte (`painel/fonte/`) montados numa página só. A meta "metade dos 405 KB" não coube: os textos das 120 ações e dos 74 campos ficam, e o site não tem etapa de compactação. O `verificar_site.mjs` trava em 400 KB (o painel não pode ficar maior que o de hoje).
8. **"Agenda por médico" (entrega 2):** a chave fica no alto de Agenda › Horários › Médicos e tipos (seção 6, ação 46); em Assistente › O que ela faz, ela aparece na lista "Em outro lugar", com o estado e o caminho. O teste `painel_agenda_medico.mjs` confere ali.
9. **E-mails do banco (entrega 5):** os e-mails da Central (workflow 04) e do painel (workflow 29) não são montados no n8n, e sim no banco (`rx_central_email`, `sql/029`, e `rx_painel_email`, `sql/042`, com os corpos em funções dos `sql/042` e `051`). Para mudar só o visual, o `sql/064` troca as duas molduras (com a `rx_email_visual`, que muda as cores e faz o botão em tabela sem tocar no texto); nenhuma função com o texto foi copiada.
10. **Aparência da Central (entrega 5):** era "Automática, Clara ou Escura" (a automática seguia o aparelho); ficou "Clara ou Escura", com a clara de padrão (P12, item 15). Quem tinha guardado "Escura" continua na escura.
11. **Testes do painel (pente fino de 26/10/2026):** são 11 `painel_*` (os 9 do painel antigo com seletores novos, o `painel_acessibilidade.mjs` da entrega 2 e o `painel_o_que_mudou.mjs` da entrega 3), no Chrome e no motor do Safari; o plano fala em "os 9 testes" porque era o número antes do painel novo.



---

# RXSync: plano do novo front

Oct 25, 2026 · @Jean

## Situação

**Versão 7 (25/10/2026), final.** O plano passou por quatro revisões, 13 pesquisas e um pente fino no código, e as 13 decisões foram respondidas (abaixo). Não vai haver conversa com uma clínica real (risco aceito pelo Jean), e as decisões de negócio ficam para depois. Daqui em diante, este documento é a única coisa necessária: o Claude Code segue o "Roteiro para o Claude Code" logo abaixo, etapa por etapa.

## Roteiro para o Claude Code (comece aqui)

**Desde 02/11/2026, toda mudança de tela começa pelo [método de produto](metodo.md) (DEC-192): primeiro o fluxo, depois o design.**

**Para o Jean, o que fazer em cada conversa nova do Claude Code** (conectado aos dois repositórios):

- **Na primeira vez:** anexe este documento (o arquivo `.md` único) e escreva: *"Siga o Roteiro para o Claude Code deste documento."*
- **Nas próximas:** escreva só: *"Siga o roteiro do `docs/front/plano.md` e faça a próxima entrega."* (depois da entrega 1, o documento fica guardado no repositório).
- **O seu trabalho fica em três coisas:** colar o link de cada PR no chat de revisão (o Claude do chat lê o diff e diz se pode ou o que corrigir) e só então fazer o Merge; aprovar o esqueleto pelas fotos; usar o painel novo no piloto e anotar o que estranhou.

**Para o Claude Code: regras de cada sessão**

1. Leia antes: o `CLAUDE.md` dos dois repositórios e este documento inteiro (com as subabas de Pesquisas). Faça **só a próxima entrega não marcada** na lista "Andamento" do `docs/front/plano.md`, inteira.
2. **Escopo fechado.** Cada PR tem a lista do que entra, na tabela abaixo. Tudo da lista entra; nada fora dela. Valem, sem exceção, as "Regras que não mudam" e as "Decisões do Jean": é rebranding do que existe, sem recurso novo, sem servidor, n8n (exceto os e-mails da entrega 5), banco ou infraestrutura nova.
3. **Nada sobra.** O que aparecer no meio do trabalho e couber no escopo da entrega entra no mesmo PR. O que não couber (precisa de servidor ou é recurso novo) vai para a seção "Fora do escopo" do `plano.md`, no mesmo PR. **Nunca** abra PR extra, Issue nova ou "PR de correção".
4. **Correção é no mesmo PR.** O que o Jean ou a revisão pedirem é commit no PR aberto, antes do Merge. Se algo quebrar depois do Merge, o caminho é reverter o PR e refazer certo, não empilhar outro.
5. Quando o documento e o código discordarem sobre um **fato** (nome de ação, campo, caminho), vale o código: corrija o `plano.md` no mesmo PR. Sobre uma **decisão**, vale o documento.
6. Nunca faça Merge nem mexa na `main`. PRs em português, no modelo do repositório, com: o que muda, fotos das telas (390 px e 1024 px) quando houver tela, e "o que o Jean confere" em até 5 linhas. Rode o `verificar.mjs`, o `verificar_site.mjs` e os testes antes de abrir.
7. Pare e pergunte só se algo não tem volta e pode ir para os dois lados. No resto, decida pelo documento e anote a decisão no PR.
8. No fim da sessão: marque a entrega em "Andamento" no `plano.md` (dentro do PR do `rxsync-sistema`) e diga ao Jean, em até 3 linhas, o link de cada PR (para ele mandar ao chat de revisão) e a ordem do Merge. Se a revisão pedir correção, o Jean cola o pedido aqui e você corrige no mesmo PR.

**São 5 entregas e 9 PRs, número fechado.** Cada entrega com tela tem 2 PRs porque o `CLAUDE.md` exige o mapa no `rxsync-sistema` junto de cada PR do site (Merge do site primeiro). Nenhuma Issue nova: o andamento e o "Fora do escopo" ficam no próprio `plano.md`.

| Entrega | PRs | O que entra (lista fechada) | O que o Jean faz |
| --- | --- | --- | --- |
| **1. Documentos** | PR 1 (`rxsync-sistema`) | Este documento como `docs/front/plano.md`, com a lista "Andamento" e a seção "Fora do escopo" (servidor e decisões de negócio, já listadas na aba Pente fino); `docs/mapa/painel-novo.md` (texto no fim desta aba); a DEC do rebranding; as correções velhas do mapa. Só documento | Merge |
| **2. Painel novo** | PR 2 (`rxsync`) + PR 3 (mapa) | O painel inteiro em `/painel/` com os 8 moldes e as cores da P12; um arquivo único de cores e tamanhos; testes no Safari; regras da P1 como teste automático; limite de tamanho; os 9 testes `painel_*` só com seletores novos. **Primeiro commit em cinza**: o Claude Code põe as fotos no PR e só segue para a cor depois do seu "aprovado". O `autoedicao.html` não muda; as clínicas não veem nada | Aprova o cinza no PR; depois Merge do PR 2 e do PR 3 |
| **3. Piloto e troca** | PR 4 (`rxsync`) + PR 5 (mapa) | Depois do piloto (feito em 30 minutos em 26/10/2026, decisão do Jean; antes, 1 a 2 semanas): **todos** os ajustes do piloto e a troca (o `autoedicao.html` vira a página mínima que leva para `/painel/`, com o mesmo `?t=`); a identidade do painel (favicon, `theme-color`, manifest) | Usa `rxsync.com.br/painel/` na clínica de teste e manda numa mensagem só o que estranhou; depois Merge dos dois no mesmo dia |
| **4. Parte pública** | PR 6 (`rxsync`) + PR 7 (mapa) | Site (início, planos, privacidade, termos) e o pacote de SEO da P8 que não precisa de conta nova; entrada e saída da clínica (contratar, onboarding, conectar, teste da assistente, excluir a conta) no molde F; a identidade de todas as páginas públicas (favicon, `theme-color`, prévia de compartilhamento, `og-rxsync.png` nova e a página 404) | Merge |
| **5. Parte interna e e-mails** | PR 8 (`rxsync`) + PR 9 (`rxsync-sistema`: mapa e e-mails) | Central (visual claro, mesmos nomes do painel, seções iguais); demonstração por link (entrada, central da demo, escopo, manual; o app do paciente não muda); os e-mails do n8n só no visual e no texto, com a cópia nova do n8n pedida antes; a identidade da Central (`theme-color` e manifest em branco), a prévia da demonstração e o logo dos e-mails. No PR 9, o `plano.md` fica "concluído" | Merge |

**Fim:** depois do PR 9 o rebranding está terminado. O único resto é a seção "Fora do escopo", que não é pendência: são coisas que precisam de servidor ou de decisão de negócio e que o Jean decidiu deixar de fora. Em toda entrega com tela valem os moldes da aba Telas, as cores e regras da P12 e as medidas da aba Pente fino como comparação.

**Como ler este documento**, na ordem:

| Aba | O que tem | Para quem |
| --- | --- | --- |
| Esta (Plano) | o objetivo, as regras, as fases e os PRs, a arquitetura do painel, o manual de montagem, os estados, as decisões e o texto do PR 1 | todos |
| Pente fino | o painel de hoje medido, o que falta antes de desenhar, a paleta conferida e os estados da consulta | Jean |
| Jornadas | as 5 jornadas de quem usa e os estados da conta | Claude Code (fase 3) |
| Telas | como cada tela está montada hoje, os 8 moldes de tela, as regras de disposição e onde fica cada tela nova | Claude Code (fase 3) |
| Ações do painel | as 120 ações do painel com lugar, controle, confirmação e dependências | Claude Code (PR 1 e PR 2) |
| Pesquisas | os prompts e, nas subabas, o resultado de cada pesquisa conferido no código | consulta |

## Objetivo

Redesenhar o front da RXSync **de dentro para fora**: primeiro o que cada pessoa precisa fazer, depois onde cada coisa fica, e só no fim a aparência. Hoje, quando se pede a uma IA para "redesenhar o layout", ela só tapa buraco, porque parte do HTML atual e herda a bagunça.

O que o Jean pediu, em ordem:

1. **Desconstruir** todas as funções de todas as telas (são cerca de 263 a 269).
2. Montar o **fluxograma de operação**: o que precisa estar perto do quê, menus, acessos, a experiência mais intuitiva.
3. **Pesquisar** como os melhores fazem hoje (2026): design limpo, com cara de fintech, porque médico tem bom gosto.
4. Só então o **design** visual.
5. Tudo tem de continuar simples de usar, mesmo com tantas funções.

A RXSync é um SaaS de Florianópolis que dá às clínicas uma assistente de IA no WhatsApp. O paciente fala só pelo WhatsApp; quem usa telas é o médico (dono), a equipe dele, o visitante do site e o Jean (na Central).

## O que já existe

**A desconstrução já está quase toda feita.** O `rxsync-sistema` tem um catálogo com 269 funcionalidades (o número de "263" do Jean), cada uma com o que faz, onde está, quem usa, que plano libera e se está no ar. O trabalho da fase 1 é **reorganizar** esse catálogo pela tarefa de quem usa, não refazê-lo.

| Documento (no `rxsync-sistema`) | O que tem | Para que serve aqui |
| --- | --- | --- |
| `docs/mapa/funcionalidades.md` | As 269 funcionalidades em 9 áreas: site 22, contratação 18, painel 62, atendimento 38, assistente de gestão 8, Central 64, backend 34, Enterprise 8, integrações 15 | A lista mestra da desconstrução |
| `docs/mapa/painel.md` | Cada tela e ação do painel da clínica e o endpoint que ela chama | Garantir que nenhum botão se perca |
| `docs/mapa/jornadas.md` | As jornadas de ponta a ponta (contratação, agenda, cobrança, pacientes) | Base do fluxograma |
| `docs/mapa/central-design.md` | O sistema de design "Âncora" da Central (DEC-068): seções, navegação, cores, componentes, acessibilidade | Ponto de partida do sistema de design único |
| `docs/mapa/site.md` e `planos.md` | As páginas públicas e o que cada plano libera | Onde mostrar o "conheça o plano" |
| `docs/decisoes.md` | Mais de 150 decisões do Jean (DEC-NNN) | Não contrariar o que já foi decidido |

As telas de hoje, no `rxsync` (GitHub Pages, HTML, CSS e JavaScript puro):

| Front | Arquivo | Quem usa | Estado |
| --- | --- | --- | --- |
| Painel da clínica | `autoedicao.html` | médico (dono) e equipe (até 3) | **O caos**: um arquivo só, 4.499 linhas, 405 KB, 860 funções, 43 cores soltas. 6 áreas: Hoje, Agenda, Pacientes, Assistente, Resultados, Conta, mais o chat do assistente de gestão |
| Central RXSync | `central/` (montada de `central/fonte/`) | Jean | Já redesenhada em 15/10/2026 com o sistema "Âncora"; organizada em 7 seções |
| Site | `index.html` (161 KB), `contratar`, `teste`, `onboarding`, `conectar`, `conta-excluir`, `privacidade`, `termos/` | visitante e clínica nova | Funciona, mas cada página tem seu próprio CSS |
| Demonstração por link | `demo/clinica/` | médico em negociação | Recente (DEC-125); simula o app e a Central |

**Fora do escopo:** tudo do antigo cliente Enterprise (a demonstração por link do antigo cliente Enterprise, repositório do antigo cliente Enterprise, workflow 42, tabelas `demo_*`). Não muda mais (DEC-153).

## Mapa do produto

O produto tem 6 categorias. O catálogo de 269 funções confere, mas só cerca de 145 têm tela. Para o painel, a medida certa é a de 120 ações e 74 campos.

| Categoria | Páginas | Quem usa | Funções | No redesenho |
| --- | --- | --- | --- | --- |
| Site público | `index`, `privacidade`, `termos/` (v1 a v7) | visitante | 17 | sim, onda 2: landing, planos e SEO (P7, P8) |
| Ciclo da clínica (entrada e saída) | `contratar`, `onboarding`, `conectar`, `teste.html`, `conta-excluir` | clínica nova; dono saindo | 10 com tela e 8 automáticas | sim, onda 3, com os nomes do painel; o `teste.html` entra junto, porque é o "Testar" do painel |
| **Painel da clínica** | `autoedicao.html` | dono e até 3 da equipe | 120 ações, 74 campos | **agora** |
| Central RXSync | `central/` (Operação, Análise, Marketing, Administração e o assistente) | Jean | 56 com tela | sim, onda 4: visual novo e os nomes do painel; a organização (DEC-068) fica |
| Demonstração por link | `demo/clinica/` | médico convidado | 57 itens próprios | sim, onda 5: entrada, central da demo, escopo e manual; o app do paciente dentro dela não muda |
| Fora das telas | cerca de 30 e-mails, 38 mensagens ao paciente, 7 ao dono e à equipe, Telegram | clínica, paciente, Jean | — | e-mails no visual novo (onda 6); mensagens ao paciente só mudam texto, pela Issue do servidor |

- **A Central não precisa ser dividida** em CRM, financeiro e marketing: é uma pessoa só e os grupos do menu já separam. O defeito é que os contatos novos estão em 3 lugares (pedidos e mini testes em Análise › Crescimento, leads em Prospecção, links em Demonstrações). Juntar num grupo "Vendas" fica para depois do painel.
- **Dicionário de nomes.** A mesma coisa tem nomes diferentes em cada lugar: "Espera", "Fila de espera" e "Lista de espera"; "Acessos recentes" no painel e "Histórico do painel" na Central; "Agrupar pacientes" e "Empilhamento"; "Lançar consulta" e "Nova consulta". "Assistente" são 3 coisas e "teste" são 4. O PR 1 traz uma tabela com cada coisa e o nome dela no painel, no onboarding, na Central, nos e-mails e no servidor.
- **Os caminhos que o servidor cita continuam existindo**, com o mesmo nome: "Conta › Plano e pagamento", "Conta › Baixar meus dados", "Conta › WhatsApp", "Conta › Assistente de gestão", "Conta › Acessos recentes", "Conta › Contato e responsável técnico", "Agenda › Horários", "Agenda › Integração", "Agenda › Documentos", "Assistente › Mensagens automáticas" e "Assistente › Informações extras". Por isso o perfil se chama "Conta" e os ajustes da agenda se chamam "Horários". A busca também acha os nomes antigos.
- **Jornadas:** as 5 jornadas de ponta a ponta, contadas por quem usa, estão na aba "Jornadas", com os buracos marcados. A fase 3 parte delas.

## Quem usa e o que quer fazer

O redesenho deve partir de **cinco pessoas**, não de 269 botões. Cada uma faz poucas coisas com frequência e muitas coisas raramente; a tela mostra as frequentes e esconde bem as raras.

| Pessoa | Onde | O que faz todo dia | O que faz de vez em quando | O que faz quase nunca |
| --- | --- | --- | --- | --- |
| Médico (dono) | painel, no celular | ver o dia, ver se a assistente está no ar, perguntar ao assistente de gestão (plano Gestão) | mudar horários, preços e o que a assistente fala; ver resultados | assinatura, equipe, Asaas, importar planilhas, baixar dados, excluir conta |
| Equipe (secretária ou médico sócio, até 3) | painel, no computador ou celular | agenda: marcar, remarcar, cancelar, link de pagamento, paga, visto; filtrar por médico | pacientes: ficha, juntar duplicados | quase nada de configuração |
| Visitante | site | entender o produto, testar a assistente, ver preço | contratar ou pedir demonstração | termos e privacidade |
| Clínica nova | contratação e onboarding | — | aceitar, pagar, onboarding, conectar o WhatsApp | — |
| Jean | Central, no iPad | o que precisa de atenção, clientes, dinheiro; suporte pela ficha da clínica | prospecção, saúde do sistema | ajustes e chaves |

- **A equipe vê o que o servidor deixa.** O servidor só conhece "dono" e "equipe" (DEC-115). Esconder mais seria regra nova de permissão. Para ajudar a secretária, muda-se o que vem primeiro na tela, não o que ela pode ver.
- **WhatsApp ou tela:** nesta rodada, nada novo vai para o WhatsApp. No Essencial não existe assistente de gestão, então o painel continua completo; no Gestão, ele mostra o atalho "isso você também pode pedir pelo WhatsApp".
- **Mesmo vocabulário no painel e na Central (novo na 2ª revisão):** o Jean dá suporte pela ficha da Central, então "Agenda › Ajustes › Feriados" tem de ter o mesmo nome nos dois lugares.

## Regras que não mudam

- **O backend fica como está.** O n8n, o banco e os endpoints não mudam por causa do redesenho. Cada botão chama uma ação que já existe; o que precisar de servidor novo vira Issue à parte no `rxsync-sistema`, fora do redesenho.
- **Sem infraestrutura nova.** GitHub Pages, os dois repositórios atuais, sem DNS e sem mexer no servidor.
- **HTML, CSS e JavaScript puro**, no mesmo esquema da Central: arquivos em `painel/fonte/` e um script `montar` que gera a página e recalcula a regra de segurança (CSP).
- **Segurança da página igual:** CSP estrita, só scripts de `assets/vendor/`, nada interno no `rxsync`.
- **Plano, papel e permissão vêm do servidor** (`recursos`, dono ou equipe). A tela nunca decide sozinha.
- **O endereço `autoedicao.html` continua funcionando**, porque 7 e-mails do n8n apontam para ele, inclusive com o link antigo `?t=`.
- **Salvar ao sair de cada campo continua**, senão texto se perde.
- **A sessão fica só na aba** (é assim hoje): abrir outra aba pede a entrada de novo, salvo com "Lembrar este aparelho". A tela explica isso.
- **Peso (novo):** a página de hoje tem 405 KB. O painel novo tem um limite de tamanho conferido pelo `verificar_site.mjs`; a proposta é metade do atual.
- **Os 9 testes `painel_*.mjs`** podem mudar só os seletores, nunca o que conferem.
- **Celular primeiro**, alvos de 44 px, ação principal embaixo; iPad e computador usam a barra lateral da Central.
- **Poucos PRs, em português**, e cada PR do site atualiza o mapa num PR do `rxsync-sistema`.
- **Começa e termina.**
- **Fora do escopo, por escrito:** o app do paciente que aparece dentro da demonstração por link, as mensagens ao paciente no WhatsApp (só texto, pela Issue do servidor) e tudo do antigo cliente Enterprise. Os e-mails entram na onda 6.

**Regras novas das decisões de 25/10:**

- **Rebranding, não recurso novo.** Tudo o que existe muda de cara e de organização; nada novo entra, além de botões ou organizações simples. Ficam marcados como **depois (opcional)**: a busca por ações e campos, o "próximo horário livre", as estimativas de horas poupadas e de receita em Resultados, e o arrastar para remarcar. Continuam porque são botão ou organização: o botão "Bloquear horário", os primeiros passos em Hoje, a separação de Agenda › Horários em páginas e os moldes de tela.
- **Branco predominante.** Fundos brancos ou cinza claríssimo; nenhuma barra, menu ou cartão grande em cor escura; a cor do logo só em detalhes de ação.

## As fases

São cinco fases e duas aprovações do Jean. A pesquisa agora vem antes da arquitetura, porque ela decide os menus; e o "sistema de design" deixou de ser uma fase própria, porque o Âncora da Central já existe.

[embedded content: as 5 fases · 2 aprovações do Jean\]

| Fase | O que sai dela | Como saber que terminou |
| --- | --- | --- |
| 1. Tarefas e estados | Uma tabela com **cada ação que o painel pede ao servidor** (cerca de 75, nos workflows 24, 12, 13, 23, 29 e 32), a tarefa a que pertence, quem usa e a frequência; e a lista de **estados da tela** (seção própria abaixo) | Toda ação do `painel.md` tem linha |
| 2. Pesquisa | As referências com o que copiar e os 7 princípios (seção Pesquisa) | Feitas as 13 pesquisas (aba Pesquisas) |
| 3. Arquitetura | As 10 a 15 tarefas principais passo a passo, os menus, onde fica cada ação e a tabela "estado × tela" | Cada tarefa do dia a dia em até 3 toques; Jean aprova o esqueleto clicável em cinza no iPhone e no iPad |
| 4. Painel novo | O painel montado de `painel/fonte/` com o Âncora, publicado em `/painel/`, testado com o n8n simulado do `testes_tela.mjs`. Componentes novos só os que faltam: agenda dia e semana, folha da consulta, formulário longo, faixa de estado, cartão de recurso de outro plano | Os testes conferem ação por ação; Jean aprova no iPad e no celular |
| 5. Piloto e troca | A clínica de teste da RXSync e o Jean usam `/painel/` (o piloto foi de 30 minutos, em 26/10/2026, decisão do Jean; o plano previa 1 a 2 semanas); depois o `autoedicao.html` passa a levar para `/painel/` | Nenhuma reclamação de "não acho X" sem resposta |

**De onde vem a frequência (novo).** A segunda revisão sugeriu contar as ações no `painel_registro`. Ele guarda mesmo o nome de cada ação e o aparelho, mas hoje são só duas clínicas e poucos dias de uso, e ler isso exigiria uma consulta que o Jean não roda pelo iPad. Então o Claude Code estima a frequência pelas jornadas, pelo código e pelas medidas da aba Pente fino, e o piloto corrige. O Jean não precisa levantar nada.

**Os PRs: 9 no total, em 5 entregas, número fechado** (tabela completa no "Roteiro para o Claude Code", no topo desta aba). Nenhuma Issue nova e nenhum PR de correção: o que aparece no meio entra no PR aberto ou na seção "Fora do escopo" do `plano.md`.

1. **Documentos:** PR 1 (`rxsync-sistema`).
2. **Painel novo**, com o esqueleto em cinza aprovado antes da cor: PR 2 (`rxsync`) e PR 3 (mapa).
3. **Piloto e troca**, com todos os ajustes do piloto: PR 4 (`rxsync`) e PR 5 (mapa). Para voltar atrás, basta reverter o PR 4.
4. **Parte pública** (site, SEO, entrada e saída): PR 6 (`rxsync`) e PR 7 (mapa).
5. **Parte interna e e-mails** (Central, demonstração, e-mails do n8n): PR 8 (`rxsync`) e PR 9 (`rxsync-sistema`).

**As ondas do rebranding** (decisão 1). Cada onda usa o mesmo sistema de design e os mesmos moldes; a seguinte só começa quando a anterior está no ar.

| Onda | O que entra | Base |
| --- | --- | --- |
| 1 | Painel da clínica (PRs 1 a 4 acima) | este plano, P1 a P5, P12, P13 |
| 2 | Site: página inicial, planos, privacidade, termos, e o pacote de SEO | P6, P7, P8, P9 |
| 3 | Entrada e saída da clínica: contratar, onboarding, conectar, teste da assistente, excluir a conta | P5, P12 |
| 4 | Central: visual novo e os rótulos do painel; a organização de seções (DEC-068) fica | P12, P13 |
| 5 | Demonstração por link: entrada, central da demo, escopo e manual; o app do paciente dentro dela não muda | P12 |
| 6 | E-mails enviados pelo n8n (só visual e texto) | P12, P9 |

## Pesquisas

**Feitas as 13**, cada uma guardada numa subaba de "Pesquisas" e conferida no código: design (P1, P2), agenda (P3), IA e pessoa (P4), primeiro dia e Resultados (P5), concorrência (P6), landing e planos (P7), SEO (P8), CFM e LGPD (P9), WhatsApp (P10), mensagens ao paciente (P11), regras de design com as cores finais (P12) e organização de cada tela (P13). Nenhuma outra pesquisa é necessária; daqui em diante, o teste de verdade é o piloto.

**Os 7 princípios** (decidem as dúvidas de design daqui em diante):

1. Cada tela responde uma pergunta. Hoje responde "está tudo bem e o que eu faço agora?".
2. O que se usa todo dia fica na frente; o que se ajusta fica a um toque, em "Ajustes", nunca a mais de 3 níveis contando a aba (aba Telas, regra 10).
3. Cada função tem um lugar só, e a busca acha pelo nome que o médico usaria ("preço" leva a Valores).
4. Números grandes e calmos; cor só para estado; vermelho só quando há algo a fazer.
5. A assistente mostra o que fez e se está no ar, e pausar está sempre a um toque.
6. Um recurso de outro plano aparece onde seria usado, uma vez, com o benefício, sem atrapalhar.
7. Plano, papel e permissão vêm do servidor; o polegar alcança tudo, com alvos de 44 px.

## Proposta para o painel

A ideia central é **separar "usar" de "configurar"**: 4 abas embaixo, a Conta no perfil, e em cada aba os ajustes a um toque. Esta é a versão com os ajustes da segunda revisão; a final sai da fase 3.

[embedded content: painel da clínica · 4 abas + Conta\]

O que muda em relação ao painel de hoje:

- **6 abas viram 4** (ou 3 no Essencial, decisão 6). Resultados vira "Ver resultados" dentro de Hoje; a Conta sai da barra e vai para o perfil.
- **Hoje usa só o que o servidor já manda:** `agenda_listar` (as de hoje, as não pagas e as novas), `agenda_documentos`, `assistente_estado`, `termos_estado`, `indicadores` e `abrir`. "Paciente pedindo humano" e "WhatsApp caiu" saíram.
- **Hoje abre na hora.** As consultas e o "Precisa de você" primeiro; os 3 números do mês chegam depois, porque o `indicadores` consulta o Chatwoot e demora. Cada número diz de onde vem.
- **Cobrar os pacientes fica num lugar só:** Agenda › Horários › "Receber dos pacientes" (o servidor já cita "Agenda › Horários › Pagamento") junta o link, o valor e o Asaas da clínica, com atalhos para o valor de cada tipo e o "paga no consultório" do bloco Médicos. A Conta fica só com "Sua assinatura RXSync".
- **Bloquear horário vira um botão próprio.** Hoje é preciso escrever "BLOQUEIO" no campo Serviço; o botão usa o mesmo `agenda_criar`.
- **Ganharam lugar:** a Lista de espera, o filtro por médico, o "Exportar para Google Agenda, Outlook ou iPhone" (Agenda › Mais), o `func_empilhamento` (em Regras); o "Pedir ajuda para configurar" continua onde já está, no fim de Agenda › Horários.
- **"Paga" na própria linha**, com um toque que marca e desmarca. **"Visto"** quer dizer "a equipe viu a consulta nova" e o servidor só marca, não desmarca: fica dentro da consulta (decisão 8).
- **O estado da assistente no alto é tocável** ("Atendendo" → Pausar e Testar). "Testar" pede confirmação, porque tira a assistente do WhatsApp até alguém tocar em "Voltar".
- **O chat** fica num ícone no alto (seção "O chat com a IA").
- **A busca** segue a regra 16 do manual de montagem.

Como cada tela se organiza por dentro (os 7 moldes e a ordem dos blocos de cada tela) está na aba Telas.

## Manual de montagem

Uma regra por tipo de controle, para o painel ter um jeito só de fazer cada coisa. Hoje são 3 jeitos de salvar, 3 de travar recurso de outro plano e 21 janelinhas de confirmação do navegador. A lista de cada ação com a sua regra está na aba "Ações do painel".

1. **Liga/desliga.** Aplica na hora, com a mensagem "Ligado · Desfazer" por 6 segundos, como na Central. Fica no alto do bloco que ele controla ("Agenda por médico" no topo de Médicos). Desligado, o bloco vira uma linha ("Desligada: a assistente não faz isso"); só os campos dependentes somem. **Ligar** o que manda mensagem a quem não pediu (retorno vencido, convidar quem sumiu, pesquisa) pede confirmação de nível 2; desligar é sempre um toque.
2. **"Funções da assistente" vira "O que ela faz":** um resumo com o estado de cada função e um atalho para o lugar dela. Só as funções sem nada para configurar continuam ligáveis ali.
3. **Campo de preencher.** Edita no lugar e salva ao sair, como hoje; sem "modo edição". Ao lado do rótulo: "Salvando…", "Salvo" ou "Não foi salvo" com o motivo. Número com a unidade ("30 min"); telefone abre o teclado de números.
4. **Escolha.** Até 5 opções: botões lado a lado. Mais de 5: lista que abre numa folha. Várias opções: caixas de marcar. Salva na hora.
5. **Configuração longa.** Lista de assuntos e uma página por assunto, no máximo 2 níveis, sem seções que abrem e fecham.
6. **Item de lista** (consulta, paciente, médico, tipo, pergunta). Tocar abre o item numa folha (celular), numa janela (iPad em pé) ou ao lado da lista (iPad deitado e computador), com "Salvar". Fechar com mudança pergunta "Descartar?".
7. **Ação na linha:** no máximo uma, o selo "Paga / Não paga". O resto fica dentro do item (hoje uma consulta tem até 6 botões soltos).
8. **Níveis de confirmação**, os mesmos da Central (DEC-066):
   - **Nível 0**, um toque com "Desfazer", quando dá para voltar (religar, desmarcar paga, retomar, remover médico).
   - **Nível 1**, o botão "Salvar".
   - **Nível 2**, uma janela dizendo o que vai acontecer, quando não dá para voltar ou sai mensagem para o paciente (cancelar consulta, enviar link, desconectar, Testar).
   - **Nível 3**, digitar algo, só onde o erro custa caro (excluir paciente, voltar a mandar avisos).
9. **Configurações.** Cada aba tem um botão de ajustes com nome claro e, onde o servidor já cita um nome, o mesmo nome (os ajustes da agenda se chamam "Horários"; o perfil, "Conta"). O que afeta mais de uma aba mora num lugar e aparece como atalho nos outros ("2 médicos recebem no consultório · 3 tipos com valor próprio →").
10. **Recurso de outro plano.** Fica travado no lugar, com o selo "Gestão", e o benefício aparece uma vez por bloco. Nada some (hoje Médicos e Perguntas somem).
11. **O que só o dono faz.** O que a equipe não pode ver some (Plano, Equipe, Acessos, Baixar dados, Reconectar, conectar o Asaas). O que ela vê mas não muda fica travado, com "Só o dono muda" uma vez no topo.
12. **Faixa, aviso e mensagem rápida.** A faixa no alto só para o que afeta tudo, uma por vez. O aviso do bloco fica no bloco. O resultado de uma ação vai numa mensagem rápida.
13. **Selos.** Contador só na barra (Agenda: novas) e nos filtros. Etiqueta é palavra e ícone, nunca só cor, no máximo 3 por linha.
14. **Importar.** Sempre os 4 passos em página própria (Arquivo, Colunas, Prévia, Pronto); "Importar N" é nível 2; a lista mostra "Desfazer até dd/mm".
15. **Integração** (Asaas, Reservio, WhatsApp). Cartão com a situação; conectar é formulário com aceite; desconectar é nível 2, dizendo o que some.
16. **Busca.** Acha telas, os 74 campos (pelo rótulo e por sinônimos: "preço" leva a Valores), ações ("bloquear", "pausar"), pacientes (no Gestão) e as consultas já carregadas. Tocar num campo abre a tela no campo; tocar numa ação abre o formulário dela, **nunca executa direto**.

## O chat com a IA

**Ícone no alto, igual à Central (DEC-145):** painel ao lado a partir de 1.180 px de largura, tela cheia abaixo disso. Balão flutuante disputa o canto com o "Nova consulta" e cobre conteúdo; aba própria gasta 1 das 4 abas e ficaria vazia no Essencial.

- No Essencial, o ícone não aparece; o benefício aparece uma vez em Hoje (dá para fechar) e no Perfil.
- No topo do chat: "Também no seu WhatsApp, pelos números autorizados".
- Quando ele muda dados, a confirmação continua sendo responder "sim", porque o workflow 13 só devolve texto; depois, a tela recarrega a agenda e avisa "A agenda foi atualizada".

## Celular, iPad e computador

Os tamanhos são os da Central.

|  | Celular | iPad em pé | iPad deitado | Computador |
| --- | --- | --- | --- | --- |
| Navegação | barra de baixo com as abas; no alto, estado da assistente, lupa, chat e perfil | trilho lateral estreito | barra lateral que recolhe | barra lateral |
| Item (consulta, paciente) | folha que sobe | janela no meio | lista e item lado a lado | lado a lado |
| Ajustes | página nova com "voltar" | página nova | assuntos à esquerda, página à direita | idem |
| Calendário | começa no Dia | começa na Semana | Semana com a consulta ao lado | Semana |
| Ação principal | botão fixo embaixo | no alto | no alto | no alto |
| Chat | tela cheia | tela cheia | ao lado | ao lado |
| Busca | lupa, tela cheia | lupa, janela | lupa ou ⌘K | ⌘K |
| Hora da consulta | data, horário e duração (o fim é calculado) | idem | idem | idem |

## Estados da tela

O painel quebra mais nos estados do que nas telas. Para cada estado, o que acontece com os controles; a fase 3 detalha tela por tela.

| Estado | Chaves e campos | Formulários e botões | Listas | Teste que já existe |
| --- | --- | --- | --- | --- |
| Carregando | travados, com o desenho do conteúdo | travados | o desenho das linhas | — |
| Vazio | — | a ação principal à vista ("Nenhuma consulta hoje · Nova consulta") | o que vai aparecer ali | — |
| Erro ao carregar | escondidos | escondidos | o que houve e "Tentar de novo" | — |
| Salvando | "Salvando…" ao lado do rótulo | o botão vira "Salvando…" e trava | — | — |
| Salvo | "Salvo" some em 3 s; chave: mensagem com "Desfazer" | mensagem rápida; a folha fecha | a linha atualiza | — |
| Sem conexão | faixa no alto; o texto fica na tela com "Não foi salvo · Tentar de novo" **(novo: não salva sozinho depois, para não passar por cima de outra mudança)**; chaves travadas | travados | o que já estava carregado continua | — |
| Sessão vencida | a entrada abre por cima, sem recarregar e sem perder o texto (só na memória) | o pedido refaz depois de entrar | — | precisa de teste novo |
| Pausada | faixa; tudo continua editável | Testar avisa que está pausada | normal | `painel_pausa_acessos.mjs` |
| Modo teste | faixa "Não está atendendo no WhatsApp · Voltar" | normal | normal | — |
| Link antigo `?t=` | faixa "Crie sua senha"; o que precisa de sessão fica travado com o motivo | idem | normal | `painel_entrada.mjs` |
| Termos atualizados | faixa com "Li e aceito" | normal | normal | — |
| Teste grátis, falta conectar, suspensa | cartão de estado em Hoje com a ação certa | normal | normal | — |
| Equipe | o que é do dono some ou fica travado (regra 11) | idem | normal | `painel_equipe.mjs` |
| Essencial | travado com o selo "Gestão" (regra 10) | idem | o benefício uma vez | — |
| Fim do contrato | só a tela de baixar e sair | — | — | `painel_fim_contrato.mjs` |

**Estados que a quarta revisão acrescentou** (todos com o que o servidor já manda):

| Estado | O que a tela faz |
| --- | --- |
| Primeiro dia (tudo vazio) | Hoje mostra "Primeiros passos": WhatsApp conectado, mandar "oi" do próprio celular e ver a IA responder, horários conferidos e lembretes de amanhã ligados (P5); cada um marcado pela ação real, e some quando feito |
| Cancelamento agendado (30 dias) | cartão em Hoje com a data e "Desistir do cancelamento" |
| Pedido anual em análise | cartão em Hoje: "Recebemos seu pedido" |
| Teste terminou, falta pagar | cartão em Hoje com "Pagar o teste agora" |

O "modo teste" passa a se chamar **"Atendendo só no teste"**, para não confundir com o "Em teste" do teste grátis.

A faixa no alto mostra um estado por vez, nesta ordem: sem conexão › fim ou suspensa › pausada › modo teste › Termos › crie sua senha.

## Riscos e decisões do Jean

**Riscos e como o plano cobre cada um:**

| Risco | Como fica coberto |
| --- | --- |
| Perder uma função | A fase 1 lista cada ação do servidor; os testes conferem ação por ação |
| Repetir a bagunça de hoje | O painel novo parte do mapa e do Âncora; o `autoedicao.html` só serve para ver qual endpoint cada botão chama |
| Clínicas no ar afetadas | O painel novo nasce em `/painel/`; a troca só depois do piloto; voltar atrás é reverter um PR |
| Teste afrouxado passando sem provar nada | Os testes `painel_*.mjs` mudam só os seletores |
| Página pesada no celular | Limite de tamanho conferido no `verificar_site.mjs` |
| A equipe se perder na troca | Uma página "o que mudou e onde ficou cada coisa" e um aviso antes da troca |
| Duas versões do Âncora (novo) | As cores e tamanhos ficam num arquivo só, usado pela Central e pelo painel, sem mudar a aparência da Central |

**Decisões do Jean (respondidas em 25/10/2026):**

1. **Escopo: rebranding de tudo**, em ondas, não tudo de uma vez: painel, site (landing, planos, SEO), entrada e saída da clínica, Central, demonstração por link e e-mails. O painel é a onda 1 (tabela "As ondas" acima).
2. **O Âncora vira o sistema único**, com o ajuste de cara fintech dentro dele.
3. **Nomes:** "Assistente" (a dos pacientes), "Assistente de gestão" (como está) e "Assistente da Central".
4. **Piloto: a clínica de teste da RXSync.** Feito em 26/10/2026, em 30 minutos, sem as 1 a 2 semanas (decisão do Jean).
5. **Nada novo:** é rebranding do que existe, na totalidade; no máximo botões ou organizações simples. O que passa disso fica marcado como "depois" (regra nova em "Regras que não mudam").
6. **Pacientes no Essencial: 3 abas**, como recomendado, desde que não fique difícil de usar (o benefício aparece uma vez em Hoje e na busca; o piloto confere).
7. **Feriados e lembretes:** um controle só na tela.
8. **Abrir a consulta já marca como vista.**
9. **Arrastar para remarcar fica para depois.**
10. **FAQ editável pelo painel: sim.** Precisa de servidor, então vai para a Issue do servidor (P2); o painel novo já reserva o lugar em Assistente › O que ela sabe.
11. **A demonstração por link entra no redesenho**, menos o app do paciente que aparece dentro dela (é o produto vendido sob medida e não muda).
12. **Os mesmos nomes em todo lugar:** a ficha da Central e os títulos do onboarding usam os nomes do painel.
13. **Branco predominante; nada de áreas grandes em cor escura.** O cabeçalho escuro do painel e o menu lateral escuro da Central viram claros. A cor do logo (petróleo) fica só como destaque pequeno: botão principal, link e item selecionado. O verde fica só para "deu certo". O modo escuro deixa de ser automático: só aparece se a pessoa escolher.

**Respostas finais (25/10/2026):**

- **Conversa com uma clínica real: não vai acontecer.** O risco fica aceito; a frequência de uso vem dos registros do servidor, das medidas da aba Pente fino e do piloto na clínica de teste.
- **Decisões de negócio ficam para depois:** prospecção, API oficial do WhatsApp, taxa de implantação de R$ 999, o que o teste libera e o advogado. Nenhuma trava o PR 1 nem o rebranding (lista na aba Pente fino, "Projetos que ficam fora do redesenho").

## Texto para o Claude Code (PR 1)

É a etapa 1 do roteiro do topo desta aba. O Claude Code faz isto (o Jean não precisa colar nada à parte):

> Faça só o PR 1 do plano, no `rxsync-sistema`, sem mexer no `rxsync`, no n8n nem no banco. (a) Guarde este documento como `docs/front/plano.md`, com uma lista "Andamento" das 5 entregas no topo e uma seção "Fora do escopo" com o que precisa de servidor (lista do fim da aba "Ações do painel" e da aba "Pente fino": FAQ editável, "Precisam de você", chegou e faltou, "inteligência artificial" na apresentação, texto fixo de emergência, "aba Assinatura" no e-mail do workflow 23 e "Central › Funil" nos avisos dos workflows 40 e 41, "Pedir ajuda" na ficha da Central) e as decisões de negócio adiadas. (b) Crie `docs/mapa/painel-novo.md` com, nesta ordem: (1) o mapa do produto (as 6 categorias, todas as telas e as ligações); (2) o dicionário de nomes (painel, onboarding, Central, e-mails e servidor); (3) os caminhos do painel que o n8n e o SQL citam, que o painel novo mantém; (4) o inventário dos e-mails; (5) as 5 jornadas; (6) a tabela da aba "Ações do painel", conferida no `autoedicao.html`, com "quem usa" e a frequência estimada por você pelas jornadas e pelo código; (7) o manual de montagem e os níveis de confirmação; (8) a tabela de estados; (9) a arquitetura final, os 8 moldes e as regras de disposição da aba "Telas"; (10) o mapa de dependências; (11) os princípios e as regras de P1, P2 e P12, com as cores finais; (12) o contrato de dados por tela; (13) os estados da consulta e da conta; (14) as medidas de hoje da aba "Pente fino" como linha de base. (c) No mesmo PR, corrija o que está velho no mapa (lista no fim da aba "Jornadas"), registre a DEC do rebranding no `docs/decisoes.md` e ligue a página no índice do mapa. **Não abra Issue.** Nenhuma ação pode ficar sem lugar. Rode o `verificar.mjs` e abra o PR em português.

---

# Pente fino antes do design

Oct 25, 2026 · os dois repositórios, o plano e as 11 pesquisas, cruzados entre si e medidos no código.

**Fechado em 25/10: as pesquisas, as medidas, os moldes e as 13 decisões estão no doc, e o próximo passo é o PR 1.** Nada disso precisa mudar o servidor. A conversa com uma clínica real não vai acontecer (o Jean aceitou o risco); quem faz esse papel são o piloto na clínica de teste, as medidas desta aba e o esqueleto em cinza, que o Jean aprova no iPhone e no iPad antes da cor. Os testes de hoje só rodam no Chrome; o PR 2 acrescenta o Safari.

## Como está o painel hoje (medido)

O painel atual foi aberto no tamanho de um iPhone (390 px), com o n8n simulado e dados inventados, e cada uma das 28 telas foi fotografada e medida. Nas imagens, "undefined" e as mensagens de erro em Pacientes e Resultados são efeito dos dados de teste, não defeitos do painel.

[image: Dez telas do painel atual no celular\]

| Medida (28 telas) | Hoje | Meta (P1) |
| --- | --- | --- |
| Testes do site e de tela | 26 de 26 passam; conferidor do site OK | continuar passando |
| Tamanho do `autoedicao.html` | 405 KB (104 KB comprimido), 4.499 linhas, 860 funções, um arquivo só | metade, dividido em arquivos |
| Textos com contraste abaixo do mínimo (4,5:1) | 207 de 762 (27%); o pior é a barra de abas de baixo, 3,1:1 em todas as telas, e o horário da agenda, 2,6:1 | 0 |
| Textos abaixo de 12 px | 233 de 762 (31%); quase todos de 11 px | 0 |
| Tamanho do texto mais usado | 14 e 15 px; só 28 textos com 16 px | corpo de 16 px |
| Alvos de toque abaixo de 44 px | 117 de 406 (29%): abas da Agenda (38 px), chaves de liga/desliga (50 × 30), "Testar" (40 × 21), botões de voltar (33 px) | 0 |
| Alvos abaixo de 24 px (o mínimo legal da WCAG) | 23, nas caixas de marcar dos lembretes (20 × 20) e nos campos da grade | 0 |
| Altura de Agenda › Horários no celular | 5.038 px (cerca de 6 telas de rolagem) | dividir em páginas |
| Botão flutuante "Perguntar" | cobre conteúdo em várias telas (o "+ Adicionar faixa" de sexta, a chave de "Resumo do paciente") | sai do canto (já no plano: ícone no alto) |
| Botões sem nome para leitor de tela | 0 | 0 |

Esses números são a linha de base: o painel novo tem de chegar à coluna da direita, e o piloto compara com eles.

## O que já está pronto

| Item | Onde |
| --- | --- |
| Catálogo das 269 funcionalidades e o mapa do sistema | `rxsync-sistema/docs/mapa/` |
| As 120 ações do painel com lugar, controle e confirmação | aba "Ações do painel" |
| As 5 jornadas de ponta a ponta e o que corrigir no mapa | aba "Jornadas" |
| Manual de montagem (16 regras), estados da tela, chat, aparelhos | aba principal |
| 11 pesquisas guardadas e conferidas no código | aba "Pesquisas" |
| Sistema de design de partida (Âncora) e fontes Inter e Figtree já no site | `central-design.md`, `assets/fontes/` |
| Testes de tela com o n8n simulado | `rxsync/scripts/` (26 testes) |

## O que falta

| # | Tipo | O que falta | Por que importa | Quem e quando |
| --- | --- | --- | --- | --- |
| 1 | Pesquisa | **Conversa com as duas clínicas** (dono e secretária, 20 minutos cada) e observar a secretária usando o painel por 30 minutos | Seria a única fonte de "o que é todo dia". Sem ela, "todo dia" vem dos registros de uso, das medidas desta aba e do piloto | **não vai acontecer** (Jean, 25/10): risco aceito |
| 2 | Pesquisa | **P12** (regras de design por tela) | Transforma P1 e P2 em regras para o site, o painel, a Central e os e-mails | **feita em 25/10** (subaba P12 em Pesquisas) |
| 3 | Engenharia | **Testes também no Safari** (WebKit) | Os 26 testes rodam só no Chrome; os médicos usam iPhone e iPad. Falha só de Safari passa despercebida | no PR 2, uma linha a mais na Action do `rxsync` |
| 4 | Engenharia | **As regras da P1 viram teste automático** | A medição desta aba vira um teste (contraste, letra mínima, alvo mínimo, tamanho da página) que barra o PR quando uma regra quebra. Sem isso, as regras se perdem no terceiro PR | no PR 2 |
| 5 | Engenharia | **Um arquivo só de cores e tamanhos** para o painel, a Central e o site | Hoje a Central tem as cores dentro do próprio CSS, cada página do site tem o seu CSS e a Central tem uma cópia própria da Figtree. Sem um arquivo comum, o "Âncora único" vira três | no PR 2 |
| 6 | Engenharia | **Contrato de dados por tela**: que ação do servidor cada tela chama e que campos usa | O painel novo não pode depender de adivinhar o formato das respostas; hoje o formato só está nos testes | no PR 1 (documento) |
| 7 | Fluxos | **Fluxos desenhados**, não só em texto: os estados da consulta (abaixo), os estados da conta e as 10 a 15 tarefas principais passo a passo | A fase 3 decide telas a partir deles | feito: estados da consulta (nesta aba) e da conta (aba Jornadas); as tarefas passo a passo ficam no PR 1 |
| 8 | Visualização | **Esqueleto clicável em cinza** (sem cor nem marca) das telas principais, no celular e no iPad, antes do design final | É o jeito barato de ver "como deve ficar" e errar cedo. Hoje o plano pula da arquitetura direto para o código final | fase nova, entre a arquitetura e o painel novo |

## A paleta da P2, conferida

Contraste medido pela WCAG e pelo APCA (as duas medidas da P1). **Três cores da proposta precisam de ajuste antes de virar regra.**

| Par | WCAG | APCA | Passa? |
| --- | --- | --- | --- |
| Texto `#15191C` sobre fundo `#F7F8F8` | 16,6:1 | Lc 100 | sim |
| Branco sobre a marca `#0F5C63` (botão) | 7,7:1 | Lc 91 | sim |
| Marca `#0F5C63` sobre branco (link) | 7,7:1 | Lc 86 | sim |
| Branco sobre a cor do logo `#0A5148` | 9,2:1 | Lc 95 | sim |
| Secundário `#5E676E` sobre branco | 5,8:1 | Lc 79 | sim |
| Secundário `#5E676E` sobre o fundo `#F7F8F8` | 5,4:1 | Lc 74,6 | **por pouco não** no APCA: escurecer um tom |
| Sucesso `#1E7A4C` sobre branco | 5,3:1 | Lc 76 | sim |
| Erro `#C23B2E` sobre branco | 5,3:1 | Lc 75 | sim, no limite |
| Atenção `#B4741A` sobre branco | 3,9:1 | Lc 66 | **não** como texto: usar um âmbar mais escuro no texto e este só no fundo do aviso |
| Borda `#E3E7E8` sobre branco | 1,3:1 | Lc 12 | **não** para borda de campo (a WCAG pede 3:1 no que identifica o campo); serve só para divisória |
| Escuro: marca `#5FB0AE` sobre `#161B1E` | 6,9:1 | Lc 51 | só para botão e texto grande |
| Âncora hoje: branco sobre `#047857` | 5,5:1 | Lc 82 | sim (para comparar) |

## Estados da consulta

[embedded content: estados da consulta · conferidos na tabela agendamentos\]

No banco, a consulta só tem dois estados (`confirmado` e `cancelado`) e três marcas soltas (`visto`, `presenca_confirmada` e o pagamento). Por isso "faltas" (P5) e "chegou e faltou" (P3) não podem aparecer no painel novo sem servidor. A "confirmada" já existe e é o diferencial da P3: o paciente responde ao lembrete e a linha muda sozinha.

## A ordem antes de desenhar

- [x] Medir o painel de hoje (esta aba)
- [x] Conferir a paleta da P2, desenhar os estados da consulta e da conta, e mapear as telas (aba Telas)
- [x] Jean: as 13 decisões (respondidas em 25/10, na aba Plano)
- [x] Conversa com uma clínica real: não vai acontecer (Jean, 25/10); o piloto é na clínica de teste
- [x] P12 (regras de design) e P13 (organização das telas), feitas em 25/10
- [x] As 5 entregas e os 9 PRs do "Roteiro para o Claude Code" (aba Plano), do PR 1 ao PR 9 (concluído em 26/10/2026)
- [x] Esqueleto clicável em cinza, aprovado pelo Jean no iPhone e no iPad (26/10/2026)
- [x] Só então: o painel novo com a cor e a marca (PR 2)

## Roteiro da conversa com as clínicas

Fica guardado caso o Jean mude de ideia; em 25/10 ele decidiu não fazer a conversa. Para o dono e para a secretária, separado, 20 minutos cada. Não mostrar a proposta antes; o objetivo é ouvir.

1. O que você abre no painel todo dia? E o que abriu só uma vez?
2. Qual foi a última coisa que você procurou no painel e não achou (ou demorou para achar)?
3. Quando um paciente pede para falar com alguém, como você fica sabendo e o que faz?
4. Você usa mais no celular ou no computador? Em que momento do dia?
5. O que você gostaria de ver logo ao abrir, sem tocar em nada?
6. (secretária) Me mostra como você marca, remarca e cancela uma consulta. (Observar, contar os toques, anotar onde hesita.)
7. (dono) O que faria você indicar a RXSync para outro médico? E o que faria você cancelar?

Anotar as respostas e trazer para este chat: viram a coluna "frequência" do PR 1.

## Projetos que ficam fora do redesenho

Apareceram nas pesquisas e precisam de decisão do Jean, mas não entram no painel novo. **Ficam para depois (Jean, 25/10):** nenhum deles trava o PR 1 nem o rebranding.

| Projeto | De onde veio | Primeiro passo |
| --- | --- | --- |
| Servidor para o painel novo (seção "Fora do escopo" do plano.md, sem Issue) | P3, P4, P5, P9, P11 | P2: modo teste ao abrir, FAQ editável, "inteligência artificial" na apresentação e texto fixo de emergência, "Precisam de você" no painel. P4: chegou e faltou, motivo do cancelamento, linha do tempo da conversa |
| Prospecção | P10 | não ligar com mensagem fria; decidir o caminho "o médico escreve primeiro" |
| API oficial do WhatsApp | P10, P6 | retomar a DEC-029 com os custos da P10 |
| Jornada do teste grátis | P5 | QR no dia 0, resumo diário, pagamento no dia 5 |
| Site e SEO | P7, P8 | um PR pequeno no `rxsync`: Search Console, título e descrição, texto revisado pelo CFM; o redesenho do site vem depois do painel |
| Advogado | P9, P10 | depoimentos de médicos, documento de governança da IA, contrato de operador LGPD, política de devolução, legítimo interesse da prospecção |
| Taxa de implantação de R$ 999 | P6 | manter e justificar, ou rever |

---

# Jornadas

As 5 jornadas do produto contadas por quem usa, não pelo servidor. O `jornadas.md` de hoje conta só o lado do servidor, então estas foram desenhadas pela quarta revisão (25/10/2026). Entre colchetes, onde cada passo acontece. ⚠ marca um buraco.

> **Histórico (o retrato de 25/10/2026).** Os passos abaixo contam o produto daquela data: a prospecção e as
> demonstrações saíram depois (DEC-214, DEC-224), e o Telegram saiu de todos os workflows (ADR 0011 do
> `saas-standards`); onde a jornada passava por ele, hoje o aviso aparece na Central, em Avisos.

| Jornada | Situação no mapa de hoje |
| --- | --- |
| 1. Visitante → primeiro dia no painel | incompleta |
| 2. Dia a dia da clínica | faltando |
| 3. Paciente → agenda → lembrete → pagamento | incompleta (falta o lado da equipe) |
| 4. Jean, da prospecção à cobrança | faltando |
| 5. Saída do cliente | incompleta |

## 1. Visitante → primeiro dia

1. [Site\] "Teste a assistente agora" (5 mensagens) → \[Central\] Avisos → \[Central\] Análise › Crescimento › Mini testes.
2. [Site\] Planos → \[Contratar\] Quem vamos atender › Dados de faturamento › Termos → "7 dias grátis" ou contratar.
3. [Contratar\] "Contratação registrada" → \[E-mail\] comprovante → \[Central\] Clientes › Implantação ou Em teste.
4. (contratado) paga → \[E-mail\] "Pagamento confirmado — próximos passos".
5. [E-mail\] "Falta pouco…" → \[Onboarding\] 6 etapas → "Recebemos tudo". ⚠ A FAQ digitada aqui não pode mais ser mudada.
6. [E-mail\] "Último passo — conectar o WhatsApp" e "Seu ambiente de teste está pronto" → \[teste.html\].
7. [Conectar\] QR → "Conectado!".
8. [E-mail\] "Sua assistente está no ar" → "Entrar no painel". ⚠ O e-mail cita a "aba Assinatura", que não existe.
9. [Painel\] Criar senha → código no e-mail → senha e aceite dos Termos → \[Central\] Avisos "criou a senha".
10. [Painel\] Hoje. ⚠ Sem "primeiros passos": a tela abre vazia.
11. (equipe) \[Painel\] Conta › Equipe › Convidar → \[E-mail\] convite → \[Painel\] Criar senha.

## 2. Dia a dia da clínica

**Equipe:**

1. [Painel\] abre pelo aparelho lembrado ou com e-mail, senha e código.
2. Hoje: consultas de hoje e as novas que a IA marcou → toca numa consulta → visto, paga, remarcar, cancelar ou link de pagamento.
3. Paciente ligou → Agenda › Lançar consulta (ou bloqueio, hoje escrevendo "BLOQUEIO").
4. Documentos e Espera.
5. ⚠ **O momento mais importante do dia acontece fora das telas.** Quando o paciente pede uma pessoa ou tem urgência, o aviso chega no WhatsApp de avisos e a equipe responde pelo WhatsApp da clínica; a IA fica em silêncio por algumas horas. O painel não mostra nada disso.

**Dono:**

1. Hoje: a assistente está no ar?
2. [WhatsApp\] resumo do dia (Gestão).
3. Pergunta ao assistente de gestão, no chat ou no WhatsApp.
4. De vez em quando: Assistente, Agenda › Horários, Resultados. Raro: Conta.

## 3. Paciente → pagamento

1. [WhatsApp\] o paciente escreve → a assistente se apresenta → horários livres → (perguntas antes de agendar) → consulta confirmada.
2. (se ligado) \[WhatsApp\] link de pagamento → página do Asaas ou do banco.
3. [Painel\] a consulta aparece em Novos → a equipe abre → visto.
4. [WhatsApp\] lembretes (com o link, se não pagou) → "vou" → presença confirmada.
5. Pagou: pelo Asaas da clínica, o painel marca "Paga" sozinho; pelo link fixo, a equipe marca na mão. ⚠ A tela não diz qual dos dois vale para a clínica.
6. Cancelou → a vaga vai para a Espera → \[WhatsApp\] oferta ao próximo da fila.
7. Depois: \[WhatsApp\] pesquisa → nota baixa vai ao WhatsApp de avisos → \[Painel\] Resultados › Avaliações; convite do Google.

## 4. Jean: prospecção → cobrança

1. [Central\] Marketing › Prospecção (desligada hoje) → \[WhatsApp\] números de prospecção → \[Central\] Leads e Conversas → o lead clica → \[Site\] com `?ref=PX-`.
2. [Site\] formulário → \[Central\] Avisos → \[Central\] Crescimento › Pedidos → Jean chama pelo WhatsApp dele.
3. [Central\] Demonstrações › Criar → \[Demo\] → \[Central\] Avisos → \[Central\] visitas e escopo. ⚠ Da demonstração para o cliente não há caminho.
4. Cliente novo: \[Central\] Clientes › Implantação → ficha › Caminho da clínica → Ações (reenviar onboarding, link de conexão, link do painel).
5. Acompanhamento: \[Central\] Hoje → ficha (Histórico do painel, uso, WhatsApp). ⚠ A ficha usa rótulos diferentes do painel. ⚠ O "Pedir ajuda para configurar" chegava só no Telegram (hoje, na Central, em Avisos; S9).
6. Cobrança: \[Central\] Financeiro e ficha › Cobrança → \[Central\] Avisos (Financeiro).

## 5. Saída do cliente

- **O dono pede:** \[Painel\] Conta › Baixar meus dados → Conta › Plano e pagamento › Cancelar e excluir → \[E-mail\] link de 24 horas → \[conta-excluir\] Confirmar. Mensal: segue 30 dias, com "Desistir do cancelamento". Anual: vira pedido. No dia: \[E-mail\] "Cancelamento concluído" → \[Painel\] 15 dias só para baixar e sair → (se pedir) \[Central\] Enviar conversas → dia 15, dados apagados.
- **Teste não pago:** \[E-mail\] "Seu teste grátis vai até…" → "Seu teste terminou" → a assistente para → \[Painel\] "Pagar o teste agora" → pagou: volta ao ar; não pagou: apagado em 15 dias.
- **Atraso:** \[E-mail\] "Pagamento em atraso" (5 dias) → "Assistente suspensa" (10 dias) → pagou: volta ao ar.
- **Nunca foi ao ar:** \[E-mail\] "Sua assistente ainda não foi ao ar" → "Seu pedido é encerrado em…".

## Estados da conta

[embedded content: estados da conta · nomes como na Central\]

| Estado | O que o painel mostra |
| --- | --- |
| Onboarding (aguardando dados) | o painel ainda não abre; o e-mail "Falta pouco…" leva ao onboarding |
| Em implantação (falta o WhatsApp) | cartão em Hoje: "Conectar o WhatsApp" |
| Em teste | cartão em Hoje com os dias que faltam e "Pagar"; primeiros passos |
| Ativo | o painel normal; pausada e "só no teste" são faixas, não estados da conta |
| Teste encerrado | IA parada; cartão "Pagar o teste agora" (pagou: volta a Ativo); apagado em 15 dias se não pagar |
| Suspenso | faixa no alto: "Assistente suspensa · Pagar" |
| Cancelamento agendado (dentro de Ativo, 30 dias) | cartão com a data e "Desistir do cancelamento" |
| Cancelado | tela "O contrato terminou": só baixar os dados e sair, por 15 dias |

Os nomes são os do banco (`Aguardando dados`, `Em implantação`, `Em teste`, `Ativo`, `Teste encerrado`, `Suspenso`, `Cancelado`; a Central mostra "Implantação") e as transições vêm da jornada 5 acima. Conferido na entrega 1 nos workflows 25, 30 e 31 (`painel-novo.md`, seção 13).

## O que o PR 1 corrige no mapa (só documento)

- `painel.md`: Hoje tem mais que 2 ações; os filtros da Agenda; o bloqueio; "Link de agendamento" e "Importar agenda" ficam em Agenda › Integração; "Pedir ajuda para configurar" fica no fim de Agenda › Horários; já existe Acessos recentes; Termos v7.
- Catálogo: "Pedir ajuda" (3.12) no lugar certo; mini testes em 6.15; a FAQ como ❌ (prometida e não existe).
- `central-design.md`: 9 abas na Prospecção, o grupo Marketing e o assistente no diagrama.
- `site.md`: nomes novos da Central (Hoje, Financeiro, Crescimento, Segurança).
- README do mapa: 13 páginas e Termos v1 a v7.
- `jornadas.md`: a 6 cita os Termos v3; a 14 cita o "reenviar" que o painel não usa mais.

---

# Telas: organização e disposição

**Hoje o painel não tem um jeito único de montar uma tela: cada tela foi crescendo do seu jeito.** O mapa abaixo veio do código (21 telas abertas no celular, cada bloco listado na ordem em que aparece). A solução é ter só **8 moldes de tela**, cada um com a mesma ordem de cima para baixo, e encaixar cada tela nova num deles. A P13 confirmou os moldes com as referências e acrescentou o oitavo, a Folha (subaba "P13" em Pesquisas).

## Como as telas estão montadas hoje

| Tela | O que aparece, de cima para baixo | Problema |
| --- | --- | --- |
| Hoje | saudação grande · cartão da assistente com "Testar" · consultas novas · consultas de hoje · 4 atalhos (Lançar consulta, Testar a assistente, Horários, Ver resultados) | "Testar" aparece duas vezes; os atalhos repetem o menu; a saudação ocupa o melhor lugar da tela |
| Agenda › Consultas | título · 5 abas (Consultas, Horários, Documentos, Espera, Integração) · 4 visões (Lista, Dia, Semana, Mês) · Exportar e Nova · Anterior, Hoje, Próximo | **4 fileiras de controles antes da primeira consulta**: a agenda só começa a 360 px de 844 |
| Agenda › Horários | grade (7 dias, "+ Adicionar faixa" em cada) · "Salvar horários" · regras (salvam sozinhas) · agrupar pacientes · Médicos · Perguntas · Feriados · "Salvar feriados" · pagamento e Asaas · pedir ajuda | **8 assuntos numa página de 5.038 px**, com 3 jeitos de salvar na mesma tela |
| Agenda › Integração | Reservio · link de agendamento do seu sistema · importar a agenda | 3 assuntos sem relação entre si |
| Agenda › Documentos e Espera | título "Agenda" e as 5 abas, depois a lista | listas de uso escondidas como abas de configuração |
| Pacientes | título · busca e "Novo" · 4 filtros · 3 links (Importar planilha, Importações, Possíveis duplicados) · lista | duas fileiras de controles; ações raras (importar) no mesmo nível do uso diário |
| Pacientes › Importar, Importações, Duplicados | "‹ Pacientes" · título · conteúdo | aqui é subpágina com "voltar"; na Agenda, o mesmo nível é aba |
| Assistente | título · cartão Testar · cartão Pausar · lista de 8 assuntos | o estado da IA (no ar ou pausada) fica no meio da página, não no topo |
| Assistente › Funções | 12 chaves em lista · aviso · mais 2 chaves | 2.612 px de chaves, cada uma longe do que ela liga |
| Assistente › outros assuntos | "‹ Assistente" · título · campos (salvam sozinhos) | bom: é o melhor molde de hoje |
| Resultados | título · escolha do período · números | ok, mas fora de Hoje |
| Conta | 11 linhas iguais (plano, WhatsApp, assistente de gestão, contato, equipe, acessos, dados, contrato, Termos, Privacidade, falar com a RXSync) · Sair | tudo no mesmo peso: o que é raro e o que é legal se misturam |
| Conta › subpáginas | "‹ Conta" · título · conteúdo; o botão principal fica onde couber (Convidar abaixo do campo, Reconectar no meio) | a ação principal muda de lugar em cada página |

## Os 9 problemas que se repetem

1. **Configuração misturada com uso**: Horários e Integração são abas ao lado de Consultas.
2. **Páginas que juntam assuntos demais**: Horários (8 assuntos), Integração (3), Funções (14 chaves).
3. **Muitas fileiras de controles antes do conteúdo**: a Agenda tem 4.
4. **Três jeitos de navegar o mesmo nível**: abas (Agenda), links em texto (Pacientes), lista com seta (Assistente e Conta).
5. **A ação principal muda de lugar**: ao lado da busca, ao lado de Exportar, no meio da página, abaixo de um campo.
6. **Três jeitos de salvar**, às vezes na mesma tela (sozinho ao sair do campo, "Salvar horários", "Salvar feriados").
7. **O estado fica no meio**: "no ar ou pausada" aparece no meio de Assistente e num cartão de Hoje, nunca no mesmo lugar.
8. **Atalhos que repetem o menu** (Hoje) e ações duplicadas ("Testar" duas vezes).
9. **Tudo com o mesmo peso**: na Conta, "Sair", "Termos" e "Plano e pagamento" têm a mesma cara.

## Os 8 moldes de tela

Toda tela do painel novo usa um destes moldes, e cada molde tem sempre a mesma ordem, de cima para baixo: **onde estou → estado → o que precisa de mim → o conteúdo → o resto → o que é perigoso, no fim.**

[embedded content: os 8 moldes de tela, no celular\]

| Molde | Para quê | Regras fixas | iPad e computador |
| --- | --- | --- | --- |
| A. Início | Hoje (painel operacional: ação rápida) | Sem saudação grande nem atalhos que repetem o menu. O que precisa de ação vem antes do que é só informação. Números por último, com "Ver resultados" | duas colunas, com "precisa de você" e "consultas de hoje" na maior |
| B. Lista | Agenda, Pacientes, Documentos, Espera, Equipe, Acessos, Importações | No máximo 1 fileira de controles antes da lista. Ação principal sempre no mesmo lugar (fixa embaixo no celular). Ações de cada linha só ao tocar ou no ⋯. Ações raras no ⋯ ao lado do título. A Agenda é uma variante: mesmo cabeçalho, corpo em grade, e no celular abre na lista do dia | ação principal no topo; lista e item lado a lado (lista com largura fixa) |
| C. Item | Ver um registro: consulta, paciente, médico | Topo: nome, estado e ação principal. Até 3 ações rápidas. Dados que definem o item, depois dados de apoio e histórico. Perigo no fim, separado | ao lado da lista; duas colunas: o principal à esquerda (dois terços), situação e apoio à direita |
| D. Índice de ajustes | Assistente, Agenda › Horários, Pacientes › Organizar, Conta | Topo: o estado do que a tela controla (ex.: "Atendendo · Pausar"). Grupos com título; cada linha com nome, valor atual e seta. Sair e excluir no fim | vira barra lateral, com a página ao lado |
| E. Página de ajuste | Um assunto só (Sua clínica, Feriados, Horários de atendimento…) | Voltar, título e uma frase. A chave do assunto no topo. Seções com título, campos em uma coluna. Salva sozinho ao sair do campo (como hoje); só a grade de horários tem botão "Salvar" fixo. Perigo no fim | "com anotação": título e explicação da seção à esquerda, campos à direita |
| F. Passos | Importar, conectar Reservio, Asaas e WhatsApp; entrada; contratação e onboarding | Voltar e "Passo 2 de 4". Uma pergunta por tela. "Continuar" fixo embaixo. Termina em "Confira suas respostas" e numa tela de concluído | coluna estreita no centro |
| G. Relatório | Resultados (painel analítico) | Período no topo, números grandes, um gráfico principal (barra ou linha), lista por item | duas colunas no iPad, três no computador |
| H. Folha | Tarefa curta por cima da tela: nova consulta, novo paciente, editar um item, convidar, confirmar | Cancelar e título no topo, campos, botão de confirmar. Se precisar rolar muito, vira página (molde E ou F) | janela no centro, ou painel lateral quando a pessoa precisa ver a tela de trás |

**Regras de disposição que valem para todos os moldes:**

1. **Cabeçalho do app fixo e igual em todas as telas**: o estado da assistente (tocável), a busca, o chat (só no Gestão) e a Conta.
2. **Uma faixa de estado por vez**, logo abaixo do cabeçalho (sem conexão, pausada, só no teste, Termos…).
3. **O título diz onde estou**, em tamanho médio (não 26 px em peso 800 em toda tela).
4. **Subpágina sempre com "‹ Voltar" para o nível de cima**, nunca abas para o mesmo nível.
5. **Abas só para visões do mesmo conteúdo** (Dia, Semana; Todos, Não contatar), nunca para assuntos diferentes.
6. **Ação principal: uma por tela**, sempre no mesmo lugar do molde.
7. **O que é raro fica atrás de "Mais" (⋯)** ou no índice de ajustes, nunca ao lado do uso diário.
8. **O que é perigoso fica no fim e separado**, nunca ao lado da ação principal.
9. **Nenhuma página de ajuste com mais de um assunto**, nem mais de cerca de 2 telas de rolagem no celular.

**Regras que a P13 acrescentou:**

10. **No máximo 3 níveis** (aba, lista ou índice, item ou página). Folha e item aberto ao lado não contam como nível.
11. **Agrupar primeiro por espaço;** cartão só quando o espaço não basta, e nunca cartão dentro de cartão.
12. **Formulário em uma coluna;** só junta na mesma linha o que é parte de uma coisa só (DDD e telefone).
13. **Densidade igual dentro da mesma tela.**
14. **Um jeito de salvar por seção:** chave salva na hora; campo salva ao sair; nunca os dois com botão "Salvar" na mesma seção.
15. **Sempre um "‹ Voltar" visível** fora do primeiro nível; o ⋯ só guarda o que é raro.

**Conferido tela por tela** (a parte D da P13, feita neste chat com os critérios dela: uma ação principal no topo ou fixa, perigo no fim, nada de uso diário escondido no ⋯ ou a mais de 3 níveis):

- **Todas passam**, com quatro ajustes já aplicados na tabela abaixo:
  - "Nova consulta" e "Novo paciente" abrem em Folha (H), não em página.
  - Médico, tipo de consulta e pergunta abrem em Folha ou ao lado da lista, para Agenda › Horários › Médicos e tipos › médico não virar 4 níveis.
  - Documentos e Espera ficam como visões da Agenda (abas "Consultas · Espera · Documentos" no topo da lista), porque são uso diário e não podem ir para o ⋯.
  - Contratação e onboarding (onda 3) usam o molde F, com "Confira suas respostas" no fim.
- **Site:** não usa os moldes; segue a ordem de página de venda da P7, com as regras gerais.

## Onde fica cada tela do painel novo

| Tela nova | Molde | Ordem dos blocos | Vem de |
| --- | --- | --- | --- |
| Hoje | A | faixa de estado · primeiros passos (só no começo) · precisa de você (não pagas, não vistas, documentos) · consultas de hoje · amanhã em uma linha · 3 números do mês + "Ver resultados" | Hoje |
| Agenda | B | visão (Dia, Semana) e data na mesma fileira · filtro por médico (só com médicos) · lista ou calendário · "+ Nova consulta" fixo · ⋯ Mais: Bloquear horário, Exportar, Canceladas | Agenda › Consultas |
| Consulta | C | paciente, hora e estado · Paga, Enviar link, Remarcar · dados, perguntas antes de agendar, observações · abrir no WhatsApp · Cancelar (no fim) | linha da agenda |
| Agenda › Espera | B (visão da Agenda) | lista da fila | aba Espera |
| Agenda › Documentos | B (visão da Agenda) | lista dos documentos | aba Documentos |
| Agenda › Horários (ajustes) | D | Horários de atendimento · Regras da agenda · Médicos e tipos · Perguntas antes de agendar · Feriados · Receber dos pacientes · Integração e planilhas · Pedir ajuda para configurar | aba Horários e aba Integração |
| Horários de atendimento | E | a grade, um dia por linha · "Salvar" fixo embaixo | parte da aba Horários |
| Regras da agenda | E | duração, intervalo, antecedência, janela, fuso, agrupar pacientes | parte da aba Horários |
| Médicos e tipos | D + C | chave "Agenda por médico" no topo · lista de médicos · cada médico abre em C ao lado da lista, ou em Folha (H) no celular | parte da aba Horários |
| Perguntas antes de agendar | E + C | chave no topo · lista de perguntas | parte da aba Horários |
| Feriados | E | chave "Não atender em feriados" · estado e cidade · facultativos · exceções | parte da aba Horários |
| Receber dos pacientes | E | chave do link · link, frase, valor · no lembrete · Asaas da clínica (situação, conectar em F) · resumo dos médicos que recebem no consultório | Horários › Pagamento e Asaas |
| Integração e planilhas | D | Reservio (F) · Link do seu sistema (E) · Importar agenda (F) · Importações (B) | aba Integração |
| Pacientes | B | busca · filtros na mesma fileira · lista · "+ Novo paciente" fixo · ⋯ Mais: Organizar | Pacientes |
| Paciente | C | nome, telefone, código · consultas · não contatar · juntar · excluir (no fim) | ficha |
| Pacientes › Organizar | D | Possíveis duplicados · Importar pacientes (F) · Importações (B) | links de Pacientes |
| Assistente | D | estado (Atendendo · Pausar · Testar) no topo · O que ela sabe · Como ela fala · O que ela pode fazer (cada um com as suas páginas E) | Assistente |
| Páginas do Assistente | E | uma por assunto; a chave de cada função fica na página do assunto que ela liga | Assistente › assuntos e Funções |
| O que ela faz (resumo) | D | cada função com o estado e a seta para a página dela | Funções |
| Resultados | G | período · números · gráficos · avaliações | Resultados |
| Conta | D | **Assinatura e WhatsApp** (Plano e pagamento, WhatsApp da clínica) · **Pessoas** (Equipe, Acessos recentes, Assistente de gestão) · **Dados e contrato** (Contato e responsável técnico, Dados do contrato, Baixar meus dados) · **Ajuda** (Falar com a RXSync, Termos, Privacidade) · Sair · Excluir a conta (no fim, separado) | Conta |
| Subpáginas da Conta | E, ou F para Reconectar | ação principal sempre fixa embaixo | Conta › subpáginas |
| Entrada, Termos, fim do contrato | F | uma coisa por tela | telas de entrada |

Os caminhos que o servidor cita continuam com o mesmo nome; o único que muda de lugar é "Agenda › Integração" (workflow 12), que passa a ser Agenda › Horários › Integração e planilhas, e a busca do painel novo acha o nome antigo (lista em painel-novo.md, seção 3).

---

# Ações do painel

Todas as 120 ações do painel de hoje, já no lugar da proposta (4 abas e o Perfil). "Nível" é o nível de confirmação da regra 8 do manual de montagem, na aba principal. Fonte: terceira revisão, conferida no código em 25/10/2026. Desde a versão 5, onde a tabela diz "Agenda › Ajustes", leia "Agenda › Horários", e onde diz "Perfil", leia "Conta" (são os nomes que o servidor já cita).

| # | Ação | Tipo de controle | Onde fica | Como abre | Confirmação | Depende de |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Entrar (e-mail e senha) | formulário | Entrada | página | — | — |
| 2 | Lembrar este aparelho | caixa | Entrada | no lugar | — | — |
| 3 | Confirmar o código | campo de código | Entrada › Código | página | — | 1, 4 ou 5 |
| 4 | Criar senha (primeiro acesso) | link → formulário | Entrada | página | — | e-mail cadastrado ou convite |
| 5 | Esqueci a senha | link → formulário | Entrada | página | — | — |
| 6 | Salvar a senha nova (com "Li e aceito" quando pedido) | formulário | Entrada › Senha nova | página | caixa de aceite | código |
| 7 | Voltar | link | Entrada | — | — | — |
| 8 | Retomar pelo aparelho lembrado | automático | — | — | — | aparelho lembrado |
| 9 | Criar minha senha | botão na faixa | alto de todas as telas | leva a 6 | — | link antigo `?t=` |
| 10 | Aceitar os Termos novos | faixa (caixa + Aceitar) | alto de todas as telas | no lugar | caixa | dono, com sessão, Termos pendentes |
| 11 | Ver os Termos depois | botão na faixa | idem | — | — | idem |
| 12 | Retomar a assistente | botão na faixa | alto de todas as telas | no lugar | nível 0 | pausa feita pelo painel |
| 13 | Ação do estado (Testar / Conectar / Pagar agora / Continuar) | botão no cartão | Hoje › Estado | leva à tela | — | situação da conta (`abrir`) |
| 14 | Abrir uma consulta de hoje | linha da lista | Hoje › Consultas de hoje | folha / ao lado | — | — |
| 15 | Ver as consultas novas | item "Precisa de você" | Hoje | Agenda, filtro Novas | — | haver novas |
| 16 | Ver os documentos recebidos | item "Precisa de você" | Hoje | Agenda › Documentos | — | recurso documentos |
| 17 | Ver as não pagas | item "Precisa de você" | Hoje | Agenda, filtro Não pagas | — | `func_pagamento_link` |
| 18 | Ver resultados | link | Hoje (números do mês) | página | — | — |
| 19 | Trocar o período | escolha (7/30/90) | Hoje › Resultados | no lugar | — | — |
| 20 | Ler as avaliações | lista | Hoje › Resultados › Avaliações | no lugar | — | recurso pesquisa e `pesquisa_ativa` |
| 21 | Trocar a visão (Lista/Dia/Semana/Mês) | botões lado a lado | Agenda | no lugar | — | — |
| 22 | Anterior, Hoje, Próximo | 3 botões | Agenda | no lugar | — | visão ≠ Lista |
| 23 | Filtrar por médico | lista de escolha | Agenda | folha | — | modo médicos |
| 24 | Filtros Novos, Próximos, Passados, Cancelados, Não pagas | filtros com contagem | Agenda | no lugar | — | Não pagas: `func_pagamento_link` |
| 25 | Nova consulta | botão principal | Agenda (embaixo no celular) | folha / janela / ao lado | nível 1 | — |
| 26 | Bloquear horário (hoje: escrever "BLOQUEIO") | botão próprio | Agenda › botão "+" | folha | nível 1 | — (mesmo `agenda_criar`) |
| 27 | Abrir uma consulta | toque na linha ou no calendário | Agenda | folha / ao lado | — | — |
| 28 | Editar ou remarcar | formulário | folha da consulta | no lugar | nível 1 | não veio do Reservio |
| 29 | Permitir encaixe | caixa | folha da consulta | no lugar | aparece depois do erro "conflito" ou "fora da grade" | — |
| 30 | Escolher médico e tipo | lista de escolha | folha da consulta | no lugar | — | modo médicos; tipos do médico |
| 31 | Enviar o link ao criar | caixa (desmarcada) | folha nova consulta | no lugar | — | `func_pagamento_link`, médico sem "paga no consultório", não é bloqueio |
| 32 | Enviar link agora | botão | folha da consulta | — | nível 2 (sai mensagem) | o de 31, mais: não enviado e não paga |
| 33 | Marcar ou desmarcar paga | selo-botão | linha da consulta | no lugar | nível 0 com Desfazer | não é bloqueio |
| 34 | Marcar como vista | automático ao abrir, ou botão | folha da consulta | — | nível 0, sem desfazer (o servidor não desmarca) | consulta nova |
| 35 | Abrir a conversa no WhatsApp | link | folha da consulta | app externo | — | não é bloqueio |
| 36 | Cancelar consulta | botão de perigo | folha da consulta | janela | nível 2 (vira vaga para a fila; aviso do Reservio) | — |
| 37 | Excluir uma cancelada | botão de perigo | folha (canceladas) | janela | nível 2 | cancelada |
| 38 | Excluir todas as canceladas | ação em lote | Agenda, filtro Canceladas | janela | nível 2, com a quantidade no botão | haver canceladas |
| 39 | Exportar para Google, Outlook ou iPhone | botão secundário | Agenda › menu "Mais" | baixa arquivo | — | — |
| 40 | Ver e excluir documentos | lista + excluir | Agenda › Documentos | no lugar | excluir: nível 2 | recurso documentos |
| 41 | Ver a lista de espera | lista (só leitura) | Agenda › Espera | no lugar | — | recurso fila e `func_fila` |
| 42 | Editar a grade (faixa +, ×, horário) e salvar | editor de horários | Agenda › Ajustes › Horários | página | nível 1 | aviso no modo médicos ou com horários do Reservio |
| 43 | Duração, intervalo, antecedência, janela | números | Agenda › Ajustes › Regras | no lugar | salva ao sair | — |
| 44 | Fuso horário | lista | Agenda › Ajustes › Regras | folha | — | — |
| 45 | Agrupar pacientes (`func_empilhamento`) | liga/desliga | Agenda › Ajustes › Regras | no lugar | nível 0 | recurso empilhamento |
| 46 | Agenda por médico (`func_medicos`) | liga/desliga | alto do bloco Médicos | no lugar | nível 0 | recurso médicos; pausa com o Reservio |
| 47 | Adicionar médico | campo + botão | Ajustes › Médicos | no lugar | o primeiro médico: nível 2 (muda o modo) | recurso médicos |
| 48 | Renomear médico | campo | folha do médico | folha | nível 1 | — |
| 49 | Remover / reativar médico | botão | folha do médico | — | nível 0 com Desfazer; o último: nível 2 | — |
| 50 | A assistente marca com este médico | liga/desliga | folha do médico | no lugar | nível 0 | `func_agendamento` |
| 51 | Paciente paga no consultório | liga/desliga | folha do médico | no lugar | nível 0 | só importa com `func_pagamento_link` |
| 52 | Novo / editar tipo (nome, duração, retorno, link, valor) | formulário | folha do médico › Tipos | folha | nível 1 | — |
| 53 | Remover / reativar tipo | botão | idem | — | nível 0 com Desfazer | — |
| 54 | Horários do médico | editor de horários | folha do médico | página | nível 1 | modo médicos |
| 55 | Perguntas antes de agendar (`func_preconsulta`) | liga/desliga | alto do bloco Perguntas | no lugar | nível 0 | recurso pré-consulta |
| 56 | Nova / editar pergunta (texto, vale para, obrigatória, ordem) | formulário | Ajustes › Perguntas | folha | nível 1 | tipos de consulta para "vale para" |
| 57 | Remover / reativar pergunta | botão | idem | — | nível 0 com Desfazer | — |
| 58 | Não atender em feriados (`func_feriados` + o "Não atender" de Feriados) | um liga/desliga | Ajustes › Feriados | no lugar | nível 0 | decisão 7 |
| 59 | Estado e cidade, facultativos, "Atendo" | lista com busca e caixas | Ajustes › Feriados | página | nível 1 ("Salvar feriados") | 58 ligado |
| 60 | Mandar o link depois de marcar (`func_pagamento_link`) | liga/desliga | Ajustes › Receber dos pacientes | no lugar | nível 0 | — |
| 61 | Link, frase e valor padrão | campos | idem | no lugar | salva ao sair | 60 |
| 62 | Mandar também no lembrete | liga/desliga | idem | no lugar | nível 0 | 60 e lembretes ligados |
| 63 | Conectar o Asaas (chave + aceite) | formulário | idem › Asaas | no lugar | nível 1 com caixa de aceite | só o dono, com sessão |
| 64 | Desconectar o Asaas | botão de perigo | idem | janela | nível 2 | só o dono |
| 65 | Situação do Asaas | leitura | idem | — | — | — |
| 66 | Conectar o Reservio (plataforma, token, negócio) | formulário | Ajustes › Integração | página | nível 1 | — |
| 67 | Configurar (serviço, profissional, usar os horários de lá) | formulário | idem | no lugar | nível 1 | conectado |
| 68 | Sincronizar agora / Atualizar a lista | botões | idem | — | — | conectado |
| 69 | Desconectar o Reservio | botão de perigo | idem | janela | nível 2 (as consultas de lá somem) | conectado |
| 70 | Integração com o Reservio (`func_reservio`) | liga/desliga | alto do cartão Integração | no lugar | nível 0 | conexão feita |
| 71 | Enviar link de agendamento + o link | liga/desliga + campo | Ajustes › Link do seu sistema | no lugar | nível 0 | ligado, substitui o agendamento pela assistente |
| 72 | Importar agenda (arquivo, colunas, lembrete das futuras, prévia, importar, relatório) | 4 passos | Ajustes › Importar agenda | página | "Importar N": nível 2 | — |
| 73 | Desfazer importação da agenda | botão de perigo | Ajustes › Importações | janela | nível 2 | até 7 dias |
| 74 | Pedir ajuda para configurar | botão | fim de Agenda › Ajustes | — | nível 1 | — |
| 75 | Buscar paciente | busca | Pacientes | no lugar | — | recurso pacientes |
| 76 | Filtros Todos, Sem conversa, Importados, Não contatar | filtros | Pacientes | no lugar | — | idem |
| 77 | Mostrar mais 50 | botão | fim da lista | no lugar | — | idem |
| 78 | Novo paciente | botão principal | Pacientes | folha | nível 1; duplicado → "Abrir o que já existe" | idem |
| 79 | Abrir a ficha | linha | Pacientes | página / ao lado | — | idem |
| 80 | Editar a ficha | formulário | ficha | folha | nível 1 | idem |
| 81 | Juntar com outro | busca + escolha | ficha | folha | nível 2 (mostra qual fica e qual sai) | idem |
| 82 | Não quer receber avisos | botão | ficha | janela | nível 2 | idem |
| 83 | Voltar a enviar avisos | frase digitada | ficha | janela | nível 3 (o servidor confere) | marcado |
| 84 | Excluir paciente (LGPD) | botão de perigo | ficha | janela | nível 3 (digitar o nome) | sem consulta futura |
| 85 | Abrir a Agenda (quando há consulta futura) | link | aviso da ficha | Agenda | — | 84 recusado |
| 86 | Possíveis duplicados → juntar estes dois | lista + botão | Pacientes › menu | página | nível 2 | recurso pacientes |
| 87 | Importar pacientes (4 passos, linhas com erro) | 4 passos | Pacientes › menu | página | nível 2 | idem |
| 88 | Desfazer importação de pacientes | botão de perigo | Pacientes › Importações | janela | nível 2 | até 7 dias |
| 89 | Conhecer o plano Gestão (vitrine) | cartão do benefício | onde Pacientes seria usado | folha | — | Essencial |
| 90 | Pausar a assistente | botão | Assistente (e o estado no alto) | janela | nível 2 (cláusula 8.4) | sessão; clínica no ar |
| 91 | Retomar | botão | idem e faixa | — | nível 0 | pausa do painel |
| 92 | Testar a assistente | botão | Assistente | janela, depois o link | nível 2 (tira do WhatsApp) | salva o que está pendente |
| 93 | Voltar a atender no WhatsApp | botão | Assistente e faixa "modo teste" | — | nível 1 | teste aberto |
| 94 | Sua clínica (7), Jeito de conversar (6), Valores (4), Urgência (6), Limites (3), Informações extras (1) | campos | Assistente › cada assunto | página | salva ao sair | contador do plano em Extras |
| 95 | Lembretes, retomar conversa | várias escolhas, lista | Assistente › Mensagens automáticas | página | salva na hora | `func_lembretes` |
| 96 | Pesquisa + quando + link do Google | liga/desliga + campos | idem | página | ligar: nível 2 | recurso pesquisa |
| 97 | Retorno vencido + prazo; Convidar quem sumiu + quando; limite por dia | liga/desliga + campos | Assistente › Mensagens automáticas (sai de Funções) | página | ligar: nível 2 | recurso relacionamento |
| 98 | Leitura de fotos e PDFs, agendamento, resumo, 1ª vez ou retorno, reconhecer, regras de linguagem, lembretes, fila | liga/desliga | Assistente › O que ela faz | página | nível 0 | recursos de cada um |
| 99 | Ver plano, valor e cobranças | leitura | Perfil › Plano e pagamento | página | — | só o dono |
| 100 | Trocar de plano | botão por plano | idem | janela | nível 2 (valor antes e depois) | só o dono |
| 101 | Pagar o teste agora | botão | idem | janela | nível 2 | em teste |
| 102 | Pedir mudança de ciclo ou plano | texto longo + Enviar | idem | no lugar | nível 1 | só o dono |
| 103 | Desistir do cancelamento | botão | idem | — | nível 1 | cancelamento marcado |
| 104 | Cancelar e excluir a conta | botão de perigo | idem (fim) | janela → link no e-mail | nível 2 + confirmação pelo e-mail | só o dono |
| 105 | Ver o número / Reconectar ou trocar (código na tela) | leitura + botão | Perfil › WhatsApp | no lugar | nível 1 | Reconectar: só o dono, com sessão |
| 106 | Contato e responsável técnico (7) | campos | Perfil › Contato | página | salva ao sair | equipe vê travado |
| 107 | Assistente de gestão (ligar, números, pode alterar, resumo, dias) | liga/desliga + campos | Perfil › Seu assistente | página | nível 0 / salva ao sair | só o dono; recurso |
| 108 | Ver, convidar e remover pessoas | lista + campo | Perfil › Equipe | página | convidar: nível 1; remover: nível 2 | só o dono, com sessão |
| 109 | Acessos recentes | lista | Perfil › Acessos | página | — | só o dono |
| 110 | Baixar agenda / pacientes | 2 botões | Perfil › Baixar meus dados | baixa arquivo | — | só o dono |
| 111 | Dados do contrato | leitura | Perfil › Contrato | página | — | — |
| 112 | Termos, Privacidade, Falar com a RXSync | links | Perfil (fim) | página externa | — | — |
| 113 | Sair | botão | Perfil (fim) | — | nível 0 | — |
| 114 | Abrir e fechar o chat | ícone | barra de cima | ao lado / tela cheia | — | recurso + `assistente_dono_ativa` |
| 115 | Sugestões prontas | chips | chat | no lugar | — | — |
| 116 | Escrever e enviar | campo + botão | chat | no lugar | — | limite de 60 por dia |
| 117 | Confirmar uma mudança pedida | responder no texto ("sim") | chat | no lugar | a do próprio assistente | `dono_pode_editar` |
| 118 | Ligar o assistente (quando desligado) | atalho | chat | leva a 107 | — | só o dono |
| 119 | Buscar | lupa ou ⌘K | barra de cima | tela cheia / janela | — | — |
| 120 | Baixar agenda, baixar pacientes, sair (fim do contrato) | 3 botões | tela "O contrato terminou" | página | — | equipe: só "Sair" |

## Como as funções dependem umas das outras

```
PLANO (recursos do "abrir")
├─ documentos ──► Leitura de fotos e PDFs ──► Agenda › Documentos ──► Hoje "documentos recebidos"
├─ fila ────────► func_fila ──► Agenda › Espera ──► cancelar consulta oferece a vaga
├─ pesquisa ────► pesquisa_ativa ──► quando perguntar, link do Google ──► Resultados › Avaliações
├─ médicos ─────► func_medicos + 1 médico ativo + Reservio desligado
│                 ──► MODO MÉDICOS: grade por médico, médico obrigatório na consulta,
│                     filtro por médico, tipos (duração, retorno, link, valor), "paga no consultório"
├─ pré-consulta ► func_preconsulta ──► Perguntas (gerais ou por tipo ◄── tipos do modo médicos)
├─ relacionamento ► retorno (+ prazo ◄── prazo do tipo) e reativação (+ quando) ──► limite por dia
├─ empilhamento, reconhecer, 1ª vez ou retorno ► a chave de cada um
├─ assistente de gestão ► assistente_dono_ativa ──► números, pode alterar, resumo, CHAT
│                                                     └─ dono_pode_editar ──► o chat muda dados
├─ pacientes ───► aba Pacientes, importar pacientes
└─ limite do plano ► contador de Informações extras

AGENDAMENTO
func_agendamento ──► a assistente marca  ◄── link_agendamento_ativo LIGADO desvia: ela manda o link
func_reservio + Integração conectada ──► consultas de lá só se editam lá; horários podem vir de lá;
                                         MODO MÉDICOS fica pausado
func_feriados  E  Feriados "Não atender" (2 chaves, a mesma ideia) ──► cidade, facultativos, exceções

COBRANÇA DOS PACIENTES
func_pagamento_link ──► link, frase, valor padrão, "no lembrete" (◄── lembretes ligados)
        ├─► nova consulta: caixa "Enviar link"; consulta: "Enviar link agora"; etiqueta "Não paga"
        ├─► Asaas conectado + valor (padrão ou do tipo) ──► link por consulta; "Paga (Asaas)" sozinha
        └─► médico "paga no consultório" ──► não manda link

LEMBRETES: func_lembretes  E  horários de lembrete ≠ "Não enviar"   (2 controles)
RESUMO: func_briefing ──► func_tipo_visita só faz sentido com ele
LIMITES: func_regras_linguagem ──► só aí valem "Assuntos que ela evita" e "Palavras proibidas"

QUEM E EM QUE ESTADO
papel equipe ──► somem Plano, Equipe, Acessos, Baixar dados, Reconectar, conectar Asaas;
                 Contato e Gestão travados
sessão (e não link ?t=) ──► Pausar, Reconectar, Termos, Equipe, Acessos e Baixar dados
situação da conta ──► em teste, falta conectar, teste acabou, suspensa ──► cartão de estado
pausa ──► faixa em todas as telas; o painel só retoma a pausa que ele fez
Testar a assistente ──► o WhatsApp para até "Voltar a atender"
fim do contrato ──► só baixar e sair
```

Como a tela mostra isso sem a pessoa se perder: a chave fica no alto do bloco que ela libera; o bloco que depende de outra coisa diz a dependência numa linha com atalho ("Pausada enquanto o Reservio estiver ligado. Ver Integração →"); "O que ela faz" mostra todas as funções com o estado e o atalho; e os pares duplicados (feriados, lembretes) viram um controle só.

## O que precisa de servidor (fica na seção "Fora do escopo" do plano.md, sem Issue)

- **Junto com o redesenho:** saber, ao abrir o painel, se a assistente está em modo teste. Sem isso, a faixa "não está atendendo no WhatsApp" some ao recarregar a página e a clínica pode ficar sem atendimento sem perceber.
- **Depois:** desmarcar "visto"; registrar se o paciente chegou ou faltou; cartões com "Confirmar" no chat; o workflow 13 dizer o que mudou; juntar as duas chaves de feriados numa coluna; desfazer um cancelamento de consulta.

---

# P12 · Regras de design para todas as telas

Recebida em 25/10/2026, feita no Claude Code com os dois repositórios. **É o sistema de design final do rebranding:** as cores com o contraste medido, a tipografia, os espaços, o que muda no Âncora, as regras de cada onda, os componentes e o que vira teste automático. Os contrastes foram conferidos de novo neste chat (WCAG e APCA) e batem.

## Cores do modo claro (padrão)

Branco predominante; a marca (cor do logo) só no botão principal, no link, no foco e no item selecionado. Os números são WCAG e APCA.

| Nome | Cor | Uso | Contraste |
| --- | --- | --- | --- |
| Fundo | `#FFFFFF` | página, cartões, campos | — |
| Fundo 2 | `#F7F8F8` | áreas agrupadas, menu lateral | — |
| Texto | `#15191C` | todo texto principal | 17,7:1 · Lc 104 no branco |
| Texto 2 | `#4A545A` | texto secundário, ícones, dica de campo | 7,8:1 · Lc 87 no branco; 7,3:1 · Lc 83 no fundo 2 |
| Borda de campo | `#848E93` | campos, caixas de marcar | 3,4:1 |
| Divisória | `#E3E7E8` | só linhas entre itens e borda de cartão (enfeite) | 1,3:1 |
| Marca | `#0A5148` | botão principal, link, foco, item selecionado | 9,2:1 · Lc 91 |
| Marca pressionada | `#083F38` | botão ao tocar | branco: 11,8:1 |
| Marca suave | `#E7F1EF` | fundo do item selecionado | texto: 15,4:1 |
| Deu certo | `#17653F` sobre `#EAF5EE` | etiqueta e aviso de sucesso | 6,3:1 · Lc 77 |
| Atenção | `#7A4A00` sobre `#FDF4E3` | etiqueta e aviso de atenção | 6,9:1 · Lc 80 |
| Erro | `#962318` sobre `#FCEDEB` | erro de campo, aviso de perigo | 7,2:1 · Lc 78 |
| Botão de perigo | `#B42318`, texto branco | excluir, suspender | 6,6:1 · Lc 86 |
| Toggle desligado | `#6B767C` | trilho do toggle | 4,7:1 |
| Desativado | `#8A9499` | texto e borda desativados | 3,1:1 (a WCAG dispensa) |
| Informação | fundo 2 + texto + ícone "i" | avisos neutros (sem cor própria) | — |

## Cores do modo escuro (só se a pessoa escolher)

| Nome | Cor | Contraste na superfície |
| --- | --- | --- |
| Fundo / superfície | `#0E1214` / `#161B1E` | — |
| Texto | `#E8ECED` | 14,6:1 · Lc 94 |
| Texto 2 | `#C9D0D3` | 11,1:1 · Lc 76 |
| Borda de campo | `#9AA4A9` | 6,8:1 |
| Divisória | `#2A3135` | enfeite |
| Marca (link, foco, seleção) | `#A8DDD9` | 11,6:1 · Lc 79 |
| Botão principal | fundo `#A8DDD9`, texto `#0E1214` | 12,6:1 |
| Item selecionado | fundo `#173A36`, texto `#E8ECED` | 10,4:1 |
| Deu certo / Atenção / Erro | `#A3E8BE` em `#12291D` · `#F7D48E` em `#2E2410` · `#FAC2BB` em `#33181A` | todos acima de Lc 75 |
| Botão de perigo | fundo `#FAC2BB`, texto `#0E1214` | 12,1:1 |

Os valores escuros da P2 foram reprovados: passavam na WCAG e falhavam no APCA.

## Tipografia, espaços, cantos, bordas e medidas

| Nível | Tamanho / linha | Peso |
| --- | --- | --- |
| Título da tela | 24 / 32 px | 600 |
| Título de bloco | 18 / 26 | 600 |
| Número de destaque | 28 / 36 | 600 |
| Corpo | 16 / 24 | 400 |
| Botão / rótulo de campo | 16 / 24 e 14 / 20 | 500 |
| Secundário | 14 / 20 | 400 |
| Pequeno (etiqueta, legenda) | 12 / 16, sem maiúsculas | 500 |
| Título do site (Figtree) | 32 / 40 no celular, 44 / 52 no computador | 600 |

- **Fonte:** Inter em tudo, com números de largura fixa ligados na página inteira; Figtree só nos títulos do site. Texto corrido com no máximo cerca de 70 caracteres por linha.
- **Espaços:** 4, 8, 12, 16, 20, 24, 32, 40, 48; o 64 só entre seções do site.
- **Cantos:** 6 px (caixa de marcar, dica), 8 px (botão, campo), 12 px (cartão), 16 px (janela e folha); cápsula só em etiquetas de situação.
- **Bordas:** 1 px em tudo; 2 px no campo com erro. Foco: anel de 3 px na marca, afastado 2 px.
- **Sombras:** só no que flutua, em dois níveis (menus e busca leve; janela e folha média). Cartão sem sombra. No escuro, sem sombra.
- **Medidas:** alvo mínimo de 44 px; botão principal e barra de baixo com 48 px. Ícones Lucide de 16, 20 ou 24 px, traço 1,75, na cor do texto 2.
- **Movimento:** 150 a 250 ms. Uma microinteração caprichada: o "Salvo" com check (até 500 ms), desligada por "Reduzir movimento".

## O que muda no Âncora

1. Fonte de Figtree para Inter, pesos 400, 500 e 600 (saem 700 e 800).
2. Números de largura fixa na página inteira.
3. Rótulo de 11 a 12 px, peso 700 e maiúsculas vira 12 px, peso 500, letra normal.
4. Fundo `#f2f5f7` vira branco; o fundo 2 só para agrupar.
5. Cinzas azulados viram neutros levemente esverdeados (tingidos pela marca).
6. Texto-3 `#5b6676` (Lc 73 hoje, abaixo do mínimo) vira o texto 2 `#4A545A`.
7. Cor principal de verde `#047857` para petróleo `#0A5148`; verde só para "deu certo".
8. Menu lateral escuro vira claro: fundo 2, borda à direita, item selecionado na marca suave com barra de 3 px.
9. Aviso de informação deixa o índigo e fica neutro.
10. Deu certo, atenção e perigo recalibrados, sempre com ícone e palavra.
11. Borda de campo ganha cor própria de 3:1.
12. Cantos de 6/10/14/20 para 6/8/12/16.
13. Cartão perde a sombra.
14. Links do caminho de 32 para 44 px.
15. Aparência passa de "Claro, escuro ou automático" para "Claro ou escuro", claro de padrão.
16. Escuro refeito (hoje falha no APCA).
17. Movimento de 150 a 250 ms e a microinteração do "Salvo".
18. Estado vazio com uma frase, o benefício e uma ação, sem desenho.
19. Espera longa diz o que está acontecendo (o assistente da Central pode levar até 5 minutos).
20. Gráficos só de barra ou linha: série principal na marca, comparação em cinza.
21. Na confirmação, "Confirmar" nunca no lugar do botão que abriu nem pré-selecionado.
22. O documento do Âncora passa a valer para todas as telas, com uma seção por onda; navegação, níveis de confirmação, acessibilidade e CSP não mudam.

Ficam de fora, por serem recurso novo: os estados da IA por conversa, "Assumir conversa", o resumo automático, a fonte serifada e as fotos de clínicas.

## Regras por onda

**Igual em todas:** branco predominante, sem área escura grande; as cores, fontes, cantos e ícones acima; a marca só em botão principal, link e selecionado; estado com cor, ícone e palavra; alvos de 44 px; nada abaixo de 12 px; um botão principal por área; claro como padrão; "Reduzir movimento"; sem rolagem para o lado em 360 px nem com zoom de 200%; sem degradê, vidro, emoji, médico desenhado ou banco de imagem.

| Onda | Regras próprias |
| --- | --- |
| 1. Painel | cabeçalho escuro vira branco com borda embaixo; aba ativa na marca; densidade média; no máximo 4 blocos no topo de cada aba; gráficos (Chart.js, que já está no site) com as cores novas, pizza vira barras; o "Salvo" é a microinteração |
| 2. Site | Figtree só nos títulos, Inter no resto; texto corrido até 70 caracteres por linha; os Termos v1 a v6 não mudam, só o vigente; as cores da janela de chat vêm do servidor do chat e ficam |
| 3. Entrada e saída | pouca densidade, uma decisão por tela; botão principal fixo embaixo no celular; em excluir a conta, o botão de perigo longe do principal e sem "Sim" pré-selecionado |
| 4. Central | seções iguais; menu lateral, trilho e barra de baixo claros; densidade maior (linhas de 56 a 60 px); a espera do assistente explica o que acontece |
| 5. Demonstração | entrada, central da demo, escopo e manual com os componentes da Central; o app do paciente não muda; continuam as proibições de preço, emoji e WhatsApp |
| 6. E-mails | fonte do sistema (Arial ou Helvetica); cores escritas em cada elemento; 600 px de largura; fundo branco e logo em PNG; botão feito com tabela, na cor da marca; corpo de 16 px; sem SVG, sombra ou fundo escuro |

## Componentes e estados

Foco: sempre o anel de 3 px na marca. Desativado: fundo 2, texto `#8A9499` e uma frase dizendo por quê. Carregando: o componente mantém o tamanho.

| Componente | Normal | Erro | Carregando |
| --- | --- | --- | --- |
| Botão principal | marca, texto branco 500, 48 px | — | "Salvando…" com ícone girando |
| Botão secundário | branco, borda de campo | — | igual |
| Botão fantasma / link | texto na marca, sublinhado no link | — | — |
| Botão de perigo | `#B42318`, texto branco | — | "Excluindo…" |
| Campo, seleção, área de texto | borda de campo, rótulo visível, 16 px | borda de erro 2 px, ícone e o que fazer | ícone girando no campo |
| Caixa de marcar / opção | 20 px, alvo de 44 px | texto de erro embaixo | — |
| Toggle | 52 × 32 px; ligado na marca | volta ao estado anterior e avisa | trilho apagado até o servidor responder |
| Abas | ativa com texto 500 e barra de 2 px na marca | — | esqueleto |
| Menu lateral, trilho, barra de baixo | selecionado na marca suave com barra | — | — |
| Cartão | branco, divisória, canto 12 | erro dentro, com "Tentar de novo" | esqueleto |
| Lista e tabela | linha de 60 px, números à direita | etiqueta de erro na linha | 3 linhas de esqueleto |
| Etiqueta de situação | cápsula, ícone e palavra | (a de erro) | "Atualizando" |
| Aviso | ícone, título e o que fazer | variante de erro | — |
| Janela / folha | canto 16, sombra média | erro dentro, sem fechar | botão carregando |
| Mensagem rápida | 6 s, com "Desfazer" | fica até fechar | — |
| Busca | campo grande | "Nada encontrado" e sugestão | esqueleto |
| Indicador | rótulo, valor 28/600, variação com sinal e seta | "—" e o motivo | esqueleto |
| Gráfico | barras ou linhas, descrição em texto | "Não deu para carregar" e "Tentar de novo" | moldura vazia |
| Estado vazio | uma frase e uma ação | — | — |

## O que vira teste automático

**No `verificar_site.mjs` (lendo o código):** toda cor das páginas migradas está na lista acima; `#B4741A` e `#5E676E` não aparecem; `#E3E7E8` nunca em campo; nada abaixo de 12 px; nenhum peso acima de 600; Figtree fora do site é erro; números de largura fixa ligados; sombra só em menu, janela e folha; o escuro só pela escolha da pessoa; toda página com "Reduzir movimento"; nenhuma animação acima de 300 ms, menos o "Salvo"; a tabela de pares de cores recalculada nas duas medidas, no claro e no escuro; nos e-mails (no `rxsync-sistema`), sem fonte de fora, sem SVG, 600 px e cores da lista.

**Nos testes de tela:** todo clicável com 44 px ou mais; todo texto com 12 px ou mais e contraste medido contra o fundo real; sem rolagem para o lado em 360 px nem com zoom de 200%; anel de foco ao navegar com Tab; com o celular em modo escuro, a página continua branca; com "Reduzir movimento", nada anima.

**Precisa de olho humano:** a hierarquia da tela e os e-mails no Gmail e no Mail do iPhone (uma olhada num envio de teste).

## Como medir no piloto

Comparar com os números de hoje (aba Pente fino), nas mesmas telas:

1. Falhas automáticas (contraste, alvos, textos pequenos, cores fora da lista): meta zero.
2. Tarefas reais com tempo e toques (mudar o horário de atendimento, achar um paciente, pausar a assistente): igual ou menor em todas.
3. Erros e voltas nessas tarefas: menos.
4. Primeira impressão: tela por 5 segundos, nota de 1 a 5 para "parece confiável" e "parece organizado": subir.
5. Funil da Central (Análise › Crescimento): quantos param no contratar e no onboarding, 30 dias antes e depois.

Ficou melhor se a 1 zerou, a 2 e a 3 não pioraram e a 4 subiu.

---

# P13 · Organização e disposição de cada tela

Recebida em 25/10/2026. **Os 7 moldes estão certos; falta um oitavo, a "Folha"**, para tarefas curtas por cima da tela. A aba "Telas" colada junto não chegou à pesquisa, então a parte (D) (mudanças tela por tela) foi feita neste chat, aplicando os critérios dela à tabela da aba "Telas". Cada afirmação vem marcada como estudo, guia oficial ou opinião.

## O que muda na aba "Telas"

1. **Molde novo: Folha** (criar paciente, editar um campo, nova consulta, confirmar). Cancelar e título, campos, botão de confirmar. No computador vira janela no centro ou painel lateral; se a edição precisa rolar, vira painel lateral ou página ([Apple, folhas](https://developer.apple.com/design/human-interface-guidelines/sheets.md); [IBM, edição](https://carbondesignsystem.com/community/patterns/edit-pattern)). Sem esse molde, cada tela inventa a sua janelinha. O "Item" (C) fica só para ver um registro.
2. **Lista e Item lado a lado** no iPad deitado e no computador (lista com largura fixa, detalhe no resto), como o Material 3 manda ([layouts canônicos](https://www.sap.com/design-system/fiori-design-android/v26-4/foundations/adaptive-layout/canonical-layouts)). Já estava no plano.
3. **Índice de ajustes vira barra lateral no computador**, com a página ao lado; no celular continuam separados, como nos Ajustes do iPhone (opinião, padrão comum).
4. **Agenda é uma variante da Lista:** mesma ordem de cabeçalho e filtros, mas o corpo é a grade; no celular, abre na lista do dia (opinião).
5. **Item no computador em duas colunas:** o que define o item à esquerda (dois terços), situação e dados de apoio à direita; no celular, empilha ([Polaris](https://polaris-react.shopify.com/patterns/resource-details-layout)).
6. **Página de ajuste no computador "com anotação":** título e explicação de cada seção à esquerda, controles à direita ([Polaris](https://polaris.shopify.com/components/layout)).
7. **Passos termina com "Confira suas respostas" e uma tela de concluído**, uma pergunta por página, coluna estreita mesmo no computador ([GOV.UK](https://design-system.service.gov.uk/patterns/question-pages)). O governo da Escócia mediu menos de 1% de erros com esse padrão ([estudo](https://designsystem.gov.scot/patterns/question-page)).
8. **Início e Relatório continuam separados:** um é painel operacional (ação rápida), o outro analítico (decidir com calma) ([NN/g](https://www.nngroup.com/articles/dashboards-preattentive/)).

## Regras que valem para todas as telas

1. **Uma ação principal por tela** ([IBM](https://carbondesignsystem.com/components/button/guidelines/)).
2. **Agrupar primeiro por espaço; caixa só quando o espaço não basta.** Proximidade é um dos agrupamentos mais fortes (estudo, [NN/g](https://www.nngroup.com/articles/gestalt-proximity/)).
3. **Caixa vence a proximidade, então sem caixa dentro de caixa** (estudo: Palmer 1992, [NN/g](https://www.nngroup.com/articles/common-region/)).
4. **No máximo 3 níveis de profundidade** (estudo, [NN/g](https://www.nngroup.com/articles/flat-vs-deep-hierarchy/?so=1)).
5. **O ⋯ só para o que é raro**, perto do que ele afeta, sempre com o mesmo ícone (estudo, [NN/g](https://www.nngroup.com/articles/contextual-menus-guidelines/)).
6. **Um jeito de salvar por seção:** o toggle salva na hora ([Primer](https://primer.style/product/components/toggle-switch/guidelines)); nunca misturar dois jeitos na mesma seção.
7. **Perigo no fim, separado;** confirmar só o grave e sem volta, com o título dizendo o que acontece e o foco no Cancelar; no resto, "Desfazer" ([Primer](https://primer.style/product/components/confirmation-dialog/guidelines)).
8. **Formulário em uma coluna;** só junta na mesma linha o que é parte de uma coisa só, como DDD e telefone (estudo, [Baymard](https://baymard.com/blog/avoid-multi-column-forms)).
9. **Densidade igual dentro da mesma tela** ([Shopify](https://shopify.dev/docs/apps/design/layout)).
10. **Sempre um Voltar visível**, sem depender do botão do navegador.

Gestalt: proximidade e semelhança têm estudo (Wertheimer); região comum também (Palmer 1992). "8 px de espaço", "título 4 tamanhos maior" e "cartão para tudo" são opinião.

## Onde a P13 discorda do plano, e o que fica

| A P13 diz | O plano dizia | O que fica | Por quê |
| --- | --- | --- | --- |
| Formulário com botão Salvar e barra "Salvar · Descartar" | campo salva sozinho ao sair (como hoje) | **salvar sozinho ao sair continua** nas páginas de ajuste; só a grade de horários e as folhas têm botão | o painel já funciona assim nos 74 campos e a decisão é rebranding, não trocar o que funciona; a regra da P13 que importa (nunca dois jeitos na mesma seção) é cumprida |
| Início com até 3 ou 4 atalhos | sem atalhos que repetem o menu | **sem atalhos que repetem o menu**; atalho só se levar a algo que o menu não tem | os 4 atalhos de hoje repetem o menu (aba Telas) |
| Ação principal da Lista no topo | fixa embaixo no celular, no topo no iPad e no computador | **fica como no plano** | a P1 aceita o botão principal embaixo no celular; no topo nas telas grandes, como a P13 |
| Demonstração com os moldes do painel e faixa "Quero testar" | demonstração entra no rebranding, menos o app do paciente | **a parte da demonstração que é da RXSync** (entrada, central da demo, escopo, manual) usa os moldes; o app do paciente não muda | a pesquisa supôs que a demo mostra o painel; ela mostra um app sob medida |

## Os moldes nas outras partes

- **Site:** não usa os moldes; segue a ordem de página de venda (promessa, prova, como funciona, preço, perguntas, contato), com as regras gerais. Igual à P7.
- **Contratação e onboarding:** molde Passos puro, uma pergunta por página, "Confira suas respostas" no fim, progresso visível; primeiro as perguntas que eliminam quem não se encaixa ([NHS](https://service-manual.nhs.uk/content/how-to-write-good-questions-for-forms/get-the-questions-into-order)).
- **Central:** os mesmos moldes, com o computador como aparelho principal; o Início dela é quase um Relatório; a Lista vira tabela de largura total; no celular, só consulta.
- **Demonstração:** a parte da RXSync usa os moldes da Central.

## Os 5 erros mais comuns em painéis de SaaS

1. Vários botões "principais" na mesma tela.
2. Ajustes sem grupo, ou a tela de ajustes virando depósito.
3. Esconder o que é usado todo dia (no ⋯, em seções que abrem e fecham, em menus fundos) ([GitLab](https://gitlab.com/gitlab-org/gitlab-ce/issues/49417)).
4. Salvar inconsistente.
5. Confirmação para tudo, ou para nada.

## Limite da pesquisa

O Mobbin exige login e não abriu: as comparações com os Ajustes do iPhone, Nubank, Linear, Stripe, Jane App e Google Agenda vêm do padrão conhecido desses apps, não de telas conferidas.

---

# P1 · Design: fundamentos científicos

Versão única, juntando as duas rodadas da P1 (25/10/2026). As duas concordam em tudo o que importa; a segunda acrescentou o texto secundário, o tempo de resposta, o padrão de leitura e as regras de confirmação. **O que mais pesa, e tem mais evidência, é o básico bem feito:** texto grande e escuro sobre fundo claro, contraste conferido, alvos de toque grandes, poucas decisões por tela, números em barras e linhas e um visual sóbrio, porque a credibilidade é julgada pela aparência em frações de segundo. A fonte importa muito menos que tamanho, contraste e espaço.

Tipo de cada regra: **estudo** (com pessoas, ou revisão), **norma** (WCAG 2.2), **guia** (Apple, Google, Nielsen Norman, Baymard) ou **opinião** (prática de designer, sem estudo achado).

## O que muda para a RXSync

O Âncora (sistema de design da Central) já cumpre quase tudo: texto de 16 px, contraste medido (texto principal 17:1), estado com cor, ponto e palavra, alvos de 44 px, espaços em múltiplos de 4, "Reduzir movimento" e níveis de confirmação com "Desfazer". Ajustes:

1. **Contraste em duas medidas:** WCAG 4,5:1 **e** APCA Lc 75 no corpo (ideal Lc 90). O texto fraco (`--texto-3`, hoje 5,8:1) precisa passar no APCA também; provavelmente escurece.
2. **Alvos de 44 a 48 px**, maiores nas bordas e cantos; os links do caminho (hoje 32 px) sobem para 44 px no celular.
3. **Texto secundário de 13 a 14 px, nunca abaixo de 12.** Os rótulos de 11 px do Âncora sobem para 12.
4. **Números tabulares** em horários, valores e indicadores; a Inter tem. Testar na Figtree e, no painel, usar a Inter (decisão junto da P2).
5. **Modo claro como padrão**, seguindo o aparelho; escuro como opção.
6. **Gráficos só de barra e linha**, limpos, sem pizza nem enfeite.
7. **Resposta ao toque em até 0,1 s**; animações de 200 a 300 ms no celular.
8. **Confirmação só para o que tem consequência séria**, sem "Sim" pré-selecionado e com o botão de confirmar em outro lugar que o botão que abriu; para o resto, "Desfazer" (igual ao manual de montagem).
9. **A "zona do polegar" é em parte mito:** o botão principal fixo embaixo continua, mas o resto não precisa ser empurrado para baixo.
10. **O mais importante no topo, em até 4 blocos.**

## As regras com número

| Assunto | Regra | Tipo | Fonte |
| --- | --- | --- | --- |
| Texto do corpo | Celular: mínimo 16 px (73% de 518 sistemas de design usam 16 px; Apple: 17 pt) | guia | [Apple HIG (espelho)](https://apple-docs.everest.mt/docs/design/human-interface-guidelines/typography/) |
| Texto secundário | 13 a 14 px, nunca abaixo de 12 | opinião | — |
| Níveis de tamanho | Bem diferentes entre si (16 contra 15 px ninguém percebe) | opinião | — |
| Texto pequeno | Quanto menor a letra, maior a vantagem do modo claro | estudo (Piepenbrock 2014) | [NN/g, modo escuro](https://www.nngroup.com/articles/dark-mode/) |
| Altura de linha | 1,5 no corpo; a tela não pode quebrar com linha 1,5×, parágrafo 2×, letra 0,12×, palavra 0,16× | norma + opinião | [WCAG 1.4.12](https://www.w3.org/TR/WCAG22/#text-spacing) |
| Largura da linha | 50 a 75 caracteres (máx. 80); uma revisão de 2005 achou 50 a 70 os mais fáceis; faixa razoável, não lei; pesa pouco no celular em pé | estudo + guia | [Baymard](https://baymard.com/blog/line-length-readability) |
| Números | Tabulares em tabelas, horários e valores, alinhados à direita; a Inter tem (e zero cortado) | convenção | [Inter](https://rsms.me/inter/) |
| Peso | Corpo 400 a 500; nada de 100 a 300; no APCA, ir de 400 para 700 vale cerca de 15 pontos de contraste | guia (APCA) | [APCA](https://git.apcacontrast.com/documentation/APCA_in_a_Nutshell.html) |
| Fonte | Não existe fonte melhor para todos (16 fontes; variação individual de até 35%). Inter: letra minúscula alta e aberta, pensada para tela; Figtree: geométrica, boa em títulos e rótulos curtos. Sem estudo comparando as duas | estudo (Wallace 2022) | [ACM](https://dl.acm.org/doi/10.1145/3502222), [NN/g](https://www.nngroup.com/articles/best-font-for-online-reading/) |
| Contraste do texto | Mínimo 4,5:1 (texto grande 3:1); meta 7:1 | norma | [WCAG 1.4.3](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) |
| Contraste de controles | Bordas, ícones e linhas de gráfico ≥ 3:1 | norma | [WCAG 1.4.11](https://w3.org/WAI/WCAG22/Understanding/non-text-contrast) |
| APCA | Lc 90 ideal no corpo; Lc 75 mínimo (18 px a 400 ou 16 px a 500); Lc 60 textos médios; Lc 45 títulos grandes e elementos sem texto. Pares que passam na WCAG (até 5,7:1) podem falhar no APCA. Ainda em teste (a WCAG 3 não definiu; previsão 2030+): usar os dois | guia | [W3C, APCA](https://www.w3.org/WAI/GL/task-forces/silver/wiki/Visual_Contrast_of_Text_Subgroup/APCA_model), [Roselli 2026](http://adrianroselli.com/2026/04/wcag3-contrast-as-of-april-2026.html) |
| Cor e estado | Nunca só cor: cor + ícone + palavra | norma | [WCAG 1.4.1](https://www.w3.org/TR/WCAG22/#use-of-color) |
| Daltonismo | 8% dos homens e 0,5% das mulheres, 99% vermelho-verde; nunca vermelho × verde sozinhos | estudo | [PMC](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12385717/), [Eye](https://www.nature.com/articles/eye2009251) |
| Quantas cores | Sem estudo; "60-30-10" é gosto | — | — |
| Claro × escuro | Claro venceu para visão normal, jovens e idosos, sem diferença de cansaço; o escuro pode ajudar quem tem catarata; as pessoas gostam do escuro, mas se comportam igual sem ele. Seguir o aparelho, claro como padrão | estudo (revisão NN/g) | [NN/g](https://www.nngroup.com/articles/dark-mode/) |
| Espaços | 4, 8, 12, 16, 24, 32, 48 px; 8 px entre alvos. Sem estudo: vale pela consistência | convenção | [Google](https://support.google.com/accessibility/android/answer/7101858) |
| Densidade | Uso diário aguenta mais densidade; uso raro pede menos. Quem prefere densidade alta sofre as mesmas dificuldades, só reclama menos | estudo (NN/g) + opinião | [Material 3](https://m3.material.io/foundations/layout/grids-spacing/density) |
| Padrão de leitura | O "F" aparece em vários estudos, mas uma análise de 99 sites não o achou. Regra segura: o mais importante no topo, começando pela esquerda | estudo | [NN/g](https://nngroup.com/articles/f-shaped-pattern-reading-web-content/) |
| Memória | Cerca de 4 blocos em adultos jovens, menos em idosos | estudo (Cowan 2001) | [PDF](https://memory.psych.missouri.edu/assets/doc/articles/2001/cowan-bbs-2001.pdf) |
| Reconhecer × lembrar | Mostrar opções em vez de pedir para digitar de memória | estudo | [NN/g](https://www.nngroup.com/articles/recognition-and-recall/) |
| Lei de Hick | O tempo de decisão cresce com o número de opções, mas quase não cresce com opções conhecidas | estudo (Hick 1952; Proctor 2018) | — |
| Lei de Fitts | Alvo menor e mais longe leva mais tempo | estudo (Fitts 1954) | — |
| Tempo de resposta | 0,1 s parece instantâneo; 10 s é o limite da atenção | estudo | [NN/g](https://nngroup.com/articles/website-response-times/) |
| Divulgação progressiva | Opções secundárias numa segunda tela; boa prática, poucos estudos | guia | — |
| Opções por tela | Nenhum número comprovado; prática: 1 ação primária | opinião | — |
| Alvo de toque | WCAG AA: 24 px (piso); AAA: 44 px; Apple 44 pt; Google 48 dp; NN/g 1 cm × 1 cm. Usar 44 a 48 | norma + estudo | [NN/g](https://www.nngroup.com/articles/touch-target-size/), [WCAG 2.5.8](https://kb.daisy.org/publishing/docs/wcag/target-size-minimum.html) |
| Polegar | Sem diferença de erro a partir de 9,2 a 9,6 mm (cerca de 48 px) | estudo (Parhi 2006, 20 pessoas) | [Microsoft Research](https://www.microsoft.com/en-us/research/publication/target-size-study-for-one-handed-thumb-use-on-small-touchscreen-devices/) |
| Precisão | 7 mm no centro, 9 mm nas bordas, 12 mm nos cantos | estudo de campo (Hoober) | [UXmatters](https://www.uxmatters.com/mt/archives/2017/07/design-for-fingers-touch-and-people-part-3.php) |
| Como seguram | 49% com uma mão, 75% das interações com o polegar; trocam de pegada o tempo todo; o próprio Hoober diz que a "zona do polegar" virou regra rígida demais | estudo (Hoober 2013) | [UXmatters](https://www.uxmatters.com/mt/archives/2013/02/how-do-users-really-hold-mobile-devices.php) |
| Confirmação | Só para consequência séria; sem "Sim" pré-selecionado; botão de confirmar fora do lugar do que abriu; "Desfazer" é preferido (sem estudo comparando) | guia | [NN/g](https://www.nngroup.com/articles/confirmation-dialog/) |
| Gráficos | Posição > comprimento > ângulo > área > cor; barras e linhas, nunca pizza | estudo (Cleveland e McGill 1984; Heer 2010) | [PDF](http://snoid.sv.vt.edu/~npolys/projects/safas/science.pdf) |
| Indicador | Número grande + comparação (ontem, meta) + minigráfico de linha | opinião (Few, Tufte) | — |
| Enfeite em gráfico | Gráfico enfeitado foi entendido igual e lembrado melhor, mas para painel de uso diário, limpo | estudo (Bateman) | [PDF](https://vis.csail.mit.edu/classes/6.859/readings/pdfs/Bateman-UsefulJunk.pdf) |
| Animação | 100 a 500 ms (quanto mais longe o objeto anda, mais lenta); celular 200 a 300 ms; é mais arte que ciência | guia | [NN/g](https://www.nngroup.com/articles/animation-duration/), [Material 3](https://m3.material.io/styles/motion/easing-and-duration/tokens-specs) |
| Reduzir movimento | Respeitar a preferência do aparelho; animação pode causar tontura e náusea | norma | [WCAG 2.3.3](https://w3c.github.io/wcag/understanding/animation-from-interactions.html) |
| Estética | Beleza aumenta a facilidade percebida e esconde problemas pequenos em teste, mas não salva uma interface ruim | estudo (Kurosu 1995; Tractinsky 1997; Tuch 2012) | [Laws of UX](https://lawsofux.com/aesthetic-usability-effect/index.md) |
| Primeira impressão | Apelo visual julgado em 50 ms, e isso contamina o julgamento seguinte | estudo (Lindgaard 2006) | [Semantic Scholar](https://www.semanticscholar.org/paper/Attention-web-designers:-You-have-50-milliseconds-a-Lindgaard-Fernandes/f9715b117c57d4e7064afe1c1cb95d5bf4cc1831) |
| Credibilidade | Aparência foi o fator mais citado (46,1%; 54,6% em finanças; em saúde, 41,8% dos leigos contra 7,6% dos especialistas). Em saúde, evitar visual chamativo; pesam pessoas reais, endereço, credenciais e contato fácil | estudo (Fogg, Stanford 2002, 2.684 pessoas) | [Consumer Reports](https://advocacy.consumerreports.org/research/how-do-people-evaluate-a-web-sites-credibility) |

## Mitos que não guiam decisões

1. "7 ± 2": o número real é perto de 4, e menu visível é reconhecimento.
2. "Menos opções sempre": Hick quase não vale para opções conhecidas.
3. "Regra dos 3 cliques": sem aumento de abandono depois do 3º ([estudo](https://www.researchgate.net/publication/265283936_Testing_the_Three-Click_Rule)).
4. "Todo mundo lê em F".
5. "Passou 4,5:1, está legível": pode falhar no APCA.
6. "Existe uma fonte mais legível para todos".
7. "Modo escuro é melhor para os olhos".
8. "Zona do polegar é mapa fixo".
9. "24 px basta porque a WCAG aceita".
10. "200 ms em tudo".
11. "50 a 75 caracteres é ciência exata".
12. "Bonito compensa uso ruim".
13. "Divulgação progressiva é comprovada".
14. "Base 8 é comprovada" e "pizza mostra bem proporções".

## As 10 regras para o painel no celular

1. Corpo 16 px, secundário 13 a 14, nada abaixo de 12, linha 1,5, peso 400 a 500.
2. Contraste: corpo com 4,5:1 **e** Lc 75 (ideal Lc 90); bordas e ícones 3:1.
3. Estado (confirmado, faltou, erro) sempre com cor, ícone e palavra.
4. Alvos de 44 a 48 px; nunca menos de 24.
5. Ação principal embaixo; excluir e cancelar longe dela, com "Desfazer" e, se for sem volta, confirmação sem "Sim" padrão.
6. Topo da tela = o que importa hoje (próximas consultas, pendências), em até 4 blocos.
7. Números tabulares, alinhados à direita, com comparação ao lado.
8. Barras e linhas; nada de pizza.
9. Resposta ao toque em até 0,1 s; animação de 200 a 300 ms, desligada quando o aparelho pedir.
10. Modo claro como padrão, seguindo o aparelho; visual sóbrio. Testar com médicos e secretárias de verdade antes de polir.

## Limites da pesquisa

- A página oficial da Apple não abriu; os dados vieram de um espelho fiel.
- Base 4/8, número de cores, opções por tela e formato de indicador não têm estudo.
- Hoober não é revisado por pares; Parhi é de 2006, com 20 pessoas.
- Não há estudo específico de painel de clínica no Brasil.

---

# P2 · Design: linguagem visual de 2026

Versão 2, de 25/10/2026, que **substitui a primeira** (a primeira tinha fontes de segunda mão e sugeria copiar o índigo da Stripe; foi descartada). **O que faz um produto parecer premium em 2026 é contenção:** uma cor só, uma família de fonte, números alinhados, bordas finas no lugar de sombra e nenhum efeito chamativo. A confiança vem da qualidade do acabamento, não de truques de cor.

Aviso da própria pesquisa: as cores e fontes exatas de Mercury, Stripe, Nubank, Wise e Ramp vêm de extrações feitas por terceiros, não de documentação oficial; Doctolib e Oscar não publicam seus sistemas; sobre os sistemas brasileiros de clínica não há análise séria.

## O que muda para a RXSync

**A cor da marca já é a que a pesquisa recomenda.** A P2 sugere um "petróleo profundo" (cerca de `#0F5C63`), entre o azul da confiança e o verde da saúde, e pede para evitar o verde do WhatsApp. **O logo da RXSync já é desse tom** (cerca de `#0A5148`, conferido no arquivo do logo). O que destoa é a interface: o Âncora usa um verde-esmeralda (`#047857`) no botão principal e o site usa verde-claro (`#6EE7B7`), mais perto do verde do WhatsApp. **Recomendação:** a cor da interface passa a ser a do logo (petróleo), e o verde fica só para "deu certo".

| A P2 recomenda | O Âncora hoje | Muda? |
| --- | --- | --- |
| Uma cor de marca só, no botão principal, no link e no item selecionado | verde-esmeralda `#047857` | sim: a cor do logo (petróleo) |
| Verde só para "deu certo", âmbar para atenção, vermelho para erro, sempre com ícone ou texto | já é assim (ok, atenção, perigo, info) | só separar o verde de sucesso da cor da marca |
| Inter na interface, pesos 400, 500 e 600, números alinhados em todo lugar | Figtree; títulos e números em 800 | sim: Inter no painel e na Central; nada de 800 |
| Serifada só nos títulos grandes do site (opcional) | Figtree no site | decisão do Jean |
| Cinzas levemente tingidos com a cor da marca | cinzas azulados | ajuste fino na P12 |
| Borda fina de 1 px no lugar de sombra; sombra só em menus e janelas | sombra 1 nos cartões | sim: cartão com borda, sem sombra |
| Cantos de 8 px em botões e campos, 12 px em cartões, cápsula só nas etiquetas | 10 e 14 px | ajuste fino na P12 |
| Espaços de 4 em 4 | já é assim | não |
| Uma família de ícones de traço fino (Lucide ou Phosphor) | Lucide e 24 ícones próprios | não |
| Navegação igual em todo lugar, barra lateral mais apagada que o conteúdo | barra lateral escura (`--nav`) | sim: barra lateral clara e discreta |
| Claro padrão, escuro opcional | claro, escuro ou automático | padrão: automático seguindo o aparelho |
| Uma microinteração caprichada: a consulta confirmada | — | sim, só essa |
| A IA visível: estado de cada conversa ("IA atendendo", "Aguardando você", "Equipe atendendo"), botão "Assumir conversa", resumo ao assumir e histórico com desfazer | o painel não mostra conversas | precisa de servidor (igual à P4) |

**Concorda com a P1:** claro como padrão, Inter sem ganho comprovado sobre outras fontes, números tabulares, cor nunca sozinha, sem enfeite.

## O que copiar de cada referência

| Referência | O que copiar |
| --- | --- |
| Mercury | Uma cor de destaque usada com parcimônia só nos botões principais; confiança pela qualidade, não pela psicologia das cores ([análise](https://blakecrosley.com/pt-BR/guides/design/mercury)) |
| Stripe | Números de largura fixa; peso leve nos títulos em vez de negrito pesado |
| Nubank | A disciplina (uma cor só, pesos 400 e 500, sem sombra), não o roxo ([Refero](https://styles.refero.design/style/f1a2100a-7cda-4787-b8af-5c5edcfcdff0)) |
| Wise | Uma cor só, sem degradê, elevação por contraste de superfície ([análise](https://getdesign.md/design-md/wise/preview)) |
| Ramp | Modo claro, Inter, grade de 4 px: a referência mais próxima do que a RXSync precisa |
| Revolut | Muitos produtos numa interface simples para uso diário: o mesmo problema da RXSync (656 telas no [Mobbin](https://mobbin.com)) |
| C6 | Preto, branco e nuances; ilustração geométrica limpa ([C6](https://c6bank.com.br/carbon-brand-space/cores)) |
| Linear | A melhor referência para o painel: o redesenho de março de 2026 trouxe cabeçalhos e navegação iguais em todas as áreas, barra lateral mais apagada, menos ícones e divisórias mais suaves, mantendo a densidade ([Linear](https://linear.app/changelog/2026-03-12-ui-refresh), [parte II](https://linear.app/blog/how-we-redesigned-the-linear-ui)) |
| Vercel Geist | Poucos materiais fixos: cantos, preenchimentos, traços e sombras pré-definidos ([Geist](https://vercel.com/geist)) |
| Raycast | Uma barra de ações fixa no rodapé; rápido, simples e agradável ([Raycast](https://www.raycast.com/blog/a-fresh-look-and-feel)) |
| Things | Uma microinteração caprichada (o check de meio segundo) |
| Zocdoc | Fugiu dos azuis e verdes frios da saúde; a marca antiga com médicos de desenho mostra o que não fazer ([Cannes](https://www.lovethework.com/work-awards/campaigns/zocdoc-39464)) |
| Doctolib | O sistema de design como forma de manter a identidade quando o código é feito com IA: o caso da RXSync |
| Oscar | Nível AA de acessibilidade obrigatório |
| Sistemas brasileiros | O padrão do setor é "tudo numa tela" (Feegow, Amplimed): a chance da RXSync é ser o oposto |
| Produtos com IA | Mostrar o plano, pedir aprovação na etapa arriscada, histórico com desfazer separado do chat, cada tarefa com dono e status; o Fin da Intercom resume a conversa ao passar ([Intercom](https://community.intercom.com/fin-tips-from-the-intercom-team-85/save-time-and-avoid-repetition-with-ai-summaries-10554), [padrões](https://pub.towardsai.net/designing-for-ai-agents-ux-patterns-713a0c926933)) |
| Radix | Escalas de 12 tons, cada tom com uma função (fundo, hover, borda, sólido, texto); cinza levemente tingido com a cor da marca ([Radix](https://www.radix-ui.com/colors/docs/palette-composition/understanding-the-scale)) |
| Atlassian | Cores nomeadas por função e estado; nunca cor decorativa onde a cor tem significado ([Atlassian](https://atlassian.design/foundations/color)) |
| Polaris | Estado vazio explica o benefício e nunca culpa a pessoa ([Polaris](https://polaris.shopify.com/components/empty-state)) |
| Apple | O vidro líquido teve críticas de legibilidade e a Apple reduziu a transparência no WWDC 2026 ([Wikipedia](https://en.wikipedia.org/wiki/Liquid_Glass)) |
| Material 3 Expressive | 46 estudos e 18 mil pessoas, mas a preferência pelo estilo expressivo é maior entre 18 e 24 anos, não o público médico ([Google](https://design.google/library/expressive-material-design-google-research)) |

## Os 10 traços de uma interface premium

1. **Uma cor de marca só, usada com avareza:** botão principal, link e item selecionado.
2. **Uma família de fonte, poucos pesos:** regular e médio, sem negrito pesado.
3. **Números com largura fixa** em tabelas, valores e horários.
4. **Cinzas que fazem o trabalho:** texto cinza-escuro sobre branco, bordas finas, cor só no que importa.
5. **Borda fina no lugar de sombra;** sombra só no que flutua.
6. **Navegação calma e igual em todo lugar,** barra lateral mais apagada que o conteúdo.
7. **Cor com significado fixo,** sempre com ícone ou texto.
8. **A IA visível e auditável:** histórico, resumo na passagem e botão para assumir (padrão novo, que veio para ficar).
9. **Estados vazios que ensinam:** uma frase, um benefício e uma ação, sem desenho fofo.
10. **Uma microinteração caprichada, não vinte.**

Todos são padrões que duram, segundo a pesquisa.

## O que evitar

- Vidro e transparência por cima de conteúdo (a própria Apple recuou).
- Degradê roxo e azul "cara de IA" e brilho em volta de botões de IA.
- Grade em blocos ("bento") em tudo.
- Imagens geradas por IA, rolagem sequestrada e fotos de banco de médico sorrindo.
- Formas 3D infladas, sombra macia e degradê saturado.
- Médico de desenho, estetoscópio, cruz e coração.
- Azul hospital vivo ou verde-WhatsApp como cor de marca.
- Muitas cores de destaque, emoji, negrito em tudo, sombra pesada e cantos muito redondos.
- "Carregando" sem explicação: quando a IA está trabalhando, dizer o que ela está fazendo.

## Direção visual da RXSync (proposta)

- **Personalidade: recepção de consultório de alto padrão.** Calma, precisa e discreta; fala pouco e sabe onde está tudo. Médico confia em quem parece organizado, não em quem parece animado.
- **Tipografia:** Inter na interface, pesos 400, 500 e 600, números alinhados em todo lugar. No site, opcionalmente uma serifada só nos títulos grandes.
- **Paleta:** marca petróleo (proposta `#0F5C63`, hover `#0B4A50`, fundo suave `#E8F1F1`; a P12 confere contra o logo `#0A5148`); texto `#15191C`, secundário `#5E676E`, borda `#E3E7E8`, fundo do app `#F7F8F8`, cartões brancos. Estados: sucesso verde-floresta `#1E7A4C`, atenção âmbar `#B4741A`, erro `#C23B2E`, informação na cor da marca. Escuro: fundo `#0E1214`, cartão `#161B1E`, marca `#5FB0AE`. Todos os pares ainda precisam passar no contraste da P1 (WCAG e APCA).
- **Formas:** cantos de 8 px em botões e campos, 12 px em cartões, cápsula só em etiquetas; borda de 1 px; sombra só em menus e janelas; espaços de 4 em 4.
- **Ícones:** uma família só, de traço fino. Nada de ilustração no painel. No site, imagens reais do produto (com pacientes fictícios, P9).
- **Números:** formato brasileiro (R$ 1.250,00; "ter, 28 out · 14h30"); números grandes no topo em peso 500 ou 600; variação com sinal, seta e cor.
- **A IA na tela:** a assistente tem nome e um ícone discreto, sem cor própria.
- **Tom:** "você", frases curtas, verbo na frente ("Rúbia confirmou a consulta de Ana às 14h30 · Ver conversa"); sem exclamação nem emoji; estado vazio em uma linha e um botão.

## Resumo da pesquisa

1. Uma cor de marca (petróleo), só em ação e seleção.
2. Uma fonte (Inter), poucos pesos, números alinhados.
3. Cinzas e branco, borda fina, sem sombra.
4. Navegação igual em todas as telas, barra lateral discreta.
5. IA visível: estado, "Assumir", resumo e histórico com desfazer.
6. Cores de estado fixas, sempre com ícone ou texto.
7. Estados vazios com uma frase útil e uma ação.
8. Nada de vidro, degradê "de IA", 3D, banco de imagem ou médico desenhado.
9. Uma microinteração caprichada: a consulta confirmada.
10. Claro como padrão, escuro opcional.

---

# P3 · Agenda médica no celular

Recebida em 25/10/2026. **Os melhores mostram o estado da consulta na própria linha** (agendado, confirmado, chegou, atendido, faltou, cancelado), abrem o celular no dia de hoje com um médico por vez, e no iPad usam a tela dividida. Fontes oficiais abertas: Jane, Cliniko, iClinic, Feegow, Cal.com e Google Agenda; de Doctoralia e Clinicorp só há páginas de marketing e avaliações.

## O que muda para a RXSync

| Recomendação | Situação na RXSync (conferida no código) |
| --- | --- |
| Estado na linha com ícone e cor | Hoje existem "visto", "paga" e a confirmação do paciente pelo lembrete. **"Chegou" e "faltou" não existem**: precisam de servidor (já está na Issue do servidor) |
| A resposta do paciente ao lembrete muda o estado sozinha | Já acontece (o lembrete pede confirmação). É o diferencial: mostrar na linha |
| Celular abre em hoje, em lista, um médico por vez | Igual ao plano (Dia no celular, filtro por médico) |
| iPad com a tela dividida, sem janelinhas | Igual ao plano (lista e consulta lado a lado no iPad deitado) |
| Computador com semana e vários médicos em colunas | Novo: a visão "múltipla" (médicos lado a lado) entra na fase 3 |
| "Próximo horário livre" ao criar consulta | Novo; só tela, se a grade já vier com o `agenda_listar` |
| Bloqueio e encaixe com botões próprios; encaixe marcado na linha | Igual ao plano (bloqueio próprio; o "permitir encaixe" já existe) |
| Remarcar guarda a original; cancelar pede o motivo | Precisa de servidor: entra na Issue do servidor como P4 |
| Cancelamento liga com a lista de espera | Já acontece |
| Avisar choque de horário na lista | Novo; só tela |
| Não exagerar em estados e cores | Igual à regra 13 do manual (no máximo 3 etiquetas por linha) |

## Como cada um faz

- **Visão e filtro por médico:** Jane escolhe o profissional numa lista lateral e alterna Dia, Semana e "Equipe hoje" ([Jane](https://community.jane.app/jane-for-administrators/post/admins-1-schedule-o3YQ3Hq8vKkKCwb)). iClinic escolhe o profissional numa coluna à esquerda e a cor indica o tipo de procedimento ([iClinic](https://intercom.help/iclinic-bc30384852a6/pt-BR/articles/5181487-criacao-de-um-agendamento)). Feegow tem diária, semanal e "múltipla", com profissionais lado a lado ([Feegow](https://ajuda-franquia.feegow.com/support/solutions/articles/67000740287-agenda-di%C3%A1ria-semanal-m%C3%BAltipla-e-de-equipamento)). No Google, a visão escolhida vira a padrão ([Google](https://support.google.com/calendar/answer/37189)).
- **Criar consulta:** botão "Novo agendamento" ou tocar no horário vazio; busca do paciente acima da agenda; o iClinic tem "Próximo horário livre" ([iClinic](https://intercom.help/iclinic-bc30384852a6/pt-BR/articles/5187632-agendar-paciente-cadastrado)). O Cliniko cadastra paciente novo dentro do agendamento ([Cliniko](https://www.cliniko.com/tour/appointments)).
- **Estado da consulta:** Jane tem "Chegou" e "Faltou" no topo da consulta; chegou e pago fica verde-escuro, chegou sem pagar verde-claro ([Jane](https://jane.app/guide/patient-arrivals-no-shows)). Cliniko usa símbolos pequenos na consulta (chegou, nota, online, lembrete enviado) e o dinheiro vermelho quando não pago ([Cliniko](https://help.cliniko.com/articles/1023901-a-guide-to-the-symbols-on-appointments)). iClinic: agendado, confirmado, cancelado, aguardando, não compareceu e atendido, cada um com ícone de cor ([iClinic](https://blog.iclinic.com.br/controle-de-agenda/)); a resposta do paciente ao lembrete do WhatsApp aparece na agenda ([iClinic](https://suporte.iclinic.com.br/pt-br/lembrete-e-confirmacao-de-consulta-via-whatsapp)).
- **Encaixe e bloqueio:** no Feegow o encaixe pode ser fora da grade, fica marcado e a grade pode limitar a quantidade ([Feegow](https://ajuda.feegow.com/support/solutions/articles/67000146100-como-realizar-agendamento-de-encaixe-)); há botões próprios para Encaixe, Bloqueio, remarcar em massa e Espera. O app de celular do Feegow só mostra a agenda diária e cria ou apaga bloqueios ([Feegow](https://ajuda.feegow.com/support/solutions/articles/67000726688-recursos-do-novo-app-feegow)).
- **Remarcar e cancelar:** no Cal.com remarcar cria uma nova e cancela a original, guardando o histórico; as consultas ficam em próximas, a confirmar, passadas e canceladas ([Cal.com](https://mintlify.com/calcom/cal.com/features/bookings)). O Cliniko guarda o motivo do cancelamento ([Cliniko](https://help.cliniko.com/en/articles/1782604-see-cancelled-and-missed-appointments)). No computador, o padrão é arrastar e confirmar numa janela.

## Padrões que se repetem

1. A cor indica o tipo de consulta; um ícone indica o estado.
2. Estados: agendado → confirmado → chegou → atendido, com faltou e cancelado de lado.
3. A confirmação pelo WhatsApp muda o estado sozinha.
4. O encaixe aparece marcado.
5. Bloqueio e encaixe têm botão próprio.
6. Cancelamento abre vaga para a lista de espera.

## Por aparelho

|  | Copiar | Evitar |
| --- | --- | --- |
| Celular | Abrir no dia de hoje, um médico por vez, menu embaixo ([Jane](https://jane.app/guide/using-jane-on-a-smartphone)); lista simples do dia em vez de grade de horas; Chegou e Faltou com um toque; botão + | Lista que esconde horários sobrepostos ([Macworld](https://www.macworld.com/article/219839/review-fantastical-for-iphone-shines-despite-ios-caused-limitations.html)); agenda espremida (reclamação da Doctoralia no [Capterra](https://www.capterra.com/p/253301/Doctoralia-Pro/reviews/?page=3)) |
| iPad | Tela dividida: dia de um lado, consulta do outro, sem janelinhas ([Jane, tablet](https://jane.app/guide/using-jane-on-a-tablet)); a mesma tela em pé e deitado; 2 ou 3 médicos lado a lado para a secretária | — |
| Computador | Semana e visão "múltipla"; arrastar para remarcar com confirmação; filtros por médico, estado e período; aba "a confirmar" | Excesso de estados e cores (o Jane deixa desligar a cor de "pago") |

**Na linha:** hora, nome, tipo, estado, pago ou não, origem (IA ou secretária), encaixe e ícone de nota. **Dentro da consulta:** botões de estado no topo, telefone com atalho para o WhatsApp, remarcar, cancelar com motivo, cobrança, observações e histórico.

## Resumo da pesquisa

1. Estado na linha com ícone e cor.
2. A resposta do paciente à IA muda o estado sozinha: é o diferencial da RXSync.
3. Celular: hoje, lista, um médico, Chegou e Faltou num toque.
4. iPad: tela dividida, sem janelinhas.
5. Computador: semana, médicos em colunas, arrastar e confirmar.
6. Criar tocando no horário ou no +, com busca e "próximo horário livre".
7. Encaixe e bloqueio com botões próprios.
8. Remarcar guarda a original; cancelar pede motivo.
9. Na linha só o essencial.
10. Cancelamento liga com a lista de espera.

---

# P4 · IA passando a conversa para uma pessoa

Recebida em 25/10/2026. **Pedido de pessoa ou urgência vai para a equipe na hora, com resumo e motivo; a IA fica calada enquanto a equipe é dona da conversa e só volta de forma explícita.** O aviso continua no WhatsApp, mas precisa de um lugar na tela onde nada se perde.

## O que muda para a RXSync

| Recomendação | Situação na RXSync (conferida) | Onde entra |
| --- | --- | --- |
| Aviso no WhatsApp com nome, assunto em uma linha, motivo e link da conversa | O aviso já existe; conferir se tem os 4 itens | texto do workflow 10 (servidor) |
| Faixa "Precisam de você (2)" no painel, com tempo de espera e estado | O painel não recebe esses avisos | Issue do servidor (já listada como P4; esta pesquisa sugere subir para P2) |
| Assumir = responder pelo WhatsApp | Já funciona assim | nada muda |
| Botão "Devolver para a IA" e a hora em que ela volta | Hoje a IA volta sozinha depois da pausa escolhida no painel | Issue do servidor |
| Segundo aviso se ninguém assumir em alguns minutos | Não existe | Issue do servidor |
| Em urgência, orientar o paciente a buscar emergência enquanto espera | A resposta de urgência é a que a clínica escreve no painel; não há regra fixa | servidor (ver também a P9) |
| Ao voltar, a IA não se reapresenta | Já é regra do prompt ("proibido cumprimentar de novo ou se reapresentar") | nada muda |
| Linha do tempo da conversa e filtro "conversas que geraram aviso" | O painel não mostra conversas | Issue do servidor, P4 |
| Pausa geral da IA | Já existe (Pausar, DEC-136) | plano |
| Pausa por paciente | **Já existe**: "Números que ela não responde" (`numeros_sem_ia`). Falta só aparecer na ficha do paciente | tela (fase 3) |
| "IA pede opinião antes de responder" | Função nova | depois, Issue |

## O que os produtos fazem

- **Intercom Fin:** passa para humano quando o cliente pede, quando há frustração forte ou quando ele repete a mesma coisa; pedido explícito é atendido na hora. Tem o modo "pedir opinião": segura a resposta e mostra o rascunho a alguém da equipe. Na passagem, anexa um resumo como nota interna ([Intercom](https://www.intercom.com/help/en/articles/12396892-manage-fin-ai-agent-s-escalation-guidance-and-rules)).
- **Zendesk:** quem assume recebe a transcrição, um resumo e o motivo; evitar saudação repetida ([Zendesk](https://support.zendesk.com/hc/en-us/articles/10169333291290-About-voice-AI-agents)).
- **Ada:** devolver para a IA é parte do fluxo, com um comando próprio ([Ada](https://docs.ada.cx/release-notes/2026/3/30)).
- **Sierra:** toda passagem leva resumo, e há relatório de por que as conversas são passadas ([Sierra](https://sierra.ai/uk/blog/sierra-speaks)).
- **Decagon:** conta as passagens por regra; abrir com "Oi, como posso ajudar?" desfaz a passagem, porque mostra que a pessoa não leu o contexto ([Decagon](https://decagon.ai/glossary/what-is-a-warm-handoff)).
- **Bots de saúde (Keragon):** cada mensagem cai numa faixa (rotina, falta informação, urgente); na dúvida, urgente; mensagem que mistura agendamento com assunto clínico é tratada como clínica. O aviso traz nome, assunto, motivo e link ([Keragon](https://help.keragon.com/hc/en-us/articles/36735007759250-Inbound-message-portal-triage)). O Talkie.ai orienta buscar emergência conforme o protocolo da clínica ([Talkie](https://talkie.ai/message-for-provider/)).

## O que a pesquisa diz sobre confiança

- **Nielsen Norman:** quando o usuário pede uma pessoa, atender na hora; ser honesto sobre o limite ([NN/g](https://www.nngroup.com/articles/dimensions-of-ai-chatbots/)).
- **Google PAIR:** quem assume precisa entender a situação e o próximo passo; em saúde e dinheiro, dizer o porquê; dar mais autonomia à IA só conforme a confiança cresce ([PAIR](https://pair.withgoogle.com/chapter/People%20+%20AI%20Guidebook%20-%20Explainability%20+%20Trust.pdf)).
- **Microsoft HAX:** deixar claro o que o sistema faz e por quê, permitir correção fácil e oferecer um botão de pausa ([Microsoft](https://www.microsoft.com/en-us/research/publication/guidelines-for-human-ai-interaction/)).
- **Five9** (pesquisa do próprio fornecedor, só sinal): a confiança na IA foi de 26% para 55% quando havia uma pessoa visível ao alcance ([fonte](https://letsdatascience.com/news/five9-survey-finds-consumers-want-a-human-backup-for-ai-serv-04c7b107)).

## Riscos do silêncio por tempo fixo

- A IA pode voltar no meio de uma conversa que a equipe ainda conduz.
- Se ninguém responde, o paciente fica horas sem resposta.

## Resumo da pesquisa

1. Pedido de pessoa ou urgência vai para a equipe na hora.
2. Na dúvida, ou se mistura clínico com agendamento, tratar como urgente; a IA nunca orienta clinicamente.
3. Aviso no WhatsApp com nome, assunto, motivo e link.
4. Segundo aviso se ninguém assumir; em urgência, orientar a buscar emergência.
5. Faixa "Precisam de você" no painel.
6. IA calada enquanto a equipe é dona; botão de devolver e a hora da volta.
7. Ao voltar, sem se reapresentar.
8. Linha do tempo com o motivo de cada passagem.
9. Pausa geral e pausa por paciente.
10. Depois: "IA pede opinião" vira Issue.

---

# P5 · Primeiro dia, teste grátis e Resultados

Recebida em 25/10/2026. **A clínica decide se vale a pena quando vê números da própria agenda:** consultas marcadas pela IA, faltas evitadas e mensagens que a secretária não precisou responder. Por isso a IA precisa atender pacientes reais nas primeiras 24 a 48 horas, e o pedido de pagamento deve mostrar esses números.

## O que muda para a RXSync

- **No painel (redesenho):** os "Primeiros passos" de Hoje passam a ter 4 itens marcados por ação real (WhatsApp conectado; mandar "oi" do próprio celular e ver a IA responder; horários conferidos; lembretes de amanhã ligados); cartões com conteúdo real mesmo zerados; destaque da primeira vitória ("A IA atendeu Maria às 22h14 e marcou para quinta").
- **Tela Resultados:** os 7 números abaixo. Três já existem no `indicadores` (consultas pela IA, confirmações e cancelamentos, tempo de resposta). "Horas poupadas" e "receita protegida" podem ser calculados na tela com o valor padrão da consulta que a clínica já informa, sempre escritos como estimativa e com a conta à mostra. **"Taxa de faltas" depende do estado "faltou"**, que precisa de servidor.
- **Fora do redesenho (jornada do teste, workflows 22, 23 e 25 e e-mails):** QR e teste no dia 0, o resto do onboarding depois; resumo diário; pedido de pagamento no dia 5 com os números da clínica; contato humano com quem não ativou. Vira um projeto próprio depois do painel, porque mexe no servidor.

## Parte 1 · Ativação

- **Três momentos:** preparação, "aha" e hábito; a maioria dos onboardings para na preparação (Reforge, [resumo](https://echai.ventures/startingup/growth-metrics/how-do-i-measure-activation-and-where-should-the-activation-moment-actually-sit-in-my-onboarding)). Conectar o WhatsApp é só preparação; o valor aparece quando a IA atende um paciente de verdade.
- **Teste para pago (OpenView, mais de 150 empresas):** mediana de 14%; só 12% pediam cartão no início; ativação real das melhores entre 20% e 40% ([OpenView](https://openviewpartners.com/productbenchmarks?ref=refind)).
- **Quem chegou ao valor converteu 5 vezes mais**, e 79% das empresas falavam com o cliente no primeiro mês.
- **Listas de primeiros passos (188 empresas):** conclusão média de 19,2% e mediana de 10,1%; devem ser curtas e marcar cada item pela ação real ([Userpilot](https://userpilot.com/blog/wp-json/wp/v2/posts/197841), [Appcues](https://testcompany-appcues.helpjuice.com/en_US/checklist-best-practices)).
- **Tela vazia boa** diz que está tudo funcionando, ensina o que vai aparecer e oferece o próximo passo ([NN/g](https://www.nngroup.com/videos/empty-states-in-application-design-guidelines/)).
- **Teste de 7 dias** teve 5,6% mais conversão, 6,4% mais retenção e 7,9% mais receita que o de 30 dias, num experimento único ([Science Says](https://app.sciencesays.com/p/optimal-free-trial-length)). Apoia os 7 dias da RXSync.
- **Opinião de mercado:** avisos com 7, 3 e 1 dia, citando o que o cliente fez; quem nunca ativou recebe ajuda, não "seu teste está acabando". Os "3% a 5,5% de conversão sem cartão" que circulam não têm origem confirmada.

## Parte 2 · Valor

- **Lembrete digital reduz faltas em cerca de 25%** (21 estudos; 15% contra 21%) ([BMJ Open](https://pubmed.ncbi.nlm.nih.gov/27798006/)).
- **Mas lembrete sozinho pode não bastar:** num estudo brasileiro, o WhatsApp não reduziu faltas em pediatria; no SUS, funcionou quando o paciente podia responder; em São Paulo, confirmação ativa com preenchimento de vagas levou as faltas de 50% para 10% ([UFES](https://sappg.ufes.br/tese_drupal//tese_14416_Doc%20Resumo%20Jon.pdf), [CORE](https://core.ac.uk/works/139833143), [CEJAM](https://evento.cejam.org.br/index.php/AECC/article/view/990/964)). **O valor está em confirmar, remarcar e preencher a vaga.**
- **Referências de falta:** MGMA, de 7% (2020) para 5% (2023); no Brasil, 34% das clínicas têm mais de 11% ([Doctoralia](https://medicinasa.com.br/doctoralia-consultorio-julho/embed/)).
- **Fora do horário:** 48% dos agendamentos da Zocdoc são fora do horário comercial ([Zocdoc](https://www.zocdoc.com/resources/blog/article/what-convenience-factors-matter-most-to-patients/)). É onde a IA mais se destaca.
- **Produtos de IA mostram** a parte das conversas que a IA resolveu sozinha e as horas poupadas; resolver bem pouca coisa ainda dá pouco resultado.

## O que mostrar

**Tela Hoje no primeiro dia:** antes do QR, um único botão "Conectar WhatsApp"; depois, a lista de 4 passos, os cartões com conteúdo real ("Consultas de amanhã: X lembretes programados", conversas atendidas hoje, marcações pela IA) e o destaque da primeira vitória. Exemplos, se houver, marcados como exemplo.

**Tela Resultados:**

| # | Número | Como mostrar | Também em Hoje? | Hoje dá? |
| --- | --- | --- | --- | --- |
| 1 | Consultas marcadas pela IA | número grande + "X fora do horário" | sim (as do dia) | sim |
| 2 | Taxa de faltas | % do período contra a taxa informada no início, com as confirmações | sim (confirmadas e sem resposta) | precisa do "faltou" (servidor) |
| 3 | Conversas resolvidas sem a secretária | % e número sobre o total | sim (contador do dia) | conferir no `indicadores` |
| 4 | Horas poupadas (estimativa) | conversas resolvidas × minutos por conversa, fórmula visível | não | só tela |
| 5 | Receita protegida (estimativa) | (marcações + faltas evitadas) × valor médio, contra o preço da RXSync | não | só tela (sem as faltas, por enquanto) |
| 6 | Pacientes novos atendidos | número + quantos viraram consulta | não | conferir |
| 7 | Tempo de resposta | segundos da IA | não | sim |

Hoje também mostra vagas livres hoje e amanhã e as conversas que precisam de uma pessoa (esta última depende do servidor, P4).

**Os 7 dias do teste (proposta, fora do redesenho):** dia 0, QR e teste no mesmo dia; dia 1, lembretes e resumo "ontem a IA atendeu X e marcou Y", e contato humano com quem não conectou; dia 2, destacar conversas fora do horário; dia 3, os números reais e contato pessoal com quem ativou; dia 5, pedido de pagamento com o resumo e "a RXSync custa o mesmo que N consultas"; dia 6, o que acontece no dia 8; dia 7, último aviso, e quem não ativou ganha mais dias em troca de terminar a configuração; dia 8 a 10, uma mensagem só. WhatsApp antes de e-mail.

**Os 3 números para a RXSync medir o teste:** % de testes ativados em 48 horas (IA atendeu e fez ao menos 1 marcação ou confirmação); conversão separada entre ativados e não ativados; horas até a primeira conversa real atendida.

## Resumo da pesquisa

1. O "funcionou" é a IA atender um paciente real.
2. QR e teste no dia 0; o resto do onboarding depois.
3. Lembretes de amanhã dão valor mesmo sem paciente novo.
4. Confirmar e remarcar vale mais que só lembrar.
5. Pagamento pedido no dia 5, com os números da clínica.
6. Quem não ativou recebe ajuda humana.
7. Resultados: marcações, faltas, % resolvido, horas e receita (estimadas, com a conta).
8. Hoje mostra consultas, confirmações, vagas e pendências.
9. Lista de 4 passos marcados por ação real.
10. Medir ativação em 48 horas, conversão por ativação e tempo até o primeiro valor.

---

# P6 · Concorrência no Brasil

Recebida em 25/10/2026. **A maior reclamação contra os concorrentes é implantação lenta e suporte demorado; o teste de 7 dias sem cartão é raro.** O concorrente mais parecido é a PixelJarbas (R$ 197 ou R$ 397, sem implantação).

## O que muda para a RXSync

- **Confirmado no código: a RXSync usa o WhatsApp não oficial** (a Evolution com `WHATSAPP-BAILEYS`, nos workflows 23 e 54). O site nunca pode dizer "API oficial" nem "sem risco de bloqueio". O risco está na P10.
- **Taxa de implantação de R$ 999** (confirmada nos preços oficiais) está acima da Cloudia (a partir de R$ 700) e da PixelJarbas (zero). Decisão do Jean: justificar no site ou rever.
- **Preços da RXSync** (oficiais): Essencial R$ 299 por mês, Gestão R$ 599 por mês.
- **O que destacar no site:** implantação rápida com prazo em dias; teste de 7 dias sem cartão; sem fidelidade e cancelamento fácil; lista de espera e link de pagamento já no plano de entrada (na Doctoralia só no plano mais caro); trava clínica (a IA não orienta sintoma nem remédio); LGPD com encarregado e e-mail; preço completo, incluindo quem paga a tarifa da Meta, se um dia a API oficial for adotada.
- **Nunca prometer:** API oficial ou "sem bloqueio"; números de resultado ("reduz X% das faltas"); "substitui a secretária" ou "nunca erra"; "integra com qualquer sistema"; orientação clínica ou "aprovado pelo CFM".

## Tabela comparativa

| Quem (o que promete) | Preço | Teste grátis | API oficial | Avaliações e reclamações |
| --- | --- | --- | --- | --- |
| [Cloudia](https://cloudia.com.br/planos/) (secretária IA, mais de 1.500 clínicas) | a partir de R$ 449,90/mês + implantação a partir de R$ 700; fidelidade mínima de 3 meses no mensal; resumo de conversas +R$ 100 | não achado | sim, exige validar na Meta | [Reclame Aqui](https://www.reclameaqui.com.br/empresa/cloudia/lista-reclamacoes/): implantação de 30 dias a 2 meses, suporte demorado, endereço errado, robô "robotizado", horários de médicos misturados |
| [PixelJarbas](https://www.pixeljarbas.com.br/blog/quanto-custa-secretaria-virtual-whatsapp-consultorio) (Porto Alegre, consultório solo) | R$ 197 ou R$ 397, sem implantação | não; garantia de 30 dias | sim | não achadas; não se integra a sistemas de gestão e não ouve áudio |
| [Clina.ai](https://www.capterra.com/p/10049959/clina-ai/) (secretária "Sofia" + prontuário com IA) | base grátis; módulos R$ 35 a 99; Pro R$ 219; Clínica R$ 397 | sim | não informa | 0 avaliações no Capterra |
| [Doctoralia](https://pro.doctoralia.com.br/preco) (agenda + vitrine de pacientes) | R$ 429 / 529 / 679 ("anual 12x") | não achado | não informa | lembretes só a partir do Plus; pagamento e lista de espera só no VIP |
| [Nina Tecnologia](https://www.baguete.com.br/noticias/dimeg-confirma-consultas-com-nina-tecnologia) (Palhoça/SC, confirmação) | sob consulta | não achado | não informa | foco em Unimeds e redes grandes; mais de 50 milhões de consultas confirmadas |
| Dr. IAgenda (IA de agendamento, 2025) | não público (reclamação cita parcelas de R$ 1.500) | não achado | não informa | cobrança depois do pedido de cancelamento |
| iClinic (gestão, Afya) | não achado | não achado | não informa | [Reclame Aqui](https://www.reclameaqui.com.br/empresa/iclinic/lista-reclamacoes/) "Regular": sistema cai, acesso bloqueado por cobrança |
| Clinicorp / Feegow (gestão; IA por parceiros) | a partir de R$ 159,90 / R$ 129 por profissional | Clinicorp: 48h | depende do parceiro | [Clinicorp](https://www.reclameaqui.com.br/empresa/clinicorp/) "Ótimo" |

## Onde a RXSync pode se diferenciar

1. Implantação rápida e acompanhada, com prazo prometido e cumprido.
2. Teste de 7 dias sem cartão.
3. Tudo importante já no plano de entrada.
4. Sem fidelidade e cancelamento simples (cobrança depois do cancelamento aparece em várias reclamações).
5. Consultórios pequenos de Florianópolis e SC estão pouco atendidos (a Nina mira redes grandes).

## Resumo da pesquisa

1. Confirmar o canal do WhatsApp (feito: não oficial). Banimento é o pior risco do setor.
2. Implantação lenta e suporte demorado são o espaço da RXSync.
3. Teste sem cartão é raro: destacar.
4. Preço completo no site.
5. Taxa de R$ 999 acima da concorrência.
6. Lista de espera e link de pagamento no plano de entrada batem a Doctoralia.
7. Sem fidelidade vira argumento.
8. Concorrente mais direto: PixelJarbas.
9. Nunca prometer números nem "integra com tudo".
10. Consultórios pequenos de SC estão pouco atendidos.

Fonte adicional: [Evolution ou API oficial](https://horadecodar.com.br/evolution-api-vs-api-oficial-whatsapp/).

---

# P7 · Landing page e planos

Recebida em 25/10/2026. **O site é decidido no celular e na primeira tela:** 79% das visitas a páginas de SaaS vêm do celular, a primeira tela leva 57% do tempo de atenção e 53% abandonam se a página leva mais de 3 segundos.

## O que muda para a RXSync (cruzado com as outras pesquisas)

- **Tirar uma frase que a P7 sugeriu:** "você aprova o que a IA responde" não é verdade na RXSync (a IA responde e marca sozinha). Usar "a IA passa a conversa para a equipe quando o paciente pede uma pessoa".
- **Depoimentos:** a P7 sugere duas clínicas clientes com nome e foto, mas a P9 diz que depoimento de médico sobre a RXSync é o ponto mais delicado da Resolução 2.454 e precisa de advogado. Hoje o bloco de depoimentos do site está escondido de propósito, "até ter depoimentos reais com autorização por escrito". Continua escondido até o advogado validar.
- **Planos:** o anual já sai por 10 vezes o mensal (R$ 2.990 e R$ 5.990), ou seja, já é "2 meses grátis": falta só escrever isso.
- **Upgrade no painel:** as 6 regras abaixo entram no manual de montagem (regra 10), com uma mudança: o aviso do recurso de outro plano some por 30 dias depois de "Agora não".
- **"Durante o teste, liberar tudo"** é decisão do Jean (hoje o teste usa o plano escolhido).

## Estrutura da página

**Dados:** 79% das visitas de SaaS vieram do celular e a conversão mediana de SaaS é 3,8% ([Unbounce](https://unbounce.com/conversion-benchmark-report/saas-conversion-rate/)); 57% do tempo na primeira tela, 17% na segunda ([NN/g](https://www.nngroup.com/articles/scrolling-and-attention/)); 53% abandonam acima de 3 segundos no celular ([Google](https://thinkwithgoogle.com/intl/en-gb/marketing-strategies/app-and-mobile/mobile-page-speed-new-industry-benchmarks)); 66% dos médicos usaram IA em 2024, mas um quarto está mais preocupado que animado, e o maior uso esperado é reduzir trabalho administrativo ([AMA](https://advisory.com/daily-briefing/2025/02/17/ai-use)); a conversão subiu de 1,1% para 1,8% entre quem interagiu com a demonstração ([HockeyStack](https://hockeystack.com/lab-blog-posts/do-interactive-demos-work)).

**Ordem recomendada (opinião baseada nos dados):**

1. **Topo:** título com o resultado ("Sua clínica responde no WhatsApp 24h, sem contratar"), para quem é, o botão "Testar 7 dias grátis, sem cartão" e o teste da assistente logo abaixo, tudo numa tela de celular.
2. **Faixa de confiança:** quantas clínicas usam, LGPD e a passagem para a equipe.
3. **O problema** em 3 frases.
4. **Como funciona** em 3 passos, com imagens do WhatsApp (pacientes fictícios, P9).
5. **Depoimentos** (só depois do advogado).
6. **Segurança e controle.**
7. **Planos.**
8. **Perguntas frequentes.**
9. **Chamada final** com o teste grátis.

Cada seção com um título que diz a conclusão.

## Planos

**Dados:** destacar um plano atrai atenção para ele, sobretudo à direita ([CXL](https://conversionxl.com/research-study/pricing-page-study-highlight/)); a ordem do mais caro para o mais barato puxa escolhas mais caras ([Speero](https://speero.com/post/pricing-page-optimization-how-to-order-pricing-plans-original-research)); empresas com mais clientes anuais têm até 5 vezes menos cancelamento ([ProfitWell](https://www.paddle.com/studios/shows/profitwell-report/combat-churn)); teste grátis converteu 16,7% contra 11,37% do plano gratuito ([Appcues](https://appcues.com/blog/product-metrics-benchmark-report)). Os números sobre exigir cartão só apareceram em sites secundários.

**Recomendação:** três planos, o Enterprise sem preço e com "Falar com a gente"; Gestão em destaque, com "Mais escolhido" só se for verdade; no celular, o plano em destaque primeiro; mensal como padrão e anual com "2 meses grátis"; comparação curta (6 a 8 linhas) abaixo dos cartões; manter "sem cartão".

## Upgrade dentro do painel

Base: avisos funcionam quando a pessoa sente que escolheu pagar porque gosta do produto ([Appcues](https://www.appcues.com/blog/best-freemium-upgrade-prompts)); ajuda na hora em que é útil é lida ([NN/g](https://www.nngroup.com/videos/just-in-time-help/)).

1. Só no lugar de uso, quando a pessoa tenta usar; nunca ao abrir o painel.
2. Uma vez por recurso: depois de "Agora não", some por 30 dias e fica só um cadeado discreto.
3. Falar do benefício ("Lembretes reduzem faltas"), não da trava.
4. Nunca bloquear a assistente: o atendimento ao paciente nunca para por causa de upgrade.
5. Um toque para resolver, com o preço da diferença; "Agora não" tão visível quanto "Quero".
6. Durante o teste, liberar tudo e avisar no fim o que o plano escolhido não inclui (decisão do Jean).

## O que testar e o que tirar

**Testar, um por vez:** a posição do teste da assistente; título de resultado contra título de produto; o texto do botão; a ordem dos planos no celular. Com pouco tráfego, cada teste leva semanas.

**Tirar:** carrossel, fotos de banco de imagens, janelas que abrem sozinhas, chat que pula sozinho, mais de uma chamada na primeira tela, textos longos sobre IA e tudo que deixe a página acima de 3 segundos.

## Resumo da pesquisa

1. Celular primeiro, abaixo de 3 segundos.
2. Título de resultado, botão de teste e demonstração na primeira tela.
3. Responder à desconfiança cedo.
4. Três planos, Gestão em destaque, Enterprise sob consulta.
5. Mensal padrão, anual com "2 meses grátis".
6. Comparação curta.
7. Upgrade só no lugar de uso, uma vez, com o benefício.
8. Nunca bloquear o atendimento.
9. Primeiro teste: a posição da demonstração.
10. Tirar carrossel, janelas e fotos genéricas.

---

# P8 · SEO: Google e busca por IA

Recebida em 25/10/2026. **Aparecer na busca com IA do Google é SEO comum: indexar bem vem antes de tudo.** O que mais pesa na IA são menções reais em outros sites; `llms.txt` e marcações "para IA" são apostas de pouco retorno. A pesquisa não teve ferramenta de volume de busca, então não há números de volume.

## O que muda para a RXSync

- **Conferido:** o `robots.txt` do site já libera todos os robôs (inclusive o da busca do ChatGPT) e aponta o `sitemap.xml`. A ação 2 já está feita.
- **Ações de um PR só no `rxsync`, sem DNS:** verificação do Google Search Console e do Bing por arquivo; título e descrição claros na página inicial (o que é, para quem, onde e quanto custa); revisão de linguagem pelo CFM (tirar "melhor", "garante", "100%"); dados estruturados de Organização e de Software iguais ao que está visível. A verificação por arquivo exige o Jean criar a conta no Search Console (é o único passo manual).
- **Páginas novas** ficam para depois do painel; a primeira a valer a pena é "IA no WhatsApp e as regras do CFM e da LGPD", que concorrente nenhum tem.
- **Perfil de Empresa no Google (Maps):** provavelmente não serve, porque a RXSync é online e o Google exige atendimento presencial; criar mesmo assim arrisca suspensão.

## Google

**Termos, do mais promissor ao menos (estimativa relativa):**

- "chatbot para clínica" e "chatbot WhatsApp clínica": volume provavelmente alto e muita concorrência ([Amplimed](https://www.amplimed.com.br/blog/chatbot-para-clinicas/), [Clínica nas Nuvens](https://clinicanasnuvens.com.br/blog/chatbot-para-clinicas-conheca-as-vantagens/), [Falamais](https://falamais.ai/blog/chatbot-whatsapp-clinicas-medicas-guia-completo/), [Halk](https://www.halk.io/blog/pt/chatbot-ia-clinicas-consultorios)).
- "agendamento automático pelo WhatsApp": intenção de compra mais clara e menos disputa.
- "secretária virtual para clínica": ambíguo, muita gente busca uma pessoa remota. Vale uma página comparando as duas opções.
- Cauda longa local ("…em Florianópolis") e por especialidade: volume baixo, mas é onde um site novo ganha.

Para confirmar volumes: Planejador de Palavras-chave do Google Ads (grátis, funciona no iPad) e, depois de alguns meses, o Search Console.

## Busca por IA

**Tem evidência:**

- A IA do Google usa os mesmos sistemas de ranking; a página precisa estar indexada e apta a trecho ([Google](https://developers.google.com/search/docs/fundamentals/ai-optimization-guide)).
- O ChatGPT só mostra sites que liberam o robô `OAI-SearchBot` ([OpenAI](https://developers.openai.com/docs/gptbot)); a busca dele usa também o índice do Bing, então vale cadastrar no Bing.
- Menções em outros sites pesam. Um estudo (de quem vende o serviço) mediu 239% mais citações com conteúdo em veículos de terceiros.
- Menção falsa prejudica e pode marcar o site como spam.

**É aposta:** `llms.txt` (300 mil domínios, sem ligação com citações; o Google diz que não precisa); dados estruturados "para IA" (não existem, mas os comuns ajudam a entender a empresa); Gemini e Perplexity não documentam como escolhem fontes.

## CFM no conteúdo

A [Resolução 2.336/2023](https://crmes.org.br/wp-content/uploads/2023/09/Resolucao-2336-2023-publicidade-e-propaganda-medica.pdf) vale para médicos e clínicas (os clientes). O WhatsApp conta como canal de publicidade do médico, então as mensagens da assistente seguem as mesmas regras. **Pode:** explicar como marcar, horários, funcionamento, valores e formas de pagamento. **Não pode:** prometer ou insinuar resultado, orientar paciente como substituto da consulta, entrar em listas de "melhor médico". Dentistas, psicólogos e nutricionistas seguem os próprios conselhos (CFO, CFP, CFN).

## As 10 ações (impacto alto e esforço baixo primeiro)

1. Search Console e Bing Webmaster Tools, com verificação por arquivo.
2. `robots.txt` e `sitemap.xml` liberando os robôs (já feito).
3. Página inicial com título, descrição e frase de abertura claros.
4. Preço e perguntas frequentes visíveis.
5. Revisão de linguagem pelo CFM, no site e nos textos da assistente.
6. Página "IA no WhatsApp e as regras do CFM e da LGPD".
7. Três páginas: assistente de IA para clínicas, agendamento pelo WhatsApp, secretária virtual (IA ou pessoa).
8. Página de Florianópolis com o que é real.
9. Menções reais fora do site: estudo de caso (com autorização), diretórios de software, ACATE, imprensa de SC.
10. Dados estruturados de Organização e de Software; por último, se quiser, `llms.txt`.

**Para medir:** uma vez por mês, as mesmas 5 perguntas ao ChatGPT, ao Gemini e ao Perplexity, anotando se a RXSync aparece.

## Páginas de conteúdo que valem a pena

1. Assistente de IA no WhatsApp para clínicas.
2. Agendamento automático pelo WhatsApp.
3. Secretária virtual: IA ou pessoa remota?
4. Preços e planos.
5. Perguntas frequentes.
6. IA no WhatsApp e as regras do CFM.
7. LGPD e dados de pacientes no WhatsApp.
8. Assistente de IA para clínicas em Florianópolis.
9. Por especialidade, só onde houver cliente ou demanda.
10. Lembretes e confirmação para reduzir faltas (só com dados próprios).
11. Integrações de agenda.
12. Chatbot de menu ou assistente com IA.

---

# P9 · CFM e LGPD aplicadas ao produto

Recebida em 25/10/2026. **Não é parecer jurídico; os itens marcados com (advogado) precisam de um.** A norma que mais afeta a assistente é a **Resolução CFM 2.454/2026** (IA na medicina), em vigor desde 26/08/2026: a IA tem de se apresentar como IA, oferecer atendimento humano e nunca comunicar diagnóstico, prognóstico ou conduta. A Resolução 2.336/2023 (publicidade médica) vale desde 11/03/2024 para médicos e clínicas, e pega o site, os depoimentos e as mensagens da assistente em nome da clínica.

## Conferido no código

| Regra | Situação na RXSync |
| --- | --- |
| Não interpretar exames, fotos e PDFs | **Já cumpre.** O prompt do workflow 10 diz: "Você nunca interpreta conteúdo clínico de anexo: resultados, valores, imagens de lesões, diagnósticos, medicamentos ou doses"; a leitura de anexos é "só para fins administrativos" |
| Apresentar-se como IA | **Quase.** Hoje diz "assistente virtual da clínica, um atendimento automatizado e não uma pessoa". A P11 mostra que "assistente virtual" não deixa claro para todos: trocar por "inteligência artificial" (texto do workflow 10 e dos convites do 14) |
| Oferecer atendimento humano | Existe a passagem para a equipe; falta dizer na primeira mensagem que dá para pedir uma pessoa |
| Regra fixa para sintomas graves | **Não existe.** A resposta de urgência é a que a clínica escreve. Sugestão: um texto mínimo fixo ("procure atendimento de emergência") quando a clínica deixar vazio |
| Não dar orientação de saúde nas perguntas antes de agendar | Já cumpre ("não interprete, não comente e não avalie as respostas, e não dê orientação de saúde") |
| Depoimentos de médicos no site | O bloco está escondido de propósito; continua até o advogado validar |
| Convite do Google sem filtro por nota | Já cumpre (vai para qualquer nota, 1 por paciente por ano) |

Tudo o que é texto da assistente fica no servidor (workflows 10 e 14): vai para a Issue do servidor, como P2, fora do redesenho.

## O que é obrigatório

- **Avisar que é IA**, deixando claro que ela apoia e não substitui a decisão humana ([Res. 2.454](https://sistemas.cfm.org.br/normas/arquivos/resolucoes/BR/2026/2454_2026.pdf), [CFM](https://portal.cfm.org.br/noticias/regras-sobre-uso-da-ia-na-medicina-entram-em-vigor-no-dia-26-de-agosto)).
- **Informar o grau de risco** do sistema (baixo, médio, alto ou inaceitável). Agendamento e informações gerais, sem conselho clínico personalizado, são o exemplo de baixo risco.
- **Oferecer atendimento humano** e respeitar a recusa do paciente ao uso de IA; supervisão humana obrigatória.
- **Governança do lado da clínica** (Anexo III da 2.454). A RXSync pode entregar pronto um documento de transparência: o que a IA faz, que dados usa, os limites e quem supervisiona.
- **Publicidade da clínica:** nome, CRM seguido de "MÉDICO" e, quando houver, especialidade com RQE.
- **Política de pagamento e devolução clara** (advogado): se a consulta não acontece, devolver ([parecer CREMEC](https://sistemas.cfm.org.br/normas/arquivos/pareceres/CE/2020/20_2020.pdf)); também pelo Código de Defesa do Consumidor.
- **LGPD** (advogado): dado de saúde é sensível; base legal mais comum é a tutela da saúde; o paciente pode pedir revisão de decisão só automatizada ([Lei 13.853](https://planalto.gov.br/ccivil_03/_Ato2019-2022/2019/Lei/L13853.htm)); contrato clínica (controladora) e RXSync (operadora); encarregado (já é o Jean).

## O que é proibido

- IA comunicar diagnóstico, prognóstico ou conduta sem mediação humana.
- Prometer resultado ou garantir êxito ([Res. 2.336](https://portal.cfm.org.br/noticias/cfm-atualiza-resolucao-da-publicidade-medica)).
- Depoimentos com superlativos ou que insinuem resultado.
- Caso clínico identificável ou paciente em anúncio, mesmo com autorização ([Código de Ética](https://portal.cfm.org.br/etica-medica/codigo-2010/codigo-de-etica-medica-res-1931-2009-capitulo-ix-sigilo-profissional)).
- Usar dado de saúde para vantagem econômica (advogado): não usar conversas de pacientes no marketing da RXSync nem para treinar modelo sem análise.
- Cobrar consulta não realizada (art. 59 do Código de Ética). Cobrar antes não é proibido.

## O que mudar

**Site:**

- Depoimentos de médicos sobre a RXSync só depois do advogado (advogado); se usados, sóbrios e sobre gestão e agenda, sem resultado clínico.
- Imagens e demonstrações só com pacientes fictícios.
- Nada de "a IA tria", "a IA analisa exames" ou "substitui a secretária"; usar "agenda, responde dúvidas administrativas e encaminha para a equipe".
- Citar a conformidade com a Res. 2.454 como argumento (baixo risco, desde que a assistente não personalize conselho clínico).

**Assistente (servidor):**

- Apresentar-se como "inteligência artificial" na primeira mensagem e oferecer falar com uma pessoa.
- Fotos e PDFs: só receber, organizar e encaminhar (já é assim).
- Sem "melhor clínica" ou "resultado garantido", nem nos convites de retorno.
- Link de pagamento com a política de cancelamento e devolução aprovada pela clínica (advogado).
- Regra fixa para sintomas graves: orientar a buscar emergência e avisar a equipe.

**Painel, WhatsApp, e-mails e avisos** (recomendação com base na LGPD; a ANPD não tem regra de tela):

- Avisos e assuntos de e-mail sem conteúdo de saúde ("Nova mensagem de paciente"), porque telas bloqueadas são vistas por terceiros.
- Confirmar que é o próprio paciente antes de falar de exame ou valor.
- No painel: acesso por perfil (a recepção não precisa ver o conteúdo de exames), registro de quem viu o quê e prazo para apagar anexos. Hoje o painel só conhece "dono" e "equipe"; perfis mais finos precisam de servidor.
- A ANPD tem 75 fiscalizações previstas em 2026 e 2027, e o primeiro eixo são dados sensíveis como saúde ([Teletime](https://teletime.com.br/23/01/2026/anpd-define-75-fiscalizacoes-para-bienio-2026-2027-confira-prioridades/)); ela alerta para respostas inventadas pela IA ([ANPD](https://www.gov.br/anpd/pt-br/assuntos/noticias/anpd-releases-english-version)).

## Resumo da pesquisa

1. A assistente não comenta exames, sintomas ou condutas: só encaminha.
2. Ela se apresenta como IA e oferece atendimento humano.
3. A clínica precisa de um documento de governança da IA; a RXSync entrega pronto (advogado).
4. Depoimentos de médicos no site: sóbrios, sem resultado clínico, validados com advogado.
5. Avisos, e-mails e prévias sem conteúdo de saúde (advogado).
6. Contrato de operador LGPD com cada clínica (advogado).
7. Cobrança antecipada é permitida, com política de devolução clara junto do link.
8. Imagens e demonstrações só com dados fictícios.
9. Mensagens sem promessa nem superlativos.
10. Perfis de acesso e prazo para apagar anexos no painel.

---

# P10 · WhatsApp: risco, API oficial e prospecção

Recebida em 25/10/2026. **A prospecção fria pelo WhatsApp viola a política da Meta em qualquer API e já gerou multa da ANPD: não ligar como está.** As clínicas correm risco real de banimento pelo WhatsApp não oficial, e nenhum ajuste resolve; a saída é a API oficial, que a própria Evolution aceita, com a "coexistência" já funcionando no Brasil.

## Conferido no código

- **As clínicas e a prospecção usam o WhatsApp não oficial:** `integration: "WHATSAPP-BAILEYS"` no workflow 23 (conexão das clínicas) e no 54 (números da prospecção).
- **A prospecção está pronta e desligada** (workflows 50 a 54, chaves da busca, da IA e do disparo desligadas).
- **A decisão sobre a API oficial está adiada** desde a DEC-029. Esta pesquisa é o material para retomá-la.

## O que muda para a RXSync

Nada disso é do redesenho do front; são duas decisões do Jean, cada uma com o seu projeto:

1. **Prospecção:** não ligar com mensagem fria. Caminho seguro: o médico escreve primeiro (anúncio que leva ao WhatsApp, ou e-mail pedindo autorização), e aí a IA conversa. Se mesmo assim testar, isolar número e servidor, ter "responda SAIR" e documentar o legítimo interesse (advogado).
2. **API oficial para as clínicas:** migrar as clínicas pagantes primeiro e fazer as novas já entrarem pela coexistência. A troca é de canal dentro da Evolution; o n8n e a lógica da assistente continuam. Custo estimado de R$ 90 a 110 por mês para uma clínica média e quase zero para as pequenas. Isso muda o preço (quem paga a tarifa da Meta, P6) e os lembretes, que passam a ser modelos aprovados.

## Tamanho do risco

**Clínicas: risco médio, que não dá para zerar.** Os Termos do WhatsApp proíbem clientes não oficiais e mensagens automatizadas. Há relato de dois números banidos só por ler o QR ([GitHub, issue #2497](https://github.com/evolution-foundation/evolution-api/issues/2497)). Ninguém publica a taxa real; os "2 a 8 semanas" de blogs não têm fonte.

- **Aumenta o risco:** mensagem para quem não escreveu antes, textos iguais em volume, denúncias, listas compradas ou raspadas.
- **Diminui:** o uso da RXSync, em que o paciente escreve primeiro, em volume baixo, com número antigo.
- **A política de IA da Meta não atinge as clínicas:** empresas podem oferecer os próprios chatbots ([TechCrunch](https://techcrunch.com/2026/01/13/brazil-orders-meta-to-suspend-policy-banning-third-party-ai-chatbots-from-whatsapp)).

**Prospecção: risco alto.**

- **WhatsApp:** só pode contatar quem deu o número e autorizou aquela empresa, inclusive na API oficial ([Meta, opt-in](https://developers.facebook.com/documentation/business-messaging/whatsapp/getting-opt-in)).
- **LGPD:** a primeira multa da ANPD (R$ 14,4 mil) foi de disparos em massa por celular e WhatsApp; usar dado público não foi aceito porque fugia da finalidade da coleta ([Convergência Digital](https://convergenciadigital.com.br/?p=26045), [Conjur](https://www.conjur.com.br/2023-jul-17/leale-reis-primeira-decisao-sancionatoria-anpd2//?print=1)).
- **Hipótese sem fonte:** se a prospecção roda no mesmo servidor das clínicas, um banimento em massa pode chamar atenção para os números das clientes.

## API oficial: custo e quando migrar

**Preços da Meta no Brasil desde 01/10/2026** ([Meta](https://developers.facebook.com/documentation/business-messaging/whatsapp/pricing.md)): R$ 0,035 por mensagem de serviço, utilidade ou autenticação; R$ 0,3217 por modelo de marketing. Cada número tem 1.000 mensagens de serviço grátis por mês. O que o paciente envia nunca é cobrado.

- **Atendimento:** texto livre só dentro de 24 horas da última mensagem do paciente; para a IA respondendo, quase nada muda.
- **Lembretes:** viram modelos aprovados, classificados como utilidade (R$ 0,035), nunca marketing (R$ 0,32): a mesma mensagem com nove vezes de diferença de preço.
- **Exigências:** verificar a empresa na Meta leva de 2 a 7 dias úteis.
- **Coexistência já funciona no Brasil:** a clínica mantém o app WhatsApp Business (versão 2.24.17 ou mais nova, número em uso há 7 dias) e a RXSync usa a API no mesmo número. Cuidados: abrir o app a cada 14 dias; alguns recursos do app ficam desligados; conversas antigas ficam só no app; não funciona com WhatsApp pessoal ([Wati](https://support.wati.io/pt-BR/articles/11822402-introduzindo-a-coexistencia-do-whatsapp), [Whautomate](https://whautomate.com/whatsapp-coexistence)).
- **Custo por clínica (conta da pesquisa, preço de lista):** 600 consultas por mês com um lembrete cada e cerca de 3.000 envios da IA dão uns R$ 21 de lembretes e R$ 70 de serviço, **cerca de R$ 90 a 110 por mês**; abaixo de 1.000 respostas, quase só os lembretes. Intermediário (BSP) soma a mensalidade dele.
- **Quando migrar:** quando perder o número significa perder cliente que paga, que já é o caso.
- **Outras empresas:** a Aurora Inbox oferece as duas conexões ([Aurora](https://www.aurorainbox.com/2026/03/11/como-migrar-whatsapp-business-a-api/)); a Digisac vende API oficial com coexistência ([Digisac](https://digisac.com.br/lp/whatsapp-api)); há relato de startup com números banidos mesmo na API oficial.

## Regras para ligar a prospecção com segurança

1. Nenhuma primeira mensagem fria pelo WhatsApp.
2. O médico escreve primeiro (anúncio ou e-mail com autorização); a resposta abre até 7 dias de janela grátis.
3. Legítimo interesse só com teste de balanceamento documentado; a ANPD pode pedir relatório de impacto ([Confidata](https://confidata.com.br/blog/lgpd-comentada-08-legitimo-interesse)).
4. Só o telefone comercial da clínica, nunca o celular pessoal do médico.
5. Toda mensagem diz quem é a RXSync, de onde veio o contato e como sair ("responda SAIR"), com lista de bloqueio permanente.
6. Se ainda testar mensagem fria: número e instância separados do servidor das clínicas; 20 a 30 por dia em horário comercial é chute, sem dado confiável.

## Resumo da pesquisa

1. Prospecção fria pelo WhatsApp: não ligar como está.
2. Caminho seguro: o médico escreve primeiro.
3. As clínicas correm risco real pelo WhatsApp não oficial.
4. A coexistência funciona no Brasil.
5. Custo de R$ 90 a 110 por mês para uma clínica média; quase zero para as pequenas.
6. Lembretes como modelos de utilidade, nunca de marketing.
7. A Evolution aceita a API oficial: o n8n continua igual.
8. Migrar as pagantes primeiro; novas já pela coexistência.
9. Se mantiver a prospecção: isolar, ter SAIR, documentar o legítimo interesse.
10. Validar a LGPD com advogado antes de ligar.

---

# P11 · Mensagens ao paciente

Recebida em 25/10/2026. **O que mais tem prova é um lembrete cerca de 24 horas antes, com opção de confirmar ou desmarcar ali mesmo, e uma lista de espera que ocupa as vagas liberadas.** Pagamento antecipado, frequência de reativação e tom da IA têm pouca prova: nesses pontos, testar.

## Conferido no código

| Recomendação | Situação na RXSync |
| --- | --- |
| Lembrete na véspera pedindo confirmação | **Já existe:** o painel oferece 48h, "na véspera (24 horas antes)", manhã do dia, 3h e 2h, e o lembrete pede confirmação. Sugestão: deixar a véspera como padrão e explicar no painel que é a que mais reduz faltas |
| Lista de espera ligada ao cancelamento | Já existe (a vaga cancelada vai para a fila) |
| Link do Google para todos, qualquer nota | **Já cumpre a regra do Google:** o convite vai para qualquer nota, no máximo 1 por paciente por ano |
| Reativação: até 3 mensagens e para | Já para depois de 2 convites sem resposta, com "responda SAIR" |
| Dizer "inteligência artificial" | Hoje diz "assistente virtual" (workflows 10 e 14). Trocar (ver P9) |
| Frase de valor no lembrete ("este horário foi reservado só para você") | Novo: só texto do servidor |
| Oferta da fila com prazo de 30 a 60 minutos | Conferir o prazo atual no workflow 11 |

Os textos das mensagens são do servidor: vão para a Issue do servidor, fora do redesenho.

## Lembretes

- Notificação reduz em 25% a chance de faltar (15% contra 21%, 21 estudos) ([BMJ Open](https://pubmed.ncbi.nlm.nih.gov/27798006/)); a Cochrane também confirma ([Cochrane](https://pubmed.ncbi.nlm.nih.gov/24310741/)).
- **Quando mandar (WhatsApp, Buenos Aires, 475 mil consultas, ainda sem revisão por pares):** um lembrete 24h antes teve a maior queda de faltas (RR 0,76); 72h + 24h deu 0,80; só 72h deu 0,91. O segundo lembrete não reduz faltas, mas aumenta os cancelamentos antecipados, que liberam vaga para a fila ([medRxiv](https://www.medrxiv.org/content/10.64898/2026.08.17.26360609.full.pdf)).
- **O texto conta:** dizer o custo exato da falta reduziu faltas em 23% num estudo randomizado no Reino Unido ([gov.uk](https://gov.uk/government/publications/reducing-missed-hospital-appointments-using-text-messages/a-zero-cost-way-to-reduce-missed-hospital-appointments)).
- **Pedir confirmação:** sem estudo direto em consultas; em remédios, mensagem em que o paciente responde funcionou melhor (RR 1,23 contra 1,04).
- **Multa ou pagamento antecipado:** multa de €34 na Dinamarca não mudou a falta (5% nos dois grupos) ([PMC](https://pmc.ncbi.nlm.nih.gov/articles/PMC5988103)); os "depósito reduz 50%" são de blogs.

## Lista de espera

- Os melhores sistemas dos EUA preenchem cerca de 39% das vagas oferecidas pela fila; quem entrou pela fila faltou menos (3,1% contra 6,6%) ([JMIR 2026](https://www.jmir.org/2026/1/e90091/XML)).
- Na Sutter Health, as ofertas expiravam em 30 minutos; pacientes mais velhos aceitaram menos ([JMIR 2020](https://jmir.org/2020/6/e16451/PDF)).

## Pesquisa e avaliação no Google

- Perguntar logo depois aumenta a resposta (60% na hora, numa clínica australiana) ([CSIRO](https://publish.csiro.au/sh/sh22021)); a nota piora quanto mais tempo passa ([Springer](https://link.springer.com/doi/10.1186/1471-2288-12-13)).
- **O Google proíbe pedir avaliação só para quem gostou** ([Vendasta](https://www.vendasta.com/blog/review-gating/)). A RXSync já cumpre.

## Retorno e reativação

- Lembrete de retorno (limpeza dentária) aumentou em 2,6 a 2,9 vezes a chance de voltar, e 89% a 96% gostaram de receber.
- Sem estudo sobre qual frequência irrita.
- **WhatsApp:** cada pessoa recebe no máximo cerca de 2 mensagens de marketing por dia, somando todas as empresas; lembretes são utilidade e não contam, convites de retorno e reativação contam (isso vale para a API oficial, P10).

## Tom e dizer que é IA

- Pacientes preferiram respostas escritas pela IA; saber que era IA baixou um pouco a satisfação, mas mais de 75% ficaram satisfeitos ([Duke, JAMA](https://www.beckershospitalreview.com/ai/patients-like-ai-messages-until-they-learn-they-were-ai-written-study.html)).
- A maioria prefere saber que é IA; a questão é como avisar ([Michigan](https://si.umich.edu/about-umsi/news/focus-ai-ai-has-joined-chat)).
- "Assistente virtual" não deixou claro para todos que não havia uma pessoa ([JAMA](https://pmc.ncbi.nlm.nih.gov/articles/11061768)).

## Sequência ideal (textos de exemplo)

1. **Na marcação:** "Oi, Maria! Aqui é a Ana, assistente de inteligência artificial da Clínica X. Sua consulta com a Dra. Paula está marcada para terça, 4/11, às 14h. Se quiser falar com alguém da equipe, é só pedir."
2. **Link de pagamento** (só se a clínica usar): "Para garantir seu horário, o pagamento pode ser feito aqui: \[link\]. Se desmarcar até 24h antes, devolvemos o valor."
3. **Lembrete com confirmação** (15 a 27h antes, de preferência entre 9h e 19h da véspera): "Maria, sua consulta é amanhã às 14h. Responda 1 para confirmar ou 2 para remarcar. Este horário foi reservado só para você."
4. **Aviso 72h antes**, só para consultas marcadas há mais de 7 dias, para liberar vagas cedo.
5. **Oferta da fila** (vale 30 a 60 minutos): "Abriu um horário amanhã às 10h com a Dra. Paula. Quer? Responda SIM nos próximos 30 minutos."
6. **Pesquisa e Google** (1 a 2h depois, para todos): "Como foi sua consulta hoje, de 0 a 10? Se puder, sua avaliação no Google ajuda outros pacientes: \[link\]." Nota baixa: alguém da equipe chama.
7. **Convite de retorno** (na data indicada, com 1 lembrete 7 a 14 dias depois, e para): "Maria, já está na época do seu retorno com a Dra. Paula. Quer que eu veja um horário?"
8. **Paciente que sumiu** (até 3 mensagens em 8 semanas, sempre com "responda SAIR"): "Oi, Maria, faz tempo que você não vem. Se quiser marcar, é só me responder aqui."

## O que testar

1. Só 24h contra 72h + 24h (faltas e vagas ocupadas pela fila).
2. Frase de valor contra lembrete neutro.
3. Pagamento antecipado obrigatório contra opcional, só na primeira consulta (faltas e desistências).
4. Prazo da oferta da fila: 30 contra 60 minutos.
5. Pedido de avaliação 1h contra 3h depois.
6. "Inteligência artificial" contra "assistente virtual" (respostas e pedidos de pessoa).

## Resumo da pesquisa

1. Um lembrete 24h antes é o que mais reduz faltas.
2. Confirmar ou remarcar respondendo à própria mensagem.
3. Cancelamento ligado à lista de espera.
4. O lembrete de 72h não reduz faltas, mas libera vagas cedo.
5. Dizer o que se perde com a falta: vale testar.
6. Multa não funcionou; pagamento antecipado só como teste.
7. Pesquisa e avaliação 1 a 2h depois, link do Google para todos.
8. Retorno: 1 convite e 1 lembrete; reativação: até 3 mensagens.
9. Convites de retorno e reativação contam no limite de marketing; lembretes não.
10. Dizer que é IA numa frase curta e oferecer uma pessoa.


# P14 · Guias do site: conteúdo e SEO

Feita em 27/10/2026, no chat do Jean (documento "Guias da RXSync: pesquisa de conteúdo e SEO", no claude.ai dele). Alimenta a seção Guias do site (DEC-172) e a lista de trabalho em [`docs/front/guias.md`](guias.md). **Guias por dúvida real de clínica, poucos e muito bons, publicados aos poucos. Nada de página em escala:** o Google pune "muitas páginas feitas principalmente para manipular a busca", feitas à mão ou por IA, e a punição pega o site inteiro.

## O que o Google premia e pune (2026)

- **Premia** a página feita para a pessoa: experiência própria, completa, que resolve sem a pessoa precisar procurar de novo ([Google](https://developers.google.com/search/docs/fundamentals/creating-helpful-content)).
- **Pune** o conteúdo em escala, desde março de 2024 ([PPC Land](https://ppc.land/scaled-content-abuse/)). Em 2026 apertou: agências relatam quedas de 30% a 80% em sites com muitas páginas de IA ou de modelo depois da atualização de março ([Digital Applied](https://www.digitalapplied.com/blog/scaled-content-abuse-google-march-update-ai-pages-decimated)); na de agosto, um site com 85% de páginas programáticas caiu no domínio inteiro ([GSQI](https://gsqi.com/marketing-blog/august-2026-google-spam-update-case-studies/)). Os números são de agências, não do Google.
- **Saúde pede mais cuidado:** experiência própria e autor identificável ([iPullRank](https://ipullrank.com/eeat-ymyl-ai-search)). A RXSync fica no que conhece (atendimento, agenda, WhatsApp, regras), nunca em orientação médica.

## Busca com IA

- Quando aparece o resumo de IA, o clique cai de cerca de 61% para 51%; "como fazer" e comparação seguram melhor (63% a 65%) que definição (44%) ([Indexed](https://www.joinindexed.com/studies/ctr-study-2026), 50 pesquisas).
- O ChatGPT citou o site do próprio fornecedor só 11,6% das vezes; o resto veio de blogs, listas e comparativos. As páginas citadas tinham lista, tabela de comparação e perguntas frequentes ([estudo DerivateX](https://norfolkdailynews.com/online_features/press_releases/study-chatgpt-cites-a-recommended-saas-tools-own-site-just-12-of-the-time/article_65f306ad-3a9b-5658-86b7-a8c5668c5a83.html)). Ser citado fora do site (listas de software, imprensa de SC, ACATE) pesa tanto quanto os guias. Os dois estudos são de quem vende SEO.

## O que a Contabilizei fez

Não fez uma página por serviço: guias para as dúvidas de quem tem empresa, seções por profissão, tabelas de consulta e calculadoras ([Blog da Contabilizei](https://www.contabilizei.com.br/contabilidade-online/)). Para a RXSync: guias por dúvida, seções por tipo de clínica só quando houver o que dizer, e a calculadora da página inicial como página própria.

## O que as clínicas pesquisam e onde há espaço

- **O maior desafio das clínicas é atrair paciente novo (33%)**, não as faltas (16%) ([Doctoralia, Panorama 2025](https://pro.doctoralia.com.br/blog/clinicas/desafios-das-clinicas-no-brasil)). 75% pagam anúncio e 85% usam o Instagram; 32% já usam IA e 40% pretendem ([Panorama 2026](https://medicinasa.com.br/doctoralia-panorana-2026/), conteúdo patrocinado).
- 77% dos usuários falam com empresas pelo WhatsApp, e 47% dos que têm conta comercial agendam por ele; o áudio é o recurso mais usado (80%) ([Opinion Box 2026](https://blog.opinionbox.com/pesquisa-whatsapp-no-brasil/)).
- 78% dos médicos usam IA; 37% se preocupam com os dados ([Afya e Conexa, 2026](https://oimparcial.com.br/noticias/2026/06/uso-de-inteligencia-artificial-cresce-na-saude-e-ja-faz-parte-da-rotina-de-78-dos-medicos-brasileiros/)).
- No Ceará, lembretes pelo WhatsApp baixaram as faltas da rede estadual de 35,5% para 23,2% ([O Povo](https://www.opovo.com.br/noticias/ceara/2025/12/02/faltas-de-pacientes-a-consultas-em-hospitais-do-ceara-caem-12-apos-lembretes-por-whatsapp.html); rede pública, não consultório).
- Médicos relatam mensagens de madrugada no WhatsApp pessoal e esgotamento ([Diário do Pará](https://diariodopara.com.br/dr-responde/whatsapp-vira-o-mais-novo-pesadelo-dos-medicos)); o CFM permite o WhatsApp com sigilo e sem substituir a consulta ([Parecer CFM 14/2017](https://sistemas.cfm.org.br/normas/arquivos/pareceres/BR/2017/14_2017.pdf)).
- Quem aparece hoje: nas pesquisas gerais, nomes grandes (Afya, Zenvia, Digisac); em "agendamento pelo WhatsApp", o guia mais visível é traduzido do México, sem CFM e com preços em dólar; sobre a Resolução CFM 2.454/2026, só escritórios e notícias. Ninguém explica o que muda no WhatsApp da clínica.

## Os assuntos

Lote 1 e lote 2: os 12 de [`docs/front/guias.md`](guias.md), nessa ordem. Por especialidade (dentistas, psicólogos, pediatras), só com conteúdo diferente de verdade e as regras de cada conselho. **Evitar:** WhatsApp oficial ou não oficial (concorrentes usam o tema contra quem não usa a conexão oficial, caso da RXSync; [exemplo](https://medicinasa.com.br/consulta-whatsapp)) e qualquer assunto clínico. Mais tarde, com mais clínicas, um estudo com números agregados e anônimos seria o conteúdo mais forte (cuidado com a LGPD).

## Formato e ritmo

- Molde: título com a pergunta; "revisado em" visível; resposta curta de 2 ou 3 frases logo no início; índice; seções curtas com passo a passo, telas da demonstração e tabela; a RXSync no meio do texto, onde resolve; 3 a 6 perguntas frequentes; chamada "Testar 7 dias grátis, sem cartão"; guias relacionados dentro do texto; assinatura "Equipe RXSync" ([Powered by Search](https://www.poweredbysearch.com/blog/b2b-saas-blog-design/)).
- Regras de texto: Resolução CFM 2.336/2023 (pode explicar como marcar, horários e valores; não pode prometer resultado), as frases da P9, número só com fonte (DEC-111); os guias de CFM e LGPD dizem que não são parecer jurídico. Conferir a situação da Resolução 2.454/2026 antes de escrever sobre ela (há notícias de contestação por entidades de saúde).
- Ritmo: Search Console antes (J-25); lote 1 em cerca de 2 guias por semana; meses 2 e 3, melhorar os que quase aparecem antes de escrever novos; todo mês, as mesmas 5 perguntas ao ChatGPT, Gemini e Perplexity; revisão de cada guia a cada 6 meses. A indexação leva cerca de uma semana ([AIOSEO](https://aioseo.com/pt-br/docs/how-long-does-it-take-for-my-content-to-appear-on-google/)); aparecer bem leva meses.

---

# Pesquisas

**As 13 pesquisas estão feitas (25/10/2026).** Cada resultado está guardado numa subaba desta aba, na versão mais nova, e foi conferido no código. Os prompts ficam abaixo só como registro, caso alguma precise ser refeita.

| Código | Pesquisa | Alimenta |
| --- | --- | --- |
| P1 | Design: fundamentos científicos · feita duas vezes em 25/10; subaba com a versão única | sistema de design de todas as telas |
| P2 | Design: linguagem visual de 2026 · refeita em 25/10; a segunda versão substituiu a primeira | sistema de design de todas as telas |
| P3 | Agenda médica no celular · feita em 25/10 | aba Agenda do painel |
| P4 | IA passando a conversa para uma pessoa · feita em 25/10 | Hoje e Assistente do painel |
| P5 | Primeiro dia, teste grátis e Resultados · feita em 25/10 | Hoje, Resultados, e-mails do teste |
| P6 | Concorrência no Brasil · feita em 25/10 | site e posicionamento |
| P7 | Landing page e planos · feita em 25/10 | site |
| P8 | SEO: Google e busca por IA · feita em 25/10 | site |
| P9 | CFM e LGPD aplicadas ao produto · feita em 25/10 | site, assistente, painel |
| P10 | WhatsApp: risco, API oficial e prospecção · feita em 25/10 | todo o produto e a prospecção |
| P11 | Mensagens ao paciente · feita em 25/10 | lembretes e avisos da assistente |
| P12 | Design: regras para cada tela · feita em 25/10 no Claude Code; subaba "P12 · Regras de design" (cores finais, Âncora, ondas, componentes) | junta P1 e P2 com o Âncora; vale para todas as ondas |

**P13 · Organização e disposição de cada tela** · feita em 25/10; subaba "P13 · Organização das telas". Alimenta a aba Telas: confirmou os moldes, acrescentou o oitavo (Folha) e as regras de disposição.

**P14 · Guias do site: conteúdo e SEO** · feita em 27/10, no chat do Jean (seção "P14" acima). Alimenta a seção Guias do site (DEC-172) e o [`docs/front/guias.md`](guias.md).

As pesquisas foram cruzadas umas com as outras (a P6 e a P9 mudaram a P7; a P9 mudou a P11; a P12 corrigiu as cores da P2; a P13 corrigiu os moldes da aba Telas). Quando duas discordam, vale a mais nova, e a decisão está anotada na subaba dela.

## P1. Design: fundamentos científicos

```
[P1] Pesquisa para a RXSync, um SaaS de Florianópolis que dá às clínicas uma assistente de IA no WhatsApp, com um painel para o médico e a secretária (celular, iPad e computador), uma central para o dono da empresa e um site. O público é médico, exigente e com pouco tempo. Queremos o design mais profissional possível, baseado em evidência, não em gosto.

Pesquise o que a ciência e a pesquisa de usabilidade dizem (estudos, Nielsen Norman Group, Baymard, WCAG 2.2 e APCA, pesquisa de leitura e de percepção, rastreamento do olhar) sobre:
1. Tipografia de tela: tamanho mínimo no celular, altura de linha, largura da linha, peso, números tabulares, fontes para interface (compare Inter e Figtree, que já usamos, com as alternativas).
2. Cor: contraste (WCAG 2.2 e APCA), quantas cores uma interface deve ter, cor para estado (erro, aviso, sucesso), daltonismo, modo claro e escuro.
3. Espaço e hierarquia: grade, escala de espaços, densidade de informação para quem usa todo dia e para quem usa raramente.
4. Carga cognitiva e decisão: lei de Hick, lei de Fitts, divulgação progressiva, quantas opções por tela, reconhecimento contra lembrança. Separe o que é comprovado do que é mito (por exemplo, o "7 mais ou menos 2").
5. Toque: tamanho do alvo, zona do polegar, ações perigosas longe da ação principal.
6. Números e gráficos: como mostrar indicadores para leitura rápida (Tufte, Few, pesquisa de visualização).
7. Movimento: quando animação ajuda, durações, redução de movimento.
8. Confiança e estética: o efeito estética-usabilidade e o que faz uma interface parecer confiável em saúde e finanças.

Abra as páginas e cite os links. Para cada item, separe o que é estudo do que é opinião de designer, e diga quando não achou fonte.

Devolva: (A) as regras com número (exemplo: "texto do corpo no celular: no mínimo 16 px"), cada uma com a fonte; (B) o que é mito e não deve guiar decisões; (C) as 10 regras mais importantes para um painel de clínica usado no celular. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P1]". Português simples, sem código.
```

## P2. Design: linguagem visual de 2026

```
[P2] Pesquisa para a RXSync, um SaaS de Florianópolis que dá às clínicas uma assistente de IA no WhatsApp, com painel para o médico e a secretária, uma central para o dono e um site. Queremos uma cara limpa e premium, puxada para fintech, porque médico tem bom gosto.

Pesquise como os melhores produtos estão desenhados hoje (2026) e o que eles têm em comum:
1. Fintech: Nubank, Mercury, Ramp, Stripe, Revolut, Wise, Inter, C6.
2. Ferramentas de trabalho muito bem desenhadas: Linear, Notion, Raycast, Arc, Vercel, Things.
3. Saúde: Doctolib, One Medical, Oscar, Zocdoc e os sistemas brasileiros de clínica.
4. Produtos com IA dentro: como mostram o que a IA fez e como o humano assume.
5. Sistemas de design públicos: Apple, Material 3, Vercel Geist, Radix, Shopify Polaris, Atlassian.

Para cada um, diga o que copiar: tipografia, uso de cor, espaços, cartões, tabelas, números, ícones, estados vazios, ilustração ou nenhuma, modo escuro, microinterações. Separe o que é tendência passageira do que é padrão que vai durar. Abra as páginas e cite os links (blogs de design das empresas, análises, galerias como Mobbin).

Devolva: (A) os 8 a 12 traços que fazem uma interface parecer premium e confiável em 2026, cada um com exemplos e links; (B) o que evitar (o que envelhece rápido ou parece barato); (C) uma direção visual para a RXSync em uma página: personalidade, tipografia, paleta (uma cor de marca e as cores de estado), formas, ícones, números e tom, com o porquê de cada escolha. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P2]". Português simples, sem código.
```

## P3. Agenda médica no celular

```
[P3] Pesquisa para a RXSync (assistente de IA no WhatsApp para clínicas, com um painel onde a secretária e o médico veem a agenda no celular, no iPad e no computador). Pesquise como os melhores apps de agenda de clínica e de agendamento montam a agenda: Doctoralia, iClinic, Feegow, Clinicorp, Jane App, Cliniko, Cal.com, Google Agenda, Fantastical. Compare: visão do dia e da semana, criar consulta, remarcar, cancelar, bloquear horário, encaixe, filtro por médico, estado da consulta (confirmada, paga, chegou, faltou), o que aparece na própria linha e o que fica dentro da consulta. Abra as páginas (guias de ajuda, vídeos oficiais, análises) e cite os links.

Devolva: os padrões que se repetem entre os melhores, o que copiar para a RXSync e o que evitar, separando celular, iPad e computador. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P3]". Português simples, sem código.
```

## P4. IA passando a conversa para uma pessoa

```
[P4] Pesquisa para a RXSync: uma assistente de IA atende os pacientes da clínica no WhatsApp. Quando o paciente pede uma pessoa ou tem urgência, a equipe recebe um aviso no WhatsApp e responde pelo WhatsApp da clínica, e a IA fica em silêncio por algumas horas. Hoje o painel da clínica não mostra nada disso.

Pesquise como os melhores produtos fazem a passagem da IA para o humano e de volta (Intercom Fin, Zendesk AI, Sierra, Decagon, Ada e bots de saúde) e o que a pesquisa diz sobre confiança em IA (Google PAIR, Nielsen Norman Group, Microsoft HAX Toolkit). Abra as páginas e cite os links.

Devolva: como mostrar "um paciente precisa de você", como a equipe assume e devolve a conversa, como o médico confere o que a IA fez e quando pausar, separando o que precisa de tela e o que pode continuar no WhatsApp. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P4]". Português simples, sem código.
```

## P5. Primeiro dia, teste grátis e Resultados

```
[P5] Pesquisa para a RXSync (assistente de IA no WhatsApp para clínicas, com teste grátis de 7 dias sem cartão, onboarding em 6 etapas, conexão do WhatsApp por QR e um painel com uma tela Hoje e uma tela de Resultados). A pergunta é uma só: como fazer a clínica perceber rápido que a RXSync vale o que custa.

Duas partes:
1. Ativação: o que faz um cliente B2B chegar rápido ao "funcionou" e virar assinante. Listas de primeiros passos, estados vazios, e-mails do teste, o momento de pedir o pagamento. Use dados de empresas e estudos (Appcues, Userpilot, ProfitWell, OpenView, Reforge, Nielsen Norman Group) e exemplos de SaaS conhecidos.
2. Valor: quais indicadores importam para quem administra consultório e clínica (faltas, ocupação da agenda, novos pacientes, retorno, receita, tempo da secretária) e como painéis de SaaS mostram o valor do produto ("quanto a IA economizou").

Abra as páginas e cite os links; separe dados de opinião.

Devolva: (A) o que mostrar no primeiro dia do painel; (B) a sequência ideal dos 7 dias do teste; (C) os 5 a 8 números da tela Resultados, como mostrar cada um e quais aparecem na tela Hoje; (D) os 3 números para a RXSync medir se o teste funciona. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P5]". Português simples, sem código.
```

## P6. Concorrência no Brasil

```
[P6] Pesquisa para a RXSync (assistente de IA no WhatsApp para clínicas, com agenda, lembretes, lista de espera, link de pagamento, leitura de documentos e painel; base em Florianópolis; planos Essencial, Gestão Inteligente e Enterprise). Ache quem vende algo parecido no Brasil: assistentes de IA e chatbots de WhatsApp para clínicas e consultórios, e os sistemas de gestão de clínica que têm isso dentro.

Para cada um: preço, o que promete, teste grátis, se usa a API oficial do WhatsApp, avaliações (Reclame Aqui, Google, lojas de apps) e do que os clientes reclamam. Abra as páginas e cite os links.

Devolva: (A) uma tabela comparativa; (B) onde a RXSync pode se diferenciar; (C) o que o site deve destacar e o que nunca deve prometer. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P6]". Português simples.
```

## P7. Landing page e planos

```
[P7] Pesquisa para o site da RXSync (rxsync.com.br): assistente de IA no WhatsApp para clínicas, com um teste da assistente na própria página, três planos (Essencial, Gestão Inteligente e Enterprise) e teste grátis de 7 dias sem cartão.

Duas partes:
1. Landing page: o que faz uma página B2B converter, com dados (CXL, Baymard, Unbounce, Nielsen Norman Group) e exemplos de SaaS de saúde e de IA. Ordem das seções, título, prova social, demonstração ao vivo, chamada para o teste, velocidade, celular. Considere o público médico (desconfiança de IA, pouco tempo).
2. Planos e preço: quantos planos, plano em destaque, mensal contra anual, tabela de comparação, e como mostrar um recurso do plano superior dentro do produto sem irritar (no lugar onde seria usado, uma vez, com o benefício). Use dados (Price Intelligently, OpenView) e exemplos.

Abra as páginas e cite os links; separe dados de opinião.

Devolva: (A) a estrutura ideal da página, seção por seção; (B) como montar a parte de planos; (C) as regras do upgrade dentro do painel; (D) o que testar primeiro e o que tirar. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P7]". Português simples, sem código.
```

## P8. SEO: Google e busca por IA

```
[P8] Pesquisa para o site da RXSync (rxsync.com.br, hospedado no GitHub Pages, páginas em HTML puro, sem servidor próprio): assistente de IA no WhatsApp para clínicas, começando por Florianópolis.

Duas partes:
1. Google: quais termos as clínicas buscam (secretária virtual, agendamento automático pelo WhatsApp, chatbot para clínica e outros), volume aproximado, quais páginas e conteúdos valem a pena, SEO local e o que dá para fazer num site estático.
2. Busca por IA: como aparecer quando alguém pergunta ao ChatGPT, ao Gemini, ao Perplexity ou ao Google com IA qual a melhor assistente para clínica (dados estruturados, menções em outros sites, llms.txt). Separe o que tem evidência do que é aposta.

Abra as páginas e cite os links. Considere as regras de publicidade médica do CFM no conteúdo.

Devolva: as 10 ações em ordem de impacto e esforço, e a lista das páginas de conteúdo que valem a pena criar. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P8]". Português simples, sem código.
```

## P9. CFM e LGPD aplicadas ao produto

```
[P9] Pesquisa para a RXSync: uma assistente de IA atende os pacientes da clínica no WhatsApp (marca consultas, tira dúvidas, manda link de pagamento, lê fotos e PDFs, faz pesquisa de satisfação, convida para retorno); a clínica vê tudo num painel; o site vende isso para médicos.

Pesquise:
1. A resolução do CFM sobre publicidade médica (2.336/2023) e o que ela muda no site da RXSync, nos depoimentos de médicos e no que a assistente pode dizer em nome da clínica.
2. Regras do CFM e dos conselhos sobre cobrança antecipada de consulta e sobre IA no atendimento ao paciente.
3. A LGPD para dados de saúde: o que pode aparecer na tela do painel, no WhatsApp, nos e-mails e nas notificações; o que a ANPD já disse sobre IA e saúde.

Abra as páginas (textos oficiais primeiro) e cite os links.

Devolva: o que é obrigatório, o que é proibido e o que mudar no site, na assistente e no painel, em três listas. Marque o que precisa de advogado; isto não é parecer jurídico. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P9]". Português simples.
```

## P10. WhatsApp: risco, API oficial e prospecção

```
[P10] Pesquisa para a RXSync, que conecta o WhatsApp de cada clínica pela Evolution API (WhatsApp não oficial, por QR code) para uma assistente de IA atender os pacientes. A RXSync também tem pronta, e desligada, uma prospecção ativa: uma IA manda mensagem pelo WhatsApp a clínicas achadas na busca do Google e conversa com quem responde.

Pesquise:
1. O risco real de bloqueio de números que usam API não oficial em 2026, e o que aumenta ou diminui esse risco.
2. A API oficial da Meta (WhatsApp Business Platform): preço por mensagem no Brasil, exigências, modelos de mensagem, o que muda para o atendimento e para os lembretes; e se a "coexistência" (usar o app e a API no mesmo número) já funciona no Brasil.
3. Prospecção: o que a LGPD e a ANPD dizem sobre mensagem comercial B2B a quem não pediu (legítimo interesse, dados públicos de empresa, como sair da lista), as regras do WhatsApp sobre isso, e o que funciona com médicos (primeira mensagem, quantidade por dia, horário, taxa de resposta).
4. O que empresas parecidas fizeram.

Abra as páginas e cite os links.

Devolva: (A) o tamanho do risco para as clínicas e para a prospecção; (B) o custo de migrar para a API oficial por clínica e quando vale migrar; (C) as regras para ligar a prospecção com segurança. Isto não é parecer jurídico. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P10]". Português simples.
```

## P11. Mensagens ao paciente

```
[P11] Pesquisa para a RXSync: uma assistente de IA manda aos pacientes da clínica, pelo WhatsApp, lembretes de consulta, link de pagamento, oferta de vaga da lista de espera, pesquisa de satisfação, convite de retorno e convite para quem sumiu.

Pesquise o que os estudos dizem sobre:
1. Lembretes que reduzem faltas: quando mandar, quantos, com ou sem pedido de confirmação, com ou sem pagamento antecipado.
2. Lista de espera e vagas de última hora: o que faz o paciente aceitar.
3. Pesquisa de satisfação e pedido de avaliação no Google: quando e como perguntar.
4. Convites de retorno e reativação: frequência que não irrita.
5. O tom que o paciente aceita de uma IA, e se ela deve dizer que é uma IA.

Use estudos médicos (PubMed, revisões sistemáticas) e dados de empresas. Abra as páginas e cite os links; separe estudo de opinião.

Devolva: a sequência ideal de mensagens, com horários e um exemplo de texto para cada uma, e o que testar. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P11]". Português simples.
```

## P13. Organização e disposição de cada tela

Num chat novo com a pesquisa avançada ligada. **Cole junto o conteúdo da aba "Telas"** (exportada como Markdown), porque a pesquisa parte dela.

```
[P13] Pesquisa para a RXSync, um SaaS de Florianópolis que dá às clínicas uma assistente de IA no WhatsApp e um painel onde o médico e a secretária veem a agenda e os pacientes e configuram a assistente e a conta (celular primeiro, também iPad e computador). O painel tem cerca de 120 ações. Vamos fazer o rebranding de tudo o que existe, sem criar recurso novo: só nova aparência e nova organização (no máximo botões ou organizações simples). Colado abaixo está o mapa de como cada tela do painel está montada hoje, os 9 problemas de organização encontrados e uma proposta de 7 moldes de tela (Início, Lista, Item, Índice de ajustes, Página de ajuste, Passos, Relatório), com a ordem dos blocos de cada tela.

Objetivo: confirmar ou corrigir essa proposta com as melhores referências, para que cada tela tenha ordem e organização visual e nada fique "cada coisa num canto". Não é sobre cor nem fonte; é sobre o que vai onde, em que ordem e com que agrupamento.

Pesquise:
1. Moldes de página dos sistemas de design públicos: Apple Human Interface Guidelines (listas, ajustes, folhas, barras), Material 3 (layouts canônicos: lista e detalhe, painel de apoio, feed), Shopify Polaris (modelos de página: índice, detalhe, ajustes), Atlassian, GOV.UK Design System ("uma coisa por página", padrões de formulário), IBM Carbon.
2. O que a Nielsen Norman Group e a Baymard dizem sobre: hierarquia visual, agrupamento (proximidade, região comum), páginas de configurações, quantos níveis de navegação, abas contra listas com seta, onde fica a ação principal, ações destrutivas, menus "Mais" (⋯), formulários longos (uma página, seções ou passos), salvar sozinho contra botão Salvar.
3. Como apps bons organizam telas parecidas: os Ajustes do iPhone, o app do Nubank, o Linear, o Stripe Dashboard, o Jane App, o Google Agenda. Use galerias de telas reais (Mobbin) quando possível.
4. Os princípios da Gestalt aplicados a interface, separando o que tem estudo do que é regra de designer.

Abra as páginas e cite os links. Separe estudo, guia oficial e opinião.

Devolva: (A) os 7 moldes estão certos? Falta algum, sobra algum, algum deve juntar? (B) para cada molde, a ordem dos blocos de cima para baixo e o que muda entre celular, iPad e computador, com a referência que sustenta; (C) as regras de disposição que valem para todas as telas (as 9 propostas, corrigidas ou completadas); (D) para cada tela da tabela "Onde fica cada tela do painel novo", o que você mudaria na ordem dos blocos, só onde houver motivo; (E) os 5 erros de organização mais comuns em painéis de SaaS e como evitá-los; (F) os mesmos 7 moldes servem também para as outras partes que vão passar pelo rebranding (o site, as telas de contratação e onboarding, a central do dono, com muitas tabelas e números, e a demonstração por link)? O que muda em cada uma. Termine com um resumo de até 10 linhas, em ordem de importância. Comece a resposta com "[P13]". Português simples, sem código.
```

## P12. Design: regras para cada tela

No **Claude Code**, porque precisa ler os repositórios. Cole junto o conteúdo das subabas P1 e P2.

```
[P12] Você vai transformar duas pesquisas de design (P1, fundamentos científicos, e P2, linguagem visual de 2026, coladas abaixo) e as decisões do dono em regras visuais para TODAS as telas da RXSync. Leia os repositórios BlushingMoonlight/rxsync e BlushingMoonlight/rxsync-sistema, principalmente docs/mapa/central-design.md (o sistema de design "Âncora", que vai virar o sistema único). Não mude nada nem abra PR nem Issue: só responda.

O que vai passar pelo rebranding, em ondas: 1) o painel da clínica (autoedicao.html); 2) o site (index, privacidade, termos); 3) a entrada e a saída da clínica (contratar, onboarding, conectar, teste.html, conta-excluir); 4) a Central (central/), mantendo a organização de seções; 5) a demonstração por link (demo/clinica/: entrada, central da demo, escopo e manual; o app do paciente dentro dela não muda); 6) os e-mails que o n8n envia.

Decisões já tomadas pelo dono:
- É rebranding do que existe, sem recurso novo: só aparência e organização (no máximo botões ou organizações simples).
- Branco predominante. Nada de áreas grandes em cor escura: o cabeçalho escuro do painel e o menu lateral escuro da Central viram claros.
- A cor de destaque é a do logo (petróleo, perto de #0A5148), só no botão principal, no link e no item selecionado. O verde fica só para "deu certo".
- Fonte Inter no painel e na Central, pesos até 600; a Figtree pode ficar só nos títulos do site.
- Modo claro sempre; o escuro só aparece se a pessoa escolher.
- Contraste: WCAG 4,5:1 e APCA Lc 75 no texto do corpo; 3:1 em bordas de campo e ícones. Alvos de toque de 44 a 48 px. Nenhum texto abaixo de 12 px.
- Três cores sugeridas pela P2 já foram reprovadas no contraste: o âmbar #B4741A como texto, a borda #E3E7E8 em campos e o cinza #5E676E sobre o fundo #F7F8F8.

Limites técnicos: HTML, CSS e JavaScript puro no GitHub Pages; fontes e ícones hospedados no próprio site (já temos Inter, Figtree e Lucide); regra de segurança (CSP) estrita, sem nada de fora; celular primeiro; e-mails com os limites dos programas de e-mail.

Devolva: (A) as cores finais, cada uma com o nome, o uso e o contraste medido nas duas medidas, no claro e no escuro opcional; a escala de tipografia; os espaços; os cantos; as bordas e as sombras; (B) o que muda no Âncora, item por item, com o porquê vindo de P1, P2 ou das decisões; (C) as regras para cada onda (painel, site, entrada, Central, demonstração, e-mails), dizendo o que é igual em todas e o que muda; (D) a lista de componentes com os estados de cada um (normal, foco, desativado, erro, carregando); (E) quais regras dá para conferir automaticamente no verificar_site.mjs e nos testes de tela; (F) como medir no piloto se ficou melhor que hoje (a aba Pente fino tem as medidas de hoje). Comece a resposta com "[P12]". Português simples, sem código.
```
