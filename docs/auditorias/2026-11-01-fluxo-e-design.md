# Fluxo e design depois do rebranding (01/11/2026)

**Pedido do Jean:** no rebranding (DEC-156) o fluxo veio primeiro (o dicionário de nomes, as 120 ações, os 8 moldes, o
lugar de cada tela e os caminhos, no [`painel-novo.md`](../mapa/painel-novo.md) e nas pesquisas P1, P12 e P13 do
[`docs/front/plano.md`](../front/plano.md)) e o visual (Âncora) depois. Desde 26/10/2026 entraram muitas coisas novas na
interface: os S1 a S13 da #203 e o [plano dos testes do Jean](../planos/2026-10-31-testes-do-jean.md) (onboarding em
listas, "Pagamento confirmado", Implantação completa, avisos da Central, notificações, instalar o app, tour, entrada por
e-mail). Esta auditoria confere se tudo isso continua no fluxo e no padrão, ou se foi "colado" onde coube.

**O que ficou de fora:**
- o código: nada foi mudado nas telas, nos workflows nem no banco (só documentação, neste PR);
- o projeto do antigo cliente Enterprise (DEC-153) e o app do paciente da demonstração;
- os guias do site (têm o próprio `guias_telas.mjs` e o PR de cada guia);
- o que o plano da #225 ainda tem aberto (o PR 11, Asaas em produção, e o item 17).

**Base:**
- `rxsync` 1ef9cfd (Merge do #107, o tour);
- `rxsync-sistema` ff11f40 (Merge do #231, o PR 8).

**Como foi feito:**
1. Listei pelo `git log` tudo o que mudou na interface desde o pente fino de 26/10 (`rxsync` 060198f e
   `rxsync-sistema` 1ccde53): 72 commits no `rxsync` e 91 no `rxsync-sistema` (seção "Começo").
2. Li o diff de cada tela (painel, Central, página inicial, contratar, onboarding, conectar) e dos e-mails (workflows e
   SQL 065 a 083), e comparei cada botão, cartão, aviso ou campo novo com o molde e a ordem da seção 9 do
   `painel-novo.md`, o manual de montagem (seção 7), o dicionário (seção 2), a lista de caminhos
   (`scripts/caminhos_validos.json`) e as regras da P1 e da P12 (seção 11).
3. Tirei fotos de cada tela mudada a 390 px (celular), 820 px (iPad em pé) e 1024 px (iPad deitado), com o n8n simulado
   dos testes de tela e dados inventados (nada saiu para a internet). As medidas de altura e de botões vêm do mesmo
   roteiro.
4. Rodei os dois verificadores (`verificar_site.mjs`: tudo certo, 48 páginas; `verificar.mjs`: tudo certo, 34 workflows)
   e procurei na lista de caminhos os nomes novos. O teste de alcance (`painel_alcance.mjs --gravar`) foi iniciado, mas
   não terminou em 15 minutos neste ambiente e foi parado sem gravar nada; gravar a lista de novo fica no PR 1 (FD-22).

**Legenda:** **certo** (está no lugar e no padrão) · **ajustar** (com a correção proposta, dentro do padrão que já
existe) · **decisão do Jean** (com a recomendação) · **fora** (com destino). Os achados vão de FD-01 a FD-41.

## Começo: o que mudou na interface desde 26/10/2026

| Quando | Onde | O que entrou na tela | Origem |
| --- | --- | --- | --- |
| 26/10 | Página inicial | ordem da P7, uma chamada só, comparação dos planos | `rxsync` #86 |
| 27/10 | Página inicial | a taxa de implantação explicada nos planos e nas Dúvidas | `rxsync` #87 (depois substituída pela DEC-182) |
| 27/10 | Painel › Hoje | "Atendendo só no teste" já ao abrir (S1); "Precisa de você" com os chamados (S3, P4); a faixa do teste com o Gestão liberado (DEC-166) | `rxsync` #88, #92 |
| 27/10 | Painel › Agenda | "Marcar como não vista" e "Desfazer o cancelamento" (S10, S13); "Chegou" e "Faltou" e o motivo do cancelamento (S4); "Ver a conversa" (S5) | `rxsync` #88, #92 |
| 27/10 | Painel › Assistente | Perguntas frequentes editáveis (S2); o chat com "Confirmar" e "O que mudou" (S11) | `rxsync` #92 |
| 27/10 | Painel › Resultados | Taxa de faltas (S4) | `rxsync` #92 |
| 27/10 | Central | o pedido de ajuda com a agenda no alto da ficha (S9); testes grátis por origem do clique (S15) | `rxsync` #92 |
| 27/10 | Painel como app | o chat e o trilho fora da barra e do entalhe do iPhone | `rxsync` #91 |
| 28/10 | Painel › Agenda | o botão "Horários" ao lado do ⋯ (#219); o Reservio do jeito novo (#220) | `rxsync` #101, #102 |
| 31/10 | Página inicial | botões, topo, a conversa no celular, o chat, sem a barra de baixo, o nome do CNPJ (itens 1 a 12) | `rxsync` #103 |
| 31/10 | Onboarding, conectar, painel | listas no onboarding, tela final com o painel, /conectar no Âncora, Hoje antes de conectar, chat sem asteriscos | `rxsync` #104 |
| 01/11 | Central, painel | Avisos com o texto, notificações, instalar (Central e painel); entrada da Central pelo e-mail (DEC-186) | `rxsync` #105, #106 |
| 01/11 | Contratar, Termos, Política, painel, Central | Implantação completa opcional, aceite de novidades, "Pagamento confirmado", Termos v8, Política v20 | `rxsync` #106 |
| 01/11 | Painel | tour na primeira vez em cada tela, "Rever o tour" | `rxsync` #107 |
| 27/10 a 01/11 | E-mails | a jornada do teste (DEC-166), "Alerta na Central", "Código de entrada na Central", "Implantação completa — RXSync", o e-mail do 22 com o painel pronto, o aviso dos Termos v8 | `rxsync-sistema` #206, #229, #230, #231 |

## Meio: os achados, por área

### Hoje (painel)

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-01 | Hoje no primeiro dia | **ajustar** | Na mesma tela, de cima para baixo: o cartão "Instale o painel no seu aparelho" com 6 passos, o cartão "Falta conectar o WhatsApp", os "Primeiros passos" (que repetem "WhatsApp conectado · A fazer") e o cartão do tour por cima dos primeiros passos (no celular, por cima do cartão de estado). "Precisa de você" só aparece depois de 1,5 tela no iPad em pé. O molde A pede "o que precisa de ação antes do que é informação" e a regra 12 do manual, uma faixa ou aviso por vez. **Correção:** (1) o instalar e o "Ativar notificações" viram uma linha a mais em "Primeiros passos" ("Instalar o painel neste aparelho"), e o passo a passo abre numa folha (molde H), sem cartão próprio no alto; (2) "WhatsApp conectado" sai dos primeiros passos enquanto o cartão de estado disser "Falta conectar o WhatsApp"; (3) o tour de Hoje não começa na mesma abertura em que há cartão de estado (começa na próxima), e o cartão do tour fica do lado oposto da área apontada. Fotos: [390](../front/fotos/fluxo-painel-hoje-primeiro-dia-390.png), [820](../front/fotos/fluxo-painel-hoje-primeiro-dia-820.png), [1024](../front/fotos/fluxo-painel-hoje-primeiro-dia-1024.png). |
| FD-02 | "Agora não" do instalar (painel e Central) | **ajustar** | Vale só até fechar a página (fica na memória); o plano (item 28) dizia "some por 30 dias". Quem usa sempre no navegador vê o cartão a cada abertura. **Correção:** guardar a escolha no aparelho por 30 dias (conveniência do aparelho, como a lembrança de "Lembrar este aparelho"), com a leitura protegida se o navegador não deixar guardar. |
| FD-03 | "Precisa de você" com os chamados (S3, P4) | **certo** | No lugar do molde A ("o que precisa de mim"), com a urgência primeiro, "Abrir no WhatsApp" e "Resolvido" (nível 0). Foto: [390](../front/fotos/fluxo-painel-hoje-dia-390.png), [1024](../front/fotos/fluxo-painel-hoje-dia-1024.png). |
| FD-04 | O nome do bloco | **decisão do Jean** | O painel escreve "Precisa de você" (o título em Hoje e o tour); a DEC-171, o catálogo, o assunto da Central e o texto da notificação escrevem "Precisam de você". É a mesma coisa com dois nomes (decisão 12 do rebranding). **Recomendação:** "Precisa de você" em tudo o que se vê (é o título que a clínica já lê); a DEC-171 fica como está (registro). |
| FD-05 | A faixa do teste com o Gestão liberado; Resultados › Taxa de faltas | **certo** | A frase vai no cartão de estado; a taxa de faltas é mais um número do molde G, com a explicação quando não há marca. |
| FD-06 | Antes de conectar o WhatsApp (item 22) | **certo** | Sem a faixa "Atendendo só no teste" e sem o "Voltar" quebrado; o cartão "Falta conectar o WhatsApp" tem "Conectar" (principal) e "Testar a assistente" (secundário). |
| FD-07 | Cabeçalho no iPad em pé | **ajustar** | A 820 px, o estado longo ("Falta conectar o WhatsApp") encosta no nome da clínica ao lado. **Correção:** o mesmo corte com "…" que o estado já tem no celular, ou o nome da clínica escondido quando o estado é longo, sem mexer na ordem do cabeçalho (regra 1). Foto: [820](../front/fotos/fluxo-painel-hoje-primeiro-dia-820.png). |

### Agenda

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-08 | A consulta (molde C) | **ajustar** | Uma consulta que já começou, não paga e já vista mostra **6 ações rápidas**: "Marcar como paga", "Enviar link agora", "Remarcar", "Marcar como não vista", "Chegou" e "Faltou". O molde C pede até 3. "Enviar link agora" e "Remarcar" numa consulta que já passou quase nunca servem. **Correção:** antes do início: "Marcar como paga", "Enviar link agora" e "Remarcar"; depois do início: "Chegou", "Faltou" e "Marcar como paga". "Marcar como não vista" desce para uma linha discreta antes da zona de perigo (o raro longe do uso diário, regra 7). Foto: [390](../front/fotos/fluxo-painel-consulta-passada-390.png), [1024](../front/fotos/fluxo-painel-consulta-passada-1024.png). |
| FD-09 | O botão "Horários" ao lado do ⋯ (#219) | **certo** | Não é aba (regra 5) e leva ao índice de ajustes (molde D); está nas três visões. Foto: [390](../front/fotos/fluxo-painel-agenda-390.png). |
| FD-10 | Cancelar com motivo, desfazer o cancelamento, "Chegou" e "Faltou" | **certo** | Cancelar continua nível 2, com o motivo opcional na própria janela; desfazer é nível 2 e diz que nada vai ao paciente; "Chegou" e "Faltou" são nível 0 com "Desfazer". |
| FD-11 | "Ver a conversa" e "Abrir a conversa no WhatsApp" | **ajustar** | Dois botões sobre a mesma conversa, em blocos separados (um numa caixa, outro solto embaixo). **Correção:** os dois no mesmo bloco "Conversa com a assistente" ("Ver aqui" e "Abrir no WhatsApp"). |
| FD-12 | Integração › Reservio | **fora** | Um cartão por serviço e a lista "Para fazer" na mesma página pesam a tela, mas o desenho dessas telas já é a #223 (pede o desenho aprovado antes). |

### Pacientes

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-13 | "Pacientes › ⋯ › Organizar › Importações" no texto da janela de importar | **certo** | É o caminho de toque que existe (a lista o tem como "Pacientes › Mais › Organizar…", a mesma convenção do ⋯). |

### Assistente

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-14 | Assistente › O que ela sabe › Perguntas frequentes | **ajustar** | Cada pergunta é um cartão aberto com os dois campos (até 20), e "Salvar as perguntas" fica no fim: com 6 perguntas, a página tem 2.549 px no celular (mais de 3 telas; a regra 9 pede até cerca de 2). Sair da página com mudança não pergunta "Descartar?" (regra 6). **Correção:** o mesmo desenho de "Perguntas antes de agendar" (E + C): a lista das perguntas (a pergunta e o começo da resposta), "Adicionar pergunta" e cada uma numa folha (molde H) com "Salvar" (grava a lista inteira, como hoje) e "Remover" no fim. Foto: [390](../front/fotos/fluxo-painel-faq-390.png), [1024](../front/fotos/fluxo-painel-faq-1024.png). |
| FD-15 | "Acrescentar pergunta" | **ajustar** | O resto do painel e o onboarding usam "Adicionar" ("Adicionar médico", "Adicionar tipo de consulta"). **Correção:** "Adicionar pergunta" (entrou no dicionário). |
| FD-16 | "Testar a assistente" antes de conectar | **certo** | Abre numa folha (molde H) com "Conversar com a assistente" e o atalho para conectar. |
| FD-17 | Chat do assistente de gestão: "Confirmar"/"Não" e "O que mudou" (S11); sem asteriscos | **certo** | O cartão de confirmação não fica no lugar do botão que abriu e repete o que o WhatsApp faz. |

### Conta e entrada do painel

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-18 | Entrada › "Primeiro acesso: criar senha" | **ajustar (prioridade alta)** | A caixa diz "Li e aceito os Termos de Uso, versão **2026-10-v7**" com o link para a **v8** (`painel/fonte/pagina.html`, linha 48). Quem cria a senha aceita a v8 lendo "v7". **Correção:** o texto montado da mesma constante `VERSAO_TERMOS` que o link usa, e o `painel_entrada.mjs` confere que a versão escrita é a do link. |
| FD-19 | "Criar a senha" no fim do onboarding e no e-mail do 22 | **ajustar** | O onboarding e o e-mail "Último passo — conectar o WhatsApp" dizem para tocar em "Criar a senha"; o botão do painel se chama **"Primeiro acesso: criar senha"**. **Correção:** os dois textos citam o nome do botão como ele é. Foto: [390](../front/fotos/fluxo-onboarding-fim-390.png). |
| FD-20 | Conta › Ajuda › "Rever o tour"; Plano e pagamento com a Implantação completa; faixa dos Termos v8 | **certo** | No grupo Ajuda, ao lado de "O que mudou no painel"; a linha do suporte só para quem contratou. Fotos: [conta 390](../front/fotos/fluxo-painel-conta-390.png), [plano 390](../front/fotos/fluxo-painel-plano-390.png). |
| FD-21 | Peso do painel | **decisão do Jean** | O `painel/index.html` tem **399,1 KB** (408.726 bytes) e o limite do `verificar_site.mjs` é 400 KB: sobra menos de 1 KB. O mapa ainda dizia 372 KB (corrigido neste PR). FD-01, FD-08 e FD-14 mexem no painel. **Recomendação:** manter o limite e fazer como o tour (DEC-178): a FAQ (e o que crescer) vai para um arquivo à parte carregado só ao abrir a página. Alternativa: subir o limite (não recomendado; a meta era a metade do painel antigo). |
| FD-22 | Lista dos caminhos de toque | **ajustar** | A `scripts/caminhos_validos.json` (as duas cópias, iguais) foi gravada em 28/10, antes das telas da #225: não tem "Rever o tour" (o plano deixou a cópia para o PR 11, que ainda não veio). **Correção:** gravar de novo com o `painel_alcance.mjs --gravar` no PR do site e copiar para cá no PR do mapa (regra do CLAUDE.md). |

### Central

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-23 | "Mandar alerta de teste" em Avisos | **ajustar** | Fica no fim da lista: com 91 avisos, a **17.064 px** do topo no celular e a **11.626 px** no iPad. É o exemplo do Jean: ele não achou. Testar é sobre o aparelho e o e-mail, não sobre a lista. **Correção:** o botão vai para Mais › Segurança › "Notificações neste aparelho", ao lado de "Ativar notificações" (ou "Salvar"); no fim de Avisos fica só "Apagar os lidos" (o perigoso no fim, separado). Fotos: [topo 1024](../front/fotos/fluxo-central-avisos-1024-topo.png), [fim 390](../front/fotos/fluxo-central-avisos-390-fim.png), [Segurança 1024](../front/fotos/fluxo-central-seguranca-1024.png). |
| FD-24 | A lista de Avisos | **ajustar** | O plano (item 26) pedia "o mais novo no alto, agrupado por dia"; a lista vem sem os dias e com até 300 avisos de uma vez. **Correção:** um título por dia (Hoje, Ontem, dd/mm) e os 50 mais novos, com "Mostrar mais 50" (o mesmo de Pacientes no painel). |
| FD-25 | O nome do tipo do aviso | **ajustar** | O rótulo vem da lista `TIPOS` da tela; um tipo que não está nela aparece com o nome técnico (na foto, feita com tipos inventados, aparece `senha_criada`). Nenhum teste confere que os tipos gravados desde o PR 6 têm rótulo. **Correção:** conferir os tipos que o 01, o 02 e o 04 gravam e completar a lista; o `central_avisos_app.mjs` passa a conferir que nenhum aviso aparece com "_". |
| FD-26 | Hoje da Central: "Instale a Central no iPad" | **ajustar** | O cartão de instalar fica acima de "Precisa da sua atenção" e, no computador, fala em iPad. **Correção:** o cartão desce para o fim de Hoje, com o título "Instale a Central" (o passo a passo do iPad continua; no Chrome, "Instalar app"); "Agora não" por 30 dias (FD-02). Foto: [820](../front/fotos/fluxo-central-hoje-820.png). |
| FD-27 | Ficha › Cobrança: "Cancelar a cobrança da implantação" | **ajustar** | O botão tem o nome novo, mas a janela que ele abre diz "Isentar a implantação de (clínica)" e mostra "Implantação: R$ 999 → R$ 0". **Correção:** a janela com o mesmo nome do botão e o texto da Implantação completa. Foto: [1024](../front/fotos/fluxo-central-ficha-1024.png). |
| FD-28 | Ficha: "Cobrar a Implantação completa" | **decisão do Jean** | O plano (item 13) previa uma ação para cobrar o serviço de quem não marcou na contratação; ela não entrou no PR 8 nem no PR 9 (precisa de uma ação nova no 04 e no banco). **Recomendação:** tirar do plano até a primeira clínica pedir (o serviço é opcional e a contratação já oferece). |
| FD-29 | Ficha › "Enviar conversas" | **ajustar** | O texto ainda diz "O arquivo não passa pela Central, pelo banco nem pelo Telegram". **Correção:** sai "nem pelo Telegram". |
| FD-30 | Entrada pelo e-mail (DEC-186); Mais › Segurança só com as notificações | **certo** | Nenhum texto de app autenticador, código de recuperação ou Telegram na entrada nem em Segurança. |
| FD-31 | Ficha › Contato (Implantação completa, e-mails de novidades); Crescimento › testes por origem; o pedido de ajuda no alto da ficha | **certo** | Cada um no bloco que já existia, sem cartão novo no alto. |
| FD-32 | O passo a passo de instalar em Hoje e em Segurança | **certo** | É o mesmo texto em dois lugares, mas o de Hoje some quando a Central está instalada e o de Segurança é onde se liga a notificação. |

### Site (página inicial, contratar, onboarding, conectar)

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-33 | Contratar: "Quero a Implantação completa" | **ajustar** | A caixa está no passo 5, "Confira suas respostas", depois dos aceites dos Termos e do Anexo II; o resumo logo acima não muda quando ela é marcada, e o passo de conferir fica com 4 caixas e 2 botões. No molde F, "Confira suas respostas" é para conferir; uma escolha que muda o preço fica no passo do plano. **Correção:** a caixa vai para o passo 1 ("Escolha o plano"), logo abaixo do preço, que passa a mostrar "+ R$ 999 da Implantação completa, uma vez só" quando marcada; o resumo ganha a linha "Implantação completa" com "Alterar". O aceite de novidades fica no passo 5, ao lado dos Termos. Fotos: [confira 390](../front/fotos/fluxo-contratar-confira-390.png), [passo 1 390](../front/fotos/fluxo-contratar-passo1-390.png). |
| FD-34 | "Pagamento confirmado" e "Configurar a assistente agora" | **certo** | A tela de concluído do molde F, com uma ação principal. |
| FD-35 | Onboarding em listas e a tela final com dois caminhos | **certo** | Molde F; "Conectar o WhatsApp agora" principal e "Ir ao painel e criar a senha" secundário, separados por uma linha (só o texto do FD-19 muda). Foto: [1024](../front/fotos/fluxo-onboarding-fim-1024.png). |
| FD-36 | /conectar | **certo** | O mesmo cabeçalho branco do contratar e do onboarding, sem degradê nem sombra (o `verificar_site.mjs` confere). |
| FD-37 | Página inicial: a Implantação completa nos planos e nas Dúvidas, o rodapé dos planos em lista, sem a barra de baixo | **certo** | Os preços vêm da cópia oficial (o `verificar_site.mjs` confere o R$ 999 junto de "Implantação completa"). |

### E-mails

| # | O quê | Classificação | Achado e correção |
| --- | --- | --- | --- |
| FD-38 | Os e-mails novos (jornada do teste, "Alerta na Central", "Código de entrada na Central", "Implantação completa — RXSync", o aviso dos Termos v8) | **certo** | Na moldura da P12 (o `verificar.mjs` confere) e sem Telegram. Faltavam na seção 4 do `painel-novo.md` (corrigido neste PR). |
| FD-39 | O e-mail do 22 | **ajustar** | É o FD-19 (o nome do botão "Primeiro acesso: criar senha"). |

### Documentação (corrigida neste PR)

| # | Onde | Classificação | O que estava e o que ficou |
| --- | --- | --- | --- |
| FD-40 | `docs/mapa/painel-novo.md` | **ajustar (feito)** | Telegram no mapa do produto, no dicionário e nas jornadas; a seção 4 sem os e-mails novos e com "Taxa de implantação"; a seção 8 sem os estados novos (antes de conectar, instalar, notificações, tour); a seção 13 dizendo que há uma linha de notificações em Conta (não há); o tamanho de 372 KB. O dicionário ganhou 8 linhas: Precisa de você, Chegou/Faltou, Implantação completa, Tour, Instalar, Notificações, Avisos e Adicionar. |
| FD-41 | `docs/mapa/funcionalidades.md` (catálogo) | **ajustar (feito)** | Telegram em 1.02, 1.05, 6.02, 6.06, 7.02, 7.03, 9.07 e na tabela das comunicações; a pergunta das Dúvidas (1.06), os Termos v7 (2.04, 3.05), "isentar implantação" (6.28); os números 6.55 e 6.56 repetidos (os novos viraram 6.66 e 6.67); faltavam a Implantação completa (2.19), o aceite de novidades (2.20), "Pagamento confirmado" na página (2.21), o tour (3.66), instalar e notificações no painel (3.67), testar antes de conectar (3.68) e instalar a Central (6.68). |

**Resumo:** 41 achados: 17 certos, 20 para ajustar (2 já feitos neste PR, na documentação; o FD-39 é o mesmo do FD-19),
3 decisões do Jean e 1 fora (com destino).

## Fim: o plano das correções

Dois PRs, nesta ordem. Nenhum muda preço, Termos ou banco; um só workflow muda (o texto do e-mail do 22).

| Ordem | PR | Repositório | O que entra | O que o Jean confere |
| --- | --- | --- | --- | --- |
| 1 | **Ajustes de fluxo e design** | `rxsync` | Painel: FD-01 (Hoje no primeiro dia), FD-02 (30 dias), FD-07 (cabeçalho a 820 px), FD-08 (ações da consulta), FD-11 (conversa num bloco), FD-14 e FD-15 (FAQ em lista e folha, num arquivo à parte se o Jean aprovar FD-21), FD-18 (versão dos Termos na entrada), FD-04 se aprovado. Central: FD-23 (alerta de teste em Segurança), FD-24 (dias e 50 por vez), FD-25 (rótulos), FD-26 (instalar no fim de Hoje), FD-27 (janela da implantação), FD-29 (sem Telegram). Site: FD-33 (Implantação completa no passo 1), FD-19 (texto do onboarding). A lista de caminhos gravada de novo (FD-22). Testes: `painel_entrada`, `painel_faq`, `painel_tour`, `painel_p1`, `central_avisos_app`, `contratar_fluxo`, também no Safari os `painel_`. Fotos a 390, 820 e 1024 px. | No iPad: Hoje de uma clínica nova (nada empilhado no alto, o tour depois); uma consulta passada com 3 botões; Perguntas frequentes em lista; Central › Mais › Segurança › "Mandar alerta de teste"; contratar com a Implantação completa no passo 1. |
| 2 | **Mapa e e-mail do 22** | `rxsync-sistema` | Pede antes a cópia nova do n8n. Workflow 22: o texto do e-mail com "Primeiro acesso: criar senha" (FD-19). A cópia da lista de caminhos. O mapa (`painel-novo.md`, `central.md`, `site.md`, catálogo) com as telas como ficaram. As decisões do Jean que valerem (DEC nova para FD-04, FD-21 e FD-28). | Merge **depois do PR 1** e do "Publicar" verde. Actions verde. |

**Merge:** PR 1 (`rxsync`) → PR 2 (`rxsync-sistema`). O e-mail do 22 não depende do site, mas fica no mesmo PR do mapa
para ser um PR só do lado do servidor.

## Decisões do Jean

1. **FD-04 · O nome "Precisa de você" ou "Precisam de você".** Recomendação: **"Precisa de você"** em tudo o que se vê
   (painel, Central, notificação); a DEC-171 fica como registro.
2. **FD-21 · O peso do painel (399,1 de 400 KB).** Recomendação: **manter os 400 KB** e levar a FAQ (e o que crescer) para
   um arquivo à parte, como o tour (DEC-178). Alternativa: subir o limite.
3. **FD-28 · "Cobrar a Implantação completa" na ficha da Central.** Recomendação: **tirar do plano** até a primeira clínica
   pedir; se o Jean quiser agora, entra no PR 2 (ação nova no 04 e um SQL), e o PR 2 passa a ir antes do PR 1.

## O que fica fora

| O quê | Por quê | Destino |
| --- | --- | --- |
| FD-12 · Telas do Reservio (um cartão por serviço, "Para fazer") | O desenho já tem Issue e pede aprovação antes | #223 |
| O workflow 02 ainda se chama "Notificações no Telegram" e o Leia-me do 04 descreve o código pelo Telegram | São nomes internos do n8n (nada que a clínica veja); renomear o 02 muda o arquivo e as referências em vários documentos | O próximo PR que mexer no 02 ou no 04, com a cópia nova do n8n |
| Tamanhos próprios da página inicial (14,5 px, 15 px no estilo da página) | Vêm da P7 (26/10), aprovada; o `site.css` passa por cima nas regras da P12 que o `verificar_site.mjs` confere | Ficam como estão |
| O que o plano da #225 ainda tem aberto (PR 11, Asaas em produção; item 17) | Não é desta auditoria | O próprio [plano](../planos/2026-10-31-testes-do-jean.md) |

Nenhuma Issue nova foi aberta.
