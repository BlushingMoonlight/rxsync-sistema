# Arrastar para remarcar na Agenda

<!-- caminhos-antigos: começo (documento de trabalho: cita os caminhos do painel de 12/12/2026 e os da proposta, que só existem depois do código; DEC-208) -->

**O que é:** o desenho, nos 3 passos do [método](metodo.md), do pedido do Jean de 12/12/2026: arrastar a consulta para
outro horário na Agenda do painel da clínica. Este documento é o fluxo aprovado, para a sessão que vai escrever o código.

**Estado:** o fluxo, a pesquisa e a prancheta saíram e o Jean aprovou (12/12/2026): as 5 perguntas viraram as respostas
da seção 7 ([DEC-363](../decisoes.md#dec-363)). Funcionalidade 3.14a do catálogo, **concluída**: o servidor saiu (o 24 e o
`sql/200`, [DEC-366](../decisoes.md#dec-366)) e o painel também ([DEC-369](../decisoes.md#dec-369): o arrastar, a janela,
o "Desfazer" e a folha "Remarcar" com os horários livres, no `painel/fonte/07_remarcar.js` do `rxsync`, testados pelo
`scripts/painel_arrastar.mjs` de lá). A seção 1 conta como era antes.

**A prancheta:** `_pranchetas/arrastar-remarcar.html` no `rxsync` (a pasta começa com "_": o GitHub Pages não a publica).
As fotos (390, 820 e 1024 px), feitas pelo `scripts/prancheta_fotos.mjs` de lá, ficam no ramo à parte
[`capturas-arrastar-remarcar`](https://github.com/BlushingMoonlight/rxsync-sistema/tree/capturas-arrastar-remarcar/docs/front/fotos/arrastar-remarcar).
Os nomes, as datas e o telefone são inventados.

## 1. Como era antes (12/12/2026)

- A Agenda tem 4 visões: Lista, Dia, Semana e Mês ([painel-novo.md](../mapa/painel-novo.md), ação 21). Na Dia e na
  Semana, cada consulta é um retângulo na grade de horas; tocar abre a folha da consulta.
- Para mudar o horário: abrir a consulta (1) › "Remarcar" (2) › mudar a data e a hora à mão › "Salvar". São pelo menos
  5 toques, com digitação, e a pessoa não vê, ao escolher, quais horários estão livres (com o Reservio, a lista de
  horários livres já aparece, DEC-248).
- O servidor (o 24, `agenda_editar`) confere a grade, o conflito e, desde a DEC-366 (decisão do Jean, 13/12/2026), o
  feriado da clínica (o erro `fora_da_grade`, com o nome do feriado em `feriado`; a Nova consulta, `agenda_criar`, desde a
  [DEC-370](../decisoes.md#dec-370)); com conflito, fora da grade ou no feriado, a folha
  oferece "Permitir encaixe" (ação 29), menos com o Reservio conectado. Com o Reservio, "Remarcar" faz a reserva nova lá e
  a antiga vira "Para fazer no Reservio" (`cancelar_antiga`, DEC-173 e DEC-248).
- **O paciente não é avisado** quando a equipe remarca: nenhuma mensagem sai (a remarcação pela assistente, DEC-104,
  acontece na própria conversa). O lembrete passa a valer no horário novo.
- Não dá para arrastar.

## 2. A pesquisa: como as agendas conhecidas fazem

| Produto | Arrastar | Ao soltar | Aviso ao paciente ou convidado | Celular |
| --- | --- | --- | --- | --- |
| Jane (clínicas) | Arrasta para outro horário ou outro dia na agenda ([guia de remarcar](https://jane.app/guide/booking-changing-or-moving-an-appointment-staff); [treino da recepção](https://jane.app/guide/chapter-2-appointments)) | Pergunta: só confirmar a mudança ou confirmar **e avisar** o paciente | Escolha a cada mudança. No cancelamento, o e-mail sai 3 minutos depois e desfazer nesse tempo não manda nada ([treino da recepção](https://jane.app/guide/chapter-2-appointments)) | — |
| Cliniko (clínicas) | Arrasta para outro horário ou data, "dependendo do aparelho" ([Reschedule an appointment](https://help.cliniko.com/en/articles/9492754-reschedule-an-appointment)) | Pede confirmação | O profissional é avisado da remarcação dentro de 7 dias ([notificações ao profissional](https://help.cliniko.com/en/articles/13642050-practitioner-notifications-for-rescheduled-appointments)) | Arrastar depende do aparelho |
| Trova Health (clínicas) | Segurar, arrastar e soltar; funciona melhor dentro da mesma semana ([drag and drop](https://intercom.help/trovahealth/en/articles/10660036-how-can-i-quickly-reschedule-an-appointment-using-drop-and-drag)) | — | Tem um artigo próprio de como o cliente fica sabendo da mudança ([como o cliente é informado](https://intercom.help/trovahealth/en/articles/10660056-how-will-my-client-be-informed-of-the-change-when-i-drag-and-drop)) | — |
| Fresha (salões e clínicas) | Arrastar só **no mesmo dia**; outro dia, pela própria marcação ([Reschedule appointments](https://www.fresha.com/help-center/knowledge-base/calendar/263-reschedule-appointments)) | — | — | — |
| Clínica nas Nuvens (Brasil) | Arrasta, mas recomenda não usar: a troca por arrastar não entra no histórico de remarcações nem tem motivo ([Reagendando pacientes](https://intercom.help/clinicanasnuvens/pt-BR/articles/8729274-reagendando-pacientes)) | — | — | — |
| Google Agenda | No app: **toque longo** e arrastar, só nas visões Dia, 3 dias e Semana (não no Mês) ([9to5Google](https://9to5google.com/2017/07/19/google-calendar-android-quick-time-edit-gesture/); [SlashGear](https://www.slashgear.com/1520719/things-you-didnt-know-you-could-do-google-calendar-android)) | Na edição, pergunta "Enviar" ou "Não enviar" aos convidados ([Business Insider](https://www.businessinsider.in/tech/how-to/how-to-reschedule-a-meeting-in-your-google-calendar-on-the-desktop-site-or-mobile-app/articleshow/78437047.cms)) | Escolha a cada mudança | Toque longo; as fontes são antigas (2017 a 2020) |

**O que vale para a clínica:**

1. **Soltar não muda nada sozinho.** Todas as agendas de clínica olhadas confirmam ao soltar. Arrastar erra fácil (o
   dedo escorrega, a pessoa só queria rolar), e aqui o erro custa caro: um paciente avisado de um horário errado.
2. **O aviso ao paciente é escolhido na hora**, com o texto à mostra (Jane e Google). Na clínica, o normal é avisar:
   vem marcado.
3. **Um tempo para desfazer antes de a mensagem sair** (o atraso de 3 minutos da Jane). Aqui, 1 minuto, com "Desfazer"
   na mensagem rápida.
4. **No celular, não arrastar.** O Fresha e o Google limitam o gesto, e numa coluna de 390 px com 5 dias o dedo rola a
   tela. A alternativa é a que já existe, o "Remarcar", melhorada: os horários livres a um toque.
5. **Só nas visões Dia e Semana** (o Google não arrasta no Mês; na Lista não há grade).
6. **A remarcação arrastada é a mesma remarcação** (a lição da Clínica nas Nuvens): o mesmo caminho no servidor, as
   mesmas conferências e o mesmo registro do "Remarcar", nunca um atalho que pula o histórico.

## 3. O fluxo das informações (passo 1, sem visual)

- **Quem:** a equipe (recepção) e o dono. O paciente ligou ou escreveu pedindo outro horário, ou a clínica precisa
  mover (o médico atrasou, um encaixe).
- **O quê:** pôr a consulta num horário livre e o paciente ficar sabendo.
- **Em que ordem:** ver a semana → pegar a consulta → ver onde ela cabe → soltar → conferir o "de" e o "para" e o aviso
  → remarcar → poder desfazer.
- **Onde é o lugar natural:** a própria grade da Agenda, nas visões Dia e Semana, onde a pessoa já está olhando os
  horários. No celular, a folha da consulta (onde o "Remarcar" já está).
- **Quantos toques:** no computador e no iPad, **1 gesto e 1 toque** (arrastar, "Remarcar"). No celular, **4 toques**
  (a consulta › "Remarcar" › o horário › "Remarcar"); hoje são pelo menos 5, com digitação.
- **Com que frequência:** toda semana, em muitas clínicas todo dia.

### 3.1 Arrastar (computador e iPad, visões Dia e Semana)

1. **Pegar:** no computador, clicar e arrastar; no iPad, segurar meio segundo e arrastar (sem o meio segundo, o dedo
   rola a grade). Só a consulta futura e ativa arrasta (a mesma regra do "Remarcar": não começou, não cancelada).
2. **Ver onde cabe:** enquanto arrasta, os horários livres para essa consulta (a duração dela, a grade, o médico dela no
   modo médicos) ficam marcados; o lugar de origem fica tracejado. A consulta anda de 15 em 15 minutos e só encaixa onde a grade deixa; o horário quebrado (10:10) vai
   pelo "Outro dia ou hora à mão" (resposta 5).
   Com o Reservio, os livres são os de lá, pedidos ao 12 (`horarios`) ao pegar a consulta, para o serviço dela, nos dias
   à mostra.
3. **Soltar num horário livre:** a janela "Remarcar a consulta de (nome)?" (nível 2: diz o que acontece) mostra o "de"
   e o "para", o médico e a duração; a caixa **"Avisar o paciente no WhatsApp"**, marcada, com o texto que ele vai
   receber; e "O pagamento fica como estava. Os lembretes passam a valer para o horário novo." A ação principal é
   "Remarcar"; a outra, "Voltar ao horário antigo". Fechar a janela é o mesmo que voltar.
4. **"Remarcar":** o mesmo `agenda_editar` do "Remarcar" de hoje, com as mesmas conferências. Deu certo: a mensagem
   rápida "Remarcada para (dia, hora). O paciente recebe o aviso em 1 minuto." com "Desfazer" (nível 0 depois do 2).
   Desfeito dentro de 1 minuto, a consulta volta e nenhuma mensagem sai. Com o Reservio, não há "Desfazer" (resposta 3).
5. **O aviso ao paciente** sai 1 minuto depois, pela conversa do WhatsApp da clínica, com texto fixo (feito só com o
   que veio do banco, como o link de pagamento): o dia e a hora antigos, os novos, o médico e "Se não puder, é só
   responder aqui". A resposta do paciente cai na assistente, que já sabe remarcar (DEC-104). Conta como mensagem
   enviada na franquia. Sem telefone, sem conversa ou com o "Não contatar", a caixa não aparece e a janela diz por quê.
6. **Soltar num horário ocupado, fora da grade ou num feriado:** a consulta volta para o lugar e a janela diz o motivo
   em palavra ("Esse horário já tem consulta: Paulo M."). Sem o Reservio, oferece "Permitir encaixe" (como a ação 29) e
   "Remarcar"; com o Reservio, nunca.
7. **Com o Reservio, ao soltar:** o horário é conferido lá na hora (o livre pode ter sido tomado no meio-tempo). Livre:
   a janela diz "Livre no Reservio. A reserva nova é feita lá ao remarcar. A antiga você cancela no Reservio: ela entra
   em 'Para fazer no Reservio'. Depois não há 'Desfazer': voltar seria outra reserva lá." Depois de "Remarcar", a
   mensagem rápida vem sem "Desfazer"; o aviso ao paciente sai do mesmo jeito, 1 minuto depois. Ocupado lá: a consulta volta e a janela mostra até 3 horários livres perto, um toque
   cada (que levam à janela do passo 3).
8. **Bloqueio** (o "Almoço", a folga): não arrasta nesta primeira versão; tocar abre a folha "Editar bloqueio", como hoje
   (resposta 4).

### 3.2 No celular (390 px): o "Remarcar" com os horários livres

1. Na Agenda (qualquer visão), tocar na consulta abre a folha dela (1 toque), com "Remarcar" nas ações rápidas (já é
   assim).
2. "Remarcar" (2) abre a folha "Remarcar (nome)": o horário de hoje, os dias (a semana, num seletor) e os **horários
   livres** do dia escolhido, como botões (o mesmo tipo, a mesma duração, o mesmo médico). Com o Reservio, a lista vem de
   lá (como hoje, DEC-248). "Outro dia ou hora à mão" abre o formulário de hoje (para o encaixe e para corrigir nome e
   telefone).
3. Tocar no horário (3) abre a mesma janela do passo 3.1.3. "Remarcar" (4). Depois, a mesma mensagem rápida com
   "Desfazer" (sem ele, com o Reservio).

O iPad em pé também pode usar esse caminho; o arrastar é um atalho, nunca o único jeito (acessibilidade: quem usa
teclado ou leitor de tela remarca pelo "Remarcar").

```mermaid
flowchart TD
  A([Equipe na Agenda, Dia ou Semana]) -->|computador: arrastar · iPad: segurar e arrastar| L[Os livres marcados]
  C([Equipe no celular]) -->|toque| F[Folha da consulta] -->|Remarcar| H[Horários livres do dia] -->|toque no horário| J
  L -->|solta no livre| R{Reservio?}
  R -->|não| J[Janela: de · para · Avisar o paciente marcado]
  R -->|sim: confere lá| RL{Livre lá?}
  RL -->|sim| J
  RL -->|não| P[Volta e mostra 3 livres perto] -->|toque| J
  L -->|solta no ocupado, fora da grade ou feriado| O[Volta e diz o motivo] -->|sem Reservio: Permitir encaixe| J
  J -->|Voltar ao horário antigo| V[Nada muda]
  J -->|Remarcar| E[agenda_editar: as mesmas conferências]
  E -->|sem o Reservio| M[Mensagem rápida com Desfazer]
  M -->|Desfazer em 1 minuto| V2[Volta; nenhuma mensagem sai]
  M -->|1 minuto| W[Aviso ao paciente pelo WhatsApp da clínica]
  E -->|com o Reservio| RS[Reserva nova lá; a antiga em Para fazer no Reservio; sem Desfazer]
  RS -->|1 minuto| W
```

## 4. O encaixe (passo 2)

### 4.1 A árvore

Nenhuma tela nova e nenhum nível novo: o arrastar mora na grade da Agenda (Dia e Semana); a folha "Remarcar" do celular
é a de hoje, com os horários livres no lugar dos campos de data e hora (o formulário fica no "Outro dia ou hora à mão").

### 4.2 Os moldes

- **Agenda, molde B** (a grade é o conteúdo). A dica "Arraste a consulta para outro horário." aparece só nas primeiras
  vezes, no lugar do texto da data (um aviso por vez, regra 3).
- **A janela de remarcar**, nível 2: título com a pergunta, o "de" e o "para", a caixa do aviso, uma ação principal.
- **A folha "Remarcar" do celular, molde C:** onde estou (o horário de hoje) → o dia → os horários → o raro ("Outro dia
  ou hora à mão") no fim.

### 4.3 O dicionário (seção 2 do [painel-novo.md](../mapa/painel-novo.md))

| Entra | Onde |
| --- | --- |
| **Avisar o paciente no WhatsApp** | a caixa da janela de remarcar |
| **Voltar ao horário antigo** | o botão secundário da janela, depois de arrastar |
| **Horários livres** | o título da lista da folha "Remarcar" (o nome já é usado na assistente) |
| **Outro dia ou hora à mão** | o link para o formulário de hoje |
| **Remarcada para (dia, hora)** | a mensagem rápida, com "Desfazer" |

Ficam como estão: "Remarcar", "Permitir encaixe", "Para fazer no Reservio", "Desfazer".

### 4.4 Toques e confirmação

| Ação | Onde | Toques | Confirmação | Quem |
| --- | --- | --- | --- | --- |
| Arrastar para remarcar | Agenda › Dia ou Semana (computador e iPad) | 1 gesto + "Remarcar" | 2 (a janela), depois 0 com "Desfazer" | equipe e dono |
| Remarcar pelos horários livres | folha da consulta (celular e qualquer tela) | 4 | 2, depois 0 com "Desfazer" | equipe e dono |
| Encaixe por cima de outra consulta | a janela do conflito | +1 (a caixa) | 2 | equipe e dono (sem o Reservio) |
| Desfazer (sem o Reservio) | a mensagem rápida | 1 | 0 | quem remarcou |

## 5. O que muda no servidor (a fila do código, nesta ordem)

1. **Nada de caminho novo para gravar:** o arrastar chama o `agenda_editar` do 24 com o horário novo, como o "Remarcar".
   Saiu (DEC-366): o painel só acrescenta `avisar_paciente: true` quando a caixa está marcada.
2. **Os horários livres de uma consulta** para a grade e para a folha do celular: uma leitura nova no 24 (os livres da
   duração e do médico dela, entre dois dias), feita com as mesmas regras do `agenda_editar` (grade, feriado, conflito,
   antecedência). Com o Reservio, o 12 `horarios`, que já existe. Saiu (DEC-366): `agenda_livres` (`id`, `de`, `ate`, até
   14 dias, todos os livres dos dias pedidos, sem teto: o "LIMIT 400" do `sql/200`, que não cortava nada, saiu no `sql/201`,
   [DEC-370](../decisoes.md#dec-370)), com a grade, o conflito e o feriado (a antecedência o `agenda_editar` da equipe não confere, e a leitura
   segue o editar: só tira o que já passou); com o Reservio conectado, responde `reservio: true` e o painel pede ao 12
   (`integracao_horarios`). A prévia do texto, para a janela mostrar antes de "Remarcar": `agenda_aviso_previa` (`id`,
   `inicio`), sem gravar nada.
3. **O aviso ao paciente** (novo): a remarcação feita pela equipe com a caixa marcada agenda a mensagem para 1 minuto
   depois; "Desfazer" dentro do minuto cancela a mensagem. Texto fixo, nunca da IA; só com conversa e sem o "Não
   contatar"; conta na franquia. Precisa de um SQL novo (onde fica a mensagem esperando) e do mapa
   (`docs/mapa/painel.md`, `banco.md`, `funcionalidades.md`). Saiu (DEC-366, `sql/200`): a resposta do `agenda_editar`
   traz `aviso_paciente` (`agendado`, `id`, `texto`, `sai_em`, `desfazer`, ou o `motivo` de não avisar); o 24 espera 1
   minuto depois de responder, confere de novo (a consulta confirmada, futura e ainda no horário novo; sem o "Não
   contatar", também de quem já usou a conversa; com o Reservio, a reserva no horário novo) e manda pela conversa do
   WhatsApp da clínica, com o texto montado de novo (o médico de agora). Só entra na fila logo depois de uma mudança de
   horário (a edição que não muda o horário não avisa), uma vez só por consulta (a consulta trancada e o índice único),
   e nunca com o Reservio sem resposta (a reserva lá fora do horário novo); com o Reservio confirmando, sai.
4. **Desfazer:** volta ao horário antigo pelo mesmo `agenda_editar`; com o Reservio, não há "Desfazer" (desfazer seria
   outra reserva lá; resposta 3). Saiu (DEC-366): o `agenda_editar` de volta leva `desfazer_aviso` (o `id` do aviso), e a
   resposta traz `aviso_paciente.desfeito` e a mensagem; com o Reservio conectado, `aviso_paciente.desfazer` vem falso.
5. **O painel, por último.** Saiu (DEC-369): o arrastar na grade (Dia e Semana), a janela, a mensagem rápida e a folha "Remarcar" com os
   horários livres no celular, como na prancheta; os nomes da seção 4.3 entraram no dicionário. O erro
   `fora_da_grade` com `feriado` (o nome do feriado) diz "É feriado (nome)" no lugar de "Fora dos horários de
   atendimento". A folha "Remarcar" com os horários livres abre em qualquer tela (o arrastar é atalho); a dica some
   depois de 3 remarcações na mesma aba (o painel não guarda nada no navegador); o painel coube nos 400 KB com a
   montagem sem os comentários do CSS e sem o recuo das linhas.

## 6. O que fica de fora desta vez

- Arrastar para mudar a duração (puxar a borda da consulta).
- Arrastar no Mês e na Lista.
- Arrastar de um médico para outro no modo médicos (muda o médico, não só o horário).
- Mover várias consultas de uma vez (o médico faltou).

## 7. Decidido pelo Jean em 12/12/2026

O Jean respondeu "como sugerido" às 5 perguntas ([DEC-363](../decisoes.md#dec-363)):

1. **Ao soltar, uma janela confirma** (nível 2), com o horário antigo, o novo e a mensagem que o paciente vai receber.
   O "Desfazer" vem depois, na mensagem rápida.
2. **O aviso ao paciente vem marcado**, com o texto à mostra (a recepção desmarca quando já combinou por telefone), e
   sai 1 minuto depois, para dar tempo de desfazer.
3. **Com o Reservio, também arrasta:** o horário é conferido lá ao soltar e a reserva antiga vai para "Para fazer no
   Reservio", como no "Remarcar" de hoje; **sem "Desfazer"** (desfazer seria outra reserva lá), e a janela diz isso.
4. **O bloqueio (almoço, folga) não arrasta** nesta primeira versão; abre a folha "Editar bloqueio", como hoje. Entra
   depois se a recepção pedir.
5. **A consulta anda de 15 em 15 minutos** e só encaixa onde a grade deixa; o horário quebrado (10:10) vai pelo "Outro
   dia ou hora à mão".
