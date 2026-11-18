# Pente fino da camada 3: interface, 03/11/2026

O prompt é o [`docs/pente-fino/3-interface.md`](../pente-fino/3-interface.md), com as regras do
[`pacotes.md`](../mapa/pacotes.md): só bug, nada novo, não trocar o que funciona, nenhuma Issue. Cada bug abaixo tem um
teste que falhou antes da correção e passa depois.

## Base

- `rxsync-sistema`: `9a12d63` (a `main` de 03/11/2026, com o #248), e depois `876e21d`, o pedido de cópia nova do n8n em
  `.github/backup-agora`, antes de mexer no workflow 24. A Action "Cópia diária do n8n" rodou nesse commit (sucesso) e
  não trouxe nada: o `n8n/24` do repositório é o mesmo da produção.
- `rxsync`: `12a3e30` (a `main` de 02/11/2026).
- Testes de antes: no Chrome, os 45 testes de tela do `rxsync` passaram (`node scripts/testes_tela.mjs`) e a
  demonstração também (`node scripts/demo_clinica_telas.mjs`, 170 fotos). **Nada já falhava.** O motor do Safari
  (`NAVEGADOR=webkit`) não está instalado neste ambiente e não roda aqui; o GitHub roda os testes do painel nele em
  todo PR.

## O que foi lido (por inteiro)

| Peça | O que é | Resultado |
| --- | --- | --- |
| `painel/fonte/` 01 a 12, 99, `pagina.html`, `estilo.css`; `painel/app.js`, `sw.js`, `faq.js`, `tour.js`, `tour.css` | o painel da clínica | **I-01, I-02, I-04, I-05, I-06**; D-01, D-02 |
| workflow 24, nó "Achar pelo token" (a `conta` que o painel recebe) e "Preparar assinatura" | o servidor das telas | **I-03** |
| `central/fonte/` 01 a 11, 99, `pagina.html`, os 4 estilos; `central/sw.js`, `manifest.webmanifest` | a Central | **I-07, I-08**; D-05 |
| `index.html` (estilo, dados estruturados, as seções e o script) | a página inicial | **I-09**; D-03 |
| `contratar.html`, `conectar.html`, `teste.html`, `autoedicao.html`, `404.html`, `assistente-whatsapp-clinica/index.html` | contratação, conexão, teste, redirecionamento, 404 e a página do anúncio | sem bug (observações abaixo) |
| `onboarding.html` | o formulário de configuração | **I-10** |
| `conta-excluir.html` | cancelar e excluir a conta pelo link do e-mail | **I-11** |
| `assets/consentimento.js`, `assets/ancora/site.css`, `assets/ancora/tokens.css` | cookies, chat e o Âncora no site | sem bug |
| `guias/_fonte/` (LEIA-ME, molde e os 6 guias) | os guias (as páginas `guias/*/index.html` são montadas daí; o `verificar_site.mjs` confere que batem) | sem bug |
| `demo/clinica/` (entrada, `comum/` inteira, central, escopo, manual) | a demonstração | **I-12**; D-03, D-04 |
| `demo/clinica/app/` (`app.js`, `app.css`, `index.html`) | o app do paciente da demonstração, que não muda (CLAUDE.md) | lido; uma observação, sem correção |
| `docs/front/metodo.md`, `docs/mapa/painel-novo.md`, `central.md`, `central-design.md`, `site.md`, `demonstracao-dados.md` | as fontes do que a tela promete | D-02 |

**O que não deu para ler inteiro:** nas linhas muito longas (acima de 600 a 900 letras) do `demo/clinica/comum/manual.js`,
`demo/clinica/central/central.js`, `demo/clinica/app/app.js` e `demo/clinica/escopo/itens.js`, o fim de algumas linhas
(o texto do manual e das descrições dos itens) ficou cortado na leitura, por tamanho. Em `demo/clinica/comum/icones.js`,
os caminhos dos desenhos (dados SVG) não foram lidos um a um. O texto da demonstração é conferido pelo
`verificar_site.mjs` (palavras do CFM, preço, prazo) e pelo `demo_clinica_telas.mjs`.

## Bugs (12), todos com prova e corrigidos

| Bug | Onde | O que se promete (fonte) | O que acontecia | Prova | Pacote |
| --- | --- | --- | --- | --- | --- |
| **I-01** | `rxsync` `painel/fonte/03_casca.js`, `buscaAbrir` | a busca do topo acha pacientes (painel-novo, seção 7, item 16) | quando nenhuma tela nem consulta tinha o nome, o bloco "Pacientes" não entrava na página: a resposta do servidor chegava e a busca mostrava "Nada encontrado" | `scripts/painel_pacientes.mjs`, passo 1b | P06 |
| **I-02** | `rxsync` `painel/fonte/05_campos.js`, `salvarCampo` | erro do servidor não limpa o campo (prompt, item 3) | recusado, o campo voltava ao texto antigo e o que a pessoa escreveu sumia | `scripts/painel_campo_recusado.mjs` (novo) | P09 |
| **I-03** | `rxsync-sistema` workflow 24, nó "Achar pelo token" | Hoje mostra "Cancelamento agendado para … Desistir do cancelamento" (painel-novo, seções 8, 12 e 13) | o 24 não mandava `conta.cancelar_em`: o aviso nunca aparecia | `scripts/cenarios/24_abrir_cancelamento_agendado.json` (novo) | P11 |
| **I-04** | `rxsync` `painel/fonte/07_agenda.js`, "Excluir todas as canceladas (N)" | apaga as N canceladas que a lista mostra (o botão diz N) | o painel pedia `agenda_excluir_cancelados`, e o servidor apagava **todas** as canceladas da clínica: também as de outro médico (com o filtro de médico) e as de mais de 90 dias, que a lista não mostra. Dado apagado sem aviso | `scripts/painel_cancelados.mjs` (novo) | P04 |
| **I-05** | `rxsync` `painel/fonte/12_chat.js`, `chatEnviar` | o que se digita não se perde (item 3) | sem conexão, o campo já tinha sido limpo: o texto sumia (e ficava no histórico mandado ao servidor na próxima vez) | `scripts/painel_chat_confirmar.mjs`, passo 3 | P10 |
| **I-06** | `rxsync` `painel/tour.js` | o texto usa o nome do botão (item 4) | Hoje dizia "marque como visto" (o botão é "Resolvido"); WhatsApp da clínica dizia "Se aparecer \"Conectar\"" (o botão da tela é "Reconectar ou trocar o número") | `scripts/painel_tour.mjs` (o nome entre aspas existe na tela) | P09 |
| **I-07** | `rxsync` `central/fonte/08_prospeccao.js`, "Começar do texto atual" | níveis de confirmação de 0 a 3, nunca o `confirm()` do navegador (método) | usava a caixa do navegador | regra nova no `verificar_site.mjs` (sem `confirm()`, `alert()` nem `prompt()` no painel, na Central e na demonstração) | P14 |
| **I-08** | `rxsync` `central/fonte/06_telas.js`, `07_admin.js`, `08_prospeccao.js`, `09_demonstracoes.js` | o caminho usa os grupos do menu (DEC-191) | Prospecção e Demonstrações diziam "Marketing", Segurança, API e Ajustes diziam "Administração" e Avisos dizia "Análise" | `scripts/central_caminho.mjs` (novo) | P13 |
| **I-09** | `rxsync` `index.html`, o gráfico de exemplo do painel | a barra mais alta em destaque (`.barras i.alto`) | `<i class="a81" class="alto">`: o navegador ignora o segundo `class`, e o destaque não aparecia | regra nova no `verificar_site.mjs` (atributo repetido na mesma tag) | P01 |
| **I-10** | `rxsync` `onboarding.html`, `addFaq` | "o que você digitar fica guardado neste navegador" (a própria página) | as perguntas de "Adicionar pergunta" não iam para o rascunho ao sair do campo: fechar a aba perdia o texto | `scripts/onboarding_csp.mjs`, etapa 6 | P02 |
| **I-11** | `rxsync` `conta-excluir.html`, "Confirmar o cancelamento" | "Tente de novo" (a mensagem da própria página) | recusado, a página escondia o pedido e o botão; o link já tinha saído do endereço, então recarregar não servia | `scripts/conta_excluir.mjs`, passo 2 | P19 |
| **I-12** | `rxsync` `demo/clinica/comum/demo.js`, `escuro()` | "o escuro só pela escolha da pessoa" (`comum/ancora.css`) | com o iPad em modo escuro, a entrada, o escopo e o manual ficam claros, mas o botão dizia "Usar o tema claro" e o primeiro toque não mudava nada | `scripts/demo_tema.mjs` (novo) | P15 |

As correções são as menores possíveis: nenhuma muda o arranjo de tela. As que mudam o que se vê só consertam o que a tela
já prometia (o aviso do cancelamento, o destaque do gráfico, o nome do grupo no caminho, a janela da Central no lugar da
caixa do navegador).

## Fotos

Em [`fotos/2026-11-03-camada-3/`](fotos/2026-11-03-camada-3/), a 390, 820 e 1024 px, antes (a `main`) e depois (o PR),
com o servidor simulado: `I-01-busca`, `I-02-campo-recusado`, `I-03-hoje-cancelamento` (só depois: antes, o servidor não
mandava a data e o aviso não existia), `I-04-canceladas`, `I-05-chat`, `I-06-tour-whatsapp`, `I-08-central-caminho`
(820 e 1024: no celular o caminho não aparece), `I-11-conta-excluir` e `I-12-demo-tema` (o aparelho em modo escuro). O I-07,
o I-09 e o I-10 não mudam o que se vê numa foto (a janela, uma barra de 92 px e o rascunho).

## Decisões do Jean (não corrigidas)

**D-01. Conta › Plano e pagamento, "Cancelar e excluir a conta" (`painel/fonte/11_conta.js`, linha 98).** Para a clínica
mensal, o texto diz "Pelo contrato, o aviso é de 30 dias: a assistente funciona até lá". Mas, para a clínica que ainda
não foi ao ar, o servidor (`rx_conta_exclusao_caso`, caso `sem_golive`) encerra o contrato no dia. O texto da tela
promete o que o servidor não faz nesse caso.
- A: o texto usa o `golive` que o `assinatura_ver` já manda: sem go-live, "O contrato termina hoje" (só o texto muda).
- B: deixar como está (a página do link, `conta-excluir.html`, já mostra o texto certo do servidor antes de confirmar).
- **Recomendação: A**, num PR pequeno: a página do link corrige, mas a primeira frase que a pessoa lê está errada.

**D-02. "Pedido anual em análise" (`docs/mapa/painel-novo.md`, linha 515).** O mapa lista um cartão em Hoje ("Recebemos
seu pedido") que o painel não tem. Criar seria função nova; tirar do mapa é decidir que ele não vai existir.
- A: tirar a linha do mapa. B: guardar para quando o pedido de ciclo anual pelo painel voltar ao plano.
- **Recomendação: A** (o pedido hoje vai pelo "Pedir mudança de ciclo ou plano" e a resposta é por e-mail).

**D-03. Regras de visual que a máquina não confere no site e na demonstração.** O `conferirP12` do `verificar_site.mjs`
só olha o painel e a Central. No site (`index.html`) e na demonstração há animação acima de 300 ms (as bolhas do celular
0,35 s, os cartões 0,4 s, o pulo da agenda 0,6 s, o "digitando" de 1 s e o ponto que pisca, sem fim; na demonstração, a
folha 0,42 s, a confirmação 0,9 s e o aviso 0,5 s), letra abaixo de 12 px na demonstração (o marcador "item N", a etiqueta
"Demonstração", as etiquetas do manual e o eixo do gráfico da central) e degradê no ícone da marca do site (`.marca-ic`, no
`index.html` e no `teste.html`) e num bloco da entrada da demonstração. Consertar muda o que o visitante vê.
- A: um PR só de visual que estende a regra ao site e à demonstração e ajusta o que ela acusar (o app do paciente fica
  de fora, porque não muda).
- B: deixar como está.
- **Recomendação: A**, num PR próprio, com as fotos de antes e depois.

**D-04. Demonstração, central › Metas e plano.** A tela tem o campo "Plano alimentar" e o botão "Enviar ao app", mas só
as metas vão; o plano que aparece no app é fixo (o app não muda). O texto promete mais do que a tela faz.
- A: tirar o campo da central da demonstração. B: deixar (é demonstração, e o escopo diz o que entra).
- **Recomendação: A** (uma linha), ou B se o Jean usa o campo para mostrar ao médico como seria.

**D-05. Central: a janela de confirmação fecha antes de mandar.** Em toda ação da Central, o `pedirAcao` fecha a janela e
só então o servidor responde; se ele recusa (um valor fora do limite, por exemplo), o motivo aparece na mensagem rápida
e o que foi digitado na janela (motivo, valores) tem de ser escrito de novo. Mudar é redesenhar o fluxo de todas as ações.
- A: a janela espera a resposta e, recusada, fica aberta com o motivo. B: deixar como está (o Jean é o único que usa).
- **Recomendação: B** por enquanto; A se acontecer com frequência.

## Escolhas do Jean (no PR, 03/11/2026) e conferência do workflow 24

**D-01: A. D-02: A. D-03: B. D-04: A. D-05: B** (DEC-196). Aplicado: D-01 no `rxsync` (`painel/fonte/11_conta.js`,
com o caso novo no `scripts/painel_equipe.mjs`, que falhava antes); D-02 aqui (a linha saiu do `painel-novo.md`);
D-04 no `rxsync` (`demo/clinica/central/central.js` e o manual da demonstração). D-03 e D-05: nada muda.

O Jean pediu, antes do Merge, para conferir se apagar as canceladas uma a uma com o `agenda_excluir` (a correção do
I-04) faz o mesmo que o `agenda_excluir_cancelados` fazia. O caminho dos dois no workflow 24 é o mesmo ("Montar
consulta agenda" › "Gravar na agenda" › "Levar ao Reservio?" › "Agenda Postgres" › "Mandar link de pagamento?" e
"Aviso de agenda"), com "Registrar ação (painel)" ao lado:

| O quê | `agenda_excluir_cancelados` (antes) | `agenda_excluir`, uma vez por consulta (agora) | Igual? |
| --- | --- | --- | --- |
| O que apaga | `DELETE` das canceladas da clínica (todas) | `DELETE` da consulta, só se ela está cancelada | o mesmo `DELETE`, só que nas da lista (é a correção) |
| Aviso ao paciente | nenhum (o link de pagamento só sai no `agenda_criar` pedido; o banco não tem gatilho no `DELETE` de `agendamentos`, só no `INSERT` e no `UPDATE`, sql/021) | nenhum | sim |
| Reservio | não vai ("Levar ao Reservio?" só para criar, editar e cancelar) | não vai | sim |
| Quem pode | dono e equipe (os dois na mesma lista do `rx_painel_pode`) | dono e equipe | sim |
| Respostas da pré-consulta | saem junto (sql/018) | saem junto | sim |
| Registro do painel (`painel_registro`, 12 meses) | 1 linha, "agenda_excluir_cancelados" | 1 linha "agenda_excluir" **por consulta** | **não**: N linhas no lugar de 1 |
| Aviso interno (Central › Avisos, assunto Painel) | 1 aviso: "Excluiu N consulta(s) cancelada(s)" | 1 aviso "Consulta cancelada excluída" **por consulta** | **não**: N avisos no lugar de 1 |

Para o paciente e o Reservio, é igual. **Não é igual no registro e nos avisos internos:** apagar 12 canceladas gera 12
linhas no registro de acessos da clínica (Conta › Acessos recentes mostra as 100 mais recentes) e 12 avisos na Central.
Nada foi mudado por causa disso; o Jean decide (ver a mensagem no PR).

## Observações (sem correção, nem bug provado)

- `docs/mapa/site.md`, linhas 204 a 211, descrevem a caixa da Implantação completa pelos Termos v7 (o site já está na
  v8): fica para a camada 7 (documentos).
- `painel/fonte/11_conta.js`, linha 138: "O código expirou. Toque em Reconectar de novo." (o botão é "Reconectar ou
  trocar o número"); é texto, da camada 4, e o sentido é claro.
- `contratar.html`: a mensagem de erro do envio diz "fale com a gente pelo WhatsApp", e a página não mostra o número.
- Escopo da demonstração: uma escolha tocada e a página fechada em menos de 1,5 s não é gravada (o envio espera 1,5 s).
- App do paciente da demonstração (não muda): "1 garrafa (500 mL)" mostra "+4 pontos", e os pontos do dia contam 2 por
  registro de água.
- `onboarding.html`, etapa 6: dois cartões na mesma etapa e mais de duas telas de rolagem no celular (redesenho, não
  conserto).

## Testes depois

- `rxsync`: `node scripts/verificar_site.mjs` (tudo certo, 49 páginas) e `node scripts/testes_tela.mjs` no Chrome (ver
  o PR). Os testes novos (`painel_campo_recusado`, `painel_cancelados`, `central_caminho`, `demo_tema`) entram sozinhos
  na lista.
- `rxsync-sistema`: `node scripts/rodar_cenarios.mjs 24_` (129 cenários, nenhuma falha), `node scripts/rodar_testes.mjs`
  e `node scripts/verificar.mjs`.

## PRs e ordem do Merge

1. `rxsync-sistema` (este relatório, as fotos, o mapa e o workflow 24): primeiro, porque o aviso de Hoje (I-03) depende
   do servidor.
2. `rxsync` (as correções das telas): depois.

## Retomada de 2026-11-18

Este relatório ficou desatualizado: desde a base (`rxsync` `12a3e30`), saíram o `autoedicao.html` (DEC-213), a
demonstração por link (`demo/clinica/` e a seção Demonstrações da Central, DEC-214) e a faixa "Crie sua senha" do
painel (DEC-212); entraram a página `painel-da-clinica/`, a entrada nova do painel e da Central (DEC-203), a Prospecção
em 5 passos e sem abas (DEC-211), o congelar, renovar, reativar, excluir e "Editar o cadastro" na Central (DEC-205 e
DEC-206) e a revisão de texto da página inicial (DEC-198 a DEC-202). Hoje são 25 páginas e 6 guias.

Resultado da retomada na interface: **sem bug** nas telas. Detalhes no
[relatório da retomada](2026-11-18-pente-fino-retomada.md).
