# Central RXSync (workflows 04, 05 e 06)

[← Mapa](README.md)

Painel do administrador da RXSync em `rxsync.com.br/central/`: clientes, funil, dinheiro, uso, saúde do sistema,
avisos e acessos num lugar só, com edições aos poucos. Só o Jean entra. Decisões: DEC-053 a DEC-068. A seção da prospecção
saiu em 01/12/2026 (DEC-224).

- **Página:** `central/` no site (`rxsync-website`), sem nenhum script de terceiros. Entrada nova (DEC-062) e aba Clientes
  completa (fase 4, DEC-063 a DEC-065, PR #43 do site) publicadas. Na ficha, cada bloco só aparece com a sua chave
  ligada (todas começam **desligadas**); os dados sensíveis ficam numa tela à parte (`#sensivel/...`), que some ao sair
  dela ou quando a Central vai para o fundo. Na página, só a sessão vai para o `sessionStorage`, e só a aparência, a
  lembrança do aparelho e a data do "Agora não" do cartão de instalar (30 dias, auditoria de 01/11/2026) vão para o
  `localStorage` (o `verificar_site.mjs` confere). Desde o `sql/048` (DEC-109, no lugar
  do Face ID da DEC-095), depois da senha + código a Central **lembra o aparelho** e abre direto da próxima vez.
- **IA da Central e Métricas na tela (`rxsync` #77, 23/10/2026, DEC-145 a DEC-147):**
  - **Assistente:** o balão do canto de baixo (desde a DEC-326; antes, um botão no topo), só com a chave
    `tela_assistente`; no celular, só o desenho, acima da barra de baixo; do iPad em diante, com o nome; some com a
    conversa aberta. A conversa vazia não tem exemplos (DEC-326). No iPad deitado e no computador (1180 px ou mais)
    abre como painel à direita, e o menu recolhe; no iPad em pé e no celular, ocupa a tela. Aviso fixo do "nunca" no
    alto. A conversa fica **só na memória da página** (some ao recarregar, em "Nova conversa" e ao sair); vão as últimas 6
    falas como `historico`. O texto da IA vira só texto (tópicos com "- "), nunca HTML nem link.
  - **Espera:** "Pensando… pode levar até uns 4 minutos." com o campo travado; a página espera até 4 min 30 s (as 4
    rodadas de até 60 segundos do 06); passou, ou a conexão caiu, "O assistente não respondeu agora. Tente de novo." e o
    campo destrava (o `verificar_site.mjs` confere o limite).
  - **Propostas:** cartão com Agora × Depois, o nível e "vence às"; nível 1 = o toque em Confirmar no cartão; nível 2 = a
    janela; nível 3 = o nome (`nome_nivel3`). Descartar, vencida e Desfazer.
  - **Análise › Métricas** (chave `tela_metricas`), a ficha com a pausa do painel (Visão geral) e os envios das conversas
    (Histórico), o botão "Perguntar ao assistente" na ficha e o grupo "IA da Central" em Ajustes (ligar = nível 2;
    travado sem a `assistente_politica`).
  - Testes: `scripts/testes/central_assistente.mjs` (no `rxsync-website`).
- **n8n:** workflow **04** (`POST /webhook/central`), workflow **05** (coleta) e workflow **06** (IA da Central, só
  chamado pelo 04; `sql/061`, DEC-145).
- **Banco:** `sql/027_central.sql` (tabelas `central_*`, `pedidos_demonstracao` e as funções
  `rx_central_*`), `sql/028` (entrada nova, DEC-062) e `sql/029_central_clientes.sql`
  (aba Clientes: recursos, liberações, cópia fixa do aceite, combinados, fila e foto do Asaas) e `sql/030_central_niveis.sql`
  (liga/desliga num toque, níveis de confirmação e chaves padrão, DEC-066 e DEC-067).
- **Redesenho (DEC-068):** seções, navegação e o sistema de design "Âncora" estão em [central-design](central-design.md).
  A Central redesenhada está no ar (montada de `central/fonte/` pelo `central_montar.mjs` do site), com Análise ›
  Métricas, o assistente ao lado (IA da Central), a ficha › Acessos recentes (antes "Histórico do painel") e o "Enviar
  conversas" (N-44).
- **Quem grava para a Central:** 01 (falhas), 02 (avisos), 41 (pedidos de demonstração), 05 (WhatsApp); o 03 apaga no prazo.

| Nº | Workflow | Dispara | Banco | Serviços externos |
|---|---|---|---|---|
| 04 | Sistema - Central RXSync | webhook `POST /central` (página da Central) | `rx_central`, `rx_central_preparar`, `rx_central_envio`, `rx_central_ia` (IA da Central e Métricas, `sql/061`) | e-mail de cadastro da Central (o código, DEC-186) e central de avisos pelo 02 (código de 6 dígitos, aviso de entrada, bloqueio, senha nova, chaves, edições; DEC-184); Resend (e-mail à clínica: links, suspensão, cancelamento); workflow 06 como sub-workflow (IA da Central) |
| 06 | Sistema - Assistente da Central | só pelo 04 (Executar outro workflow), com o número do pedido | `rx_central_ia_pegar`, `rx_central_ia_passo` (`sql/061`), `rx_central_ia_caminho_aviso` (`sql/094`) | a IA pelo 08 (o Claude, com outro modelo dele de reserva, DEC-321, DEC-606), até 4 rodadas; o 02 (um aviso por dia de caminho trocado, DEC-207); não guarda execuções |
| 05 | Sistema - Coleta da Central | a cada 10 minutos (WhatsApp) | `rx_central_whatsapp_gravar` | Evolution API (só leitura do estado) |

## Como funciona

```mermaid
flowchart LR
  PG_C[Página central/] -->|acao + sessão no cabeçalho| W04[04 Central]
  W04 -->|Porteiro: lista fechada| F[(rx_central*<br/>funções fixas)]
  W04 -->|IA da Central:<br/>só o número do pedido| W06[06 Assistente<br/>da Central]
  W06 -->|pedido montado pelo banco| OAI[08: o Claude<br/>com outro modelo de reserva]
  W06 -->|mensagem e consumo;<br/>o banco roda ler e propor| F
  W06 -. falha: só o tipo do erro .-> W01
  W04 -->|código de 6 dígitos:<br/>só o e-mail de cadastro| RSC[Resend: e-mail<br/>de cadastro da Central]
  W04 -. entrada, bloqueio, edição .-> W02[02 Avisos]
  W01[01 Alerta de erro] -->|sub-workflow| W02
  W41[41 Formulário] -->|sub-workflow| W02
  W02 -->|categoria, tipo, clínica, texto| F
  W02 -. notificação sem conteúdo<br/>e e-mail do que é agora .-> AP[iPad do Jean]
  W05[05 Coleta] -->|WhatsApp| F
  W03[03 Limpeza] -->|prazos| F
  F -->|email_clinica: para = e-mail do cadastro| RS[Resend]
  F -->|pedido| FILA[(central_pedidos_asaas)]
  FILA -->|a cada 15 min| W31[31 Asaas]
  W04 -->|congelar ou excluir:<br/>na hora, DEC-205 e DEC-206| W31
  F <-->|Leads| CRM[(CRM dos leads)]
  W42[42 e 43: a Maria] <--> CRM
```

| Origem | Destino | O que passa |
|---|---|---|
| Página | 04 | `{acao, dados}` no corpo; a sessão no cabeçalho `x-rxsync-sessao` (nunca no endereço); `x-rxsync-origem: rxsync-site-2026`; dicas `x-rxsync-aparelho` (iPad, iPhone, Mac…) e `x-rxsync-app: sim` (aberta pela Tela de Início). |
| 04 | banco | Uma função fixa por caminho: `rx_central_preparar` (entrar com e-mail + senha e "Esqueci a senha": sorteia o código), `rx_central_envio` (depois do e-mail do código: devolve o desafio ou cancela o código, DEC-186) e `rx_central` (todo o resto: código digitado, senha nova, chaves, telas, edições, sair). Nunca SQL montado com o pedido. |
| 04 | Resend (código) | Nó **Mandar código por e-mail**: só o `codigo_email` que o banco devolveu (o código, o aparelho e o IP, na moldura da P12), para o e-mail de cadastro da Central (`central_acesso.usuario`, `rx_central_codigo_email`). Nunca pelo 02, nunca para um destino vindo da página (o `verificar.mjs` confere; DEC-186). Se o e-mail não sair, o "Registrar envio" cancela o código. |
| 04 | central de avisos (02) | O que a função devolver em `aviso_equipe` (sql/110, DEC-225) vai ao 02 pelo nó **Notificar (aviso na Central)**: aviso de toda entrada (DEC-059), bloqueio, senha criada ou trocada, chave ligada ou desligada, edições, código que não saiu, erro interno, banco fora. |
| 04 | Resend (e-mail à clínica) | Nó **Mandar e-mail à clínica**: só quando o banco devolve `email_clinica` (como entrar no painel, link da conexão antes do go-live, acessos do painel encerrados, suspensão, cancelamento; sem o token do painel desde a DEC-097). O destino é sempre o e-mail do cadastro, lido no banco (`rx_central_email`), nunca da página (o `verificar.mjs` confere). Falhou: avisa na central de avisos e a resposta diz que o e-mail não saiu. |
| 04 (banco) | `central_pedidos_asaas` | Pedidos ao Asaas (DEC-064). A Central nunca chama o Asaas; o 31 executa a cada 15 minutos e avisa o resultado na central de avisos (ver [financeiro](financeiro.md)). |
| 04 (aparelho lembrado) | banco | `retomar` e `lembranca_usada` vão direto para a `rx_central` (DEC-109): o banco confere a lembrança pelo SHA-256, gira para uma nova e cuida da folga, dos prazos e da cópia. O Porteiro apaga de `dados` qualquer chave que comece com "_" vinda da página. |
| 04 | banco (IA da Central) | O "Executar ação" manda `assistente_perguntar`, `proposta_ver`, `proposta_confirmar`, `proposta_descartar`, `metricas` e o `ligar_chave` da `tela_assistente` à `rx_central_ia` (`sql/061`, DEC-145), com a mesma sessão; o resto continua na `rx_central`. |
| 04 | 06 | Só quando o banco devolve `pedido_assistente`: nó **Chamar assistente (06)**, só com o número do pedido (`central_ia_pedidos`: a pergunta mascarada, o histórico e a sessão ficam no banco). O 06 devolve o texto (já mascarado) e as propostas; vão só para a página, nunca para o aviso interno (o `verificar.mjs` confere). Se o 06 parar, a página recebe "não respondeu agora". |
| 06 | 08 → Anthropic | Pelos "Perguntar à IA (1 a 4)" (DEC-321): o 08 manda ao Claude Sonnet 5.5 (ao Sonnet 5.6 com a `ia_nova`, DEC-492) e, se ele falhar, ao outro dos dois (DEC-606). Só o corpo que a `rx_central_ia_pegar` montou: o prompt, as falas e os resultados das ferramentas, já sem o "nunca" (CPF, CNPJ, senhas, chaves, IP, texto das conversas; e-mail e números de 8 ou mais dígitos mascarados). |
| 06 | banco | Só a mensagem da IA (texto e chamadas de ferramenta) e o consumo. A `rx_central_ia_passo` roda `ler` e `propor` com a sessão guardada no pedido (nunca vinda da IA), corta cada resultado em 12.000 letras e, no fim, soma os tokens no registro e apaga o pedido. Desde o `sql/156` (DEC-309), soma também os tokens do cache de prompt da OpenAI (`usage.prompt_tokens_details.cached_tokens` e `.cache_write_tokens`, as colunas `tokens_cache` e `tokens_cache_escrita` do pedido) e grava os dois no `central_registro.detalhe` da pergunta, ao lado do `tokens_entrada` e do `tokens_saida`; o pedido à OpenAI e o que volta à Central não mudam. A proposta nunca roda aqui. |
| 06 | 04 (resposta) e 02 (Alertas) | **"Conferir caminhos da resposta" (DEC-207, `sql/094`):** antes do "Devolver à Central", cada caminho escrito na resposta é conferido com a lista dos caminhos de toque da Central e do painel da clínica (embutida no nó pelo `scripts/ia_listas.mjs`); o que não existe é trocado pelo lugar certo ou por 'procure "…" na busca da Central'. Com troca, sai um aviso por dia (`rx_central_ia_caminho_aviso`, "Notificar (caminho inventado)"), só com o número de trocas, sem a pergunta e sem a resposta. As regras do 06 (`rx_central_ia_prompt`) trazem os lugares da Central e os do painel da clínica, com o que fica em cada um, gerados da mesma lista. |
| 06 | 01 | Falha da IA (o Claude e a reserva) ou do banco: o nó **Parar com alerta (assistente)** leva só o tipo do erro (ex.: "ia 500", só letras e números), nunca a pergunta. |
| 04 | página | Só `resposta` (o `aviso_equipe`, o código, o token e o `email_clinica` nunca voltam para a página). Cabeçalho `Cache-Control: no-store`. |
| 04 e 24 | página (Central e painel da clínica) | A resposta que chega depois de a pessoa trocar de tela não muda a tela nem o endereço (`rxsync` #328); depois de uma gravação, quem já saiu não é levado de volta e só vê o aviso, onde estiver, também o da recusa ou da falha com a folha já fechada (`rxsync` #329). |
| 41 | central de avisos (02) e banco | O aviso de Vendas é só "📋 Novo pedido de demonstração, veja na Central › Leads" (era o "Funil" da Central até o PR B de 27/10/2026, S8, e o Crescimento até o `sql/124`); os dados (nome, clínica, e-mail, WhatsApp, sistema, plano) ficam só em `pedidos_demonstracao` e aparecem em Central › Leads (desde o `sql/124`, DEC-264). Se a gravação falhar, um segundo aviso sem dados diz que o pedido não foi guardado (DEC-061). |
| 45 | central de avisos (02) | O pedido do chat da Maria (DEC-266, Q-CM-7), em Vendas: com a Maria atendendo, só "💬 Pedido do chat (CHAT-NNN): a Maria responde no WhatsApp. Veja na Central › Leads"; na reserva, com a dúvida (até 300 letras) e sem o nome nem o telefone, que ficam no lead. O 44 avisa também, uma vez, o pedido que a Maria não recebeu em 10 minutos, com a dúvida. |
| 45 | central de avisos (02) | O teto geral do chat (DEC-269), em Alertas, no máximo um por hora: "⚠️ Teto do chat da Maria: 30 pedidos na última hora (às HHh)…", sem dado pessoal; tipo `chat_teto`; e-mail de emergência, uma vez em 24 horas (DEC-520) |
| 44 | central de avisos (02) | O chat do site fora do ar pela fila parada (DEC-293, `sql/145`), em Alertas, no máximo um por hora: "⚠️ O chat do site está fora do ar: N pedidos esperam a entrega à Maria…", sem dado pessoal; tipo `chat_fora` (DEC-294), "Chat do site fora do ar" na Central; e-mail de emergência, uma vez em 24 horas (DEC-520) |
| 01, 02, 41 | banco | O 02 grava o aviso com o texto (`rx_central_aviso_gravar`, DEC-179) e depois manda as notificações e, se for urgente, o e-mail; as falhas do próprio 02 vão por e-mail pelo 01 (DEC-184; cenários `01_*`, `02_*` e `41_*`). |
| 05 | Evolution | `GET /instance/connectionState/{instância}` das clínicas no ar, a cada 10 minutos (as mesmas que o 23 vigia, também a parada pela desconexão e a com o teste aberto, DEC-385: antes elas saíam da lista, a linha era apagada e o "desde" recomeçava na volta; cenário `05_whatsapp_mesma_lista_da_vigia`; desde a DEC-386, sem a clínica interna, a CLI-000 e a marca `interna`, cenário `05_whatsapp_sem_a_interna`). Só leitura; o 23 continua avisando quando cai. Desde o `sql/120` (DEC-257), a `rx_central_whatsapp_gravar` grava também o `motivo` (`whatsapp` quando a vigia do 23 marcou `precisa_ler` e o WhatsApp está fora agora), e a ficha da clínica mostra "desconectado pelo WhatsApp, precisa reconectar". |

## Entrada e segurança

- **Aparência da entrada (DEC-203):** o mesmo layout no painel e na Central (`assets/ancora/entrada.css` do site): logo e
  nome no alto, campos de 48 px com o rótulo em cima, "Mostrar"/"Esconder" na senha, o erro acima do botão (fundo, ícone e
  palavra), o botão "Entrando…" e, no celular, o cartão no alto. A forma de entrar não muda.
- **Peças comuns com o painel (DEC-510):** botão, etiqueta, campo, estado vazio e o passar do mouse vêm do
  `assets/ancora/paineis.css` do site (ver [central-design.md](central-design.md)).

- **Dois fatores** (Termos, Anexo II, item 7: CONTRATO; DEC-062): senha + código de 6 dígitos mandado ao e-mail de
  cadastro da Central (DEC-186; antes, o mensageiro da DEC-062). Depois dela, a Central lembra o aparelho (DEC-109): a entrada seguinte, no mesmo aparelho, é pela lembrança
  (algo que só aquele aparelho guarda), sem pedir de novo a senha e o código. Ver "Pontos de atenção", item 17.
  - **E-mail:** só o nome de usuário. Aceita apenas o `central_acesso.usuario` (jean@rxsync.com.br, gravado pelo
    `sql/028`; muda só por SQL num PR), sem diferença de maiúsculas e espaços. O e-mail da página nunca decide para onde
    algo vai.
  - **Senha:** bcrypt (`crypt`, pgcrypto, custo 12), mínimo 12 caracteres.
  - **Código:** sorteado no banco (`gen_random_bytes`), guardado só como bcrypt, junto com um **desafio** (sorteado,
    guardado só como SHA-256) que volta para a aba que pediu. Vale 10 minutos, uma vez só, 5 erros no máximo (no 5º ele
    se perde); pedir outro cancela o anterior. Só funciona com o desafio daquela aba. Para entrar, ele só sai depois do
    e-mail e da senha certos.
  - **Envio:** o 04 manda o código **direto** (nó "Mandar código por e-mail", Resend), só para o e-mail de cadastro da
    Central, nunca pelo 02 (DEC-186). O 04 não guarda execuções. Se o e-mail falhar, o código é cancelado (sem contar
    tentativa errada) e a página diz "Não consegui mandar o código por e-mail".
- **Entrar:** `entrar` (e-mail + senha) → o código vai ao e-mail de cadastro e a página recebe só o desafio → `entrar_codigo`
  (desafio + código) → sessão e aviso de entrada (DEC-059).
- **Primeira senha e "Esqueci a senha"** (o mesmo caminho): `estado` diz se já existe senha → `senha_pedir` (e-mail) →
  o código vai ao e-mail de cadastro ("Código para criar/trocar a senha") → `senha_nova` (desafio + código + senha nova) →
  avisa na central de avisos, encerra **todas** as sessões e já entra. **Nesse caminho o e-mail é um fator só** (DEC-186), por isso:
  1 pedido por minuto, 3 por hora e 10 por dia; suspenso por 24 horas depois de 3 códigos perdidos em 24 horas.
  `senha_pedir` com outro e-mail responde igual ao e-mail certo (com um desafio que não vale nada) e conta como
  tentativa errada. Senha curta não gasta o código.
- **Desbloqueio de emergência** (sem acesso ao e-mail de cadastro): só um SQL novo num PR com
  `SELECT rx_central_reiniciar();` (apaga a senha, cancela os códigos e encerra as sessões). Depois, "Criar senha" de novo,
  com o código no e-mail. Trocar o e-mail de cadastro é só por SQL num PR (`central_acesso.usuario`).
- **Sessão:** sorteada no banco (`gen_random_bytes(32)`), o banco guarda só o SHA-256; vale 8 horas no máximo e 30
  minutos sem uso. Lista de aparelhos, "encerrar" um e "Sair de todos os aparelhos" (avisa na central de avisos).
- **Lembrar este aparelho** (`sql/048`, DEC-109, no lugar do Face ID da DEC-095; o mesmo esquema do painel, `sql/042`):
  - **Lembrar:** a entrada com senha + código (`entrar_codigo`) e a senha nova (`senha_nova`) já lembram o aparelho,
    sem perguntar: a resposta traz uma **lembrança** (64 letras) que a página guarda no `localStorage`
    (`central_lembranca`); o banco guarda só o SHA-256, em `central_lembrancas`.
  - **Entrar de novo:** ao abrir a Central sem sessão, a página manda a lembrança (`retomar`) → sessão nova (`como` =
    `lembranca`) e uma lembrança **nova** (muda a cada uso); a página guarda a nova e avisa (`lembranca_usada`).
  - **Folga de rede:** se a resposta não chegou, a lembrança anterior vale enquanto a nova nunca foi usada, por 24 horas,
    só do mesmo tipo de aparelho, e devolve a **mesma** nova. Fora disso é cópia: o aparelho é esquecido e a central de avisos avisa.
  - **Prazos:** 30 dias sem uso e 90 dias no máximo; depois, senha + código de novo.
  - **Aviso na central de avisos:** só quando o IP ou o aparelho mudam (a entrada com código avisa sempre).
  - **Esquecer:** "Sair" esquece este aparelho; "Sair de todos", senha nova e `rx_central_reiniciar` esquecem todos; em
    Segurança (bloco Aparelhos), "Esquecer" um.
- **Nível 3 com senha de novo** (DEC-095): quando a última senha digitada (na sessão ou no aparelho) passou de 12 horas,
  o nível 3 responde `pedir_senha` e a página pede só a senha (`senha_reconfirmar`; errada conta para o bloqueio). A
  lembrança do aparelho não conta como senha.
- **Bloqueio** (DEC-058): 5 tentativas erradas (e-mail, senha ou código) do mesmo IP em 15 minutos bloqueiam esse IP
  por 15 minutos; 20 senhas ou códigos errados no total em 1 hora param o "Entrar" por
  15 minutos, menos no IP por onde o administrador entrou nos últimos 30 dias; o aparelho lembrado, o código e "Esqueci a
  senha" seguem só o limite do IP, e o e-mail errado não entra no total (DEC-573, `sql/341`). Um aviso na central de avisos por bloqueio.
  Código que não saiu por e-mail não conta como tentativa errada.
- **Registro** (12 meses): entrada, entrada errada (motivo: email, senha ou codigo), bloqueio, código pedido, código
  perdido, código que não saiu, senha criada ou trocada, saída, sessão encerrada, chave ligada ou desligada, cada
  edição (antes e depois), desfazer, erro interno. IP e aparelho resumido. Nunca senha, código, chave ou segredo.
- **O 04 não guarda execuções**, nem as com erro (passam senha e código). Erro inesperado no banco volta como
  "erro interno CÓDIGO" (sem o texto) e avisa na central de avisos.
- **Não entra na Central** (DEC-053): conversas, nomes e telefones de pacientes, conteúdo das execuções do n8n,
  credenciais e segredos, SQL livre, apagar clínica, ligar ou desligar workflow, modo suporte. (Plano Enterprise e
  `cancelar_em` entraram com a DEC-064 e a DEC-065, com chave própria, ligada na produção desde 03/11/2026.)

## Árvore (DEC-191, 02/11/2026)

- **Menu lateral (computador e iPad deitado, a partir de 1024 px):** Operação (Hoje, Clientes, Leads, Financeiro, Avisos),
  Análise (Crescimento, Métricas, Uso e limites, Agregados de
  pacientes) e Sistema (Saúde do sistema, Segurança, API, Ajustes da Central).
- **iPad em pé (trilho, 768 a 1023 px):** Hoje, Clientes, Leads, Avisos, Financeiro e Mais.
- **Celular (barra de baixo, até 767 px):** Hoje, Clientes, Leads, Avisos e Mais.
- **Mais:** no celular, primeiro Operação (Financeiro); depois Análise, Sistema e Conta
  (a linha "Aparência" com "Clara" e "Escura", um toque, e Sair; DEC-274). Toda seção aberta pelo Mais no celular tem
  "‹ Voltar" para o Mais (DEC-274). O botão Avisos mostra o número de avisos não lidos (o `avisos_nao_lidos` do `inicio`,
  `sql/131`), e o "Mais" a soma dos números das seções que ficaram nele (DEC-275). As listas ficam em `central/fonte/03_casca.js` (`SECOES`, `TRILHO` e `BARRA`).
- **A seção da prospecção e o grupo Vendas saíram** em 01/12/2026 (DEC-224).
- **Leads e Clientes em quadro, no servidor (`sql/285`, DEC-496):** cada clínica tem um `quadro` e uma `coluna`, calculados dos fatos. Leads: `chegou`, `contatado`, `conversa`,
  `proposta`, `conta` e, à parte, `perdido`. Clientes (do teste de 7 dias em diante): `teste`, `implantacao`, `ativo`, `atraso` e, à parte, `saiu`. As ações `crm_quadro`, `crm_marca`,
  `crm_resolvi` e o `crm_mover` com `coluna` estão na tabela das ações. A receita e a previsão não
  mudam: `coluna` não é a etapa, e `quadro` não é a relação. O fluxo: [leads-crm](../front/leads-crm.md), seção 13.
- **A conta que ainda não conectou (`sql/345`, DEC-582)** leva, na coluna `conta`, o selo `parou` com o passo do começo: só criou a conta, preencheu o cadastro, parou na agenda, parou no WhatsApp ou viu o código;
- **Quem saiu do teste sem pagar (`sql/287`, DEC-504)** fica em Leads, na coluna `saiu_teste` ("Saiu do teste"), com o selo do que houve, o dia e até onde chegou;
  `saiu`, em Clientes, é só de quem já pagou. O aviso ao Jean é da Maria; quando ela não responde `jean_avisado: true`, e no teste que acabou, é o tipo `saiu_do_teste` em Alertas (o 44, pelo 02), com e-mail.
- **Leads e Clientes em quadro, na tela (`central/fonte/09_quadro.js` e `estilo_quadro.css` do `rxsync-website`, com a chave `tela_leads_crm`):**
  - **O quadro** (`#leads` e `#clientes`): Novo, Contatado, Em conversa, Proposta enviada, Criou a conta e Saiu do teste; Em teste, Implantação, Ativos e Em atraso. No celular, uma coluna por vez,
    com as etapas em abas. No alto, a busca, "Precisa de você" (`#leads/precisa`, `#clientes/precisa`), "Esfriando" (só Leads) e "Quadro | Lista"; em cada coluna, "Ver mais".
  - **Mover** (só Leads): arrastar com o mouse, segurar e arrastar com o dedo, ou "Mover" no "⋯", com "Desfazer". Criou a conta não se move à mão. Soltar embaixo pede o motivo e marca
    como perdido. O cartão anda na hora e volta ao lugar se o servidor recusar ou a internet cair. Em Clientes, o "⋯" abre as Ações de sempre.
  - **A ficha ao lado** (por cima, no celular): o próximo passo, "Resolvi", o plano provável, quem é (com "De onde veio", DEC-618), o que pediu, o que aconteceu, a nota e "Marcar como perdido". Quem tem conta tem "Ficha
    completa", a de sempre. `#leads/LEAD-NNNNNN` abre o quadro com a ficha.
  - **Perdidos** (`#leads/perdidos`, com "Reabrir") e **Saíram** (`#clientes/sairam`), com o motivo. **Lista:** `#leads/lista` e `#clientes/lista` (a lista e os filtros de sempre, mais Em teste e
    Saíram; "Todos" e "Em atraso" são os do quadro).
  - **Atualiza sozinho:** com a aba à vista, a `crm_marca` a cada 15 segundos e na hora ao voltar; mudou, o `crm_quadro` com `sozinha`. Espera o arraste e a janela aberta; a falha dobra a
    espera, até 4 minutos, sem mensagem. Não renova a sessão, e, com o aparelho lembrado, a aba esquecida só volta quando a pessoa toca em "Voltar à Central".
  - **O menu e o Hoje** contam `leads_precisam` e `clientes_precisam`. Os endereços de antes (`#leads/funil/<etapa>`, `#leads/conversa`, `#leads/encerrados`) abrem o lugar de hoje.
  - **Reserva:** se o servidor não conhecer o `crm_quadro`, valem as telas do item abaixo.
- **Leads como CRM (a chave `tela_leads_crm`, ligada pelo Jean em 23/12/2026; pedidos do Jean de 23/12/2026; `central/fonte/08_leads_crm.js` do
  `rxsync-website`):** cliente, para a receita, é só quem já paga (`relacao`). A aba Acompanhamento, o Financeiro e os níveis valem; Leads em três visões, a tela da pessoa e Clientes só com quem
  paga ficam como reserva do quadro, acima. As telas:
  - **Leads** (`#leads`), em três visões: **Para fazer** (só o que espera o Jean: o que precisa dele, com o motivo, e quem chegou há mais de 10 minutos sem a Maria escrever, `sql/285`; com o que a Maria faz sozinha num resumo),
    **Funil** (`#leads/funil`: Procurados pela Maria, Vieram até nós, Em conversa, Em teste e Fechando, com quantas clínicas e
    quanto valem; `#leads/funil/<etapa>` é a lista) e **Perdidos** (`#leads/perdidos`, com os motivos e "Reabrir"). No Funil,
    a busca e os filtros de temperatura e de quem cuida. Os endereços antigos abrem o lugar de hoje.
  - **A pessoa** (`#leads/LEAD-NNNNNN`): a próxima ação ("Mudar", "Feito", "Eu cuido" ou "A Maria cuida"), quem é, o plano
    provável, o que pediu e o que aconteceu, com "Escrever uma nota", "Mudar a etapa" e "Marcar como perdido". Quem tem conta
    abre a **ficha da clínica**, uma só, na aba **Acompanhamento** (a primeira do lead; no cliente, antes do Histórico); o menu
    marca Leads ou Clientes conforme quem é.
  - **Clientes** mostra só quem já paga (Todos, Em atraso, Pausadas, Suspensas, Congeladas, Clínicas de teste, Dados apagados).
  - **Financeiro**: Entra por mês hoje (`#financeiro/hoje`), Se todos os leads fecharem (`#financeiro/conta`, a conta por etapa),
    O mais provável e Este mês. O **Hoje** diz "N leads esperam você".
  - Tudo é nível 1 com "Desfazer", menos o perdido com "Pediu para não chamar": nível 2, sem volta, porque apaga dos dois lados.
    Lê `crm_leads`, `crm_lead` e `receita`; grava `crm_acao`, `crm_dono`, `crm_mover`, `crm_plano`, `crm_nota`, `crm_reabrir` e
    `crm_perdido`. Com a versão velha, a tela avisa e carrega de novo. Sem a chave, vale o que está descrito abaixo.
- **Leads como funil (`sql/224`, DEC-407):** cada pessoa numa etapa só, nas visões na ordem do funil: Sem resposta,
  Em conversa, Em teste, Contratou e Encerrados (`#leads`, `#leads/conversa`, `#leads/teste`, `#leads/contratou`,
  `#leads/encerrados`), cada uma com o número. O lead sem clínica fica pelo estado (abaixo); com a clínica que aceitou os
  Termos, pela etapa dela (`rx_leads_funil`; uma linha por clínica, mesmo ligada a dois leads, DEC-425): Em teste é o teste grátis em curso (`rx_teste_em_curso`; a clínica de teste em "Excluir agora", "Aguardando dados" ou "Congelado" fica em Em teste também, DEC-424), Contratou é a
  contratada que não cancelou, e o teste que terminou sem contratar e a contratada cancelada vão a Encerrados ("o teste
  terminou", "cancelou"); no item, a situação da ficha (`rx_central_situacao`, "Em teste até dd/mm/aaaa", "Contratou:
  Ativo"). A clínica que criou a conta sem ter sido lead entra como "Conta criada no site" e o toque abre a ficha; o lead
  com clínica abre o lead, com "Abrir a ficha". Ficam fora a clínica interna, a marcada como teste e as outras que não
  contam nos totais (`rx_clinica_nos_totais`), e o lead ligado só a elas (também do número do Hoje e do Crescimento).
  A lista de cada etapa vem de 100 em 100 (`sql/232`, DEC-422): o fim do cartão diz "Mostrando 100 de 230." e o "Ver
  mais" traz os próximos no mesmo lugar (some no fim). O endereço `#leads/c-CLI-…`, aberto à mão, abre a ficha da clínica.
- **Leads (`sql/124`, DEC-264, DEC-267):** um lead por pessoa (o pedido de demonstração, o teste ao vivo, o cadastro
  parado antes do aceite e, desde o `sql/125`, o pedido do chat da Maria, juntados pelo telefone ou pelo e-mail). O
  pedido do chat aparece como "Chat do site", com a dúvida enquanto a Maria não recebe (na reserva, até 30 dias), e o
  endereço `#leads/h-CHAT-NNN` leva ao lead (o link do e-mail ao Jean, DEC-266). As visões Sem resposta (o mais antigo primeiro), Em
  conversa e Encerrados (`#leads`, `#leads/conversa`, `#leads/encerrados`) e o lead em `#leads/<id>` (quem, o que
  pediu, a linha do tempo com o que a Maria recebeu e as marcas, "Abrir a ficha" no cadastro e, no fim, "Encerrar o
  lead" com o motivo). No alto do lead, ao lado do estado: "Aceitou o WhatsApp" quando a pessoa marcou uma caixa (no
  cadastro, no teste ou num pedido do chat de antes) e, sem ela, "Pediu resposta" no pedido do chat sem a caixa (a
  `base_legal` `pedido_do_titular` no detalhe, `sql/143`, DEC-291). No item: "WhatsApp" e "Já respondi" (um toque, com "Desfazer"). O Hoje mostra os leads sem
  resposta (atenção depois de 24 horas) e o número na seção; o Crescimento ficou só com os números e a medição dos
  leads (as listas saíram, Q-LD-1) e, desde o `sql/155` (DEC-304, o CP-7), a medição do cadastro progressivo: o resumo
  das 4 últimas semanas fechadas com as metas do plano (começou → conta, conta → WhatsApp em 24 horas, primeira
  resposta em 7 dias, conta → pagou e a mediana da conta à primeira resposta, cada um com "na
  meta" ou "abaixo da meta") e "Cadastro por semana", uma linha por semana do primeiro código pedido (12 semanas; a
  da semana atual "em andamento"), com os códigos usados e o dia do pagamento (os parados que voltaram saíram com o e-mail da retomada, `sql/305`, DEC-528).
- **Caminho no topo (iPad e computador):** começa pelo grupo do menu (Operação, Análise, Sistema). Até o pente
  fino da camada 3 (I-08), Segurança, API e Ajustes diziam "Administração"
  e Avisos dizia "Análise"; o `rxsync-website/scripts/testes/central_caminho.mjs` confere.
- **Clientes (DEC-206, 10/11/2026):** a lista "Todas" mostra só as clínicas que não saíram; as canceladas, com os dados
  apagados, sendo excluídas ou com o encerramento para hoje ou antes (`saiu`, da `rx_central_tela_clientes`) ficam no
  filtro "Canceladas e excluídas" (antes "Saíram"); há o filtro "Congeladas"; pausada e congelada têm selo
  ("Pausada", "Congelada"); com a busca em "Todas", a que saiu também aparece. A contagem do topo conta só as que não
  saíram.
- **Ficha › Ações (DEC-205 e DEC-206):** "Editar o cadastro" (primeiro; a folha com o contato, a empresa, o e-mail de
  entrada do dono e, na de teste, a modalidade, no lugar dos botões soltos da aba Cadastro), Pausar ou Retomar, Suspender,
  "Congelar" (ou, na congelada, "Reativar" e "Renovar o congelamento"), Agendar o cancelamento, os links, "Enviar os
  dados ao e-mail do cadastro" e, no fim, separados, "É uma clínica de teste" e "Excluir a clínica".

## Ações

Todas: `POST /webhook/central` com `{acao, dados}`; resposta `{ok, ...}`. `ok: false` traz `mensagem`; `sair: true`
manda a página para a tela de entrada; `desligada: true` + `chave` dizem que a tela ou a edição está desligada.

| Ação | Sessão | Dados | Resposta (`ok: true`) |
|---|---|---|---|
| `estado` | não | — | `tem_senha` |
| `retomar` | não | `lembranca` (64 letras) | `sessao`, `lembranca` (a nova); `esquecer: true` quando a lembrança não vale, venceu ou é cópia (DEC-109) |
| `lembranca_usada` | não | `lembranca` (a nova) | fim da folga: a anterior deixa de valer |
| `entrar` | não | `email`, `senha` | `desafio`, `mensagem` (o código vai só para o e-mail de cadastro). Sem senha ainda: `ok: false, criar_senha: true` |
| `entrar_codigo` | não | `desafio`, `codigo` (6) | `sessao`, `lembranca` (o aparelho fica lembrado, DEC-109) (`recomecar: true` quando o código venceu, já foi usado ou errou 5 vezes) |
| `senha_pedir` | não | `email` | `desafio`, `mensagem` (a mesma com qualquer e-mail; o código vai só para o e-mail de cadastro) |
| `senha_nova` | não | `desafio`, `codigo` (6), `senha` (12 ou mais) | `sessao`, `lembranca` (todas as outras sessões terminam e os outros aparelhos são esquecidos) |
| `config` | sim | — | `chaves` (todas, com `valor`, `descricao`, `fase`, `so_por_sql`), `sessao` e `niveis` (a tabela de níveis de confirmação, DEC-066) |
| `ligar_chave` | sim | `chave`, `valor` (SIM ou NAO); num toque, sem CONFIRMAR (DEC-066), menos ligar as chaves com nível (`confirmacao` e, no nível 3, `confirmacao_nome`; ver os níveis abaixo) | `chave`, `antes`, `depois` (chave "só por SQL" é recusada) |
| `sair`, `sair_todos` | sim | `sair`: `esquecer`, `lembranca` (esquece este aparelho) | `sair: true` (`sair_todos` esquece também todos os aparelhos lembrados) |
| `aparelho_esquecer` | sim | `id` | — (aviso na central de avisos) |
| `senha_reconfirmar` | sim | `senha` | — (a senha passa a contar como digitada agora, para o nível 3) |
| `encerrar_sessao` | sim | `id` | — |
| `inicio` | sim | — | `dados`: `pendencias` (desde o `sql/124`, com `leads_sem_resposta`, `leads_24h` e `leads_mais_antigo`; desde o `sql/147`, `indicacoes_conferir` e `indicacao_mais_antiga`), `numeros`, `funil_30d`, `ultimos_avisos` |
| `clientes` | sim | — | `dados.clientes` |
| `cliente` | sim | `cliente_id` | `cliente` (ficha; desde o `sql/232`, DEC-422, `lead_repetido` no lead sem aceite que repete uma conta: `conta`, `por` e `fora`, só códigos; sem token, CPF, CNPJ, chave ou segredo; `pacientes` só com a chave de agregados ligada; desde o `sql/061`, `pausa_painel` (quando e o papel de quem pausou pelo painel, sem o e-mail) e `conversas_envios` (os 5 últimos pedidos: data, situação, mensagens e erro), N-23, DEC-147) |
| `dinheiro` | sim | — | `dados` (mesmas regras do resumo do 31; atraso detalhado só na central de avisos, porque vem do Asaas; desde o `sql/147`, `indicacoes`: para conferir, esperando os 7 dias, meses a usar e os descontos do mês) |
| `uso` | sim | — | `dados.clinicas`, `dados.total_30d` |
| `sistema` | sim | — | `dados` (falhas, SQL aplicados, último aviso, WhatsApp, integrações, avisos de eventos) |
| `avisos` | sim | `categoria`?, `cliente_id`? | `dados.avisos` (200 últimos), `dados.por_categoria_7d` |
| `funil` | sim | — | `dados` (30 dias por dia, totais e, desde o `sql/124`, `leads`: o total, os respondidos em 24 horas, a mediana até a resposta, os que viraram cliente e por origem, que desde o `sql/229` junta pela fonte, DEC-417; as listas de pedidos e de mini testes passaram à ação `leads`, DEC-264) |
| `leads` (`sql/124`, `tela_leads`) | sim | `visao` (`sem_resposta`, `conversa`, `teste`, `contratou` ou `encerrados`; as duas do meio desde o `sql/224`), `desde` (desde o `sql/232`: a partir de qual, de 100 em 100) | `dados.contagem` (as cinco etapas e os sem resposta há mais de 24 horas), `dados.leads` (até 100, a partir do `desde`; com `dados.mais` e `dados.desde` desde o `sql/232`, DEC-422; cada um com a `etapa` e a `situacao`; sem a conversa do teste; a `origem` em palavras desde o `sql/229`: a fonte, o meio, a campanha e a página, como "ChatGPT (página inicial)", DEC-417) |
| `lead` | sim | `id` (o lead, `w-<telefone>` ou `p-`, `t-`, `c-` com a referência) | `dados` (o lead, `fontes_detalhe` e `linha`); fica no registro (`viu_lead`) |
| `crm_quadro` (`sql/285`, `tela_leads_crm`) | sim | `quadro` (`leads` ou `clientes`); `busca`, `precisa`, `esfriando`; `ate` (`{coluna: quantos}`); ou `coluna` e `desde`, para "Ver mais" (também `perdido` e `saiu`, com `motivo`); `sozinha` (a carga que a aba faz sem ninguém tocar: não renova a sessão) | `dados`: `marca`, `contagem`, `valor`, `valor_hoje` e `colunas`, cada uma com o total, a soma e os cartões (20) |
| `crm_marca` (`sql/285`) | confere sem renovar | — | `dados.marca`: igual, nada mudou; diferente, carregar de novo. Com a sessão parada há 30 minutos, `sair` |
| `crm_mover` com `coluna` (`sql/285`) | sim | `lead`, `versao`, `coluna` (`chegou`, `contatado`, `conversa` ou `proposta`); nível 1 | `registro_id`, `pode_desfazer`, `versao`, `coluna`; recusa a conta e tudo de Clientes |
| `crm_resolvi` (`sql/285`) | sim | `lead`, `versao`; nível 1 | tira o "Precisa de você" e devolve à Maria, sem ação e sem data; `registro_id`, `pode_desfazer` |
| `lead_marcar`, `lead_encerrar` | sim | `id`; no encerrar, `motivo` (`nao_quis`, `parou`, `sem_retorno`); nível 1 | `registro_id`, `pode_desfazer`; o `desfazer` com o `registro_id` volta a marca |
| `indicacoes` (`sql/147`, `tela_dinheiro`) | sim | `visao` (`conferir`, `andamento`, `ganhos` ou `nao_valeram`), `cliente_id`? (só as dessa clínica) | `dados.contagem`, `dados.indicacoes` (até 100; em Para conferir, a mais antiga primeiro), `dados.ligada` (DEC-297) |
| `indicacao` | sim | `id` | `dados` (a indicação, com quem indicou, quem foi indicada, o código, o que bate, a resposta do Asaas e a `linha`; `pode_desfazer`); fica no registro (`viu_indicacao`) |
| `indicacao_marcar` | sim | `id`, `valor` (`vale` ou `nao_vale`), `motivo` (5 letras ou mais); nível 1; só numa indicação para conferir | `registro_id`, `pode_desfazer` (até a primeira cobrança do indicado ser paga ou mudar no Asaas); o `desfazer` com o `registro_id` volta a indicação a Para conferir |
| `indicacao_marcar` com `cliente_id` (`sql/237`, DEC-428) | sim | `cliente_id`, `valor` (`fora` ou `volta`), `motivo` (no `fora`, 5 letras ou mais), `confirmacao`; nível 2 | `registro_id`, `mensagem`; no `fora`, a clínica entra na `indicacao_fora` (o link não vale, nenhum mês novo; a indicação que esperava o mês não vale); no `volta`, sai; fica no registro (`indicacao_fora`) |
| `sessoes` | sim | — | `dados.sessoes`, `dados.senha_trocada_em`, `dados.aparelhos` (lembrados, sem a lembrança) e `dados.aparelho_esta` |
| `funil_completo` | sim | — | `dados` (90 dias, origem e especialidade do mini teste, origem dos cadastros, conversão, tempo até o go-live, parados, onboarding vencido) |
| `registro` | sim | — | `dados.registro` (300 últimos) |
| `chaves_api` | sim | — | `dados.chaves` (com uso de 7 dias), `dados.chaves_desconhecidas_7d` |
| `agregados` | sim | — | `dados.clinicas` (contagens e médias por clínica) |
| `editar_limites` | sim | `cliente_id`, `campos` (`franquia_mensagens`, `limitar_franquia`, `dono_limite_dia`, `relac_limite_dia`, `limite_info_extra`, `envio_limite_dia`); nível 1, ou 2 com "limitar" = SIM | `antes`, `depois`, `registro_id`, `pode_desfazer` |
| `reenviar_onboarding` | sim | `cliente_id`, `confirmacao` | `antes`, `depois` (o 21 manda de novo o e-mail "Entrar no painel" em até 10 minutos; `sql/152`, DEC-301) |
| `chave_api_criar` | sim | `cliente_id`, `nome`, `confirmacao` | `chave` (mostrada uma vez só), `prefixo` |
| `chave_api_revogar` | sim | `id`, `confirmacao` | `revogadas` |
| `aviso_destino_definir` | sim | `cliente_id`, `url`, `confirmacao` | `segredo` (uma vez só), `antes`, `depois` |
| `aviso_destino_desligar` | sim | `cliente_id`, `confirmacao` | — |
| `metricas` | sim | — (chave `tela_metricas`) | `dados`: `mrr` (mensal, anual parcelado e anual à vista ÷ 12), `pagantes_no_ar`, `ticket_medio`, `cancelamentos_mes`, `conversao_teste_90d`, `dias_ate_go_live_90d`, `custo_ia_mes` ("Custo de IA do mês", desde a DEC-429: a `rx_ia_custo_mes` com o total em reais e em dólar, `por_origem` (atendimento das clínicas, assistente de gestão, assistente da Central, mini teste do site e volta da reserva, com o `audio_segundos`, DEC-430), `por_modelo`, `sem_preco`, `dolar`, `limite_aviso_reais`, `preco_preenchido` e o `aviso` (desde a DEC-430, "Entra toda a IA…"); `central` e `total_reais` continuam, para a tela de antes; e o total de mensagens do atendimento no mês), `uso_ia_central_mes` (DEC-146) |
| `custo_ia_preco_salvar` | sim | `itens` (`tipo` = `ia_dolar` (reais por dólar), `ia_preco_<modelo>_<entrada, saida, cache_leitura, cache_escrita ou minuto>` (dólares por milhão de tokens, ou por minuto de áudio desde a DEC-430; o modelo novo entra) ou as antigas `preco_mil_tokens_*`, paradas desde a DEC-429; `valor` de 0 a 100.000); nível 1, só com a `tela_metricas` ligada; fora do assistente; grava no registro (`custo_ia_preco`) (DEC-224, `sql/109`) | `mensagem` ("Preço salvo.") |
| `cobranca_pix_combinado` | sim | `cliente_id`, `valor` (SIM = marcar, NAO = desmarcar), `motivo` (5 letras ou mais), `combinado` (para marcar); nível 3 (o nome da clínica), só com a `editar_cobranca` ligada; marcar só clínica contratada; fora do assistente; grava `cadastro.pagamento_fora_asaas`, uma linha em `combinados_comerciais` (`pix_fora_asaas` ou `pix_fora_asaas_desfeito`) e o registro (`cobranca_pix_combinado`) (DEC-226, `sql/111`, `rx_central_pix_combinado`) | `mensagem` e o aviso interno |
| `assistente_perguntar` | sim | `texto` (até 500), `historico` (até 6 falas, cada uma até 1.000); chaves `assistente_politica` e `tela_assistente`; 100 por dia e 10 por minuto | `texto` (a resposta, mascarada), `propostas` (id, ação, resumo, nível, antes e depois limpos, nome do nível 3, vencimento) (DEC-145) |
| `proposta_ver` | sim | `proposta_id` (só da mesma sessão) | `proposta` (com a `situacao`). Aceita pelo servidor e ainda sem botão na tela: fica para um "ver proposta" futuro (N-68, decisão do Jean de 24/10/2026) |
| `proposta_confirmar` | sim | `proposta_id`, `confirmacao` e, no nível 3, `confirmacao_nome` | a resposta da ação, que roda pela `rx_central` como o botão; a proposta fica confirmada e o registro leva `via: assistente` |
| `proposta_descartar` | sim | `proposta_id` | — (a proposta fica descartada e registrada) |
| `desfazer` | sim | `registro_id`, `confirmacao` | — (desfaz `editar_limites`, `chave_api_criar` e as edições de cadastro e liberações da fase 4) |

### Aba Clientes (fase 4: DEC-063 a DEC-065)

Toda ação abaixo pede `cliente_id` e a confirmação do seu nível (ver "Níveis de confirmação" abaixo; DEC-066):
nível 2 manda `confirmacao: "CONFIRMAR"` (o botão Confirmar), nível 3 manda também `confirmacao_nome` (o nome da
clínica digitado). Cada uma confere a sua chave (todas começam `NAO`), grava no registro (antes e
depois; CPF e CNPJ mascarados) e avisa na central de avisos. As de plano e cobrança valem também, com a chave desligada, para a
**clínica de teste da cobrança** (`cobranca_teste_cliente`). A clínica interna não tem edição de cobrança.

| Ação | Chave | O que faz |
|---|---|---|
| `cliente` (ficha) | `tela_cliente_completa`, `tela_cliente_asaas` | Ficha básica de antes; com a chave, a completa (assistente, configurações, recursos, liberações, linha do tempo, combinados, pedidos) e as cobranças da foto. Nas configurações, desde o `sql/176` (DEC-330), a "Frequência do resumo do teste" (diário, o padrão, ou semanal), uma lista fechada. |
| `cliente_sensivel` | `tela_cliente_sensivel` | CPF, CNPJ, faturamento, IP e a cópia fixa do aceite (DEC-065). |
| `cliente_editar_empresa`, `_assistente`, `_configuracoes`, `_recursos` | `editar_empresa`, `editar_assistente`, `editar_configuracoes`, `editar_recursos` | Os mesmos campos e regras do painel (24), pela `rx_tabela_atualizar`. Antes da 1ª edição da empresa, garante a cópia fixa do aceite. O registro do aceite nunca é editável. |
| `editar_limites` (amplia) | `editar_limites` | Agora também `relac_limite_dia`, `limite_info_extra` e `envio_limite_dia`. Franquia abaixo de 5.000: recusada; limitar só depois de 2 meses acima e 15 dias do aviso. |
| `franquia_aviso_registrar` | `editar_limites` | Registra a data do aviso de limitação (cláusula 11.4). |
| `chave_api_limites` | `editar_chaves_api` | Limites por minuto e por dia de uma chave da API. |
| `recurso_liberar`, `recurso_revogar` | `liberar_recursos` | Libera um recurso do Gestão (com motivo e data de fim opcional) ou revoga. Recursos do Enterprise: recusado. Fora do teste, só na clínica do Essencial; desde o `sql/209` (DEC-392), também na clínica no teste grátis em curso (`rx_teste_em_curso`), qualquer que seja o plano escolhido: a liberação fica marcada e vale sozinha quando ela fica num plano sem o recurso. |
| `plano_trocar` | `editar_plano` | Essencial ou Gestão pelo valor oficial; Enterprise com o valor da proposta e o combinado. A assinatura muda pela fila. |
| `preco_especial` | `editar_preco` | Valor, motivo e combinado obrigatórios (`combinados_comerciais`). |
| `cobranca_proxima_data`, `cobranca_vencimento`, `implantacao_isentar`, `pagamento_receber_dinheiro` | `editar_cobranca` | Pela fila do Asaas; só cobrança que está na foto. |
| `asaas_foto_atualizar` | `tela_cliente_asaas` | Pede uma foto nova (pela fila). |
| `teste_estender` | `editar_teste` | Até 30 dias a mais no total; reabre "Teste encerrado" (com o WhatsApp desconectado, a assistente volta quando ele reconectar, DEC-502); o vencimento da 1ª cobrança vai junto. A mesma ação, com `volta_depois_de` (de hoje a 30 dias), faz o teste contar do primeiro dia de atendimento da agenda depois da data, antes ou depois do go-live (`sql/253`, DEC-451). |
| `situacao_suspender`, `situacao_reativar` | `editar_situacao` | Suspender com motivo (`equipe` ou `inadimplencia`) e reativar. |
| `situacao_pausar`, `situacao_retomar` | `editar_situacao` | Pausa a pedido da clínica (8.4): `ativo = NAO`, sem mudar status nem cobrança. |
| `cancelamento_agendar`, `cancelamento_desfazer` | `editar_situacao` | Preenche ou limpa `cancelar_em` (o 31 cancela no dia), com e-mail à clínica. |
| `link_painel_reenviar`, `link_painel_novo`, `link_conectar_reenviar` (este só no servidor: saiu do menu Ações com a DEC-301, porque o `conectar.html` só leva ao painel) | `editar_links` | E-mail para o e-mail do cadastro; o token novo nunca volta para a página. Desde o `sql/040` (DEC-094), `link_conectar_reenviar` sorteia um token de conexão novo (o link anterior para) e o e-mail diz até quando o link vale (7 dias). Desde o `sql/042` (DEC-097): nenhum e-mail leva o token do painel; `link_painel_reenviar` (na tela, **"Reenviar o endereço do painel"** desde a DEC-212) manda "Como entrar no Painel" (o endereço `rxsync.com.br/painel/`, e-mail e senha; "Criar senha" no primeiro acesso); `link_painel_novo` (na tela, **"Encerrar todos os acessos"**, nível 3) troca a chave interna da clínica e tira as sessões e os aparelhos lembrados do painel (a senha continua). Os identificadores das duas ações não mudaram: o registro da Central guarda o histórico por eles; `link_conectar_reenviar` é recusado depois do go-live (a clínica reconecta pelo próprio painel). |
| `cliente_painel_historico` (`sql/060`, DEC-136) | `tela_cliente_completa` (leitura) | Ficha da clínica › Acessos recentes (antes "Histórico do painel"): os 100 eventos mais recentes do `painel_registro` (`rx_painel_acessos`), com quem fez (e-mail), o aparelho e o IP. Tela: ficha › Histórico, cartão "Acessos recentes" (`rxsync` #76). Fica fora da IA da Central (DEC-145). |
| `conversas_enviar` (`sql/059`, DEC-131; `sql/093`, DEC-206) | — (nível 2) | Botão "Enviar os dados ao e-mail do cadastro". Põe na fila (`conversas_envios`) o envio do histórico das conversas da clínica e, desde o `sql/093`, também da agenda e dos pacientes em planilha (`rx_dados_clinica_csv`, as colunas do "Baixar meus dados"; vale com a clínica congelada); o 31 monta o CSV (uma linha por mensagem, sem notas internas) a partir das caixas do Chatwoot e manda pelo Resend direto ao e-mail do cadastro. O arquivo nunca passa pela Central, pelo banco nem pelo aviso interno (o aviso diz só a clínica e quantas mensagens). Um pedido aberto por clínica; recusado sem e-mail válido, sem caixa ou com os dados apagados. Tela: ficha › Ações › "Enviar os dados ao e-mail do cadastro" (`rxsync` #76). |
| `cobranca_teste_definir` | — (nível 3: o nome da clínica digitado, `confirmacao_nome`; limpar é nível 2) | Escolhe (ou limpa) a clínica de teste da cobrança, com aviso na central de avisos. Só aceita clínica **nova** de teste: recusa a interna, a que já teve pagamento confirmado (`asaas_ultimo_pagamento`) e a que está Ativo, Pago ou Suspenso com modalidade contratado (cenários `04_cobranca_teste_*`). |
| `cliente_excluir` (`sql/086`, DEC-190; `sql/093`, DEC-205) | `editar_situacao` (nível 3: o nome da clínica) | Pela `rx_central_clinicas`. Clínica de teste: apaga na hora o que é do banco e marca "Excluir agora"; o 04 chama o 31 na hora ("agora", sem esperar) para a Evolution e o Chatwoot e tirar a linha (a rodada das 8h10 é a segunda chance). Clínica de verdade **a pedido dela** (`a_pedido` = true, com o motivo e o `combinado`, como ela pediu): apaga na hora do mesmo jeito (`rx_clinica_apagar_ja`), só cancela a assinatura no Asaas (o cliente e as cobranças pagas ficam) e guarda o mínimo: o cadastro e o aceite 5 anos (DEC-168, com o `expurgo_em` 15 dias à frente), o pedido em `combinados_comerciais` (`exclusao_a_pedido`) e o registro. Clínica de verdade **sem o pedido**: encerra hoje (`cancelar_em` = hoje, `ativo` = NAO, e-mail) e o 31 desconecta o WhatsApp na hora; os dados saem em 15 dias. Nos três casos, ela sai da lista "Todas" na hora. Desde o `sql/212` (DEC-396): o lead sem aceite que repete uma conta da mesma clínica (a `rx_cadastro_conta_igual`: o mesmo telefone ou WhatsApp, sem o telefone de dígitos todos iguais, ou o mesmo e-mail do cadastro ou de entrada do dono; o nome do representante não casa sozinho, só entra na resposta junto com o telefone ou o e-mail, `sql/213`; a conta é o cadastro que passou do lead e não saiu) tem os dados pessoais apagados na hora, como a limpeza do lead parado, e também grava `ativo` e `atualizado_em`, e fica "Dados apagados": sem e-mail à clínica, sem o "agora" ao 31 e sem o `cancelar_em`; a resposta diz qual conta continua igual (registro `lead_repetido_excluido`). O lead com instância na Evolution, cliente no Asaas ou caixa no Chatwoot segue o caminho de antes, pelo 31, para nada ficar órfão lá fora, e a resposta diz que a clínica vai receber o e-mail de encerramento (`sql/213`). Desde o `sql/232` (DEC-422), o diálogo do lead repetido diz, pelos códigos, qual lead sai e qual conta continua igual, e pede só o motivo. |
| `cliente_excluir_lote` (`sql/086`) | `editar_situacao` (nível 3: "EXCLUIR" e o número, `quantas`) | `ids` (até 50), só clínicas de teste; uma de verdade no meio: nada é apagado. |
| `cliente_marcar_teste` (`sql/086`) | `editar_situacao` (nível 3: o nome da clínica) | `interna = SIM`, só para quem nunca pagou (`rx_clinica_nunca_pagou`). |
| `cliente_editar_cadastro` (`sql/093`, DEC-206) | `editar_empresa` (nível 2; nível 3, o nome da clínica, quando o e-mail de entrada muda) | A folha "Editar o cadastro" (Ações, ou o botão da aba Cadastro): `campos` do contato e da empresa (pela mesma regra do `cliente_editar_empresa`, com a cópia fixa do aceite antes da 1ª edição), `login_email` (o e-mail de entrada do dono: sessões e aparelhos lembrados saem, aviso ao antigo, `para`, e ao novo, `cc`) e `modalidade` (só na clínica de teste). O e-mail novo é conferido antes de gravar qualquer coisa. Substitui o `cliente_editar_login` e o `cliente_editar_modalidade` do `sql/086`, que saíram. |
| `cliente_congelar` (`sql/093`, DEC-206) | `editar_situacao` (nível 3: o nome da clínica) | Só contratada e no ar (Ativo), sem cancelamento agendado e sem cobrança vencida na foto; `motivo` e `combinado` obrigatórios. Situação "Congelado", `ativo` = NAO, 90 dias (`congelado_ate`); a assinatura sai do Asaas pela fila (`cancelar_assinatura`); as sessões do painel acabam e ele fecha (`rx_painel_aberto`); o 04 chama o 31 na hora para desconectar o WhatsApp; e-mail à clínica; `combinados_comerciais` (`congelamento`). Os dados ficam. |
| `cliente_congelar_renovar` (`sql/093`) | `editar_situacao` (nível 2) | Mais 90 dias a partir do fim atual (ou de hoje, se já passou); `combinados_comerciais` (`congelamento_renovado`). |
| `cliente_descongelar` (`sql/093`; o limite no `sql/103`) | `editar_situacao` (nível 3: o nome da clínica) | "Reativar" da congelada: `vencimento` (depois de hoje, até 90 dias; no plano anual à vista, até o sugerido, até 12 meses, DEC-215; a Central sugere o vencimento antigo mais os dias congelados). Volta à situação de antes, soma os dias em `congelado_dias_total` (o fim do ano contratado anda junto) e põe na fila do Asaas a assinatura nova (`assinatura_recriar`, POST `/subscriptions`; o código `sub_…` da resposta vai para o cadastro). E-mail à clínica com o caminho para conectar o WhatsApp no painel. |
| `cliente_bloquear`, `cliente_desbloquear` (`sql/333`, DEC-570) | — (nível 2) | "Bloquear a entrada" e "Liberar a entrada" (ficha › Ações), pela `rx_central_entrada`. Bloquear grava `cadastro.entrada_bloqueada_em`, encerra as sessões, desativa os aparelhos lembrados e anula os códigos já pedidos; a `rx_painel_aberto` recusa a entrada até liberar. Nada é apagado, nenhum e-mail vai à clínica, e a assistente, a API e a cobrança não mudam. Fica no registro (`entrada_bloqueada`, `entrada_liberada`) e em Avisos. Fora do assistente da Central. |

## O custo da IA em reais (DEC-429, `sql/239`)

O fluxo, sem visual: de onde vêm os números, onde aparece e como o Jean é avisado. Nada é cortado das clínicas.

```mermaid
flowchart LR
  W[06, 10 e 13] --> O8[08 Perguntar à IA]
  O8 -->|cada chamada: tokens por dia, origem, provedor e modelo| U[ia_uso]
  F[10 áudio, documento e urgência no silêncio, 40 mini teste, 09 volta da reserva] -->|Registrar o uso: tokens ou segundos de áudio| U
  P[central_config<br/>ia_dolar e ia_preco_modelo_campo] --> C{rx_ia_custo_mes}
  U --> C
  C -->|Análise › Métricas| M[Custo de IA do mês<br/>por origem e por modelo]
  O8 -->|depois de somar| V{rx_ia_custo_vigiar<br/>passou de R$ 300?}
  V -->|sim, a 1ª vez no mês| A[Central › Avisos<br/>Pede ação, Financeiro]
  V -->|não, ou já avisou| N[nada]
  J[Jean: Mudar o preço] -->|custo_ia_preco_salvar| P
```

- **De onde vêm os números:** a `ia_uso` (o 08 grava cada chamada do atendimento das clínicas, 10, do assistente de
  gestão, 13, e do assistente da Central, 06). Cada linha é paga pelo preço do modelo que respondeu: o Claude pelo dele,
  a OpenAI pelo dela (antes, o assistente da Central era contado no registro e pago pelo preço da OpenAI mesmo quando o
  Claude respondia). A conta: entrada, saída, cache lido e cache gravado, cada um pelo seu preço, em dólares por milhão,
  vezes o `ia_dolar`.
- **O que não passa pelo 08 também entra** (DEC-430, `sql/240`): o áudio e o documento do 10 (`gpt-transcribe`, desde a DEC-434, e
  `gpt-6-luna`, desde a DEC-435, na origem 10), o mini teste do 40 (`claude-haiku-5-5` ou, na reserva, `claude-sonnet-5-6`, origem 40, DEC-607) e a volta do Claude no 09
  (`claude-haiku-5-5`, origem 09) gravam na `ia_uso` pela mesma `rx_ia_uso_registrar`, cada um num nó "Registrar o uso
  (…)" que continua se falhar e não muda o caminho da mensagem. O `gpt-transcribe` cobra por minuto: a `ia_uso` guarda os
  segundos de áudio (`audio_segundos`: o `usage.seconds` da OpenAI ou, sem ele, a duração que o "Medir o áudio" do 10 lê
  no arquivo) e o preço é o `ia_preco_gpt-transcribe_minuto`. O preço do `whisper-1` fica, para as linhas passadas. Métricas
  ganha as linhas "Mini teste do site" e "Volta da reserva"; nada fica de fora.
- **O preço:** na `central_config`, como o preço de antes (DEC-224), uma chave por número: `ia_dolar` (reais por dólar)
  e `ia_preco_<modelo>_<entrada, saida, cache_leitura ou cache_escrita>` (dólares por milhão de tokens, como os
  fornecedores publicam); o modelo de áudio, `ia_preco_<modelo>_minuto` (dólares por minuto, DEC-430). Modelo sem os 4 preços fica fora da soma, na lista "sem preço".
- **Onde aparece (o lugar natural, 1 toque a partir do menu):** Análise › Métricas, o cartão "Custo de IA do mês": o
  total em reais, uma linha por origem (Atendimento das clínicas, Assistente de gestão, Assistente da Central, Mini teste
  do site e Volta da reserva, DEC-430), o dólar usado e o limite do aviso; "Mudar o preço" (o botão de antes, mesmo nome e mesmo lugar) abre a
  folha com o dólar e os preços. A tela nova é do `rxsync-website` (o próximo PR); até lá, a tela de hoje mostra o total certo
  e a linha da Central pelo preço certo.
- **O aviso:** `ia_custo_mes`, em Central › Avisos (Pede ação, Financeiro), como os outros avisos que o banco grava
  (indicação, go-live parado): "O custo da IA passou de R$ 300,00 neste mês: R$ … até agora (cada origem). Nada foi
  cortado das clínicas. O detalhe está em Métricas." Uma vez por mês (a marca `ia_custo_mes` em `avisos_internos_dia`,
  no dia 1 do mês); o limite é a `ia_custo_aviso_reais`.

## Níveis de confirmação (DEC-066, `sql/030`)

O servidor confere o nível antes de qualquer edição (`rx_central_nivel` e `rx_central_conferir_nivel`); a tabela é uma só
(`rx_central_niveis`, devolvida pela ação `config`). O `verificar.mjs` acusa uma ação do 04 que mude algo sem nível, e,
desde o `sql/035` (DEC-085), o banco **recusa** a ação sem nível que não está na lista fixa de leituras
(`rx_central_leituras`: as telas e a ficha sensível; o `verificar.mjs` lê a lista dessa função; as leituras da prospecção
saíram no `sql/109`, DEC-224). Antes, ela seguia como nível 1.

| Nível | O que a página pede | O servidor confere | Ações |
|---|---|---|---|
| 1 | só o botão Salvar | nada além da sessão | `cliente_editar_assistente`, `cliente_editar_configuracoes`, `cliente_editar_recursos`, `editar_limites`, `franquia_aviso_registrar`, `chave_api_limites`, `asaas_foto_atualizar`, `custo_ia_preco_salvar` (`sql/109`) |
| 2 | antes/depois e o botão Confirmar | `confirmacao = 'CONFIRMAR'` | `cliente_editar_cadastro` (3 quando o e-mail de entrada muda), `cliente_congelar_renovar` (`sql/093`), `situacao_pausar`, `situacao_retomar`, `situacao_reativar`, `cancelamento_desfazer`, `link_painel_reenviar`, `link_conectar_reenviar`, `reenviar_onboarding`, `recurso_liberar`, `recurso_revogar`, `cliente_editar_empresa`, `chave_api_criar`, `aviso_destino_definir`, `aviso_destino_desligar`, `desfazer`, `conversas_enviar` (`sql/059`), `cliente_bloquear`, `cliente_desbloquear` (`sql/333`); `editar_limites` com "limitar" = SIM; `cobranca_teste_definir` para limpar. Pedem também a senha quando a última tem mais de 12 horas: `conversas_enviar`, `chave_api_criar` e a troca do e-mail do cadastro (DEC-576, `rx_central_pede_senha`) |
| 3 | também o nome da clínica; e a senha, se a última passou de 12 horas (DEC-095) | `confirmacao_nome` igual ao nome (sem maiúsculas e acentos, `rx_texto_busca`) e `rx_central_senha_recente` | `cliente_congelar`, `cliente_descongelar` (`sql/093`), `plano_trocar`, `situacao_suspender`, `cancelamento_agendar`, `preco_especial`, `cobranca_proxima_data`, `cobranca_vencimento`, `implantacao_isentar`, `pagamento_receber_dinheiro`, `teste_estender`, `link_painel_novo`, `chave_api_revogar` (nome da clínica dona da chave), `cobranca_teste_definir` |
| — | toggle num toque, com "Desfazer" | sessão; chave "só por SQL" recusada | `ligar_chave` (menos ligar `tela_assistente`, nível 2, DEC-145; as chaves dos Termos, `termos_v7` a `termos_v12`, nível 3, saíram no `sql/142`, DEC-290) |

Sem conferência no servidor: telas (leitura), entrada (inclusive pelo aparelho lembrado), `sair`, `sair_todos` (nível 2 só na página),
`encerrar_sessao`, `aparelho_*` e `senha_reconfirmar`.

## Chaves de ligar e desligar (`central_config`)

Todas mudam num toque pela Central (DEC-066), menos as "só por SQL". "Padrão" é o valor depois do `sql/030` (DEC-067):
ele só liga o que estava desligado, uma vez só, e nunca desliga nada.

| Chave | Padrão | Fase | Liga pela Central? |
|---|---|---|---|
| `tela_inicio`, `tela_clientes`, `tela_dinheiro`, `tela_uso`, `tela_sistema`, `tela_avisos`, `tela_funil`, `tela_sessoes` | SIM | 1 | sim (um toque) |
| `tela_leads` | SIM (`sql/124`) | — | sim (um toque) |
| `tela_funil_completo`, `tela_registro`, `tela_chaves_api`, `tela_cliente_completa`, `tela_cliente_asaas` | SIM (`sql/030`) | 2 e 4 | sim (um toque) |
| `editar_assistente`, `editar_configuracoes`, `editar_recursos`, `editar_limites`, `editar_onboarding`, `editar_links`, `liberar_recursos` | SIM (`sql/030`) | 3 e 4 | sim (um toque) |
| `tela_cliente_sensivel` | NAO | 4 | sim (um toque) |
| `editar_plano`, `editar_preco`, `editar_cobranca`, `editar_teste`, `editar_situacao`, `editar_empresa` | nascem em NAO; ligadas na produção desde 03/11/2026 | 4 | sim (um toque) |
| `editar_chaves_api`, `editar_avisos_eventos` | nascem em NAO; ligadas na produção desde 15/10/2026 | 3 | sim (um toque) |
| `tela_agregados_pacientes` | NAO | 2 | **não**: só por SQL num PR, depois da análise jurídica (DEC-057); a Central recusa (cenário `04_ligar_chave_agregados`) |
| `cobranca_teste_cliente` | vazio | 4 | não pela "ligar_chave": só por `cobranca_teste_definir` |
| `asaas_ambiente` | `producao` (desde o `sql/205`, DEC-388) | — | não: só por SQL. Desde o `sql/062` (#66, preparo), é dela que vem o endereço do Asaas da RXSync (`rx_asaas_api`, nos workflows 24, 25, 30 e 31); o `sql/205` passou de `sandbox` a `producao`, junto com a chave de produção |
| `termos_v7` a `termos_v12` | — | — | **saíram** no `sql/142` (DEC-290): a versão nova dos Termos vale sozinha (na contratação, na hora; para quem já é cliente, 30 dias depois do aviso àquela clínica, que o Jean manda à mão, DEC-501). As datas de troca já gravadas ficam em `estado_workflows`, só como registro |
| `termos_aviso_automatico` | NAO (`sql/284`, DEC-501) | 4 | **não**: só por SQL, num PR. Com NAO, nenhum e-mail sai sozinho quando os Termos mudam; o Jean avisa as clínicas à mão |
| `indicacao_ligada` | **SIM** (`sql/236`, DEC-427; nasceu NAO no `sql/147`) | 4 | **não**: só por SQL, num PR próprio. Ligada, o painel mostra o link ao dono de quem pagou, o 20 guarda o código, o 30 dá os 15% e o 31 roda o mês grátis; desligar é outro PR (a chave a NAO; as indicações ficam na Central) |
| `assistente_politica` | **SIM** (`sql/061`: a Política v18 declara a IA da Central, DEC-144) | 6 | **não**: só por SQL num PR |
| `tela_assistente` | nasce em NAO (`sql/061`); ligada na produção desde 23/10/2026 | 6 | ligar = nível 2 e só com `assistente_politica` = SIM (DEC-145, J-38); desligar = um toque. Desligada, a IA da Central recusa tudo |
| `tela_metricas` | nasce em NAO (`sql/061`); ligada na produção desde 23/10/2026 | 6 | sim (um toque) (DEC-146) |
| `preco_mil_tokens_entrada`, `preco_mil_tokens_saida` | o preço de hoje (`sql/109`) | 1 | paradas desde a DEC-429 (a conta usa as de baixo); só pela ação `custo_ia_preco_salvar` (DEC-224) |
| `ia_dolar`, `ia_preco_<modelo>_<campo>` | 5,59 reais por dólar; Claude Sonnet 5.5 (2; 10; 0,10; 2,50) e GPT-5.6 Luna (0,20; 1,20; 0,02; 0,25), em dólares por milhão de tokens (`sql/239`); GPT-4o mini (0,15; 0,60; 0,075; 0,15) e Claude Haiku 5.5 (0,10; 0,50; 0,01; 0,125), e o Whisper (`ia_preco_whisper-1_minuto`, 0,006 dólar por minuto) (`sql/240`); o GPT-Transcribe (`ia_preco_gpt-transcribe_minuto`, 0,0045 dólar por minuto) (`sql/243`, DEC-434); GPT-6 Luna (0,10; 0,50; 0,01; 0,125) (`sql/244`, DEC-435); Claude Sonnet 5.6 (2; 10; 0,10; 2,50) (`sql/282`, DEC-492) | 1 | **não** pela "ligar_chave": só pelo "Mudar o preço" de Métricas (`custo_ia_preco_salvar`, DEC-429) |
| `aviso_negocio` | SIM (`sql/302`; nasceu NAO no `sql/298`) | 2 | só por SQL: SIM = o aviso que precisa do Jean vai à Maria, menos o WhatsApp que caiu e o pedido de saída, que seguem no aparelho e no e-mail; NAO = Central, aparelho e e-mail (DEC-520, DEC-525) |
| `ia_custo_aviso_reais` | 300 (`sql/239`) | 1 | só por SQL: o valor do mês em reais que gera o aviso `ia_custo_mes` (DEC-429) |

## Tipos de aviso (`central_avisos.tipo`)

O 02 reconhece o tipo pelo começo do aviso (lista fixa no nó **Resumir aviso (central)**) e tira a clínica (`CLI-...` ou
`RX-TESTE-INTERNA`). Aviso fora da lista vira `outro` (ou `painel_movimento`, na categoria painel). A lista completa, com a rota de
cada um, é a `rx_aviso_tipos` (`sql/298`, DEC-520); o que ela diz vence o "pede ação" escrito abaixo.

| Categoria | Tipos |
|---|---|
| vendas | `cadastro_teste`, `contratacao_nova`, `mini_teste_comecou`, `mini_teste_terminou`, `pedido_demonstracao`, `pedido_demonstracao_nao_gravado` (os tipos da prospecção saíram, DEC-224) |
| clientes | `onboarding_enviado`, `onboarding_concluido`, `no_ar`, `teste_ambiente_criado`, `teste_fim_proximo`, `teste_encerrado`, `teste_virou_contrato`, `pago_na_implantacao`, `teste_parado`; desde o PR B da #191 (N-55): `link_conexao_nao_saiu`, `encerramento_adiado`, `contrato_sem_pagamento`, `contrato_parado`, `conversas_enviadas`, `conversas_falhou`, `contatos_chatwoot_ficaram` |
| alertas | `urgencia_nao_chegou` (a urgência, por conversa) e `aviso_equipe_nao_chegou` (o recado comum), `franquia_100`, `franquia_80`, `integracao_agenda`, `assistente_dono_falhou`, `whatsapp_caiu`, `whatsapp_voltou`, `aviso_evento_nao_entregue`, `mini_teste_teto`, `copia_n8n_parada`, `deploy_recusado`, `github_recusado`; desde o PR B da #191 (N-55): `deploy_sem_prova`, `limpeza_falhou`, `lembrete_nao_saiu`, `reenvio_sem_ip`; `chat_teto` (o teto geral do chat da Maria, DEC-269); `chat_fora` (o chat do site fora do ar pela fila parada, DEC-293 e DEC-294); `leitura_falhou_seguidas` (a transcrição dos áudios ou a leitura de fotos e PDFs falhou 3 vezes seguidas; gravado pelo banco, `rx_leitura_vigiar`, uma vez por dia e por tipo; pede ação; DEC-437); `chave_asaas_recusada` (o Asaas recusou a chave de uma clínica; gravado pelo banco, `rx_pagamento_asaas_chave`, uma vez até a chave voltar; só guardado: a clínica no ar e com o link ligado recebe o e-mail com os passos e resolve no painel dela, e sem o link ligado nenhum paciente fica sem pagar; DEC-515, DEC-520); `email_cobranca_asaas` (o e-mail de cobrança que a clínica trocou e não foi ao Asaas: chama o Jean, que troca lá e toca em "Já troquei no Asaas"; DEC-401, DEC-520) |
| financeiro | `ia_custo_mes` (o custo da IA passou do `ia_custo_aviso_reais` no mês; gravado pelo banco, `rx_ia_custo_vigiar`, uma vez por mês; só guardado, DEC-520; DEC-429), `cobranca_criada`, `cobranca_faltam_dados`, `cobranca_incompleta`, `pagamento_confirmado`, `mensalidade_recebida`, `taxa_recebida`, `atraso_na_implantacao`, `pagamento_atrasado`, `pagamento_nao_identificado`, `nota_fiscal_erro`, `reativado_apos_atraso`, `valor_divergente`, `aviso_suspensao`, `suspenso`, `reativado`, `atraso_30_dias`, `contrato_encerrado`, `valor_atualizado`, `troca_de_plano`, `teste_encerrado_pelo_cliente`, `pedido_cancelamento`, `cancelamento_agendado`, `cancelamento_desfeito`, `teste_quer_pagar`, `pedido_assinatura` ; desde o PR B da #191 (N-55): `valor_nao_atualizado`, `recancelado`, `recancelamento_falhou`, `pedido_asaas_falhou`, `pago_em_dobro` |
| suporte | `ajuda_agenda`, `email_recebido` |
| painel | `painel_movimento` |
| sistema | `exclusao_amanha`, `exclusao_falhou`, `dados_apagados` |

## Prazos (DEC-053)

| Dado | Prazo | Quem apaga |
|---|---|---|
| `central_registro` | 12 meses | 03 (`rx_central_limpar`) |
| `central_ia_pedidos` (a conversa de uma pergunta à IA da Central, `sql/061`; o consumo do cache desde o `sql/156`) | apagado no fim da pergunta; o que sobrar, 10 minutos | 06 (`rx_central_ia_passo`) e a própria `rx_central_ia` |
| `central_ia_propostas` (o antes e o depois já limpos) | abertas vencem em 30 minutos; a linha fica 12 meses, como o registro | `rx_central_ia` (DEC-145) |
| `conversas_envios` (`sql/059`) | 12 meses (só a situação e a contagem) | 03 (`rx_limpeza_prazos`) |
| `central_avisos`, `central_falhas` | 90 dias | 03 |
| `pedidos_demonstracao` | 180 dias (Política v9, seção 8) | 03 |
| `leads_marcas` (o "Já respondi" e o "Encerrar o lead", `sql/124`) | 12 meses, ou antes quando o lead sai | 03 (`rx_leads_marcas_limpar`, pela `rx_limpeza_prazos`) |
| `central_sessoes` | 30 dias depois do fim (entrada e saída ficam no registro) | 03 |
| `central_desafios` (desafio + código) | 1 dia depois de vencer | 03 |
| `central_lembrancas` (aparelhos lembrados, só o SHA-256) | 30 dias depois de vencer ou ser esquecido (o registro fica 12 meses) | 03 |
| `central_pedidos_asaas` | 12 meses | 03 |
| `asaas_fotos`, `recursos_liberados` | junto com a clínica (status "Dados apagados") | 03 |
| `aceites_registro`, `combinados_comerciais` | enquanto durar o prazo legal do contrato (nunca pela Central) | — |

## Central de avisos e notificações (sql/082, #225; o app autenticador saiu no sql/083, DEC-186)

Desde o PR 6 (a tela no
`rxsync` PR 7):

```mermaid
flowchart LR
  W[workflows 00 a 49] -->|Executar workflow, sem senha| W02[02 Avisos]
  W01[01 falhas] -->|Executar workflow, assunto falhas| W02
  W04[04 entradas e alerta de teste] -->|Executar workflow, assunto entradas| W02
  W10[10 Precisa de você] -->|Executar workflow, painel_chamado| W02
  W02 -->|texto, 90 dias| AV[(central_avisos)]
  W02 -->|sinal vazio, VAPID| AP[Apple, Google...]
  AP --> SW[service worker da Central ou do painel] -->|push_resumo: só números| W04
  W02 -->|agora, com a chave desligada| EM[e-mail do Jean, Resend]
  AV -->|emergência| W01E[01: e-mail de emergência]
  AV -->|agora, com a chave ligada| MA[44: a Maria]
```

| Origem | Destino | O que passa |
|---|---|---|
| 02 | `central_avisos` | Categoria, tipo, clínica e o **texto** (números longos só com os 4 últimos dígitos), 90 dias (DEC-179). `entradas` e `falhas` são categorias só da Central; o `painel_chamado` ("Precisa de você") só toca o aparelho da clínica e não entra aqui (DEC-520) |
| 02 | aparelhos | "Ler destinos (notificações)" (`rx_push_destinos`) → "Mandar notificações" (VAPID ES256 em JavaScript puro, sinal vazio) → "Anotar notificações" (`rx_push_anotar`; 404/410 apaga). O 02 calcula a chave pública (87 letras) e a grava (`rx_push_publica_gravar`; a regra do tamanho foi corrigida no `sql/083`) no primeiro aviso que passar por ele, ou na rotina de hora em hora (DEC-181) |
| 02 | Resend | "É urgente?" → "Mandar e-mail do alerta": só a clínica e o link para Avisos, sem o texto; só o "agora" de Alertas e Falhas: com a chave `aviso_negocio` ligada, só o WhatsApp que caiu (e o pedido de saída, se vier nelas); desligada, todos (DEC-520, DEC-525; [sistema](sistema.md#para-onde-vai-cada-aviso-dec-520-sql298)) |
| 04 | `rx_central_extra` | `avisos_ver` (desde o `sql/189`, o `estado` e as `vezes` de cada falha, DEC-346; desde o `sql/192`, `aberta`, `voltou` ou `fechada`, DEC-349; desde o `sql/217`, o `fecha_a_mao`, DEC-401), `avisos_lidos`, `aviso_apagar`, `avisos_apagar_lidos` (nível 2), `aviso_teste`, `push_chave`, `push_inscrever`, `push_sair` e `push_resumo` (sem sessão, só com a chave da inscrição) |
| 04 | `rx_central_falhas` | `falha_feita_mao` (nível 2; `sql/217`, DEC-401): o "Já troquei no Asaas" de Avisos, assunto Falhas, dá por feita a falha aberta do e-mail de cobrança que não foi ao Asaas (`rx_central_falha_feita`), com a linha no registro; o 01 a fecha na hora seguinte |
| 04 | `rx_central_aviso_lido` | `aviso_lido` (nível 1; `sql/235`, DEC-426): o "Lido" de um aviso em "Pede ação" marca só aquele aviso como lido, sem apagar (vai para o Histórico); com `desfazer`, o "Desfazer" da mensagem rápida, volta para "Pede ação" se foi lido há até 15 minutos |
| 04 | 02 | "Notificar (aviso na Central)": o aviso de entrada, segurança e chaves vai à Central, assunto `entradas` |
| 04 (banco) | entrada | Desde o `sql/083` (DEC-186), sem app autenticador: "entrar" e "Esqueci a senha" sorteiam o código e o 04 o manda ao e-mail de cadastro da Central (`rx_central_codigo_email`). As funções do app (`sql/082`) saíram no `sql/288` (DEC-509). |


**Os avisos que pedem ação (15/12/2026, DEC-404, `sql/220`, o [plano](../planos/2026-12-15-avisos-da-central.md)):**
- **Avisos** abre em "Pede ação" e tem "Histórico" ao lado (os dois botões ficam na fileira da busca, no lugar do "Só os não lidos": a mesma lista com outro filtro, `avisos_ver` com `historico`). O número fica no subtítulo ("N avisos pedem ação") e no botão Avisos. "Só os não lidos" saiu: "Pede ação" já é o que não foi lido. "Marcar todos como lidos" e "Já vi" ficam em "Pede ação"; "Apagar os lidos" fica no "Histórico". Desde o `sql/235` (DEC-426), cada aviso em "Pede ação" tem também o "Lido" (um toque, com "Desfazer"): ele vai para o Histórico sem ser apagado; o "Apagar" continua apagando de vez. A falha que fecha à mão ("Já troquei no Asaas") não tem o "Lido", para o item ficar em até 3 ações. Os avisos continuam 90 dias.
- **A regra única no banco (mudou na DEC-520, `sql/298`):** pede ação só o que tem a rota `agora` ou `emergencia`; o resto, também o e-mail recebido, o que o próprio Jean faz na Central e o tipo novo, nasce lido. Antes: `rx_aviso_pede_acao(tipo)` diz o que pede ação; os tipos que só contam o que aconteceu (cadastro, contratação, pagamento confirmado, resumo do dia, entre outros) nascem lidos e vão direto ao Histórico, então o número do botão Avisos (`avisos_nao_lidos`) e o do assunto contam só o que pede ação. O "e-mail recebido" pede ação (resposta do Jean em 15/12/2026). No e-mail recebido, só o mesmo e-mail repetido (o mesmo remetente e o mesmo assunto ou a mesma mensagem, pelas marcas que o 41 põe no fim do aviso) junta em "N vezes"; e-mails diferentes da mesma clínica são avisos separados (DEC-406, `sql/223`). Tipo novo pede ação até entrar na lista do registro.
- **Repetidos e pares:** o mesmo aviso ainda não lido (mesmo tipo, clínica e falha) vira um só, com "N vezes"; o que tem par fecha o outro sozinho ("WhatsApp reconectado" fecha o "WhatsApp desconectado", "Pagou o atraso" fecha o "Pagamento atrasado" e "Voltou a funcionar" fecha a falha da mesma linha). A limpeza de 15/12 marcou como lido o registro antigo e juntou os repetidos não lidos; nada foi apagado.

**Depois da auditoria de fluxo e design (01/11/2026, [relatório](../auditorias/2026-11-01-fluxo-e-design.md), DEC-187):**
- **Avisos:** agrupados por dia (Hoje, Ontem, o dia da semana), os 50 mais novos e "Mostrar mais 50"; no fim, só "Apagar
  os lidos" (FD-23 e FD-24). Todo tipo que o 02 grava tem um nome na tela (os 20 que apareciam com o nome técnico
  entraram na lista `TIPOS` de `central/fonte/04_hoje.js`; o `central_entrada_e_avisos.mjs` confere, FD-25). O assunto do
  `painel_chamado` se chama "Precisa de você" (FD-04).
- **Mais › Segurança (bloco Notificações neste aparelho):** o "Mandar alerta de teste" mora aqui, ao lado de "Ativar
  notificações" (e também no navegador, para testar o e-mail), e não mais no fim de Avisos (FD-23).
- **Hoje:** o cartão "Instale a Central" (sem "no iPad") fica no fim, depois do que precisa de atenção, e o "Agora não"
  vale 30 dias neste aparelho (FD-26 e FD-02).
- **Ficha › Cobrança:** a janela de "Cancelar a cobrança da implantação" tem o mesmo nome do botão (era "Isentar a
  implantação", FD-27); o texto do "Enviar conversas" não cita mais o mensageiro antigo (FD-29).
- **Ficha › Cobrança, Pix combinado (DEC-226):** no cartão "Plano e preço", a linha "Pagamento" diz "Pix combinado fora do
  Asaas" ou "Pelo Asaas", e o botão "Marcar Pix combinado" (ou "Voltar a cobrar pelo Asaas") abre a confirmação de nível 3,
  com o motivo e, para marcar, como foi combinado. Antes, a marca só mudava por SQL (`sql/108`).
- **Entrada:** quando a Central ainda não tem senha, a tela "Criar senha" não repete a frase do banco "Toque em Criar
  senha".
- **Workflow 02:** passa a se chamar "02 - Sistema - Avisos" (o id e os endereços não mudam); o Leia-me do 04 descreve a
  entrada pelo e-mail (DEC-186) e o campo do aviso que vem do banco (desde o `sql/110`, `aviso_equipe`, DEC-225).

## Pontos de atenção

Cada ponto leva o rótulo dele: [anotação], [risco aceito, DEC-NNN] ou [pendência, #NN]; as listas do que já saiu não levam.

**O plano e a situação mostrados (DEC-402, `sql/218`):** o gravado (`plano`, `status`) segue para as ações; Clientes, a busca, a ficha, Uso, Financeiro, Indicações e o cartão do assistente mostram o `plano_nome` (`rx_central_plano`: "Gestão" com o acento; "Teste (Gestão)" na clínica no teste em curso, pela `rx_teste_em_curso`; "Sem plano") e a `situacao_nome` (`rx_central_situacao`: "Em teste até dd/mm/aaaa" na clínica no teste em curso, também com o status "Ativo"). Desde o `sql/233` (DEC-424), a `rx_teste_em_curso` não vale com "Excluir agora", "Aguardando dados" nem "Congelado": nesses, a Central mostra o status. O lead ligado só a clínicas que não contam nos totais (DEC-399) já sai dos Leads desde o `sql/224` (DEC-407). Tela nova que mostre o plano ou a situação usa as mesmas funções.

**As clínicas de teste nos totais (DEC-399, `sql/216`):** toda contagem da Central passa pela `rx_clinica_nos_totais` (não contam a `interna` = SIM, a CLI-000 e a `cobranca_teste_cliente`): o Hoje (`rx_central_tela_inicio_base`), as métricas (`rx_central_metricas`), o funil (`rx_central_funil_dias`, `rx_central_tela_funil_completo`), o Financeiro (`rx_central_tela_dinheiro_ind`), a medição do cadastro (`rx_central_cadastro_medicao`) e o total de mensagens de 30 dias (`rx_central_tela_uso`). As listas mostram todas, com a etiqueta. Contagem nova de clínicas pergunta a ela, nunca escreve o filtro de novo. [anotação]

**Fechamento da #203, lote 1 (27/10/2026, #215 e `rxsync` #92):** a ficha da clínica mostra no alto o "Pediu ajuda para
configurar a agenda em …" (o botão do fim de Agenda › Ajustes da agenda, no painel), dos últimos 30 dias (`pedido_ajuda_agenda`,
`sql/071`, S9). Vem do aviso `ajuda_agenda` que o 02 já guarda em `central_avisos`; nenhum dado novo.

O cartão "Testes grátis por origem do clique" de Análise › Crescimento (`sql/073`) saiu com a origem do clique (DEC-224).

**Celular Android (27/10/2026):** em Análise › Crescimento (90 dias), as 90 barras do gráfico rolavam a tela para o lado
em 360 px; agora cabem (espaço de 1 px, e barras de 1 px com a letra maior do Android). A Central também fica sempre clara, como o site (`color-scheme:
only light` no `tokens.css`).

1. **[risco aceito, DEC-109]** **Mesmo endereço do site público.** A Central fica em `rxsync.com.br`, com o Google Analytics (index, contratar,
   onboarding) no mesmo endereço; as bibliotecas de fora do `conectar.html` já saíram (#93). A sessão fica só na memória da página e no
   `sessionStorage` da aba; aberta pela Tela de Início do iPad, ela fica separada do Safari.
   **A lembrança do aparelho e o Analytics (DEC-574):** a lembrança fica no `localStorage` de `rxsync.com.br`. No navegador que
   a guarda (ou a do painel), as páginas públicas não carregam o Google. Seguram também: a lembrança muda a cada uso (a cópia
   usada depois é descoberta e avisa na central de avisos), o aviso de IP ou aparelho novo, os 30 dias sem uso e os 90 no
   máximo, e o nível 3, que pede a senha de novo depois de 12 horas. A Central aberta pela Tela de Início do iPad tem o
   próprio armazenamento.
2. **[anotação]** **Sem cabeçalhos de segurança.** O GitHub Pages não deixa mandar cabeçalhos: a regra de segurança da página vai em
   `<meta>`, onde `frame-ancestors` não vale. A página se recusa a abrir dentro de outra, e cada edição pede a
   confirmação do seu nível (DEC-066).
3. **[risco aceito, DEC-052]** **O nome do n8n é de terceiro** (sslip.io, DEC-052): quem desviar esse DNS pode capturar uma entrada na hora em que
   ela acontece. O aviso de toda entrada na central de avisos (DEC-059, DEC-184) mostra isso na hora.
4. **[risco aceito, DEC-161]** **Quem tem a `N8N_API_KEY`** já tem acesso a tudo (#94, seção 2): pode mudar o 04 (por exemplo, o chat do nó do código) ou
   publicar um workflow que rode `rx_central_reiniciar`. O `DEPLOY_TOKEN` sozinho não aplica mais SQL: precisa da prova
   do GitHub de que o pedido veio da Action da `main` (DEC-106). Mesmo assim, a senha nova só se cria com o código que vai
   para o e-mail de cadastro da Central (DEC-186). O mesmo
   `DEPLOY_TOKEN` nas duas portas (`/aplicar-sql` e `/notificar-github`) fica assim, sem separar nem trocar agora (decisão do Jean de 26/10/2026, DEC-161).
5. **[risco aceito, DEC-238]** **Mesma credencial do Postgres de todos os workflows.** As funções `rx_central_*` podem ser chamadas por qualquer
   workflow; as ações da página (`rx_central`, `rx_central_ia`) conferem a sessão da Central, e as de coleta do 05
   gravam sem ela. O Jean decidiu manter a credencial única (um usuário do banco só para a
   Central ficou descartado).
6. **[risco aceito, DEC-140]** **Regras de assinantes repetidas** (#82): a tela Dinheiro repete em SQL as regras do resumo do 31. Mudou uma,
   muda a outra.
7. ~~**Saída do sandbox (#66)**~~: resolvida no `sql/205` (DEC-388), que passou `asaas_ambiente` a `producao`. O número
   fica, porque outros documentos citam os pontos seguintes pelo número.
8. **[risco aceito, DEC-186]** **Na troca de senha, o e-mail é um fator só** (DEC-186, risco aceito): quem entrar no e-mail de cadastro da Central
   consegue criar uma senha nova e entrar. Seguram: a verificação em duas etapas da própria conta de e-mail, os limites
   de "Esqueci a senha", o aviso na central de avisos e o fim de todas as sessões.
9. **[anotação]** **Senha certa avisa sem querer:** para entrar, o código só sai depois da senha certa; um código de entrada que o
    Jean não pediu quer dizer que a senha vazou (a própria mensagem diz para trocar).
10. **[risco aceito, DEC-140]** **Validação em dois lugares** (decisão I): as regras de cada campo estão no 24 (painel) e na `rx_central_validar`
    (`sql/029`). Mudou uma, muda a outra.
11. **[risco aceito, DEC-168]** **Cópia do aceite e combinados sem prazo de apagar.** `aceites_registro` e `combinados_comerciais` ficam além dos
    15 dias da exclusão (prova do contrato); pela DEC-168, os aceites ficam mesmo depois dos 5 anos, quando saem os
    dados pessoais do cadastro (decidido sem advogado; rever com um advogado no futuro).
12. **[anotação]** **Desfazer não desfaz o Asaas.** O que já foi pela fila (plano, preço, cobrança) não volta com "desfazer": é outra
    edição.
13. **[anotação]** **Clínica de teste sem a ficha completa.** As cobranças da foto do Asaas vêm dentro da ficha completa: para o teste
    da cobrança, as chaves de leitura `tela_cliente_completa` e `tela_cliente_asaas` precisam estar ligadas (as de
    cobrança, não). Sem elas, a ficha da clínica de teste mostra os botões, mas não a lista de cobranças.
14. **[anotação]** **A Central não chama serviço de fora na hora do toque** (Asaas pela fila, DEC-064). O QR e a situação dos números
    da prospecção, que vinham do 54, saíram com ela (DEC-224).
15. **[anotação]** **O Face ID saiu** (DEC-109): as funções `rx_central_faceid_*` e `rx_central_aparelho_chave` saíram no `sql/104`
    (pente fino da camada 8); a tabela `central_aparelhos`, no `sql/290` (DEC-513).
16. **[risco aceito, DEC-109]** **Aparelho lembrado = um fator na entrada** (DEC-109): quem tiver o iPad destravado (ou a lembrança copiada, ver o
    item 1) entra na Central sem a senha e sem o código. O texto do Anexo II dos Termos já diz isso desde a v6 (item 7: dois
    fatores "no primeiro acesso administrativo de cada aparelho, que pode ser lembrado por tempo limitado"). Seguram: as
    edições de nível 3 pedem a senha de novo depois de 12 horas, o aviso de IP ou aparelho novo e "Sair de todos" de
    outro aparelho (com senha + código), que esquece todos.
17. **[risco aceito, DEC-145]** **O filtro do "nunca" da IA da Central é por nome de campo e por formato** (DEC-145): saem as chaves da lista
    (`rx_central_ia_fora`) e, em todo texto, e-mails e números de 8 ou mais dígitos são mascarados. Um nome de paciente
    escrito num campo livre fora da lista passaria; os lugares conhecidos (erro da integração da agenda, envio das
    conversas, mini teste, agenda e pacientes) estão nos cenários `06_*` com uma isca. Campo livre novo numa tela da
    Central = conferir o filtro no mesmo PR. As chaves que a IA pode propor ligar ou desligar são uma lista do que pode
    (`rx_central_ia_chaves`); chave nova fica fora dela até um SQL a acrescentar (cenário `06_propor_chaves_de_fora`).
18. **[risco aceito, DEC-144]** **A IA da Central vê o que a Central vê**, menos o "nunca" e as telas de fora: nomes de clínicas e de responsáveis
    vão à IA: a Anthropic (forma ampla, DEC-144; pelo 08 desde a DEC-321).
20. **[anotação]** **A página repete os níveis do `ligar_chave`** (`NIVEL_CHAVE` e `NOME_NIVEL3_CHAVE` no `central/fonte/01_base.js`,
    `rxsync` #80). O servidor confere de novo (`rx_central`); se ele pedir um nível maior (ou outro nome no nível 3) do
    que a página sabia, a janela abre de novo no nível dele, uma vez, em vez de só mostrar "Toque em Confirmar para
    seguir" (era o que acontecia com a `termos_v7` antes do #80). Chave nova com nível: pôr também na lista da página,
    para a janela já abrir certa e com o texto próprio. Desde a DEC-290 (`sql/142`), a lista só tem a `tela_assistente`
    (nível 2): as chaves dos Termos e a lista `SEM_DESFAZER` saíram. Teste: `rxsync-website/scripts/testes/central_acoes.mjs`.
21. **[anotação]** **Os caminhos que os avisos citam são os do menu** (#219, `sql/079`). Os avisos da Central e as respostas do
    servidor citavam grupos do menu como se fossem telas (os grupos "Análise" e "Ajustes"); agora citam o toque: Central › Crescimento e Central › Ajustes da Central. No celular e no iPad em pé, as seções que não cabem
    na barra ficam em "Mais" (no celular, Central › Mais › Financeiro; desde a DEC-191, a árvore e as barras estão na seção "Árvore" acima, e o assistente cita os lugares novos, `sql/087`). O `verificar.mjs` confere com a lista dos caminhos de
    toque (`scripts/caminhos_validos.json`, do teste de alcance do `rxsync-website`, que chega a todas as seções em 360, 820 e
    1280 px).

Saiu da lista em 03/11/2026 (pente fino da camada 2, D-01): o assistente propunha as 5 ações da DEC-190 e o Confirmar
não as rodava ("Ação inválida"). Pela DEC-193 (`sql/090`), elas ficam fora da lista do assistente: só pela tela.

Saiu da lista em 23/10/2026 (N-30): o risco de o n8n não ligar o 06, que só tem o gatilho "chamado por outro workflow"
(a publicação do #187 ficou verde, com o 06 ligado).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-604](../decisoes.md#dec-604) · A clínica que está parando de usar: o cartão "A clínica está usando?" na ficha e a linha em Hoje (`sql/364`)
- [DEC-570](../decisoes.md#dec-570) · "Bloquear a entrada" e "Liberar a entrada" da clínica no painel (`sql/333`)
- [DEC-553](../decisoes.md#dec-553) · O WhatsApp que caiu continua em Hoje, com a hora da queda, e os "Números que ela não responde" aceitam linha, ponto e vírgula e barra
- [DEC-528](../decisoes.md#dec-528) · O Crescimento sem os "Parados que voltaram" (`sql/305`)
- [DEC-525](../decisoes.md#dec-525) · A chave `aviso_negocio` ligada: o "agora" vai pela Maria, sem aparelho nem e-mail do 02, menos o WhatsApp que caiu e o pedido de saída (`sql/302`)
- [DEC-520](../decisoes.md#dec-520) · O que pede ação é a rota do tipo (`agora` ou `emergencia`); o resto nasce lido (`sql/298`)
- [DEC-426](../decisoes.md#dec-426) · O "Lido" de cada aviso em "Pede ação": vai para o Histórico sem apagar, com "Desfazer" (`sql/235`)
- [DEC-404](../decisoes.md#dec-404) · Avisos em "Pede ação" e "Histórico": a regra única `rx_aviso_pede_acao`, o registro nascendo lido, os repetidos com as vezes e os pares fechando sozinhos (`sql/220`)
- [DEC-401](../decisoes.md#dec-401) · O "Já troquei no Asaas" em Avisos, assunto Falhas: fecha à mão a falha do e-mail de cobrança que não foi ao Asaas (`sql/217`)
- [DEC-400](../decisoes.md#dec-400) · "Central RXSync" (curto "Central") e "Painel RXSync" (curto "RXSync") na Tela de Início, a Central com ícone próprio; o iPhone lê as linhas da página, não o manifest
- [DEC-304](../decisoes.md#dec-304) · A medição do cadastro progressivo em Crescimento (30 dias), por semana, com as metas (`sql/155`, o CP-7)
- [DEC-301](../decisoes.md#dec-301) · "Reenviar o link de conexão" sai do menu Ações (a clínica conecta no painel); "Reenviar o onboarding" manda o e-mail "Entrar no painel" do 21
- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-054](../decisoes.md#dec-054) · Entrada na Central: senha + código do app Senhas (substituída pela DEC-062)
- [DEC-055](../decisoes.md#dec-055) · Avisos na Central sem o texto
- [DEC-056](../decisoes.md#dec-056) · Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho
- [DEC-057](../decisoes.md#dec-057) · Agregados de pacientes desligados até a análise jurídica
- [DEC-058](../decisoes.md#dec-058) · Bloqueio por tentativas erradas na Central
- [DEC-059](../decisoes.md#dec-059) · Aviso de toda entrada na Central (o canal mudou na DEC-184)
- [DEC-060](../decisoes.md#dec-060) · Coleta da Central sem credencial nova (GitHub pela Action, WhatsApp pelo 05)
- [DEC-061](../decisoes.md#dec-061) · Pedido de demonstração: aviso interno sem dados; o 41 não guarda execuções que dão certo
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código (o código vai ao e-mail de cadastro desde a DEC-186)
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-064](../decisoes.md#dec-064) · Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-066](../decisoes.md#dec-066) · Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor
- [DEC-067](../decisoes.md#dec-067) · Central: chaves padrão (telas de leitura e edições de baixo risco ligadas)
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-083](../decisoes.md#dec-083) · Política v10 publicada e balanceamento assinado: travas no banco e chaves liberadas; disparo desligado
- [DEC-085](../decisoes.md#dec-085) · Central: ação de edição sem nível é recusada
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-095](../decisoes.md#dec-095) · Central com Face ID (passkey): substituída pela DEC-109
- [DEC-108](../decisoes.md#dec-108) · Assinaturas no n8n pelo Web Crypto, sem require; sem ele, o 00 aceita só com o token e avisa
- [DEC-109](../decisoes.md#dec-109) · Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar
- [DEC-146](../decisoes.md#dec-146) · Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA" (desde a DEC-224, só o do assistente da Central)
- [DEC-226](../decisoes.md#dec-226) · O Pix combinado fora do Asaas marcado e desmarcado pela Central (ficha › Cobrança, nível 3, `sql/111`)
- [DEC-618](../decisoes.md#dec-618) · "De onde veio" na ficha do quadro, também de quem já criou a conta (`sql/373`)
- [DEC-496](../decisoes.md#dec-496) · Leads e Clientes em quadro: a coluna, a mão e o fato, o "Precisa de você" e a marca (`rx_central_crm`, `sql/285`)
- [DEC-485](../decisoes.md#dec-485) · Leads como CRM e a previsão: o servidor das telas da chave `tela_leads_crm` (a `rx_central_crm`, `sql/275`)
- [DEC-483](../decisoes.md#dec-483) · A lista e a ficha de Clientes dizem a relação (cliente ou lead)
- [DEC-484](../decisoes.md#dec-484) · Quem entra na receita do Hoje, do Financeiro e de Métricas (`rx_central_pagante`)
- [DEC-188](../decisoes.md#dec-188) · A receita mensal (Hoje, Financeiro, Métricas) conta também a clínica contratada que já pagou e está em implantação (`rx_central_pagante`); pagamento por Pix fora do Asaas nos "Combinados com a clínica" da ficha
- [DEC-147](../decisoes.md#dec-147) · Ficha da clínica: a pausa feita pelo painel e os envios das conversas
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link (substituída pela DEC-214)
- [DEC-149](../decisoes.md#dec-149) · Contatos do Chatwoot de quem sai: apagados com proteções; a limpeza dos antigos terminou em novembro e saiu no `sql/288`
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor (a Central clara, com os nomes do painel: entrega 5; ver `central-design.md`)
- [DEC-159](../decisoes.md#dec-159) · Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes
- [DEC-161](../decisoes.md#dec-161) · Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está; a seção 4 fica para depois
- [DEC-207](../decisoes.md#dec-207) · O assistente da Central com os lugares gerados da lista oficial (Central e painel da clínica) e o "Conferir caminhos da resposta"
- [DEC-212](../decisoes.md#dec-212) · Sai a chave `painel_link_antigo`; as ações passam a "Reenviar o endereço do painel" e "Encerrar todos os acessos"
- `sql/080` (#225, item 24): o assistente da Central (06) responde sem Markdown ("Devolver à Central" limpa o formato) e conhece os lugares da Central (`rx_central_ia_prompt`)
- [DEC-179](../decisoes.md#dec-179) · Central de avisos com o texto e e-mail dos urgentes (substitui a DEC-055) (mudou na DEC-520)
- [DEC-180](../decisoes.md#dec-180) · Entrada pelo app autenticador (substitui a DEC-062; substituída por DEC-186)
- [DEC-181](../decisoes.md#dec-181) · Notificações no aparelho, sem conteúdo
- [DEC-184](../decisoes.md#dec-184) · Fim do mensageiro antigo: o 04 sem nós dele (o código de entrada vai ao e-mail de cadastro, DEC-186); a chave `termos_v8` liga pela `rx_central_extra` (nível 3, `sql/083`); o `sql/083` para (e nada do PR vai ao ar) se a Central não tiver um e-mail de cadastro válido
- [DEC-186](../decisoes.md#dec-186) · Entrada da Central pelo código no e-mail de cadastro; o app autenticador sai (substitui a DEC-180)
- [DEC-187](../decisoes.md#dec-187) · Depois da auditoria de fluxo e design: "Precisa de você", o painel em 400 KB com a FAQ à parte, sem "Cobrar a Implantação completa", o 02 renomeado
- [DEC-190](../decisoes.md#dec-190) · Excluir a clínica (de teste: na hora; de verdade: encerra hoje), excluir várias de teste, marcar como teste só quem nunca pagou, o e-mail de entrada do dono e a modalidade da de teste (`rx_central_clinicas`, `sql/086`)
- [DEC-211](../decisoes.md#dec-211) · O preço da OpenAI em Métricas (o resto saiu com a DEC-224)
- [DEC-191](../decisoes.md#dec-191) · A árvore nova: 4 grupos no menu (Operação, Vendas, Análise, Sistema; o Vendas saiu com a DEC-224), as barras do iPad em pé e do celular, Mais em 3 grupos
- [DEC-205](../decisoes.md#dec-205) · Excluir na hora a clínica de verdade só a pedido dela (abre mão dos 15 dias), guardando o mínimo; sem o pedido, encerra hoje e desconecta na hora; o WhatsApp e o Chatwoot saem na hora (o 04 chama o 31)
- [DEC-396](../decisoes.md#dec-396) · O lead sem aceite repetido de uma conta da mesma clínica sai na hora, sem e-mail à clínica e sem o 31; a Central diz qual conta continua igual (`sql/212`); só pelo telefone ou pelo e-mail, sem o telefone genérico, e o lead com algo na Evolution, no Asaas ou no Chatwoot segue pelo 31 (`sql/213`)
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar a clínica; a lista sem as que saíram; o cadastro numa folha só; os dados (conversas, agenda e pacientes) por e-mail, também congelada
- [DEC-193](../decisoes.md#dec-193) · O assistente não propõe as ações da DEC-190 (excluir clínica, marcar como teste, e-mail de entrada e modalidade): só pela tela (`sql/090`)
- [DEC-214](../decisoes.md#dec-214) · As demonstrações por link saem: a seção Demonstrações, as ações `dem_*`, as chaves `tela_demonstracoes`, `editar_demonstracoes`, `demo_links` e `demo_politica_v17` e os 3 avisos (`sql/102`)
- [DEC-215](../decisoes.md#dec-215) · Reativar a clínica do plano anual à vista até o vencimento sugerido (`sql/103`)
- [DEC-219](../decisoes.md#dec-219) · Termos v9 e Política v24 (aplicam a DEC-195, a DEC-216 e a DEC-218); a chave `termos_v9` (`sql/105`); quem contratou numa versão mais nova que a de quem já é cliente segue nela
- [DEC-326](../decisoes.md#dec-326) · O assistente da Central no balão do canto de baixo, no lugar do botão do topo, e a conversa vazia sem exemplos
- [DEC-492](../decisoes.md#dec-492) · Os modelos novos da IA por chave, em Mais › Ajustes da Central: a `ia_nova` (com a IA da Central) e a `ia_nova_todas`
- [DEC-606](../decisoes.md#dec-606) · A reserva do Claude é outro modelo do Claude; as chaves `ia_claude_interna` e `ia_claude_todas` saem da tela e ficam sem efeito
- [DEC-321](../decisoes.md#dec-321) · A IA da Central pelo 08: o Claude Sonnet 5.5 (esforço médio), com a OpenAI de reserva; a chave `ia_claude_interna` liga a Central
- [DEC-224](../decisoes.md#dec-224) · A prospecção saiu: a seção, o grupo Vendas, as ações `prosp_*`, as chaves, os avisos e o sinal de vida; o "Custo de IA (assistente da Central)" com o preço da OpenAI em 2 chaves e a ação `custo_ia_preco_salvar` (nível 1)
- [DEC-225](../decisoes.md#dec-225) · Sem o nome antigo do mensageiro: a chave do aviso interno se chama `aviso_equipe` (`sql/110`), nos workflows, no verificador e nos cenários
- [DEC-237](../decisoes.md#dec-237) · Os Termos v10 (a BrasilAPI, o sslip.io e o Reservio no Anexo II); a chave `termos_v10` (`sql/115`); um e-mail só com a v9
- [DEC-276](../decisoes.md#dec-276) · Os Termos v11 e a Política v29 (a versão única da DEC-262, sem a retomada); a chave `termos_v11` (`sql/132`) pela `rx_central_termos_v11`
- [DEC-286](../decisoes.md#dec-286) · Os Termos v12 (o contratar novo como ele é); a chave `termos_v12` (`sql/139`) pela `rx_central_termos_v12`; a `termos_v11` não precisa ser ligada
- [DEC-501](../decisoes.md#dec-501) · A `termos_aviso_automatico`, em NAO: o aviso dos Termos é do Jean, à mão
- [DEC-290](../decisoes.md#dec-290) · Os Termos sem chave: saem as chaves `termos_v7` a `termos_v12` (as linhas, as funções, os gatilhos, os ramos do 04 e a parte da página); a versão nova vale sozinha, com o aviso de 30 dias automático pelo 25 (o envio automático, desligado pela DEC-501)
- [DEC-407](../decisoes.md#dec-407) · Os Leads com o funil inteiro: Sem resposta, Em conversa, Em teste, Contratou e Encerrados, pela regra da Central, sem as clínicas que não contam (`sql/224`)
- [DEC-452](../decisoes.md#dec-452) · Nos Leads, o mesmo celular com e sem o 9 é uma pessoa só (`sql/254`)
- [DEC-425](../decisoes.md#dec-425) · Uma clínica, uma linha nos Leads (a lista e a contagem pela mesma conta); a clínica interna nunca é a conta igual (`sql/234`)
- [DEC-424](../decisoes.md#dec-424) · O lead sem aceite não recebe e-mail de encerramento; a `rx_teste_em_curso` não vale em "Excluir agora", "Aguardando dados" e "Congelado" (`sql/233`)
- [DEC-422](../decisoes.md#dec-422) · Os Leads com o "Ver mais" (de 100 em 100) e o `#leads/c-CLI-…` abrindo a ficha; o diálogo do "Excluir a clínica" no lead repetido cita o lead e a conta pelos códigos (`sql/232`)
- [DEC-417](../decisoes.md#dec-417) · A origem do lead em palavras: a fonte primeiro (a lista fixa de IAs, buscadores e redes; o resto como "outro site: dominio"), com o meio, a campanha e a página; o "Leads por fonte" do Crescimento junta pela fonte (`sql/229`)
- [DEC-291](../decisoes.md#dec-291) · O lead do chat sem a caixa: "Pediu resposta" no lugar de "Aceitou o WhatsApp" (a `rx_leads_fontes` com a base legal, `sql/143`)
- [DEC-294](../decisoes.md#dec-294) · O aviso do chat do site fora do ar em Alertas com o tipo próprio `chat_fora` ("Chat do site fora do ar"), pelo 02
- [DEC-238](../decisoes.md#dec-238) · A credencial única do Postgres nos workflows fica (risco aceito, ponto 5)
- [DEC-257](../decisoes.md#dec-257) · A ficha mostra "desconectado pelo WhatsApp, precisa reconectar" (`central_whatsapp.motivo`, `sql/120`)
- [DEC-459](../decisoes.md#dec-459), [DEC-458](../decisoes.md#dec-458) e [DEC-460](../decisoes.md#dec-460) · O CRM dos leads, cliente é só quem já paga e a previsão: o desenho em `docs/front/leads-crm.md`; esta página muda quando o código sair
- [DEC-264](../decisoes.md#dec-264) · Os leads (desenho aprovado, `docs/front/leads.md`): a seção Leads em Operação, na barra e no trilho; as listas saem do Crescimento; um lead por pessoa; a Maria devolve `lead.atualizado`
- [DEC-341](../decisoes.md#dec-341) · O que a Maria fez com cada lead (o `lead.atualizado`, workflow 48, `sql/182`): no item, no lead e na linha do tempo; o lead vai a "Em conversa" ou "Não quis"
- [DEC-267](../decisoes.md#dec-267) · O código dos leads (`sql/124`, o 04, a seção Leads) e o teto de 30 e-mails de lead por dia ao Jean, com um resumo quando passa (mudou na DEC-520)
- [DEC-266](../decisoes.md#dec-266) · O chat da Maria: o pedido do chat em Avisos (Vendas, com a dúvida na reserva) e como lead ("Chat do site", `#leads/h-CHAT-NNN`, `sql/125`)
- [DEC-268](../decisoes.md#dec-268) · O pedido do chat com o mesmo `h-CHAT-NNN` no endereço e nas marcas do "Já respondi" e do "Encerrar o lead" (`sql/126`)
- [DEC-269](../decisoes.md#dec-269) · O aviso do teto geral do chat em Alertas, um por hora (tipo `chat_teto`, pelo 02)
- [DEC-271](../decisoes.md#dec-271) · O ajuste fino da Central e do painel: os 29 achados aprovados; o AF-1 e o AF-27 só com a troca do Asaas
- [DEC-272](../decisoes.md#dec-272) · A retomada da conversa parada saiu: a ficha não edita mais o `followup_horas` e o assistente da Central (06) não cita mais "Retomar conversa parada" (`sql/129`)
- [DEC-273](../decisoes.md#dec-273) · O assistente da Central (06) com os nomes novos do painel: Pacientes › Organizar, "Lista de espera", "Não atender em feriados" (`sql/130`)
- [DEC-274](../decisoes.md#dec-274) · O ajuste fino da Central: os rótulos dos campos da ficha lidos do catálogo do painel, "O que ela faz", "Clínicas de teste", o menu Ações reordenado, o "‹ Voltar" para o Mais, a aparência no Mais, "Receita do mês" e "ir ao ar", sem números repetidos
- [DEC-275](../decisoes.md#dec-275) · O número de avisos não lidos no botão Avisos (barra, trilho e menu), pelo `avisos_nao_lidos` do `inicio` (`sql/131`), e no "Mais" a soma das seções que ficaram nele
- [DEC-277](../decisoes.md#dec-277) · O assistente da Central (06) sem a tela do meio da integração: o Reservio, o link, a importação e as importações em Agenda › Ajustes da agenda (`sql/133`)
- [DEC-296](../decisoes.md#dec-296) · Avisos internos sem senha: os "Notificar (assunto)" (entradas, ações, falhas) chamam o 02 por dentro do n8n
- [DEC-428](../decisoes.md#dec-428) · Tirar uma clínica do programa de indicação: no bloco Indicação da ficha (aba Cobrança), a linha Programa e o "Tirar do programa de indicação" ou "Devolver ao programa", nível 2, com o motivo (`sql/237`)
- [DEC-297](../decisoes.md#dec-297) · O programa de indicação na Central (`sql/147`): Financeiro › "Ver as indicações" (os filtros, a indicação, o "Vale" e o "Não vale" no nível 1, com o motivo e o desfazer), o Hoje ("N indicações para conferir"), o bloco do Financeiro e o da ficha › Cobrança; a chave `indicacao_ligada`, só por SQL
- [DEC-309](../decisoes.md#dec-309) · A medição do cache de prompt da OpenAI no assistente da Central (06): o `cached_tokens` e o `cache_write_tokens` no registro da pergunta, sem mudar o pedido nem a resposta (`sql/156`)
- [DEC-388](../decisoes.md#dec-388) · O Asaas da RXSync fora do sandbox (`sql/205`): a `asaas_ambiente` em `producao`; as edições de dinheiro estão ligadas desde 03/11/2026, e o aviso de pagamento se prova no primeiro pagamento de verdade
- [DEC-330](../decisoes.md#dec-330) · A "Frequência do resumo do teste" (diário ou semanal) nas configurações da ficha, uma lista fechada (`sql/176`)
- [DEC-385](../decisoes.md#dec-385) · O 05 olha as mesmas clínicas que a vigia do 23 (também a parada pela desconexão e a com o teste aberto): o "desde" do WhatsApp na Central é o começo de verdade da queda
- [DEC-386](../decisoes.md#dec-386) · O 05 e a vigia do 23 sem a clínica interna (a CLI-000 e a marca `interna`)
- [DEC-402](../decisoes.md#dec-402) · O plano e a situação que a Central mostra, numa regra só (`sql/218`): "Gestão" com o acento, "Teste (Gestão)" e "Em teste até dd/mm/aaaa" na clínica no teste em curso
- [DEC-399](../decisoes.md#dec-399) · As clínicas de teste fora dos totais da Central, com uma regra só (`rx_clinica_nos_totais`, `sql/216`): a interna, a CLI-000 e a de teste da cobrança
- [DEC-392](../decisoes.md#dec-392) · Liberar um recurso durante o teste grátis: a liberação fica marcada e vale sozinha quando a clínica fica num plano sem o recurso
- [DEC-429](../decisoes.md#dec-429) · O custo da IA em reais, mostrar e avisar (`sql/239`): Métricas com o custo de toda a IA do 08, cada provedor pelo seu preço (dólar por milhão de tokens por modelo e o `ia_dolar`), e o aviso `ia_custo_mes` quando o mês passa de R$ 300, uma vez por mês; nada é cortado
- [DEC-430](../decisoes.md#dec-430) · O custo da IA sem nada de fora (`sql/240`): o áudio e o documento do 10, o mini teste do 40 e a volta da reserva do 09 gravam na `ia_uso` pela `rx_ia_uso_registrar`; o Whisper pelo preço por minuto (`audio_segundos`)
- [DEC-435](../decisoes.md#dec-435) · A leitura de foto e PDF dos pacientes no `gpt-6-luna` (`sql/244`); se ela falhar, o atendimento segue e a pessoa recebe resposta
- [DEC-434](../decisoes.md#dec-434) · O áudio dos pacientes no `gpt-transcribe` (`sql/243`), com o preço por minuto e a duração lida no arquivo pelo "Medir o áudio"
- [DEC-451](../decisoes.md#dec-451) · O "Estender o teste" também faz os 7 dias contarem da volta da clínica, calculada pela agenda; os avisos `teste_volta_sem_dia` e `teste_volta_andou` (`sql/253`)
- [DEC-493](../decisoes.md#dec-493) · O aviso `leitura_falhou_seguidas` conta também o documento ilegível, o que não baixou e o áudio sem texto
- [DEC-437](../decisoes.md#dec-437) · O segundo arquivo ou áudio que a assistente não leu (`sql/245`): com o "Precisa de você" já resolvido, abre outro e avisa; a pessoa recebe resposta de novo, menos nos arquivos em sequência; e a falha em série da leitura (3 seguidas) avisa a RXSync na Central, uma vez por dia
- [DEC-502](../decisoes.md#dec-502) · O teste em curso com o WhatsApp desconectado conta entre os testes do Início e do Financeiro; o "Estender o teste" dele não diz que a assistente voltou (`sql/286`)
- [DEC-513](../decisoes.md#dec-513) · Saem as tabelas e as colunas sem uso do Face ID, do app autenticador, da foto do dia e do GitHub (`sql/290`)
- [DEC-509](../decisoes.md#dec-509) · Saem da Central a foto do dia (o gráfico "Receita no fim de cada mês") e o cartão do GitHub (`sql/288`)
- [DEC-582](../decisoes.md#dec-582) · Em que passo do começo a conta nova parou, no cartão de Leads (`sql/345`)
- [DEC-504](../decisoes.md#dec-504) · Quem sai do teste sem pagar é lead: a coluna "Saiu do teste", a pergunta da Maria e o aviso na hora (`sql/287`)
- [DEC-481](../decisoes.md#dec-481) · Os botões do aviso embaixo do texto no celular, e "Aparelhos lembrados" num cartão próprio em Segurança
