# Refino visual do Âncora: pesquisa, diagnóstico e proposta

O que é: a pesquisa e a proposta para dar ao site, ao painel e à Central o acabamento de um produto pensado por meses
(confiança, cuidado, seriedade médica, simplicidade). Para quem: o Jean (que aprova) e a sessão que aplica, uma etapa
por vez. O Jean respondeu as 10 perguntas e decidiu o **plano enxuto** em 12/12/2026 (DEC-367, seção 7): só os
acabamentos necessários, bons e fáceis. A **etapa 0 saiu** (o Âncora refinado no `tokens.css`, a Figtree fora e o
conferidor de SEO e velocidade na CI do `rxsync`), e a **etapa 1 saiu** (a página inicial no Âncora, sem paleta
própria), a **etapa 2 saiu** (as outras páginas e o modelo dos guias), a **etapa 3 saiu** (o painel da clínica) e a
**etapa 4 saiu** (a Central, a limpeza final e o `metodo.md` no estado de depois): o **acabamento está concluído**
(seção 8). O estado do WhatsApp repetido em Hoje ficou como está, por decisão do Jean (o 2º passo do tour aponta para
ele).

**Isto é ajuste fino do design atual, não redesenho.** Os mesmos textos, as mesmas seções, a mesma ordem, os mesmos
endereços, as mesmas funções, os mesmos moldes (A a H) e a mesma árvore. Muda só o acabamento: tipografia, escala,
espaço, cor, borda e raio, sombra, ícones, estados, foco e movimento. O Âncora continua sendo **um sistema só** para os
três; a proposta foi uma evolução dele (as pranchetas `rxsync/_pranchetas/refino/` saíram na limpeza da etapa 4).

- Data: 12/12/2026 (horário de Brasília). "Lido" = a página abriu e eu li o trecho citado; "não abriu" = está listado
  na seção 1.9. Nada de número, estudo ou nome inventado; fonte sem data fica sem data.
- Método: `docs/front/metodo.md` (fluxo, encaixe, só então o visual). O fluxo de cada tela aparece aqui como
  diagnóstico (seção 5) e é conferido de novo dentro da etapa dela. Parte da pesquisa já existia e não foi refeita: `pesquisa-design.md` (concorrentes, WCAG
  2.2, Apple, Material, GOV.UK, Atlassian, NN/g, regras do CFM); aqui entra o que faltava para o **acabamento**.
- Pranchetas: `rxsync/_pranchetas/refino-site-inicio.html`, `refino-painel-hoje.html`, `refino-central-hoje.html` (cada
  uma com "hoje" e "refinado" lado a lado), mais `_pranchetas/refino/*.css` (a proposta em CSS); saíram na limpeza da
  etapa 4, com o acabamento já aplicado (estavam no histórico do git do `rxsync`, apagado depois de 29/12/2026, DEC-514). Capturas (390, 820 e 1024 px, dados
  inventados): ficavam no ramo `capturas-refino-visual`, que saiu em 27/12/2026.

## 1. A pesquisa, com as fontes

### 1.1 O que as pessoas julgam e quanto pesa (estudos)

| Fonte | O que li | O que mostra | Limite |
| --- | --- | --- | --- |
| Stanford Web Credibility Guidelines (credibility.stanford.edu/guidelines) | as 10 diretrizes, baseadas em 3 anos e mais de 4.500 pessoas | a 6ª diz "projete para parecer profissional", citando layout, tipografia, imagens e **consistência**; a 10ª, "evite erros de qualquer tipo, por menores que pareçam": erro e link quebrado pesam mais que se imagina; a 9ª, contenção com promoção e pop-ups | a página dá só o número do total de participantes |
| Sillence, Briggs, Fishwick e Harris, "Trust and mistrust of online health sites", CHI 2004 (hci.rwth-aachen.de, PDF) | método, amostra, resultados | em sites de saúde, **design foi 94% dos comentários de rejeição** e conteúdo 6%; citados: layout complexo e carregado, cor sem graça, letra miúda, texto demais, pop-ups, visual "corporativo" | 15 mulheres de 41 a 60 anos, num café de Newcastle: estudo pequeno e de uma população só; serve como direção, não como porcentagem do RXSync |
| Robins e Holmes, "Aesthetics and credibility in web site design", 2008 (PDF) | método e resultado | o mesmo conteúdo, com tratamento visual alto, teve credibilidade maior (1,05 contra 0,55 numa escala de -7 a +7) em 19 de 21 pares | 20 participantes, 21 páginas de uma busca; amostra de conveniência |
| Google Research, "Users love simple and familiar designs" (Tuch et al., 2012) | o resumo no blog | beleza percebida se forma em 17 a 50 ms; **complexidade visual alta reduz a beleza**, e design pouco familiar é julgado mais feio mesmo quando simples | resumo do blog; o artigo completo não abriu (seção 1.9) |
| NN/g, "Aesthetic-usability effect" | o artigo | Kurosu e Kashimura (1995): 252 pessoas, 26 telas de caixa eletrônico; a beleza correlacionou mais com a facilidade **percebida** que com a real. Cuidado: a beleza pode **esconder** problema de uso | estudo de 1995 em caixa eletrônico; o próprio NN/g pede conferir o que a pessoa faz, não só o que diz |
| NN/g, "Proximity" (Gestalt) | o artigo | aproximar o que se relaciona e afastar o que não; título mais perto do texto que ele introduz que do bloco anterior; rótulo perto do campo; refazer os agrupamentos no celular | é princípio, sem número |

**O que isso quer dizer para o RXSync (e o que não quer):** a cara de cuidado é decidida em segundos, por **simplicidade,
familiaridade e consistência**, e o erro pequeno derruba a confiança; em saúde, o visual pesa muito. Não prova que "mais
bonito vende mais": os estudos medem confiança percebida em amostras pequenas. Por isso a proposta corta complexidade e
inconsistência em vez de acrescentar efeito.

### 1.2 Guias públicos de fundamentos

| Fonte | O que li | Regra que tiro |
| --- | --- | --- |
| Apple HIG, Typography | iOS: padrão 17 pt, mínimo 11 pt; "evite pesos leves"; "minimize o número de fontes, misturar demais atrapalha a hierarquia e deixa a interface incoerente"; hierarquia por peso, tamanho e cor; o sistema ajusta o espaçamento entre letras (tracking) em cada tamanho | uma família só; tracking por tamanho (grande aperta, pequeno abre); pesos de 400 a 600 |
| Apple HIG, Motion | movimento com propósito, "não por enfeite"; feedback breve e preciso; evitar movimento em interação frequente; deixar cancelar | animação só onde informa; nada no que se toca todo dia além do feedback |
| Material 1, "Duration & easing" | mobile cerca de 300 ms (entra 225, sai 195, tela cheia 375; acima de 400 parece lento); desktop 150 a 200 ms; curvas padrão (0,4/0/0,2/1), desaceleração (0/0/0,2/1) para entrar, aceleração (0,4/0/1/1) para sair; mais longe, mais longo | quatro tempos e três curvas (seção 3.1) |
| IBM Carbon, Motion | movimento "produtivo" (botões, listas, tabelas) discreto e rápido, "expressivo" só nos momentos grandes; 70, 110, 150, 240, 400 ms; microinteração de 90 a 120 ms, ease-out na entrada do usuário | painel e Central = produtivo (até 240 ms); só o site pode ter um momento expressivo, e nunca acima de 300 ms |
| Atlassian, Elevation | cinco níveis; **borda e espaço agrupam melhor que elevação**; "raised" com parcimônia, no máximo um foco por tela; "overlay" para o que flutua (menus, janelas, botão flutuante), sem vários botões flutuantes lado a lado; no escuro, a sombra some e a superfície mais clara carrega a altura | mantém cartão sem sombra; sombra só no que flutua (seção 3.4) |
| WCAG 2.2, 2.4.11 Foco não escondido (AA) | o critério e a explicação | o item com foco não pode ficar **todo** coberto por cabeçalho, rodapé ou aviso fixo; sobra margem de rolagem. É exatamente o caso do botão flutuante do painel e da Central e do aviso de cookies do site |
| GOV.UK, escalas de tipo e de espaço | corpo 19/25 px; 16/20, 24/30, 36/40, 48/50; espaço em degraus fixos (0, 5, 10, 15, 20, 25, 30, 40, 50, 60 px), com 0 a 3 iguais em todas as telas | poucos degraus, sempre os mesmos; o Âncora já tem a base de 4 px e só ganha dois degraus de seção |
| Stripe, "Designing accessible color systems" | por que sair do HSL para um espaço perceptual (CIELAB); em escalas assim, **5 degraus de distância dão contraste de texto e 4 dão de ícone e texto grande** | o Âncora tem poucas cores por função; a regra de degraus serve quando a paleta crescer (não se propõe cor nova de marca agora) |
| Linear, "How we redesigned the Linear UI" | cabeçalhos em Inter Display e o resto em Inter; temas de 98 variáveis para 3 (base, acento, contraste); alinhamento vertical e horizontal de rótulos, ícones e botões na navegação para reduzir ruído; navegação **fora do escopo** do refino para não mudar o comportamento | prova pública de que um refino de acabamento é possível sem mexer na navegação; e de que **ajustar a tipografia da própria Inter para títulos** (em vez de outra fonte) é caminho conhecido |
| Doctolib, "How we design forms" (saúde, B2B) | rótulo **fora** do campo e sempre visível; campos agrupados, margens e espaços iguais; validação no momento certo, não só depois do "Avançar"; texto neutro e maduro; o raro escondido sob demanda | o Âncora já faz isto; serve de conferência para os formulários do contratar e do painel |
| Baymard, "Mobile forms: avoid inline labels" | rótulo que some ao digitar faz a pessoa perder o contexto e até desistir; usar rótulo separado e visível em formulários de 3 campos ou mais; placeholder só para exemplo de formato | conferir contratar, onboarding e painel: rótulo sempre visível |
| web.dev, limites dos Core Web Vitals | LCP até 2,5 s, INP até 200 ms, CLS até 0,1 (no percentil 75) | **o visual pode mexer na nota de velocidade do site**; é o motivo do bloqueio de SEO na seção 6 |

### 1.3 Referências de produto no acabamento

Só o que as páginas dizem; nenhum painel foi aberto por dentro (exigiria conta).

- **Linear** (acima): um refino público e documentado, com critério (contraste, alinhamento, densidade).
- **Doctolib** (saúde): os princípios de formulário acima; a página dos "design system" deles não abriu com conteúdo.
- **Concorrentes de gestão de clínica e de atendimento por WhatsApp** (Doctoralia, iClinic, Ninsaúde, Clinicorp, Simples
  Dental, respond.io, Kommo e outros): já analisados em `pesquisa-design.md`, seção 1. Daquela pesquisa vale aqui: preço
  visível, uma chamada, prova com origem; nenhum deles tem regra de tokens tão clara quanto o Âncora.
- **Nada foi copiado:** as fontes dão princípios (medidas, tempos, regras). Nenhuma marca, tela ou paleta é reproduzida.

### 1.4 Boas práticas por parte (e de onde vêm)

| Parte | O que a pesquisa sustenta | Fonte |
| --- | --- | --- |
| Site de venda e landing | primeira impressão em milissegundos: simplicidade e ar conhecido; sem pop-up atrapalhando o primeiro olhar; contato e organização reais visíveis; erro pequeno derruba confiança; uma chamada | Tuch (Google), Stanford 5, 9 e 10; ordem da P7 e uma chamada, em `metodo.md` regra 21 |
| Páginas de preço e contratação | rótulo visível, grupos curtos, validação no tempo certo, uma coluna | Baymard, Doctolib, `metodo.md` regras 18 e 19 |
| Guias (texto longo) | linha de leitura confortável, hierarquia por peso e espaço, título perto do que introduz, sem JavaScript | NN/g proximidade, Apple (hierarquia), `pesquisa-design.md` 3.3 (linha de até cerca de 70 caracteres). **Não li um estudo específico de leitura de artigo longo**: o que vale aqui é a base de tipografia; fica a lacuna anotada |
| Painel da clínica | hierarquia por peso e tamanho, rótulo e campo juntos, movimento produtivo, borda em vez de sombra para agrupar, flutuante que não cobre o conteúdo | Apple, Atlassian, Carbon, WCAG 2.4.11, Doctolib |
| Central (painel do Jean, denso) | densidade igual na tela, alinhamento de rótulos e ícones, alarme só onde pede ação (contador vermelho só em Hoje: é uma decisão de acabamento apoiada em "um aviso por vez", `metodo.md` regra 3, não em estudo) | Linear (alinhamento e densidade), `metodo.md` |

### 1.5 O que a pesquisa diz sobre sombra (o pedido do Jean)

Atlassian: borda e espaço são o jeito padrão de agrupar; elevação só para o que flutua ou para **um** foco por tela.
Carbon e Material pedem movimento e superfície no mesmo sentido (no escuro, quem carrega a altura é a superfície, não a
sombra). **Conclusão: manter cartão sem sombra** (o Âncora acerta) **e mudar só a sombra do que flutua** (botão
flutuante, menu, janela, cartão sobre o celular do topo): de uma camada pesada (`0 12px 32px / 18%`) para duas camadas
leves. A escolha das duas camadas é de acabamento e foi conferida **só visualmente** nas pranchetas; não há estudo que a
sustente além do princípio acima.

### 1.6 Escuro

O Âncora só entra no escuro por escolha da pessoa e a proposta mantém (`metodo.md`, regra 11). A sombra some no escuro e
a borda carrega (Atlassian), o que o Âncora já faz (`--sombra-*: none`).

### 1.7 Imagens e ícones

Os prints do painel com clínica inventada (DEC-350); a página inicial não tem mais foto de banco (DEC-497). Ícones: um
conjunto só, de traço, alinhado ao peso do texto (a nota do HIG sobre símbolos e pesos de letra). Estudo específico de
ícones **não li**; a proposta se limita a padronizar tamanho (20 px) e traço, o que se confere no diagnóstico.

### 1.8 O que o Jean pediu e a pesquisa não fecha

Não há estudo que diga qual "petróleo" transmite mais confiança. A cor da marca fica (contraste de 9,2:1, já medido).

### 1.9 O que não consegui abrir

Registrado para não parecer lido: o artigo completo da Tuch et al. (Google, PDF pediu aprovação de acesso); o NN/g
"Animation duration" (erro do servidor nas duas tentativas); o Baymard sobre formulário em várias colunas e o critério
2.5.8 da WCAG (pediram aprovação de acesso; o 2.5.8 já consta em `pesquisa-design.md` 3.1); o texto sobre superfície por
tom do Material 3 (a página só carrega com JavaScript); a página de sombras do Polaris (redirecionou); Lindgaard et al.
2006 ("50 milissegundos"), só o título apareceu na busca. Nenhuma conclusão acima depende deles.

## 2. Diagnóstico do que existe hoje

Medido por script no Chrome (Playwright) com o site servido localmente e as telas do painel e da Central com o servidor
**simulado** (clínica "Clínica Exemplo", nomes abreviados, nada real). Capturas a 390, 820 e 1024 px no ramo
`capturas-refino-visual` (pasta `hoje/`), que saiu em 27/12/2026.

### 2.1 Números

| Medida (textos visíveis) | Home | Preços | Um guia | Hoje da Central |
| --- | --- | --- | --- | --- |
| tamanhos de letra diferentes | **24** | 10 | 11 | 6 |
| raios de canto diferentes | **14** | 6 | 2 | 8 |
| cores de texto diferentes | 8 | 5 | 4 | 5 |
| sombras diferentes | 3 | 3 | 1 | 1 |
| título (h1) | 53 px, Figtree, -0,03em | 48 px | 40 px | 24 px, Inter |

Também na home: tamanhos quebrados (11, 13,5, 14,5, 15, 15,5, 17, 19 px), 4 textos de 11 px (a regra é nada abaixo de
12 px), peso 700 em botões e 800 em números e preços no CSS da página (a regra é até 600), e transições de 350 e 400 ms
no celular e nos cartões flutuantes do topo (a regra é até 300 ms). A home tem a **própria paleta** no `<style>` da
página (`--brand`, `--navy`, `--ink`, `--r-xl` de 24 px, três sombras), separada do `tokens.css`: é a causa de ela
parecer outra família que o painel. Central e painel já são disciplinados (6 tamanhos de letra na Central).

### 2.2 O que dá a cara de amador, e a regra que resolve

| Onde | O que se vê (captura) | Regra da pesquisa |
| --- | --- | --- |
| Home, topo | o cartão "Resposta em segundos" **cobre o nome da conversa** no aparelho; na primeira visita o aviso de cookies cobre o botão principal (a 1024 × 844) | Stanford 9 e 10 (pop-up, erro pequeno); Sillence (pop-up); WCAG 2.4.11 |
| Home, título | duas cores no mesmo título e 5 linhas a 1024 px; um título display em Figtree com o resto em Inter | Tuch (simplicidade); Apple (uma família) |
| Home, conversa de exemplo | balões em verde de WhatsApp e fundo bege fora da paleta; grade de pontos no fundo | Tuch (complexidade); consistência (Stanford 6) |
| Home, escala | 24 tamanhos e 14 raios | consistência (Stanford 6); GOV.UK (degraus fixos) |
| Painel, Hoje | o botão flutuante "Assistente de gestão" cobre o fim do conteúdo (a 1024 px, um botão da coluna da direita; a 390 px, o selo "Não paga" da primeira consulta); nome do paciente e título de seção quase do mesmo peso, hierarquia fraca; selos de estado em cápsula com cor forte em quase toda linha; linhas sem estado de passar o mouse ou o ponteiro | WCAG 2.4.11; Apple (hierarquia por peso); Atlassian (flutuante) |
| Central, Hoje | "R$ 5.388,00" quebra em duas linhas a 390 px (defeito, não gosto); cinco contadores vermelhos de uma vez na navegação; o cartão "Agora" estica com um vazio grande; o quinto indicador fica sozinho numa linha; barra de prioridade com canto cortado (3 px 3 px 0 0) | Stanford 10; `metodo.md` regra 3; Linear (densidade e alinhamento) |
| Os três | foco e estados ok (anel de 3 px), mas sem tempo curto padronizado: 200 ms para tudo | Carbon e Material (tempos por função) |

O que **já está certo** e fica: branco predominante, petróleo só no que se toca, números tabulares, alvos de 44 px,
contraste, "Reduzir movimento", cartão sem sombra.

## 3. A proposta: o Âncora refinado

Arquivos: `rxsync/_pranchetas/refino/tokens.css` (os tokens), `painel.css`, `central.css`, `site.css`. "Base" diz de
onde vem: **P** = pesquisa da seção 1; **V** = decisão de acabamento conferida só nas pranchetas (o Jean aprova pela foto).

### 3.1 Tokens

| Token | Hoje | Proposta | Motivo | Base |
| --- | --- | --- | --- | --- |
| Escala de letra | 12, 14, 16, 18, 24, 28 no app; na home 24 tamanhos | 12, 14, 16, 18, 20, 24 ou 28, 32; display fluido de 34 a 48 px só no site | poucos degraus fixos; saem 11, 13, 13,5, 14,5, 15, 15,5, 17, 19, 22 | P: GOV.UK, Stanford 6 |
| Título da tela | 24/32 | 28/34, tracking -0,015em | hierarquia mais clara que o título de bloco (18/26) | P: Apple |
| Número grande (indicador) | 28/36 | 32/40, tracking -0,02em, sem quebra de linha | números de painel lidos de relance; "R$ 5.388,00" não quebra | P: Apple; correção de defeito |
| Display do site | 54 px, -0,03em, Figtree | 34 a 48 px fluido, -0,025em, Inter 600 | uma família; título em menos linhas | P: Apple, Linear (Inter para título) |
| Tracking | só no h1 e em poucos títulos | por tamanho: -0,025em (display), -0,015em (título), -0,01em (bloco), 0 (corpo), +0,01em (12 px) | o sistema da Apple ajusta em cada tamanho | P: Apple |
| Peso | 400, 500, 600 (home: até 800) | 400, 500, 600; nome do item em 600 | só o que a regra P12 já manda; item mais forte que o meta | P: Apple |
| Espaço | 4 a 48 px | + 64 e 80 px (ritmo de seção do site); 32 px entre blocos do painel; título 8 px do bloco, não 12 | o título fica mais perto do que introduz | P: NN/g proximidade, GOV.UK |
| Raio | 6, 8, 12, 16, cápsula (home: 14 valores) | 6 (rótulo), 8 (controle), 12 (cartão), 16 (janela), cápsula só em avatar e no estado de conexão; a home passa a usar os mesmos | um jeito só de arredondar cada coisa | P: Stanford 6 |
| Borda | 1 nível (`#E3E7E8`) | + divisória suave de lista (`#EDF0F1`); contorno de cartão fica | linhas de lista mais leves que o contorno | V |
| Sombra | menu 0 2px 8px; janela 0 12px 32px / 18% | flutuante em duas camadas, mais leve; cartão continua sem | seção 1.5 | P: Atlassian; V |
| Movimento | 200 ms para tudo; "salvo" 450 ms | 100 ms (toque e passar o mouse), 200 ms, 240 ms (entra), 160 ms (sai); curvas padrão, entra e sai do Material; nada acima de 300 ms; painel até 250 ms; mantém "Reduzir movimento" | tempo por função | P: Material, Carbon, Apple |
| Foco | anel de 3 px | igual, mais margem de rolagem de 104 px sob o botão flutuante e a barra fixa | o foco não fica coberto | P: WCAG 2.4.11 |
| Cores de marca, estado e escuro | (as atuais) | **sem mudança** | contraste já medido; o pedido é ajuste fino | , |

Regras fixas conferidas: contraste de 4,5:1 (nenhuma cor muda), nada abaixo de 12 px (a proposta remove os 11 px),
alvos de 44 px (48 no principal), uma chamada por página, linguagem do CFM (nenhum texto muda), animação até 300 ms (250
no painel), escuro só por escolha.

### 3.2 Componentes

| Componente | Muda | Motivo | Base |
| --- | --- | --- | --- |
| Botão | peso 600; tempo de 100 ms na cor; passar o mouse; sem sombra no principal da home | um peso, um tempo, sem enfeite | P: Apple, Carbon |
| Linha de lista (painel e Central) | nome em 600; divisória suave; passar o mouse com fundo 2 | hierarquia e resposta ao ponteiro | P: Apple; V |
| Selo de estado | canto de 6 px em vez de cápsula; peso 600; estado continua com cor, ícone e palavra | rótulo e botão com o mesmo vocabulário de canto | V |
| Indicador | 32/40, sem quebra, alinhado | defeito do "R$ 5.388,00" | correção |
| Botão flutuante | sombra de flutuante, reserva de 104 px no fim do conteúdo, nunca cobre o último item | WCAG 2.4.11 e Atlassian | P |
| Contadores da navegação da Central | vermelho só no Hoje; os outros em cinza com número | um aviso por vez | `metodo.md` 3; V |
| Cartão flutuante do topo da home | desce para fora do cabeçalho do aparelho; sombra de flutuante | não cobre o nome da conversa | Stanford 10 |
| Conversa de exemplo (home) | balões na paleta do Âncora; sem grade de pontos no balão | menos complexidade, paleta única | P: Tuch |
| Título da home | uma cor só | simplicidade | P: Tuch |
| Aviso de cookies | só a sobreposição (decisão 5): o aviso continua cartão flutuante e, a partir de 768 px, fica no canto direito, sem cobrir o botão principal; **mesmo texto, mesmos dois botões de mesmo peso, mesma regra de consentimento** | deixa de cobrir o botão principal | Stanford 9; WCAG 2.4.11 |
| Cartão, passo, plano | raios da escala (12), sem sombra | consistência | P |
| Seção "Segurança" da home | clara, com as mesmas regras das outras seções (a classe `sec-escura` saiu na etapa 1; pergunta 7) | uma família só | P |

### 3.3 O que **não** muda

Texto, ordem das seções, títulos, descrições, dados estruturados, canonical, sitemap, tags e eventos, endereços, funções,
árvore, moldes, nomes do dicionário, textos da conversa de exemplo, preços, o consentimento de cookies.

## 4. As pranchetas (saíram na etapa 4)

- `rxsync/_pranchetas/refino-site-inicio.html` (a home de hoje ao lado da mesma página com o refino injetado; precisa
  ser aberta por servidor), `refino-painel-hoje.html` e `refino-central-hoje.html` (as telas Hoje com dados inventados).
- Todas com `noindex, nofollow`, fora do sitemap, só com textos que já existem. Sem parâmetro mostram "hoje" e
  "refinado" lado a lado; `?v=hoje` e `?v=novo` mostram uma versão só.
- Capturas: ficavam no ramo `capturas-refino-visual`, que saiu em 27/12/2026, nas pastas `hoje/` (diagnóstico) e `proposta/` (lado a lado, 390, 820 e 1024 px).
- Limite honesto: as pranchetas mostram o **primeiro quadro** de cada tela; a Agenda, os Pacientes, as páginas de
  ajuste, o contratar, os preços e os guias não foram desenhados e serão conferidos na etapa deles.

## 5. Conferência do fluxo de cada tela contra o método (só diagnóstico, nada muda)

Toques medidos no celular (390 px). O `painel_alcance.mjs` confirmou 44 de 44 telas do painel alcançadas por toque a
partir de Hoje e cada tela a um toque da tela de cima, a 360 e a 820 px; a execução a 1280 px caiu antes de terminar
(a janela fechou), então esse tamanho **não** foi conferido. "Principal" = botão de ação principal no DOM da tela.

| Tela | Fluxo de hoje | Toques até a função | O que foge das diretrizes | Regra do `metodo.md` |
| --- | --- | --- | --- | --- |
| Site, página inicial | promessa, prova, teste ao vivo, calculadora, como funciona, o que faz, painel, segurança, preços, dúvidas, chamada final | 0 para ler; o botão principal está no primeiro quadro | 9 botões principais no DOM com **5 nomes** ("Começar grátis", "Começar 7 dias grátis", "Testar 7 dias grátis, sem cartão", "Começar a conversa", "Testar o Gestão grátis"); a chamada é a mesma, repetida (permitido), mas o nome varia; página de ~21.000 px a 390 px | 10 (mesmo nome do botão), 21 (uma chamada; a ordem da P7 está respeitada) |
| Site, preços | planos com preço e uma chamada | 0 | 1 botão "Começar grátis" (ok) | 21 |
| Site, contratar (molde F) | passos: criar conta, entrar, confirmar, abrir o painel | 4 passos | 4 botões principais no DOM, um por passo; **conferir que só um aparece por vez** | 1, 19 |
| Site, guia | texto, uma chamada no meio e no fim | 0 | 3 chamadas com 2 nomes ("Começar grátis", "Testar 7 dias grátis") | 10, 21 |
| Painel, Hoje (molde A) | estado do WhatsApp, o que precisa de você, consultas de hoje, números por último | 0 | nenhum principal (a ação é a linha "Precisa de você": 2 ações rápidas, dentro do limite de 3); o estado de conexão aparece no topo **e** no bloco "WhatsApp da clínica" (dois avisos do mesmo assunto); o botão flutuante cobre conteúdo | 2, 3, 5, 13 |
| Painel, Agenda | dia, semana, horários, nova consulta | 1 | 1 principal "Nova consulta" (ok) | 1 |
| Painel, Pacientes | busca e lista | 1 | 1 principal "Novo paciente" (ok) | 1 |
| Painel, Assistente e Valores | índice de ajustes e página de ajuste | 1 e 2 | sem principal; dentro do limite de 2 níveis | 6, 16 |
| Painel, Conta e Equipe | índice e lista da equipe | 1 e 2 | 1 principal "Convidar" (ok) | 1, 6 |
| Central, Hoje | "Precisa da sua atenção" (10 itens), "Agora", indicadores | 0 | nenhum principal; 5 contadores vermelhos de uma vez; defeito de quebra do valor; quinto indicador sozinho | 2 (ok), 3, 13 |
| Central, Clientes e ficha | lista e item | 1 e 2 | **não medi** os principais e as ações rápidas da ficha; entra na etapa 5 | 5, 6 |

Nada disso foi corrigido aqui: é lista para a etapa de cada tela. As regras de fluxo valem como estão; o que se muda
depois é só o acabamento (e, se o Jean quiser unificar o nome do botão, é mudança de **texto**, pergunta 9).

## 6. Como aplicar sem arriscar o SEO (e a nota de velocidade)

Saiu na etapa 0 (DEC-367; o detalhe no `docs/mapa/site.md`, "Visual e identidade"): o `scripts/conferir/seo.mjs` do `rxsync`, a
referência `scripts/dados/seo_referencia.json` e a Action "SEO e velocidade". O desenho era este: uma **conferência automática
antes e depois**: extrai de cada
página o `<title>`, a descrição, o canonical, os `robots`, os dados estruturados (JSON-LD), a lista de títulos h1 a h3
com o texto, os links, as tags Open Graph, os atributos `data-origem`, `data-teste` e `data-cta` e as chamadas do
Analytics e do Ads, mais o `sitemap.xml`, e **bloqueia se qualquer um mudar**. E uma medição de LCP e CLS antes e depois
(limites de 2,5 s e 0,1 da web.dev), porque o visual mexe nelas (fonte, imagem, cartão que se mexe).

## 7. As perguntas e as respostas do Jean (12/12/2026, DEC-367)

| Nº | Pergunta | Resposta |
| --- | --- | --- |
| 1 | A Figtree sai e tudo fica em Inter? | **sim** (saiu na etapa 0, com os arquivos) |
| 2 | O título da página inicial numa cor só? | **sim** (saiu na etapa 0) |
| 3 | Cartão sem sombra, e sombra leve só no que flutua? | **sim** |
| 4 | Na Central, só o contador do Hoje vermelho? | **sim** (etapa 4) |
| 5 | O aviso de cookies vira faixa fina no pé? | **só a sobreposição**: o aviso deixa de cobrir o botão principal; o aviso, o texto e o consentimento ficam como estão (etapa 1) |
| 6 | Fundo cinza bem claro atrás dos cartões do painel? | **não** |
| 7 | A seção escura "Segurança" da inicial entra na etapa 1? | **sim**, com as mesmas regras |
| 8 | Conferência automática de SEO e de velocidade? | **sim** (saiu na etapa 0) |
| 9 | Unificar o nome do botão de chamada? | **fora** (é mudança de texto) |
| 10 | Conta de demonstração num concorrente? | **fora** |

**O plano enxuto:** fica o Âncora refinado uma vez (a escala de 8 tamanhos, só a Inter, o título numa cor só, os cantos
padronizados com o selo de estado, a borda suave nas listas, as animações mais curtas, a sombra só no que flutua, a
margem do foco), os defeitos de verdade da seção 2.2 (menos a faixa nova do aviso de cookies), o conferidor, a limpeza e
a conferência do fluxo dentro de cada etapa. **Saiu:** o fundo cinza do painel, a faixa nova do aviso de cookies,
unificar o nome do botão e as chamadas dos guias, a conta de demonstração, o teste com 5 pessoas, a linha de base do
Analytics à parte, a pesquisa complementar e as pranchetas das telas que faltavam. Na seção 3, o que não está aqui
segue só como registro da proposta.

## 8. As etapas (o plano enxuto, DEC-367)

Cada etapa é um PR por repositório (em par quando mexe no site e no mapa), com a ordem do Merge, a CI verde (o
conferidor de SEO incluído) e a conferência do fluxo das telas dela.

| Etapa | O quê | Situação |
| --- | --- | --- |
| 0 | o conferidor de SEO e velocidade e o Âncora refinado (a Figtree sai) | **concluída** |
| 1 | a página inicial: os defeitos (o cartão "Resposta em segundos" e o aviso de cookies sem tapar nada), a seção "Segurança" e a paleta própria do `<style>` dela para o Âncora | **concluída** |
| 2 | as outras páginas e o modelo dos guias (os 16 montados de novo; o `guias.css` na escala de 8 tamanhos) | **concluída** |
| 3 | o painel: o botão flutuante sem cobrir conteúdo, o estado do WhatsApp sem repetir no Hoje; depois do código do arrastar para remarcar (DEC-363) | **concluída**, menos o estado do WhatsApp repetido (decisão do Jean, etapa 4) |
| 4 | a Central (o valor em reais sem quebrar a 390 px, só o contador do Hoje vermelho), a limpeza final (o CSS sem uso, as pranchetas e o ramo `capturas-refino-visual` fora) e o `metodo.md` no estado de depois | **concluída**; o estado do WhatsApp repetido em Hoje fica como está (decisão do Jean: o 2º passo do tour aponta para ele) |

**O que a etapa 1 fez (13/12/2026, `rxsync`):**

- **A paleta:** o `index.html` carrega o `assets/ancora/tokens.css` (no lugar do `fontes.css`, com a Inter só em 400,
  500 e 600) e o `<style>` dele foi reescrito só com as variáveis do Âncora: as cores, os 8 tamanhos de letra (o título
  no display de 34 a 48 px; os números e os preços em 32), os cantos (6, 8 e 12), a sombra só no que flutua (o celular
  e os cartões sobre ele) e os tempos de até 250 ms. A paleta própria (`--brand`, `--navy`, `--ink`, `--r-xl`, as três
  sombras) e o bloco "Âncora" que a cobria saíram; o `assets/css/inicio.css` também usa só os tokens. A conversa de
  exemplo ficou na paleta do Âncora, sem a grade de pontos, e a seção "Segurança" clara, com as mesmas regras.
- **Os defeitos:** o cartão "Resposta em segundos" subiu e não cobre mais o nome da conversa (a 1024 px); o aviso de
  cookies, a partir de 768 px, fica no canto direito e não cobre o "Testar 7 dias grátis, sem cartão" (o aviso, o texto
  e o consentimento são os mesmos); o rodapé reserva 104 px embaixo, e o botão do chat não cobre mais a última linha. O
  valor em reais da página inicial não quebrava a 390 px (o defeito é da Central, etapa 4).
- **A limpeza:** saíram as regras sem uso (`.demo`, `.ao-vivo`, `.ctrl`, `.controle`, `.btn-ghost-w`, `.tag-b`, o ponto
  do selo) e a regra `text-wrap: balance` dos títulos no `site.css`, que não estava no plano enxuto.
- **O fluxo:** conferido sem mudar texto nem seção: promessa, prova, teste ao vivo, calculadora, como funciona, o que
  faz, painel, segurança, preços, dúvidas e chamada final (a ordem da P7), uma chamada só (os nomes do botão seguem
  como estão: unificar saiu do plano). O conferidor de SEO ficou "tudo igual".

**O que a etapa 2 fez (13/12/2026, `rxsync`):**

- **As outras páginas:** Preços, o Painel da clínica e a página do anúncio com o título no display do Âncora (34 a 48
  px, com o espaço entre letras do display), o preço em 32 px (era 40), os tamanhos em `rem` da página do anúncio na
  escala e a animação do assistente de gestão no tempo de entrada (240 ms, era 220 ms sem token). A Política e os Termos
  (a v16 e o `/termos/`, montado pelo `termos_fixo.mjs`) com o estilo da página só nos tokens (as cores à mão saíram,
  porque o `site.css` já pintava; as regras sem uso da v16, como `.faq-*`, `.select-field` e `.mockup-scroll`, saíram);
  sem versão nova, porque o texto não mudou. O Contratar, a 404, o `onboarding.html` e o `conectar.html` já estavam só
  nos tokens.
- **A moldura e o aviso de cookies:** a moldura de celular e o `consentimento.css` sem cor, tamanho, canto ou sombra à
  mão (o aviso com a sombra de janela; o botão do chat com a de flutuante); o texto, os dois botões e o consentimento
  iguais. O `verificar_site.mjs` trava cor à mão nos dois.
- **O modelo dos guias:** o `guias.css` na escala (o título 32 e 28 px no computador, 28 e 24 no celular; o subtítulo 20
  e 18; o texto 18, linha de 28; os 15, 13, 21 e 22 px viraram 14, 16 ou 20) e os 16 guias montados de novo pelo
  `guias_montar.mjs` (o HTML deles não mudou: o estilo vem todo do `guias.css`). O aviso do `verificar_site.mjs` virou
  bloqueio.
- **O fluxo:** conferido sem mudar texto nem seção (Preços: promessa, planos, comparação, implantação, condições,
  perguntas e chamada final; o Painel da clínica e o anúncio, a ordem de página de venda com uma chamada só; o guia:
  caminho, título, resposta curta, leitura, a RXSync, perguntas e chamada; a Política e os Termos, documento). O
  conferidor de SEO ficou "tudo igual"; as capturas de 390, 820 e 1024 px, antes e depois, no artefato do PR.
- **Ficou de fora (feito na limpeza da etapa 4):** o `conta-excluir.html`, o `parar-de-receber.html` e o
  `teste.html` (páginas de uso, fora do sitemap, com a paleta própria), os Termos antigos (v1 a v15, que não mudam) e o
  CSS do Tailwind guardado (`privacidade.css` e `termos-2026-10-v3.css`), coberto pelo `site.css`.

**O que a etapa 3 fez (13/12/2026, `rxsync`):**

- **Só o Âncora:** o `painel/fonte/estilo.css` usa só as variáveis do `tokens.css`: os 16 tamanhos de letra escritos em
  px (12 e 16) viraram `--t-peq` e `--t-corpo`, e o `verificar_site.mjs` tirou o painel das exceções (tamanho à mão
  nele agora bloqueia). O título da tela, o do item e o número do indicador com o espaço entre letras do título; o
  filtro e as sugestões do chat em 8 px (eram cápsula); as divisórias de lista com a `--borda-suave`; a barra de ação
  fixa com a sombra de flutuante; o botão, a chave, a barra de progresso e o "salvo" com a curva do Âncora nos tempos de
  sempre. O fundo segue branco (o cinza saiu do plano).
- **Os defeitos:** o balão "Assistente de gestão" cobria o fim do painel lateral fixo (do iPad deitado em diante); agora
  esse painel também reserva 104 px embaixo e rola por dentro. O estado do WhatsApp repetido em Hoje (no alto e no bloco
  "WhatsApp da clínica") ficou como está: tirar um dos dois muda texto (o 2º passo do tour de Hoje aponta o estado do
  alto, e "O que mudou no painel" diz que ele fica sempre no alto), e o ajuste fino não muda texto. Fica para o Jean
  decidir (seção 8, a etapa 4).
- **A limpeza:** saíram as regras sem uso (`.so-leitor`, `.marca-tr`, `.marca-p` e a página "com anotação",
  `.anotada`).
- **O fluxo:** conferido tela por tela sem mudar texto, seção nem nome de botão. As capturas de antes e depois de Hoje,
  Agenda, Pacientes, Resultados, Assistente, Conta e de três ajustes a 390, 820 e 1024 px, com a medida de rolar para o
  lado, dos alvos de 44 px e do que o balão cobre (`scripts/fotos/painel_capturas.mjs`, com a clínica inventada do
  `painel_prints.mjs`), ficam no artefato da Action "SEO e velocidade", que as faz quando o painel muda. O painel ficou
  em 394,9 KB (o limite é 400).

**O que a etapa 4 fez na Central (13/12/2026, `rxsync`):**

- **Só o Âncora:** o `central/fonte/estilo.css` e o `estilo_assistente.css` usam só as variáveis do `tokens.css`: os
  nomes próprios da Central (`--superficie-3`, `--texto-3`, `--t-11` a `--t-30`, `--r-1` a `--r-cheio`, `--nav-*`,
  `--info-*`, `--rapida-*`) e as três cores à mão (`#EEF1F1`, `#A8DDD9`, `#1F262A`) saíram, com os quatro tamanhos de
  letra escritos em px; o fundo de passar o mouse virou a `--borda-suave` (quase a mesma cor, nos dois modos). O
  `verificar_site.mjs` tirou a Central das exceções: cor ou tamanho à mão nela agora bloqueia. O CSS sem uso (`.chk`,
  `.tit-peq`) saiu.
- **O acabamento:** o título da tela em 28 px (era 24), o número do indicador em 32 px com o espaço entre letras do
  título, o selo de estado e o nível em 6 px (eram cápsula), o filtro em 8 px, a linha de lista e o botão com 100 ms no
  passar do mouse; o cartão ao lado da lista ("Agora") fica do tamanho do que tem.
- **Os defeitos:** o indicador tem largura para o número em uma linha (`minmax(232px)`; um por linha no celular): o
  "R$ 5.388,00" não quebra mais a 390, 820 nem 1024 px (no Hoje, no Financeiro, na ficha e em Métricas). Só o contador do
  Hoje é vermelho; o de Leads, Avisos, Saúde do sistema e o do "Mais" ficam em cinza com o número (o
  `central_contadores.mjs` confere). Na mensagem rápida do modo escuro, o texto ficava da cor do fundo; agora ela usa as
  cores invertidas do Âncora nos dois modos.
- **O fluxo:** conferido tela por tela sem mudar texto, seção, nome de botão nem caminho (a lista de caminhos não
  mudou). 390, 820 e 1024 px sem rolar para o lado, alvos de 44 px e o contraste conferidos pelo `central_telas.mjs`; as
  capturas de antes e depois (`scripts/fotos/central_capturas.mjs`, com o n8n simulado) no artefato da Action "SEO e
  velocidade", que as faz quando a Central muda.
- **Ficou para o fim da etapa 4:** a limpeza final e o `metodo.md` no estado de depois (feitos, abaixo).

**O que a etapa 4 fez na limpeza final e no método (13/12/2026, `rxsync` e este repositório):**

- **As páginas de uso:** o `conta-excluir.html`, o `parar-de-receber.html` e o `teste.html` carregam o `tokens.css` (no
  lugar do `fontes.css`) e o `<style>` delas usa só as variáveis do Âncora: a paleta própria (`--bg`, `--ink`,
  `--brand`, `--rose`…) e as cores à mão saíram, os tamanhos (13, 17 e 24 px) foram para a escala, os cantos para 8
  (botão) e 12 (cartão), e o quadrado da marca do teste ficou na cor da marca, sem degradê. O `verificar_site.mjs` trava
  cor, tamanho de letra e canto à mão nelas. Textos, botões e comportamento iguais.
- **O desenho do fundo do topo** da página inicial pega as cores do `tokens.css` (`--borda` para o ponto e `--primaria`
  perto do dedo ou do mouse, com a mesma transparência), sem cor escrita no script.
- **O `tokens.css`:** o comentário do alto não fala mais nos "nomes próprios" da Central (saíram na etapa 4) e diz quem
  usa o arquivo hoje (o painel, a Central e as páginas do site).
- **Os Termos antigos e o CSS do Tailwind ficam:** as versões numeradas (v1 a v15) seguem no ar, porque o contrato de
  cada clínica cita a versão que ela aceitou, e o `privacidade.css` e os `termos-2026-10-v1` a `v3.css` são usados por
  elas e pela Política. Não há CSS sem uso no site.
- **As pranchetas do refino** (`_pranchetas/refino-*.html` e `_pranchetas/refino/`) saíram; as
  outras saíram em 28/12/2026, com o código de todas pronto. O ramo `capturas-refino-visual` deste repositório saiu em 27/12/2026.
- **O método:** o `docs/front/metodo.md` ganhou o que o refino mudou nele (a conferência do fluxo de cada tela contra
  as diretrizes, o conferidor de SEO e velocidade e as regras do Âncora que o verificar bloqueia).
- **O mapa:** a frase da cápsula do `central-design.md` sem o avatar (ele usa o canto do cartão) e a linha da DEC-367
  na ordem da lista de Decisões do `central-design.md` e do `site.md`.
