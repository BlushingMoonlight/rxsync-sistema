<!-- caminhos-antigos: começo (proposta de 15/12/2026; os caminhos são os da época, DEC-208) -->
# Os avisos da Central: o que pede ação fica, o que é registro vira histórico (aprovado e construído, 15/12/2026)

O problema: perto de 200 avisos sem ler na Central, e o Jean não consegue saber o que importa. Este documento é o
passo 1 do método (o fluxo, sem visual) e a proposta. O Jean aprovou em 15/12/2026, 19h00, e ela foi construída no
mesmo dia (DEC-404): o `sql/220` no `rxsync-sistema` e a tela Avisos da Central no `rxsync-website`.

## 1. De onde vêm os avisos hoje (o código)

- **Uma tabela só:** `central_avisos` (categoria, tipo, clínica, texto, lido, e, nas falhas, o estado e as vezes). Quem
  grava: o workflow 02 (Avisos), chamado por 29 workflows; o banco, direto, nas falhas (`sql/189`, `sql/192`,
  `sql/217`) e na indicação (`sql/148`).
- **Nove assuntos** (categorias): Alertas, Falhas, Clientes, Financeiro, Vendas, Suporte, Painel, Sistema e Entradas, e
  o "Precisa de você" (o chamado do painel).
- **Cerca de 90 tipos** (a lista `TIPOS` da Central, `central/fonte/04_hoje.js` do `rxsync-website`). Contados pelo que pedem:
  - **pedem uma ação da equipe** (cerca de 45): pedido de demonstração (e o "NÃO guardado"), teste quer pagar, pedido de
    cancelamento, pedido de ajuda com a agenda, e-mail recebido, WhatsApp desconectado (enquanto não voltou), falha nova
    e falha que continua (enquanto aberta), cobrança com dados faltando ou pela metade, pagamento não identificado, erro
    na nota fiscal, valor diferente do esperado, pagamento atrasado, 30 dias sem pagamento, falha ao apagar dados,
    pedido ao Asaas que falhou, o Asaas que ainda não cancelou, aviso à equipe da clínica ou de evento que não chegou,
    lembrete ou link de conexão que não saiu, problema na agenda externa, assistente do dono que falhou, cópia do n8n
    parada, chat fora do ar ou no teto, mini teste no teto, franquia atingida, as recusas do deploy e do GitHub, a
    limpeza que falhou, a coleta recusada, contrato parado ou sem pagamento, valor da assinatura não atualizado, envio
    das conversas que falhou, consulta paga duas vezes, contatos do Chatwoot que ficaram, indicação para conferir,
    muitas indicações, teste parado;
  - **são só registro** (cerca de 45): teste novo, contratação nova, mini teste começou e terminou, onboarding enviado e
    concluído, clínica no ar, ambiente de teste criado, teste chegando ao fim, teste encerrado (também pelo cliente),
    teste virou contrato, pago na implantação, WhatsApp reconectado, cobrança criada, pagamento confirmado, mensalidade
    e implantação recebidas, pagou o atraso, reativado, valor atualizado, resumo do dia, troca de plano, cancelamento
    agendado e desfeito, movimento no painel, dados serão apagados amanhã, dados apagados, conversas enviadas, voltou a
    funcionar, assinatura cancelada no Asaas na nova tentativa, 80% da franquia, aviso de suspensão, suspenso, contrato
    encerrado, contatos antigos do Chatwoot.
- **Os repetidos:** só as falhas juntam as repetições num aviso com "N vezes" (`sql/189`). O resto grava um aviso por
  evento: o WhatsApp que cai e volta, o lembrete que não saiu e o movimento no painel enchem a lista.
- **Por isso o número é alto:** o contador "sem ler" soma tudo, e metade é registro, que ninguém precisa "ler".

## 2. O que os painéis de operação fazem (pesquisa)

- **Todo alerta precisa pedir uma ação** (o livro de SRE do Google, "Monitoring Distributed Systems": se nada há a fazer,
  não é alerta, é registro). O que é só informação vai para um histórico, sem contador.
- **Um incidente aberto, com o número de vezes** no lugar de um aviso por evento (a "deduplicação por chave" do
  PagerDuty e do Opsgenie: a mesma chave, o mesmo item; ele fecha quando o problema some ou alguém resolve).
- **O que fecha sozinho sai da lista** quando o par chega (o "resolve" do PagerDuty: a queda do WhatsApp fecha quando
  ele volta, sem a equipe tocar).
- **O histórico some depois de um tempo** (a retenção curta dos eventos nas ferramentas de operação); aqui, os avisos
  já ficam 90 dias.

## 3. O jeito mais simples (o fluxo proposto)

1. **Dois grupos, pelo tipo, numa regra só no banco** (`rx_aviso_pede_acao(tipo)`): "Pede ação" e "Registro". Tipo
   novo entra em "Pede ação" até alguém classificar (nada some por engano).
2. **O contador e a lista "Avisos" só com o que pede ação.** O registro nasce lido e vai para a aba "Histórico" dos
   Avisos (e para a linha do tempo da ficha da clínica), sem contador.
3. **Os repetidos viram um só:** a mesma chave (o tipo e a clínica) ainda aberta soma "N vezes" e atualiza a hora, como as
   falhas já fazem.
4. **O que tem par fecha sozinho:** "WhatsApp desconectado" fecha com o "reconectado"; "pagamento atrasado", com o
   "pagou o atraso"; a falha, com o "voltou a funcionar" (já é assim).
5. **A limpeza de hoje:** um SQL único marca como lido todo registro antigo e junta os repetidos não lidos; nada é
   apagado (os 90 dias continuam).

Toques do Jean: os mesmos de hoje (abrir os Avisos e marcar como lido); muda só o que aparece. O mapa da Central
(`docs/mapa/central.md`) saiu no PR que construiu.

## 4. As respostas do Jean (15/12/2026, 19h00; DEC-404)

- A divisão do item 1 (a lista acima) está certa? Sim, e "e-mail recebido" fica em "Pede ação".
- O "Histórico" dos Avisos guarda os 90 dias de hoje? Sim.

## 5. Como saiu (DEC-404)

- Os repetidos: a chave é o tipo, a clínica e a falha; sem clínica e sem falha, também o mesmo texto (dois e-mails ou dois
  pedidos de demonstração diferentes não viram um). O aviso novo leva a soma das vezes, e o mais antigo vai para o
  Histórico, lido.
- A limpeza também fechou os pares que já tinham chegado (o aviso aberto cujo par veio depois foi para o Histórico).
