# Central RXSync (workflows 04, 05 e 06)

[← Mapa](README.md)

Painel do administrador da RXSync em `rxsync.com.br/central/`: clientes, funil, dinheiro, uso, saúde do sistema,
avisos e acessos num lugar só, com edições aos poucos. Só o Jean entra. Decisões: DEC-053 a DEC-068 e, na seção
Marketing (prospecção), DEC-069 a DEC-079 e os Públicos, DEC-088 ([marketing](marketing.md)).

- **Página:** `central/` no site (`rxsync`), sem nenhum script de terceiros. Entrada nova (DEC-062) e aba Clientes
  completa (fase 4, DEC-063 a DEC-065, PR #43 do site) publicadas. Na ficha, cada bloco só aparece com a sua chave
  ligada (todas começam **desligadas**); os dados sensíveis ficam numa tela à parte (`#sensivel/...`), que some ao sair
  dela ou quando a Central vai para o fundo. Na página, só a sessão vai para o `sessionStorage`, e só a aparência, a
  lembrança do aparelho e a data do "Agora não" do cartão de instalar (30 dias, auditoria de 01/11/2026) vão para o
  `localStorage` (o `verificar_site.mjs` confere). Desde o `sql/048` (DEC-109, no lugar
  do Face ID da DEC-095), depois da senha + código a Central **lembra o aparelho** e abre direto da próxima vez.
- **IA da Central e Métricas na tela (`rxsync` #77, 23/10/2026, DEC-145 a DEC-147):**
  - **Assistente:** botão no topo, só com a chave `tela_assistente`. No iPad deitado e no computador (1180 px ou mais)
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
  - Testes: `scripts/central_assistente.mjs` (no `rxsync`).
- **n8n:** workflow **04** (`POST /webhook/central`), workflow **05** (coleta) e workflow **06** (IA da Central, só
  chamado pelo 04; `sql/061`, DEC-145).
- **Banco:** `sql/027_central.sql` (tabelas `central_*`, `pedidos_demonstracao`, `indicadores_dia` e as funções
  `rx_central_*`), `sql/028_central_entrada_telegram.sql` (entrada nova, DEC-062) e `sql/029_central_clientes.sql`
  (aba Clientes: recursos, liberações, cópia fixa do aceite, combinados, fila e foto do Asaas) e `sql/030_central_niveis.sql`
  (liga/desliga num toque, níveis de confirmação e chaves padrão, DEC-066 e DEC-067).
- **Redesenho (DEC-068):** seções, navegação e o sistema de design "Âncora" estão em [central-design](central-design.md).
  A Central redesenhada está no ar (montada de `central/fonte/` pelo `central_montar.mjs` do site), com Análise ›
  Métricas, o assistente ao lado (IA da Central), Marketing › Demonstrações, a ficha › Acessos recentes (antes "Histórico do painel") e o "Enviar
  conversas" (N-44).
- **Quem grava para a Central:** 01 (falhas), 02 (avisos), 41 (pedidos de demonstração), 05 (WhatsApp, GitHub, foto
  do dia); o 03 apaga no prazo.

| Nº | Workflow | Dispara | Banco | Serviços externos |
|---|---|---|---|---|
| 04 | Sistema - Central do administrador | webhook `POST /central` (página da Central) | `rx_central`, `rx_central_preparar`, `rx_central_envio`, `rx_central_ia` (IA da Central e Métricas, `sql/061`) | e-mail de cadastro da Central (o código, DEC-186) e central de avisos pelo 02 (código de 6 dígitos, aviso de entrada, bloqueio, senha nova, chaves, edições; DEC-184); Resend (e-mail à clínica: links, suspensão, cancelamento); workflow 54 como sub-workflow (números de WhatsApp da prospecção: QR e situação); workflow 06 como sub-workflow (IA da Central) |
| 06 | Sistema - Assistente da Central | só pelo 04 (Executar outro workflow), com o número do pedido | `rx_central_ia_pegar`, `rx_central_ia_passo` (`sql/061`), `rx_central_ia_caminho_aviso` (`sql/094`) | OpenAI (modelo do 10 e do 13), até 4 rodadas; o 02 (um aviso por dia de caminho trocado, DEC-207); não guarda execuções |
| 05 | Sistema - Coleta da central | todo dia às 23h50 (foto); a cada 10 minutos (WhatsApp); webhook `POST /central-github` (Action) | `rx_central_foto_dia`, `rx_central_whatsapp_gravar`, `rx_central_github_gravar`, `config_segredos` (token de deploy) | Evolution API (só leitura do estado) |

## Como funciona

```mermaid
flowchart LR
  PG_C[Página central/] -->|acao + sessão no cabeçalho| W04[04 Central]
  W04 -->|Porteiro: lista fechada| F[(rx_central*<br/>funções fixas)]
  W04 -->|IA da Central:<br/>só o número do pedido| W06[06 Assistente<br/>da Central]
  W06 -->|pedido montado pelo banco| OAI[OpenAI]
  W06 -->|mensagem e consumo;<br/>o banco roda ler e propor| F
  W06 -. falha: só o tipo do erro .-> W01
  W04 -->|Testar conversa:<br/>só o número do pedido| W52[52 Respostas e IA]
  W04 -->|Sugerir melhorias:<br/>só o número do pedido| W53[53 Rotinas e medição]
  W04 -->|código de 6 dígitos:<br/>só o e-mail de cadastro| RSC[Resend: e-mail<br/>de cadastro da Central]
  W04 -. entrada, bloqueio, edição .-> W02[02 Notificações]
  W01[01 Alerta de erro] -->|/notificar| W02
  W41[41 Formulário] -->|/notificar| W02
  W02 -->|categoria, tipo, clínica, texto| F
  W02 -. notificação sem conteúdo<br/>e e-mail dos urgentes .-> AP[iPad do Jean]
  W05[05 Coleta] -->|foto do dia, WhatsApp, GitHub| F
  GH[Action central.yml] -->|GITHUB_TOKEN só leitura| W05
  W03[03 Limpeza] -->|prazos| F
  F -->|email_clinica: para = e-mail do cadastro| RS[Resend]
  F -->|pedido| FILA[(central_pedidos_asaas)]
  FILA -->|a cada 15 min| W31[31 Asaas]
```

| Origem | Destino | O que passa |
|---|---|---|
| Página | 04 | `{acao, dados}` no corpo; a sessão no cabeçalho `x-rxsync-sessao` (nunca no endereço); `x-rxsync-origem: rxsync-site-2026`; dicas `x-rxsync-aparelho` (iPad, iPhone, Mac…) e `x-rxsync-app: sim` (aberta pela Tela de Início). |
| 04 | banco | Uma função fixa por caminho: `rx_central_preparar` (entrar com e-mail + senha e "Esqueci a senha": sorteia o código), `rx_central_envio` (depois do e-mail do código: devolve o desafio ou cancela o código, DEC-186) e `rx_central` (todo o resto: código digitado, senha nova, chaves, telas, edições, sair). Nunca SQL montado com o pedido. |
| 04 | Resend (código) | Nó **Mandar código por e-mail**: só o `codigo_email` que o banco devolveu (o código, o aparelho e o IP, na moldura da P12), para o e-mail de cadastro da Central (`central_acesso.usuario`, `rx_central_codigo_email`). Nunca pelo 02, nunca para um destino vindo da página (o `verificar.mjs` confere; DEC-186). Se o e-mail não sair, o "Registrar envio" cancela o código. |
| 04 | central de avisos (02) | O que a função devolver em `telegram` vai ao 02 pelo nó **Notificar (aviso na Central)**: aviso de toda entrada (DEC-059), bloqueio, senha criada ou trocada, chave ligada ou desligada, edições, código que não saiu, erro interno, banco fora. |
| 04 | Resend (e-mail à clínica) | Nó **Mandar e-mail à clínica**: só quando o banco devolve `email_clinica` (como entrar no painel, link da conexão antes do go-live, acessos do painel encerrados, suspensão, cancelamento; sem o token do painel desde a DEC-097). O destino é sempre o e-mail do cadastro, lido no banco (`rx_central_email`), nunca da página (o `verificar.mjs` confere). Falhou: avisa na central de avisos e a resposta diz que o e-mail não saiu. |
| 04 (banco) | `central_pedidos_asaas` | Pedidos ao Asaas (DEC-064). A Central nunca chama o Asaas; o 31 executa a cada 15 minutos e avisa o resultado na central de avisos (ver [financeiro](financeiro.md)). |
| 04 (aparelho lembrado) | banco | `retomar` e `lembranca_usada` vão direto para a `rx_central` (DEC-109): o banco confere a lembrança pelo SHA-256, gira para uma nova e cuida da folga, dos prazos e da cópia. O Porteiro apaga de `dados` qualquer chave que comece com "_" vinda da página. |
| 04 | banco (IA da Central) | O "Executar ação" manda `assistente_perguntar`, `proposta_ver`, `proposta_confirmar`, `proposta_descartar`, `metricas` e o `ligar_chave` da `tela_assistente` à `rx_central_ia` (`sql/061`, DEC-145), com a mesma sessão; o resto continua na `rx_central`. |
| 04 | 06 | Só quando o banco devolve `pedido_assistente`: nó **Chamar assistente (06)**, só com o número do pedido (`central_ia_pedidos`: a pergunta mascarada, o histórico e a sessão ficam no banco). O 06 devolve o texto (já mascarado) e as propostas; vão só para a página, nunca para o Telegram (o `verificar.mjs` confere). Se o 06 parar, a página recebe "não respondeu agora". |
| 06 | OpenAI | Só o corpo que a `rx_central_ia_pegar` montou: o prompt, as falas e os resultados das ferramentas, já sem o "nunca" (CPF, CNPJ, senhas, chaves, IP, texto das conversas; e-mail e números de 8 ou mais dígitos mascarados). |
| 06 | banco | Só a mensagem da IA (texto e chamadas de ferramenta) e o consumo. A `rx_central_ia_passo` roda `ler` e `propor` com a sessão guardada no pedido (nunca vinda da IA), corta cada resultado em 12.000 letras e, no fim, soma os tokens no registro e apaga o pedido. A proposta nunca roda aqui. |
| 06 | 04 (resposta) e 02 (Alertas) | **"Conferir caminhos da resposta" (DEC-207, `sql/094`):** antes do "Devolver à Central", cada caminho escrito na resposta é conferido com a lista dos caminhos de toque da Central e do painel da clínica (embutida no nó pelo `scripts/ia_listas.mjs`); o que não existe é trocado pelo lugar certo ou por 'procure "…" na busca da Central'. Com troca, sai um aviso por dia (`rx_central_ia_caminho_aviso`, "Notificar (caminho inventado)"), só com o número de trocas, sem a pergunta e sem a resposta. As regras do 06 (`rx_central_ia_prompt`) trazem os lugares da Central e os do painel da clínica, com o que fica em cada um, gerados da mesma lista. |
| 06 | 01 | Falha da OpenAI ou do banco: o nó **Parar com alerta (assistente)** leva só o tipo do erro (ex.: "openai 500", só letras e números), nunca a pergunta. |
| 04 | 53 | Só quando o banco devolve `pedido_sugestao` (ação `prosp_sugerir`, DEC-098): nó **Chamar sugestões (53)**, só com o número do pedido (`prosp_sugestoes_pedidos`, com as conversas já limpas). O 53 pergunta à OpenAI e devolve o diagnóstico, as sugestões e o texto novo; nada vai ao Telegram nem fica guardado. |
| 04 | 52 | Só quando o banco devolve `pedido_simulacao` (ação `prosp_simular`, DEC-096): nó **Chamar simulador (52)**, só com o número do pedido (`prosp_simulacoes`). O 52 pergunta à OpenAI com a mesma montagem da resposta de verdade e devolve só o texto, a marca e se seria barrada; nada vai ao Telegram. |
| 04 | 54 | Só quando o banco devolve `pedido_numero` (ações `prosp_numero_*`): nó **Chamar números (54)**, só com o número do pedido. O 54 é o único da prospecção com a chave geral da Evolution, faz 6 ações fixas e só em instâncias `prospec-` (DEC-071). O QR volta só na `resposta` (ver [marketing](marketing.md)). |
| 04 | página | Só `resposta` (o `telegram`, o código, o token e o `email_clinica` nunca voltam para a página; o QR do número de prospecção, só nela). Cabeçalho `Cache-Control: no-store`. |
| 41 | central de avisos (02) e banco | O aviso de Vendas é só "📋 Novo pedido de demonstração, veja na Central › Crescimento" (era o "Funil" da Central até o PR B de 27/10/2026, S8); os dados (nome, clínica, e-mail, WhatsApp, sistema, plano) ficam só em `pedidos_demonstracao` e aparecem em Análise › Crescimento. Se a gravação falhar, um segundo aviso sem dados diz que o pedido não foi guardado (DEC-061). |
| 01, 02, 41 | banco | O 02 grava o aviso com o texto (`rx_central_aviso_gravar`, DEC-179) e depois manda as notificações e, se for urgente, o e-mail; as falhas do próprio 02 vão por e-mail pelo 01 (DEC-184; cenários `01_*`, `02_*` e `41_*`). |
| 05 | Evolution | `GET /instance/connectionState/{instância}` das clínicas no ar, a cada 10 minutos (as mesmas que o 23 vigia). Só leitura; o 23 continua avisando quando cai. |
| Action `central.yml` | 05 | A cada 3 horas e depois de cada publicação ou cópia: últimas execuções das Actions, Issues abertas por prioridade (títulos só das P1) e PRs abertos. Usa o `GITHUB_TOKEN` da própria Action (só leitura) e o `DEPLOY_TOKEN` (como o aviso do 02). |

## Entrada e segurança

- **Aparência da entrada (DEC-203):** o mesmo layout no painel e na Central (`assets/ancora/entrada.css` do site): logo e
  nome no alto, campos de 48 px com o rótulo em cima, "Mostrar"/"Esconder" na senha, o erro acima do botão (fundo, ícone e
  palavra), o botão "Entrando…" e, no celular, o cartão no alto. A forma de entrar não muda.

- **Dois fatores** (Termos, Anexo II, item 7: CONTRATO; DEC-062): senha + código de 6 dígitos mandado ao e-mail de
  cadastro da Central (DEC-186; antes, o Telegram da DEC-062). Depois dela, a Central lembra o aparelho (DEC-109): a entrada seguinte, no mesmo aparelho, é pela lembrança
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
  por 15 minutos; 20 erradas no total em 1 hora bloqueiam todo mundo por 15 minutos. Um aviso na central de avisos por bloqueio.
  Código que não saiu por e-mail não conta como tentativa errada.
- **Registro** (12 meses): entrada, entrada errada (motivo: email, senha ou codigo), bloqueio, código pedido, código
  perdido, código que não saiu, senha criada ou trocada, saída, sessão encerrada, chave ligada ou desligada, cada
  edição (antes e depois), desfazer, erro interno. IP e aparelho resumido. Nunca senha, código, chave ou segredo.
- **O 04 não guarda execuções**, nem as com erro (passam senha e código). Erro inesperado no banco volta como
  "erro interno CÓDIGO" (sem o texto) e avisa na central de avisos.
- **Não entra na Central** (DEC-053): conversas, nomes e telefones de pacientes, conteúdo das execuções do n8n,
  credenciais e segredos, SQL livre, apagar clínica, ligar ou desligar workflow, modo suporte. (Plano Enterprise e
  `cancelar_em` entraram com a DEC-064 e a DEC-065, com chave própria desligada.)

## Árvore (DEC-191, 02/11/2026)

- **Menu lateral (computador e iPad deitado, a partir de 1024 px):** Operação (Hoje, Clientes, Financeiro, Avisos),
  Vendas (Prospecção, Demonstrações; antes "Marketing"), Análise (Crescimento, Métricas, Uso e limites, Agregados de
  pacientes) e Sistema (Saúde do sistema, Segurança, API, Ajustes da Central).
- **iPad em pé (trilho, 768 a 1023 px):** Hoje, Clientes, Prospecção, Demonstrações, Avisos, Financeiro e Mais.
- **Celular (barra de baixo, até 767 px):** Hoje, Clientes, Prospecção, Avisos e Mais.
- **Mais:** no celular, primeiro "Operação e vendas" (Financeiro e Demonstrações); depois Análise, Sistema e Conta
  (Aparência e Sair). As listas ficam em `central/fonte/03_casca.js` (`SECOES`, `TRILHO` e `BARRA`).
- **Prospecção:** as abas Início, Públicos, Leads, Conversas, Números e "Mais" (Relatórios, Buscas, Regras, Custos).
- **Caminho no topo (iPad e computador):** começa pelo grupo do menu (Operação, Vendas, Análise, Sistema). Até o pente
  fino da camada 3 (I-08), Prospecção e Demonstrações diziam "Marketing", Segurança, API e Ajustes diziam "Administração"
  e Avisos dizia "Análise"; o `rxsync/scripts/central_caminho.mjs` confere.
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
| `config` | sim | — | `chaves` (todas, com `valor`, `descricao`, `fase`, `so_por_sql`), `sessao`, `niveis` (a tabela de níveis de confirmação, DEC-066) e `prosp_motor` (sinal de vida do 52 e do 53 e o disparo segurado, `sql/035`, DEC-087) |
| `ligar_chave` | sim | `chave`, `valor` (SIM ou NAO); num toque, sem CONFIRMAR (DEC-066), menos ligar as chaves com nível (`confirmacao` e, no nível 3, `confirmacao_nome`; ver os níveis abaixo) | `chave`, `antes`, `depois` (chave "só por SQL" é recusada) |
| `sair`, `sair_todos` | sim | `sair`: `esquecer`, `lembranca` (esquece este aparelho) | `sair: true` (`sair_todos` esquece também todos os aparelhos lembrados) |
| `aparelho_esquecer` | sim | `id` | — (aviso na central de avisos) |
| `senha_reconfirmar` | sim | `senha` | — (a senha passa a contar como digitada agora, para o nível 3) |
| `encerrar_sessao` | sim | `id` | — |
| `inicio` | sim | — | `dados`: `pendencias`, `numeros`, `funil_30d`, `ultimos_avisos` |
| `clientes` | sim | — | `dados.clientes` |
| `cliente` | sim | `cliente_id` | `cliente` (ficha; sem token, CPF, CNPJ, chave ou segredo; `pacientes` só com a chave de agregados ligada; desde o `sql/061`, `pausa_painel` (quando e o papel de quem pausou pelo painel, sem o e-mail) e `conversas_envios` (os 5 últimos pedidos: data, situação, mensagens e erro), N-23, DEC-147) |
| `dinheiro` | sim | — | `dados` (mesmas regras do resumo do 31; atraso detalhado só na central de avisos, porque vem do Asaas) |
| `uso` | sim | — | `dados.clinicas`, `dados.total_30d` |
| `sistema` | sim | — | `dados` (falhas, SQL aplicados, último aviso, WhatsApp, integrações, avisos de eventos; `github` só com `tela_sistema_github`) |
| `avisos` | sim | `categoria`?, `cliente_id`? | `dados.avisos` (200 últimos), `dados.por_categoria_7d` |
| `funil` | sim | — | `dados` (30 dias por dia, totais, 50 últimos pedidos de demonstração e, desde o `sql/059`, os 50 últimos mini testes de 90 dias, com a clínica, o WhatsApp e a conversa, que saíram do Telegram, DEC-134) |
| `sessoes` | sim | — | `dados.sessoes`, `dados.senha_trocada_em`, `dados.aparelhos` (lembrados, sem a lembrança) e `dados.aparelho_esta` |
| `funil_completo` | sim | — | `dados` (90 dias, origem e especialidade do mini teste, origem dos cadastros, com as da prospecção numa linha só, "Prospecção" (`rx_central_origem_grupo`, DEC-086), conversão, tempo até o go-live, parados, onboarding vencido) |
| `registro` | sim | — | `dados.registro` (300 últimos) |
| `chaves_api` | sim | — | `dados.chaves` (com uso de 7 dias), `dados.chaves_desconhecidas_7d` |
| `agregados` | sim | — | `dados.clinicas` (contagens e médias por clínica) |
| `editar_limites` | sim | `cliente_id`, `campos` (`franquia_mensagens`, `limitar_franquia`, `dono_limite_dia`, `relac_limite_dia`, `limite_info_extra`, `envio_limite_dia`); nível 1, ou 2 com "limitar" = SIM | `antes`, `depois`, `registro_id`, `pode_desfazer` |
| `reenviar_onboarding` | sim | `cliente_id`, `confirmacao` | `antes`, `depois` (o 21 manda o link novo em até 10 minutos) |
| `chave_api_criar` | sim | `cliente_id`, `nome`, `confirmacao` | `chave` (mostrada uma vez só), `prefixo` |
| `chave_api_revogar` | sim | `id`, `confirmacao` | `revogadas` |
| `aviso_destino_definir` | sim | `cliente_id`, `url`, `confirmacao` | `segredo` (uma vez só), `antes`, `depois` |
| `aviso_destino_desligar` | sim | `cliente_id`, `confirmacao` | — |
| `metricas` | sim | — (chave `tela_metricas`) | `dados`: `mrr` (mensal, anual parcelado e anual à vista ÷ 12), `pagantes_no_ar`, `ticket_medio`, `cancelamentos_mes`, `conversao_teste_90d`, `dias_ate_go_live_90d`, `custo_ia_mes` ("Custo de IA (Central e prospecção)", com o aviso de que o atendimento das clínicas não entra e o total de mensagens do atendimento no mês), `uso_ia_central_mes` (DEC-146) |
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
| `cliente` (ficha) | `tela_cliente_completa`, `tela_cliente_asaas` | Ficha básica de antes; com a chave, a completa (assistente, configurações, recursos, liberações, linha do tempo, combinados, pedidos) e as cobranças da foto. |
| `cliente_sensivel` | `tela_cliente_sensivel` | CPF, CNPJ, faturamento, IP e a cópia fixa do aceite (DEC-065). |
| `cliente_editar_empresa`, `_assistente`, `_configuracoes`, `_recursos` | `editar_empresa`, `editar_assistente`, `editar_configuracoes`, `editar_recursos` | Os mesmos campos e regras do painel (24), pela `rx_tabela_atualizar`. Antes da 1ª edição da empresa, garante a cópia fixa do aceite. O registro do aceite nunca é editável. |
| `editar_limites` (amplia) | `editar_limites` | Agora também `relac_limite_dia`, `limite_info_extra` e `envio_limite_dia`. Franquia abaixo de 5.000: recusada; limitar só depois de 2 meses acima e 15 dias do aviso. |
| `franquia_aviso_registrar` | `editar_limites` | Registra a data do aviso de limitação (cláusula 11.4). |
| `chave_api_limites` | `editar_chaves_api` | Limites por minuto e por dia de uma chave da API. |
| `recurso_liberar`, `recurso_revogar` | `liberar_recursos` | Libera um recurso do Gestão (com motivo e data de fim opcional) ou revoga. Recursos do Enterprise: recusado. |
| `plano_trocar` | `editar_plano` | Essencial ou Gestão pelo valor oficial; Enterprise com o valor da proposta e o combinado. A assinatura muda pela fila. |
| `preco_especial` | `editar_preco` | Valor, motivo e combinado obrigatórios (`combinados_comerciais`). |
| `cobranca_proxima_data`, `cobranca_vencimento`, `implantacao_isentar`, `pagamento_receber_dinheiro` | `editar_cobranca` | Pela fila do Asaas; só cobrança que está na foto. |
| `asaas_foto_atualizar` | `tela_cliente_asaas` | Pede uma foto nova (pela fila). |
| `teste_estender` | `editar_teste` | Até 30 dias a mais no total; reabre "Teste encerrado"; o vencimento da 1ª cobrança vai junto. |
| `situacao_suspender`, `situacao_reativar` | `editar_situacao` | Suspender com motivo (`equipe` ou `inadimplencia`) e reativar. |
| `situacao_pausar`, `situacao_retomar` | `editar_situacao` | Pausa a pedido da clínica (8.4): `ativo = NAO`, sem mudar status nem cobrança. |
| `cancelamento_agendar`, `cancelamento_desfazer` | `editar_situacao` | Preenche ou limpa `cancelar_em` (o 31 cancela no dia), com e-mail à clínica. |
| `link_painel_reenviar`, `link_painel_novo`, `link_conectar_reenviar` | `editar_links` | E-mail para o e-mail do cadastro; o token novo nunca volta para a página. Desde o `sql/040` (DEC-094), `link_conectar_reenviar` sorteia um token de conexão novo (o link anterior para) e o e-mail diz até quando o link vale (7 dias). Desde o `sql/042` (DEC-097): nenhum e-mail leva o token do painel; `link_painel_reenviar` manda "Como entrar no Painel" (e-mail e senha; "Criar senha" no primeiro acesso); `link_painel_novo` **encerra os acessos** (token novo: o link antigo para; as sessões e os aparelhos lembrados do painel saem; a senha continua); `link_conectar_reenviar` é recusado depois do go-live (a clínica reconecta pelo próprio painel). |
| `cliente_painel_historico` (`sql/060`, DEC-136) | `tela_cliente_completa` (leitura) | Ficha da clínica › Acessos recentes (antes "Histórico do painel"): os 100 eventos mais recentes do `painel_registro` (`rx_painel_acessos`), com quem fez (e-mail), o aparelho e o IP. Tela: ficha › Histórico › "Histórico do painel" (`rxsync` #76). Fica fora da IA da Central (DEC-145). |
| `conversas_enviar` (`sql/059`, DEC-131; `sql/093`, DEC-206) | — (nível 2) | Botão "Enviar os dados ao e-mail do cadastro". Põe na fila (`conversas_envios`) o envio do histórico das conversas da clínica e, desde o `sql/093`, também da agenda e dos pacientes em planilha (`rx_dados_clinica_csv`, as colunas do "Baixar meus dados"; vale com a clínica congelada); o 31 monta o CSV (uma linha por mensagem, sem notas internas) a partir das caixas do Chatwoot e manda pelo Resend direto ao e-mail do cadastro. O arquivo nunca passa pela Central, pelo banco nem pelo Telegram (o aviso diz só a clínica e quantas mensagens). Um pedido aberto por clínica; recusado sem e-mail válido, sem caixa ou com os dados apagados. Tela: ficha › Ações › "Enviar as conversas ao e-mail do cadastro" (`rxsync` #76). |
| `cobranca_teste_definir` | — (nível 3: o nome da clínica digitado, `confirmacao_nome`; limpar é nível 2) | Escolhe (ou limpa) a clínica de teste da cobrança, com aviso na central de avisos. Só aceita clínica **nova** de teste: recusa a interna, a que já teve pagamento confirmado (`asaas_ultimo_pagamento`) e a que está Ativo, Pago ou Suspenso com modalidade contratado (cenários `04_cobranca_teste_*`). |
| `cliente_excluir` (`sql/086`, DEC-190; `sql/093`, DEC-205) | `editar_situacao` (nível 3: o nome da clínica) | Pela `rx_central_clinicas`. Clínica de teste: apaga na hora o que é do banco e marca "Excluir agora"; o 04 chama o 31 na hora ("agora", sem esperar) para a Evolution e o Chatwoot e tirar a linha (a rodada das 8h10 é a segunda chance). Clínica de verdade **a pedido dela** (`a_pedido` = true, com o motivo e o `combinado`, como ela pediu): apaga na hora do mesmo jeito (`rx_clinica_apagar_ja`), só cancela a assinatura no Asaas (o cliente e as cobranças pagas ficam) e guarda o mínimo: o cadastro e o aceite 5 anos (DEC-168, com o `expurgo_em` 15 dias à frente), o pedido em `combinados_comerciais` (`exclusao_a_pedido`) e o registro. Clínica de verdade **sem o pedido**: encerra hoje (`cancelar_em` = hoje, `ativo` = NAO, e-mail) e o 31 desconecta o WhatsApp na hora; os dados saem em 15 dias. Nos três casos, ela sai da lista "Todas" na hora. |
| `cliente_excluir_lote` (`sql/086`) | `editar_situacao` (nível 3: "EXCLUIR" e o número, `quantas`) | `ids` (até 50), só clínicas de teste; uma de verdade no meio: nada é apagado. |
| `cliente_marcar_teste` (`sql/086`) | `editar_situacao` (nível 3: o nome da clínica) | `interna = SIM`, só para quem nunca pagou (`rx_clinica_nunca_pagou`). |
| `cliente_editar_cadastro` (`sql/093`, DEC-206) | `editar_empresa` (nível 2; nível 3, o nome da clínica, quando o e-mail de entrada muda) | A folha "Editar o cadastro" (Ações, ou o botão da aba Cadastro): `campos` do contato e da empresa (pela mesma regra do `cliente_editar_empresa`, com a cópia fixa do aceite antes da 1ª edição), `login_email` (o e-mail de entrada do dono: sessões e aparelhos lembrados saem, aviso ao antigo, `para`, e ao novo, `cc`) e `modalidade` (só na clínica de teste). O e-mail novo é conferido antes de gravar qualquer coisa. Substitui o `cliente_editar_login` e o `cliente_editar_modalidade` do `sql/086`, que saíram. |
| `cliente_congelar` (`sql/093`, DEC-206) | `editar_situacao` (nível 3: o nome da clínica) | Só contratada e no ar (Ativo), sem cancelamento agendado e sem cobrança vencida na foto; `motivo` e `combinado` obrigatórios. Situação "Congelado", `ativo` = NAO, 90 dias (`congelado_ate`); a assinatura sai do Asaas pela fila (`cancelar_assinatura`); as sessões do painel acabam e ele fecha (`rx_painel_aberto`); o 04 chama o 31 na hora para desconectar o WhatsApp; e-mail à clínica; `combinados_comerciais` (`congelamento`). Os dados ficam. |
| `cliente_congelar_renovar` (`sql/093`) | `editar_situacao` (nível 2) | Mais 90 dias a partir do fim atual (ou de hoje, se já passou); `combinados_comerciais` (`congelamento_renovado`). |
| `cliente_descongelar` (`sql/093`) | `editar_situacao` (nível 3: o nome da clínica) | "Reativar" da congelada: `vencimento` (depois de hoje, até 90 dias; a Central sugere o vencimento antigo mais os dias congelados). Volta à situação de antes, soma os dias em `congelado_dias_total` (o fim do ano contratado anda junto) e põe na fila do Asaas a assinatura nova (`assinatura_recriar`, POST `/subscriptions`; o código `sub_…` da resposta vai para o cadastro). E-mail à clínica com o caminho para conectar o WhatsApp no painel. |

## Níveis de confirmação (DEC-066, `sql/030`)

O servidor confere o nível antes de qualquer edição (`rx_central_nivel` e `rx_central_conferir_nivel`); a tabela é uma só
(`rx_central_niveis`, devolvida pela ação `config`). O `verificar.mjs` acusa uma ação do 04 que mude algo sem nível, e,
desde o `sql/035` (DEC-085), o banco **recusa** a ação sem nível que não está na lista fixa de leituras
(`rx_central_leituras`: as telas, a ficha sensível e as leituras da prospecção; desde o `sql/036`, também `prosp_publicos` e
`prosp_publico`, e o `verificar.mjs` lê a lista dessa função). Antes, ela seguia como nível 1.

| Nível | O que a página pede | O servidor confere | Ações |
|---|---|---|---|
| 1 | só o botão Salvar | nada além da sessão | `cliente_editar_assistente`, `cliente_editar_configuracoes`, `cliente_editar_recursos`, `editar_limites`, `franquia_aviso_registrar`, `chave_api_limites`, `asaas_foto_atualizar` |
| 2 | antes/depois e o botão Confirmar | `confirmacao = 'CONFIRMAR'` | `cliente_editar_cadastro` (3 quando o e-mail de entrada muda), `cliente_congelar_renovar` (`sql/093`), `situacao_pausar`, `situacao_retomar`, `situacao_reativar`, `cancelamento_desfazer`, `link_painel_reenviar`, `link_conectar_reenviar`, `reenviar_onboarding`, `recurso_liberar`, `recurso_revogar`, `cliente_editar_empresa`, `chave_api_criar`, `aviso_destino_definir`, `aviso_destino_desligar`, `desfazer`, `conversas_enviar` (`sql/059`); `editar_limites` com "limitar" = SIM; `cobranca_teste_definir` para limpar |
| 3 | também o nome da clínica; e a senha, se a última passou de 12 horas (DEC-095) | `confirmacao_nome` igual ao nome (sem maiúsculas e acentos, `rx_texto_busca`) e `rx_central_senha_recente` | `cliente_congelar`, `cliente_descongelar` (`sql/093`), `plano_trocar`, `situacao_suspender`, `cancelamento_agendar`, `preco_especial`, `cobranca_proxima_data`, `cobranca_vencimento`, `implantacao_isentar`, `pagamento_receber_dinheiro`, `teste_estender`, `link_painel_novo`, `chave_api_revogar` (nome da clínica dona da chave), `cobranca_teste_definir` |
| — | toggle num toque, com "Desfazer" | sessão; chave "só por SQL" recusada | `ligar_chave` (menos ligar `prosp_busca` e `prosp_ia`, nível 2, e `prosp_disparo`, nível 3, DEC-078; ligar `demo_links`, nível 2 e só com `demo_politica_v17`, DEC-125; ligar `tela_assistente`, nível 2, DEC-145; e ligar `termos_v7`, nível 3, "Termos v7" e a senha das últimas 12 horas, DEC-150) |

**Prospecção (sql/031, DEC-078):** níveis de cada ação `prosp_*` na tabela de [marketing](marketing.md#central-página-e-ações).
Desligar e pausar são sempre um toque; ativar campanha, ligar o disparo, apagar número, encerrar e trocar o número de um
conjunto são nível 3, com o nome da campanha, do conjunto, da instância ou "Disparo de prospecção" (`rx_prosp_nome_nivel3`).
Desde o `sql/036` (DEC-088), pôr um público num conjunto ativo também é nível 3 (o nome do conjunto); salvar um público
que um conjunto ativo usa, ou pôr um contato de volta nele, sobe para o nível 2; tirar um contato é um toque.

**Demonstrações (`sql/056`, DEC-125):** `dem_criar`, `dem_desativar`, `dem_reativar` e `dem_ver` = 1; `dem_editar` = 2;
`dem_apagar` = 3, com o nome da clínica do link (não é cliente: a `rx_central_conferir_nivel` o lê em `demonstracoes`).
`dem_lista`, `dem_link` e `dem_visita` são leituras. Ações e telas em [marketing](marketing.md#demonstrações-por-link-dec-125).

Sem conferência no servidor: telas (leitura), entrada (inclusive pelo aparelho lembrado), `sair`, `sair_todos` (nível 2 só na página),
`encerrar_sessao`, `aparelho_*` e `senha_reconfirmar`.

## Chaves de ligar e desligar (`central_config`)

Todas mudam num toque pela Central (DEC-066), menos as "só por SQL". "Padrão" é o valor depois do `sql/030` (DEC-067):
ele só liga o que estava desligado, uma vez só, e nunca desliga nada.

| Chave | Padrão | Fase | Liga pela Central? |
|---|---|---|---|
| `tela_inicio`, `tela_clientes`, `tela_dinheiro`, `tela_uso`, `tela_sistema`, `tela_avisos`, `tela_funil`, `tela_sessoes` | SIM | 1 | sim (um toque) |
| `tela_funil_completo`, `tela_sistema_github`, `tela_registro`, `tela_chaves_api`, `tela_cliente_completa`, `tela_cliente_asaas` | SIM (`sql/030`) | 2 e 4 | sim (um toque) |
| `editar_assistente`, `editar_configuracoes`, `editar_recursos`, `editar_limites`, `editar_onboarding`, `editar_links`, `liberar_recursos` | SIM (`sql/030`) | 3 e 4 | sim (um toque) |
| `tela_cliente_sensivel` | NAO | 4 | sim (um toque) |
| `editar_plano`, `editar_preco`, `editar_cobranca`, `editar_teste`, `editar_situacao`, `editar_empresa` | NAO, até o teste no sandbox | 4 | sim (um toque) |
| `editar_chaves_api`, `editar_avisos_eventos` | NAO | 3 | sim (um toque) |
| `tela_agregados_pacientes` | NAO | 2 | **não**: só por SQL num PR, depois da análise jurídica (DEC-057); a Central recusa (cenário `04_ligar_chave_agregados`) |
| `cobranca_teste_cliente` | vazio | 4 | não pela "ligar_chave": só por `cobranca_teste_definir` |
| `asaas_ambiente` | sandbox | — | não: só por SQL. Desde o `sql/062` (#66, preparo), é dela que vem o endereço do Asaas da RXSync (`rx_asaas_api`, nos workflows 24, 25, 30 e 31); a troca para `producao` vai junto com a chave de produção (J-03) |
| `tela_prospeccao`, `editar_prospeccao`, `editar_numeros_prospeccao` | NAO | 5 | sim (um toque) |
| `prosp_busca`, `prosp_ia` | NAO | 5 | ligar = nível 2; desligar = um toque |
| `prosp_disparo` | NAO | 5 | ligar = nível 3 ("Disparo de prospecção") e só com `prosp_politica_v10` e `prosp_balanceamento` = SIM (DEC-072); desligar = um toque. Ligado, só sai mensagem com o 52 e o 53 rodando (sinal de vida, DEC-083) |
| `prosp_politica_v10`, `prosp_balanceamento` | **SIM** desde o `sql/034` (15/10/2026: Política v10 publicada e teste de balanceamento assinado, DEC-083) | 5 | **não**: só por SQL num PR |
| `tela_demonstracoes`, `editar_demonstracoes` | NAO (`sql/056`) | 5 | sim (um toque) |
| `termos_v7` | NAO (`sql/063`) | 2 | nível 3 ("Termos v7" e a senha das últimas 12 horas). Ligue no dia em que mandar o e-mail de 30 dias às clínicas: na primeira vez, a data da troca é gravada; daí em diante, contrato novo só grava a v7, e quem já é cliente tem 30 dias (depois, o aceite tácito da v7). Desligar ou religar depois não muda a data nem volta a v6 (DEC-150). **Ligada pelo Adminer em 24/10/2026** (a Central ainda não mostrava a janela; consertado no `rxsync` #80); o e-mail de 30 dias saiu no mesmo dia |
| `painel_link_antigo` | SIM (`sql/060`) | 2 | um toque (ligar e desligar). Desligada (DEC-137; J-23 na #167), o link antigo do painel (`autoedicao.html?t=`) não abre mais: a `rx_painel_token` recusa o token do link e só a sessão (e-mail e senha) vale; o assistente do dono pelo WhatsApp e a API continuam, com o código de uso único (DEC-148). **Não vai ser desligada** (DEC-159): quando as clínicas que ainda usam o link tiverem criado a senha (J-23), um PR exclui o `?t=` de vez, e esta chave sai junto |
| `demo_links` | NAO (`sql/056`) | 5 | ligar = nível 2 e só com `demo_politica_v17` = SIM (DEC-125); desligar = um toque. Desligada, todo link de demonstração mostra "não está mais ativo" |
| `demo_politica_v17` | NAO (`sql/056`); **SIM** desde o `sql/057` (Política v17 publicada e teste de balanceamento aprovado, DEC-125) | 5 | **não**: só por SQL num PR |
| `assistente_politica` | **SIM** (`sql/061`: a Política v18 declara a IA da Central, DEC-144) | 6 | **não**: só por SQL num PR |
| `tela_assistente` | NAO (`sql/061`) | 6 | ligar = nível 2 e só com `assistente_politica` = SIM (DEC-145, J-38); desligar = um toque. Desligada, a IA da Central recusa tudo |
| `tela_metricas` | NAO (`sql/061`) | 6 | sim (um toque) (DEC-146) |
| `chatwoot_contatos_antigos` | NAO (`sql/062`) | 2 | um toque (aparece em "Só por PR (SQL)", com o botão). Com NAO, o 03 só conta os contatos sem conversa que sobraram das clínicas que já saíram e manda o número à central de avisos; ligada, o 03 avisa e só começa a apagar na limpeza do dia seguinte, sempre com as proteções (N-33, DEC-149) |
| `prosp_politica_sugestoes` | NAO (`sql/043`) | 4 | **não**: só por SQL num PR, depois da revisão do balanceamento de 18/10/2026 assinada (DEC-098). Com NAO, "Sugerir melhorias" é recusado |

## Tipos de aviso (`central_avisos.tipo`)

O 02 reconhece o tipo pelo começo do aviso (lista fixa no nó **Resumir aviso (central)**) e tira a clínica (`CLI-...` ou
`RX-TESTE-INTERNA`). Aviso fora da lista vira `outro` (ou `painel_movimento`, na categoria painel).

| Categoria | Tipos |
|---|---|
| vendas | `cadastro_teste`, `contratacao_nova`, `mini_teste_comecou`, `mini_teste_terminou`, `pedido_demonstracao`, `pedido_demonstracao_nao_gravado`; demonstração por link (`sql/056`, mandados pelo 43, DEC-125, com a clínica e o DEM-N): `demo_aberta`, `demo_conversar`, `demo_escopo` (com nome em Análise › Avisos e em Hoje desde o `rxsync` #68); prospecção (`sql/032`, mandados pelo 54): `prosp_numero_caiu`, `prosp_numero_conectado`, `prosp_token_aceito`, `prosp_token_recusado`, `prosp_busca`, `prosp_conjunto_pausado`, `prosp_regra`, `prosp_saiu`, `prosp_interesse`, `prosp_quer_contratar`, `prosp_recusou`, `prosp_respondeu`, `prosp_cliente`, `prosp_cadastro`, `prosp_com_voce`, `prosp_resumo_do_dia` (com nome em Análise › Avisos e em Hoje, PR 3) |
| clientes | `onboarding_enviado`, `onboarding_concluido`, `no_ar`, `teste_ambiente_criado`, `teste_fim_proximo`, `teste_encerrado`, `teste_virou_contrato`, `pago_na_implantacao`, `teste_parado`; desde o PR B da #191 (N-55): `link_conexao_nao_saiu`, `encerramento_adiado`, `contrato_sem_pagamento`, `contrato_parado`, `conversas_enviadas`, `conversas_falhou`, `contatos_chatwoot_ficaram`, `contatos_antigos` |
| alertas | `aviso_equipe_nao_chegou`, `franquia_100`, `franquia_80`, `integracao_agenda`, `assistente_dono_falhou`, `whatsapp_caiu`, `whatsapp_voltou`, `aviso_evento_nao_entregue`, `mini_teste_teto`, `copia_n8n_parada`, `deploy_recusado`, `github_recusado`, `aviso_perdido`; desde o PR B da #191 (N-55): `deploy_sem_prova`, `limpeza_falhou`, `coleta_recusada`, `lembrete_nao_saiu`, `reenvio_sem_ip` |
| financeiro | `cobranca_criada`, `cobranca_faltam_dados`, `cobranca_incompleta`, `pagamento_confirmado`, `mensalidade_recebida`, `taxa_recebida`, `atraso_na_implantacao`, `pagamento_atrasado`, `pagamento_nao_identificado`, `nota_fiscal_erro`, `reativado_apos_atraso`, `valor_divergente`, `aviso_suspensao`, `suspenso`, `reativado`, `atraso_30_dias`, `contrato_encerrado`, `valor_atualizado`, `resumo_do_dia`, `troca_de_plano`, `teste_encerrado_pelo_cliente`, `pedido_cancelamento`, `cancelamento_agendado`, `cancelamento_desfeito`, `teste_quer_pagar`, `pedido_assinatura` ; desde o PR B da #191 (N-55): `valor_nao_atualizado`, `recancelado`, `recancelamento_falhou`, `pedido_asaas_falhou`, `pago_em_dobro` |
| suporte | `ajuda_agenda`, `email_recebido` |
| painel | `painel_movimento` |
| sistema | `exclusao_amanha`, `exclusao_falhou`, `dados_apagados` |

## Prazos (DEC-053)

| Dado | Prazo | Quem apaga |
|---|---|---|
| `central_registro` | 12 meses | 03 (`rx_central_limpar`) |
| `central_ia_pedidos` (a conversa de uma pergunta à IA da Central, `sql/061`) | apagado no fim da pergunta; o que sobrar, 10 minutos | 06 (`rx_central_ia_passo`) e a própria `rx_central_ia` |
| `central_ia_propostas` (o antes e o depois já limpos) | abertas vencem em 30 minutos; a linha fica 12 meses, como o registro | `rx_central_ia` (DEC-145) |
| `conversas_envios` (`sql/059`) | 12 meses (só a situação e a contagem) | 03 (`rx_limpeza_prazos`) |
| `central_avisos`, `central_falhas` | 90 dias | 03 |
| `pedidos_demonstracao` | 180 dias (Política v9, seção 8) | 03 |
| `indicadores_dia` | 25 meses | 03 |
| `central_sessoes` | 30 dias depois do fim (entrada e saída ficam no registro) | 03 |
| `central_desafios` (desafio + código) | 1 dia depois de vencer | 03 |
| `central_lembrancas` (aparelhos lembrados, só o SHA-256) | 30 dias depois de vencer ou ser esquecido (o registro fica 12 meses) | 03 |
| `central_aparelhos` (Face ID, sem uso desde o `sql/048`) | 30 dias depois de desativado | 03 |
| `central_pedidos_asaas` | 12 meses | 03 |
| `asaas_fotos`, `recursos_liberados` | junto com a clínica (status "Dados apagados") | 03 |
| `demonstracao_visitas`, `demonstracao_eventos`, `demonstracao_escopo`, `demonstracao_envios` (uso dos links de demonstração) | 180 dias depois do último acesso ao link (DEC-125) | 03 (`rx_demonstracao_limpar`, chamada pela `rx_central_limpar`) |
| `demonstracoes` (o link: clínica, médico, anotação) | quando o último acesso **e** o vencimento passaram de 180 dias (ou a Central apaga, nível 3) | 03 |
| `aceites_registro`, `combinados_comerciais` | enquanto durar o prazo legal do contrato (nunca pela Central) | — |

## Central de avisos e notificações (sql/082, #225; o app autenticador saiu no sql/083, DEC-186)

Desde o PR 6 do plano [`docs/planos/2026-10-31-testes-do-jean.md`](../planos/2026-10-31-testes-do-jean.md) (a tela no
`rxsync` PR 7):

```mermaid
flowchart LR
  W[workflows 00 a 54] -->|/notificar| W02[02 Avisos]
  W01[01 falhas] -->|/notificar, assunto falhas| W02
  W04[04 entradas e alerta de teste] -->|/notificar, assunto entradas| W02
  W10[10 Precisa de você] -->|/notificar, painel_chamado| W02
  W02 -->|texto, 90 dias| AV[(central_avisos)]
  W02 -->|sinal vazio, VAPID| AP[Apple, Google...]
  AP --> SW[service worker da Central ou do painel] -->|push_resumo: só números| W04
  W02 -->|alertas e falhas| EM[e-mail do Jean, Resend]
```

| Origem | Destino | O que passa |
|---|---|---|
| 02 | `central_avisos` | Categoria, tipo, clínica e o **texto** (o mesmo que ia ao Telegram até o PR 8; números longos só com os 4 últimos dígitos), 90 dias (DEC-179). `entradas`, `falhas` e `painel_chamado` nunca vão ao Telegram ("Vai ao Telegram?") |
| 02 | aparelhos | "Ler destinos (notificações)" (`rx_push_destinos`) → "Mandar notificações" (VAPID ES256 em JavaScript puro, sinal vazio) → "Anotar notificações" (`rx_push_anotar`; 404/410 apaga). O 02 calcula a chave pública (87 letras) e a grava (`rx_push_publica_gravar`; a regra do tamanho foi corrigida no `sql/083`) no primeiro aviso que passar por ele, ou na rotina de hora em hora (DEC-181) |
| 02 | Resend | "É urgente?" (`alertas` e `falhas`) → "Mandar e-mail do alerta": só o assunto, a clínica e o link para Avisos, sem o texto |
| 04 | `rx_central_extra` | `avisos_ver`, `avisos_lidos`, `aviso_apagar`, `avisos_apagar_lidos` (nível 2), `aviso_teste`, `totp_estado`, `totp_iniciar` e `totp_codigos_novos` (pedem a senha), `totp_ativar`, `push_chave`, `push_inscrever`, `push_sair` e `push_resumo` (sem sessão, só com a chave da inscrição) |
| 04 | 02 | "Notificar (aviso na Central)": o aviso de entrada, segurança e chaves vai à Central, assunto `entradas` |
| 04 (banco) | entrada | Desde o `sql/083` (DEC-186), sem app autenticador: "entrar" e "Esqueci a senha" sorteiam o código e o 04 o manda ao e-mail de cadastro da Central (`rx_central_codigo_email`). As funções do app (`sql/082`) ficam sem uso; `rx_central_totp_ativo()` é sempre falso. |


**Depois da auditoria de fluxo e design (01/11/2026, [relatório](../auditorias/2026-11-01-fluxo-e-design.md), DEC-187):**
- **Avisos:** agrupados por dia (Hoje, Ontem, o dia da semana), os 50 mais novos e "Mostrar mais 50"; no fim, só "Apagar
  os lidos" (FD-23 e FD-24). Todo tipo que o 02 grava tem um nome na tela (os 20 que apareciam com o nome técnico
  entraram na lista `TIPOS` de `central/fonte/04_hoje.js`; o `central_avisos_app.mjs` confere, FD-25). O assunto do
  `painel_chamado` se chama "Precisa de você" (FD-04).
- **Mais › Segurança (bloco Notificações neste aparelho):** o "Mandar alerta de teste" mora aqui, ao lado de "Ativar
  notificações" (e também no navegador, para testar o e-mail), e não mais no fim de Avisos (FD-23).
- **Hoje:** o cartão "Instale a Central" (sem "no iPad") fica no fim, depois do que precisa de atenção, e o "Agora não"
  vale 30 dias neste aparelho (FD-26 e FD-02).
- **Ficha › Cobrança:** a janela de "Cancelar a cobrança da implantação" tem o mesmo nome do botão (era "Isentar a
  implantação", FD-27); o texto do "Enviar conversas" não cita mais o Telegram (FD-29).
- **Entrada:** quando a Central ainda não tem senha, a tela "Criar senha" não repete a frase do banco "Toque em Criar
  senha".
- **Workflow 02:** passa a se chamar "02 - Sistema - Avisos" (o id e os endereços não mudam); o Leia-me do 04 descreve a
  entrada pelo e-mail (DEC-186) e o campo `telegram` que ainda vem do banco.

## Pontos de atenção

Só anotações.

**Fechamento da #203, lote 1 (27/10/2026, #215 e `rxsync` #92):** a ficha da clínica mostra no alto o "Pediu ajuda para
configurar a agenda em …" (o botão do fim de Agenda › Ajustes da agenda, no painel), dos últimos 30 dias (`pedido_ajuda_agenda`,
`sql/071`, S9). Vem do aviso `ajuda_agenda` que o 02 já guarda em `central_avisos`; nenhum dado novo.

Análise › Crescimento (90 dias) ganha "Testes grátis por origem do clique" (`testes_por_origem_90d`, `sql/073`, S15): os
cadastros dos últimos 90 dias pelo botão do site que levou ao contratar (`cadastro.origem_clique`), com quantos em teste e
quantos em contratação. Sem ferramenta nova: o Google Analytics continua contando só quem aceita os cookies.

**Celular Android (27/10/2026):** em Análise › Crescimento (90 dias), as 90 barras do gráfico rolavam a tela para o lado
em 360 px; agora cabem (espaço de 1 px, e barras de 1 px com a letra maior do Android). Com a letra maior, a etiqueta
longa da Prospecção ("disparo travado…") quebra linha. A Central também fica sempre clara, como o site (`color-scheme:
only light` no `tokens.css`).

1. **Mesmo endereço do site público.** A Central fica em `rxsync.com.br`, com o Google Analytics (index, contratar,
   onboarding) no mesmo endereço; as bibliotecas de fora do `conectar.html` já saíram (#93). A sessão fica só na memória da página e no
   `sessionStorage` da aba; aberta pela Tela de Início do iPad, ela fica separada do Safari.
   **Lembrança no mesmo endereço do Analytics (risco aceito, DEC-109):** a lembrança do aparelho fica no `localStorage`
   de `rxsync.com.br`, o mesmo endereço das páginas com o Google Analytics (index, contratar, onboarding). Um script
   dessas páginas (o do Google, ou um que entrasse no lugar dele) conseguiria ler a lembrança e entrar na Central como
   aquele aparelho, sem a senha e sem o código. Seguram: a lembrança muda a cada uso (a cópia usada depois é descoberta e
   avisa na central de avisos), o aviso de IP ou aparelho novo, os 30 dias sem uso e os 90 no máximo, e o nível 3, que pede a
   senha de novo depois de 12 horas. A Central aberta pela Tela de Início do iPad tem o próprio armazenamento (o Safari
   e o Analytics não o veem). Tirar o risco de vez = a Central num endereço só dela (outro subdomínio).
2. **Sem cabeçalhos de segurança.** O GitHub Pages não deixa mandar cabeçalhos: a regra de segurança da página vai em
   `<meta>`, onde `frame-ancestors` não vale. A página se recusa a abrir dentro de outra, e cada edição pede a
   confirmação do seu nível (DEC-066).
3. **O nome do n8n é de terceiro** (sslip.io, DEC-052): quem desviar esse DNS pode capturar uma entrada na hora em que
   ela acontece. O aviso de toda entrada na central de avisos (DEC-059, DEC-184) mostra isso na hora.
4. **Quem tem a `N8N_API_KEY`** já tem acesso a tudo (#94, seção 2): pode mudar o 04 (por exemplo, o chat do nó do código) ou
   publicar um workflow que rode `rx_central_reiniciar`. O `DEPLOY_TOKEN` sozinho não aplica mais SQL: precisa da prova
   do GitHub de que o pedido veio da Action da `main` (DEC-106). Mesmo assim, a senha nova só se cria com o código que vai
   para o e-mail de cadastro da Central (DEC-186). A Action `central.yml` usa o `DEPLOY_TOKEN` só para mandar os dados do GitHub ao 05. O mesmo
   `DEPLOY_TOKEN` nas três portas fica assim, sem separar nem trocar agora (decisão do Jean de 26/10/2026, DEC-161).
5. **Mesma credencial do Postgres de todos os workflows.** As funções `rx_central_*` podem ser chamadas por qualquer
   workflow. Um usuário próprio do banco para a Central seria mudança de credencial (fora deste pacote).
6. **Regras de assinantes repetidas** (#82): a tela Dinheiro repete em SQL as regras do resumo do 31. Mudou uma,
   muda a outra.
7. **Saída do sandbox (#66):** o PR que sair do sandbox muda também `asaas_ambiente` para `producao`.
8. **Na troca de senha, o e-mail é um fator só** (DEC-186, risco aceito): quem entrar no e-mail de cadastro da Central
   consegue criar uma senha nova e entrar. Seguram: a verificação em duas etapas da própria conta de e-mail, os limites
   de "Esqueci a senha", o aviso na central de avisos e o fim de todas as sessões.
9. **Senha certa avisa sem querer:** para entrar, o código só sai depois da senha certa; um código de entrada que o
    Jean não pediu quer dizer que a senha vazou (a própria mensagem diz para trocar).
10. **Validação em dois lugares** (decisão I): as regras de cada campo estão no 24 (painel) e na `rx_central_validar`
    (`sql/029`). Mudou uma, muda a outra.
11. **Cópia do aceite e combinados sem prazo de apagar.** `aceites_registro` e `combinados_comerciais` ficam além dos
    15 dias da exclusão (prova do contrato); o prazo exato está no rascunho da LGPD (C14), a confirmar no jurídico.
12. **Desfazer não desfaz o Asaas.** O que já foi pela fila (plano, preço, cobrança) não volta com "desfazer": é outra
    edição.
13. **Clínica de teste sem a ficha completa.** As cobranças da foto do Asaas vêm dentro da ficha completa: para o teste
    no sandbox, as chaves de leitura `tela_cliente_completa` e `tela_cliente_asaas` precisam estar ligadas (as de
    cobrança, não). Sem elas, a ficha da clínica de teste mostra os botões, mas não a lista de cobranças.
14. **A Central chama a Evolution na hora** (só o QR e a situação dos números `prospec-`, pelo 54). O resto continua sem
    serviço de fora na hora do toque (Asaas pela fila, DEC-064).
15. **O Face ID saiu** (DEC-109): `central_aparelhos` e as funções `rx_central_faceid_*` e `rx_central_aparelho_chave`
    ficam no banco sem uso (o banco só acrescenta) e podem sair num SQL futuro.
16. **Aparelho lembrado = um fator na entrada** (DEC-109): quem tiver o iPad destravado (ou a lembrança copiada, ver o
    item 1) entra na Central sem a senha e sem o código. O texto do Anexo II dos Termos (item 7, "autenticação em dois
    fatores para acessos administrativos") precisa ser ajustado na próxima versão (anotado na #101). Seguram: as
    edições de nível 3 pedem a senha de novo depois de 12 horas, o aviso de IP ou aparelho novo e "Sair de todos" de
    outro aparelho (com senha + código), que esquece todos.
17. **O filtro do "nunca" da IA da Central é por nome de campo e por formato** (DEC-145): saem as chaves da lista
    (`rx_central_ia_fora`) e, em todo texto, e-mails e números de 8 ou mais dígitos são mascarados. Um nome de paciente
    escrito num campo livre fora da lista passaria; os lugares conhecidos (erro da integração da agenda, envio das
    conversas, mini teste, agenda e pacientes) estão nos cenários `06_*` com uma isca. Campo livre novo numa tela da
    Central = conferir o filtro no mesmo PR. As chaves que a IA pode propor ligar ou desligar são uma lista do que pode
    (`rx_central_ia_chaves`); chave nova fica fora dela até um SQL a acrescentar (cenário `06_propor_chaves_de_fora`).
18. **A IA da Central vê o que a Central vê**, menos o "nunca" e as telas de fora: nomes de clínicas, de responsáveis e de
    leads vão à OpenAI (forma ampla, Política v18, DEC-144).
19. **O Safari do iPad pode cortar uma pergunta longa** (`rxsync` #77). Há relatos de que ele encerra um pedido que fica 60
    segundos sem resposta; o 04 só responde quando o 06 termina as rodadas. Cortado, a página diz "não respondeu", mas o
    06 termina a pergunta: o consumo entra no registro e as propostas ficam guardadas (abertas, vencem em 30 minutos) sem
    aparecer na tela. A conferir no J-38; se acontecer, a correção é no servidor (perguntar e depois buscar a resposta em
    partes).
20. **A página repete os níveis do `ligar_chave`** (`NIVEL_CHAVE` e `NOME_NIVEL3_CHAVE` no `central/fonte/01_base.js`,
    `rxsync` #80). O servidor confere de novo (`rx_central`); se ele pedir um nível maior (ou outro nome no nível 3) do
    que a página sabia, a janela abre de novo no nível dele, uma vez, em vez de só mostrar "Toque em Confirmar para
    seguir" (era o que acontecia com a `termos_v7` antes do #80). Chave nova com nível: pôr também na lista da página,
    para a janela já abrir certa e com o texto próprio. Depois de ligar a `termos_v7`, a mensagem não tem "Desfazer"
    (desligar não volta a v6). Teste: `rxsync/scripts/central_acoes.mjs`.
21. **Os caminhos que os avisos citam são os do menu** (#219, `sql/079`). Os avisos da Central e as respostas do
    servidor citavam grupos do menu como se fossem telas (os grupos "Marketing", "Análise" e "Ajustes"); agora citam o toque: Central › Demonstrações, Central › Crescimento, Central ›
    Prospecção (› Leads, › Números) e Central › Ajustes da Central. No celular e no iPad em pé, as seções que não cabem
    na barra ficam em "Mais" (no celular, Central › Mais › Demonstrações; desde a DEC-191, a árvore e as barras estão na seção "Árvore" acima, e o assistente cita os lugares novos, `sql/087`). O `verificar.mjs` confere com a lista dos caminhos de
    toque (`scripts/caminhos_validos.json`, do teste de alcance do `rxsync`, que chega a todas as seções em 360, 820 e
    1280 px).

Saiu da lista em 03/11/2026 (pente fino da camada 2, D-01): o assistente propunha as 5 ações da DEC-190 e o Confirmar
não as rodava ("Ação inválida"). Pela DEC-193 (`sql/090`), elas ficam fora da lista do assistente: só pela tela.

Saiu da lista em 23/10/2026 (N-30): o risco de o n8n não ligar o 06, que só tem o gatilho "chamado por outro workflow"
(a publicação do #187 ficou verde, com o 06 ligado).

## Decisões

Decisões do [registro](../decisoes.md) que valem para esta página. Decisão nova que mexe nesta parte do sistema entra aqui também (DEC-008).

- [DEC-052](../decisoes.md#dec-052) · n8n fica no sslip.io
- [DEC-053](../decisoes.md#dec-053) · Central RXSync: o que é, o que fica fora, fases e prazos
- [DEC-054](../decisoes.md#dec-054) · Entrada na Central: senha + código do app Senhas (substituída pela DEC-062)
- [DEC-055](../decisoes.md#dec-055) · Avisos na Central sem o texto
- [DEC-056](../decisoes.md#dec-056) · Falhas na Central sem a mensagem de erro; o 01 aceita falha no gatilho
- [DEC-057](../decisoes.md#dec-057) · Agregados de pacientes desligados até a análise jurídica
- [DEC-058](../decisoes.md#dec-058) · Bloqueio por tentativas erradas na Central
- [DEC-059](../decisoes.md#dec-059) · Aviso de toda entrada na Central no Telegram
- [DEC-060](../decisoes.md#dec-060) · Coleta da Central sem credencial nova (GitHub pela Action, WhatsApp pelo 05)
- [DEC-061](../decisoes.md#dec-061) · Pedido de demonstração: Telegram sem dados; o 41 não guarda execuções que dão certo
- [DEC-062](../decisoes.md#dec-062) · Entrada na Central simplificada: e-mail + senha + código no Telegram particular
- [DEC-063](../decisoes.md#dec-063) · Recursos por clínica: o plano + liberações (rx_recursos); Enterprise não se libera
- [DEC-064](../decisoes.md#dec-064) · Plano e cobrança pela Central: fila do Asaas, foto diária, preço especial com combinado
- [DEC-065](../decisoes.md#dec-065) · Cadastro, situação e links pela Central: cópia fixa do aceite, dados sensíveis à parte, suspensão com motivo
- [DEC-066](../decisoes.md#dec-066) · Central: liga/desliga num toque e confirmação em 3 níveis conferida no servidor
- [DEC-067](../decisoes.md#dec-067) · Central: chaves padrão (telas de leitura e edições de baixo risco ligadas)
- [DEC-068](../decisoes.md#dec-068) · Central redesenhada: seções, navegação, sistema de design "Âncora" e CSP
- [DEC-071](../decisoes.md#dec-071) · Números de prospecção na mesma Evolution: só o 54 usa a chave geral; IP compartilhado (risco aceito)
- [DEC-078](../decisoes.md#dec-078) · Marketing da Central: chaves desligadas e níveis (exceção à DEC-066)
- [DEC-083](../decisoes.md#dec-083) · Política v10 publicada e balanceamento assinado: travas no banco e chaves liberadas; disparo desligado
- [DEC-085](../decisoes.md#dec-085) · Central: ação de edição sem nível é recusada
- [DEC-086](../decisoes.md#dec-086) · Crescimento: as origens da prospecção numa linha só
- [DEC-087](../decisoes.md#dec-087) · Central: sinal de vida do 52 e do 53 e o disparo segurado
- [DEC-088](../decisoes.md#dec-088) · Públicos na prospecção: a busca e os contatos saem do conjunto
- [DEC-094](../decisoes.md#dec-094) · Link de conexão do WhatsApp com prazo; limite no "reenviar" do painel
- [DEC-097](../decisoes.md#dec-097) · Entrada do painel com e-mail e senha; o link antigo para quando a clínica cria a senha
- [DEC-098](../decisoes.md#dec-098) · Revisar conversas e "Sugerir melhorias" da prospecção, com a chave travada até o balanceamento assinado
- [DEC-095](../decisoes.md#dec-095) · Central com Face ID (passkey): substituída pela DEC-109
- [DEC-096](../decisoes.md#dec-096) · Prompt da prospecção inteiro: ver, editar o texto da campanha, testar a conversa e trava de preço
- [DEC-108](../decisoes.md#dec-108) · Assinaturas no n8n pelo Web Crypto, sem require; sem ele, o 00 aceita só com o token e avisa
- [DEC-109](../decisoes.md#dec-109) · Central sem Face ID: "Lembrar este aparelho" depois da senha + código, como no painel
- [DEC-145](../decisoes.md#dec-145) · IA da Central: o banco conduz a conversa e roda as ferramentas, filtro do "nunca" na leitura e na proposta, nada muda sem o Confirmar
- [DEC-146](../decisoes.md#dec-146) · Análise › Métricas: as 8 métricas, o MRR com o anual à vista dividido por 12 e o "Custo de IA (Central e prospecção)"
- [DEC-188](../decisoes.md#dec-188) · A receita mensal (Hoje, Financeiro, Métricas) conta também a clínica contratada que já pagou e está em implantação (`rx_central_pagante`); pagamento por Pix fora do Asaas nos "Combinados com a clínica" da ficha
- [DEC-147](../decisoes.md#dec-147) · Ficha da clínica: a pausa feita pelo painel e os envios das conversas; "fora da saúde" no filtro e no lote dos públicos
- [DEC-125](../decisoes.md#dec-125) · Demonstração por link: uma demonstração genérica com o nome da clínica, o uso registrado e o Telegram com a clínica
- [DEC-149](../decisoes.md#dec-149) · Contatos do Chatwoot de quem sai: apagados com proteções; os antigos, só com a chave `chatwoot_contatos_antigos` ligada pelo Jean
- [DEC-150](../decisoes.md#dec-150) · Termos v7 no banco antes do site: a chave `termos_v7` (nível 3, data gravada uma vez) e as duas regras (contrato novo × quem já é cliente)
- [DEC-156](../decisoes.md#dec-156) · Rebranding do front: painel novo em `/painel/`, o Âncora como sistema único, 9 PRs em 5 entregas e nada novo no servidor (a Central clara, com os nomes do painel: entrega 5; ver `central-design.md`)
- [DEC-159](../decisoes.md#dec-159) · Link antigo do painel (`?t=`): excluído de vez num PR, sem desligar a chave antes
- [DEC-161](../decisoes.md#dec-161) · Credenciais (#94): chave da cifra no banco, `DEPLOY_TOKEN` como está, Telegram num bot; a seção 4 fica para depois
- [DEC-207](../decisoes.md#dec-207) · O assistente da Central com os lugares gerados da lista oficial (Central e painel da clínica) e o "Conferir caminhos da resposta"
- `sql/080` (#225, item 24): o assistente da Central (06) responde sem Markdown ("Devolver à Central" limpa o formato) e conhece os lugares da Central (`rx_central_ia_prompt`)
- [DEC-179](../decisoes.md#dec-179) · Central de avisos com o texto e e-mail dos urgentes (substitui a DEC-055)
- [DEC-180](../decisoes.md#dec-180) · Entrada pelo app autenticador (substitui a DEC-062; substituída por DEC-186)
- [DEC-181](../decisoes.md#dec-181) · Notificações no aparelho, sem conteúdo
- [DEC-184](../decisoes.md#dec-184) · Fim do Telegram: o 04 sem nós de Telegram (o código de entrada vai ao e-mail de cadastro, DEC-186); a chave `termos_v8` liga pela `rx_central_extra` (nível 3, `sql/083`); o `sql/083` para (e nada do PR vai ao ar) se a Central não tiver um e-mail de cadastro válido
- [DEC-186](../decisoes.md#dec-186) · Entrada da Central pelo código no e-mail de cadastro; o app autenticador sai (substitui a DEC-180)
- [DEC-187](../decisoes.md#dec-187) · Depois da auditoria de fluxo e design: "Precisa de você", o painel em 400 KB com a FAQ à parte, sem "Cobrar a Implantação completa", o 02 renomeado
- [DEC-190](../decisoes.md#dec-190) · Excluir a clínica (de teste: na hora; de verdade: encerra hoje), excluir várias de teste, marcar como teste só quem nunca pagou, o e-mail de entrada do dono e a modalidade da de teste (`rx_central_clinicas`, `sql/086`)
- [DEC-191](../decisoes.md#dec-191) · A árvore nova: 4 grupos no menu (Operação, Vendas, Análise, Sistema), as barras do iPad em pé e do celular, Mais em 3 grupos; a Prospecção com as abas na ordem do trabalho e "Para começar"
- [DEC-205](../decisoes.md#dec-205) · Excluir na hora a clínica de verdade só a pedido dela (abre mão dos 15 dias), guardando o mínimo; sem o pedido, encerra hoje e desconecta na hora; o WhatsApp e o Chatwoot saem na hora (o 04 chama o 31)
- [DEC-206](../decisoes.md#dec-206) · Congelar, renovar e reativar a clínica; a lista sem as que saíram; o cadastro numa folha só; os dados (conversas, agenda e pacientes) por e-mail, também congelada
- [DEC-193](../decisoes.md#dec-193) · O assistente não propõe as ações da DEC-190 (excluir clínica, marcar como teste, e-mail de entrada e modalidade): só pela tela (`sql/090`)
