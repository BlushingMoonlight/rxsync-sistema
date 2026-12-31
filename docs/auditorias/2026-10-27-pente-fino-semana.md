# Pente fino da semana (27/10/2026)

**Pedido do Jean:** conferir se o que entrou na semana funciona de ponta a ponta, encaixado com o resto, sem melhorar
nada. A semana trouxe:
- o painel em `/painel/`;
- a Central e a demonstração no visual novo;
- os e-mails novos (`sql/064`);
- a página inicial nova;
- a rodada de 27/10 (`sql/065` a `068`, #206 a #211 e `rxsync` #87 a #89).

Só conta o que quebra, o que dá resultado errado, uma ponta que não conversa com a outra ou um texto que promete o que
o sistema não faz.

**Base:**
- `rxsync-sistema` 31c484c (Merge do #211, "Publicar" verde);
- `rxsync` c68adf9 (Merge do `rxsync` #89, GitHub Pages verde).

Os 9 PRs da rodada estavam na `main` antes de começar.

## O que rodei

| O quê | Resultado |
| --- | --- |
| `node scripts/verificar.mjs` | Tudo certo (34 workflows) |
| `node scripts/rodar_testes.mjs` (banco-modelo, 740 cenários, testes avulsos, publicação, assinaturas) | Tudo certo: 740 de 740 |
| `node scripts/verificar_site.mjs` | Tudo certo (39 páginas) |
| `node scripts/testes_tela.mjs` (Chrome) | 31 de 31 |
| `node scripts/demo_clinica_telas.mjs` (Chrome) | Tudo certo, 170 fotos (360 a 430 px, iPad e computador) |
| `NAVEGADOR=webkit node scripts/testes_tela.mjs` (motor do Safari) | 25 de 31. Todos os `painel_` passam (são os que o GitHub roda no Safari). As 6 falhas são do próprio teste no WebKit, não do site (abaixo) |

**As 6 falhas no WebKit, uma por uma:**
- **`central_acoes.mjs`:** é o teste instável no Safari que a #203 já tem (seção 5). Desta vez falhou em
  `prosp_numero_teto`; no Chrome passa inteiro. Não conta.
- **`conectar_csp`, `onboarding_csp`, `documentos_csp` e `teste_csp`:** a única coisa que falha é "sem aviso da regra
  no console". Todas as conferências de bloqueio de verdade (o evento `securitypolicyviolation`) passaram.
  - De onde vem o aviso: cada teste põe na página, de propósito, um script proibido, para provar que a regra bloqueia
    (`provarBloqueio`, em `scripts/csp_teste.mjs`).
  - Por que só no WebKit: o teste ignora o aviso desse bloqueio pelo resumo (hash) do script. O Chrome escreve o resumo
    no aviso; o WebKit não escreve.
  - A prova: o `documentos_csp` abre 8 documentos, faz 1 prova em cada um e mostra exatamente 8 avisos.
  - Conclusão: falha do teste, não da página.
- **`demo_clinica_telas.mjs`:** no WebKit acusa "pedido sem o código no corpo" e "61 pedidos a mais".
  - A causa: o simulador do workflow 43 (`scripts/demo_clinica_telas.mjs`, linha 23) guarda cada pedido antes de olhar
    se ele é a consulta prévia (OPTIONS) que o navegador manda antes de cada chamada. Essa consulta vem sem corpo.
  - Por que só no WebKit: as consultas prévias do WebKit passam pelo simulador; as do Chrome, não.
  - No Chrome, a demonstração passa inteira.
  - Conclusão: falha do teste, não da demonstração.

O WebKit não vem instalado neste ambiente: instalei o desta versão do Playwright (1.63) só para esta conferência.

## Os caminhos

| | Caminho | Resultado |
| --- | --- | --- |
| a | Visitante: página inicial → "Testar 7 dias grátis" → contratar → teste criado com o Gestão liberado → onboarding → conectar | ok |
| b | Jornada do teste: lembrete do dia 0, resumo diário, aviso do dia 5 com os números, fim do teste, e quem já estava em teste antes do `sql/068` | ok |
| c | Painel: entrar (e-mail, senha e código; o `autoedicao.html?t=`), Hoje, "Atendendo só no teste", "Precisa de você", Agenda (nova, cancelar, desfazer, vista e não vista), Plano e pagamento, Equipe, Baixar meus dados | ok |
| d | Paciente no WhatsApp: a assistente responde e marca, o paciente pede uma pessoa, o chamado aparece em "Precisa de você", a equipe resolve | ok |
| e | Cobrança (sandbox): assinatura, pagamento, atraso e suspensão, religação | ok |
| f | Fim: cancelamento, exclusão da conta, os 15 dias e a limpeza dos 5 anos | ok (a limpeza dos 5 anos nunca pega clínica ativa, em teste ou com contrato: só `status = 'Dados apagados'`, e a clínica que volta muda de status no workflow 20) |
| — | Exclusão do paciente a pedido dele (LGPD), que toca na tabela nova do "Precisa de você" | **problema 1, corrigido** |
| g | Central: as telas da entrega 5 e as ações que leem as tabelas novas | ok |

## As costuras

- **Ações do painel × workflow 24:** todas as ações que o painel chama no 24 (abrir, salvar, assinatura, agenda e
  pacientes, inclusive as montadas na hora, como `agenda_editar`) estão no Porteiro do 24. As 4 novas (`agenda_visto_desfazer`, `agenda_cancelar_desfazer`,
  `agenda_chamados` e `agenda_chamado_resolver`) também estão na `rx_painel_acao_nivel`. A resposta do servidor (pelo
  simulador) tem os campos que a tela lê.
- **Caminhos citados pelo servidor** (`docs/mapa/painel-novo.md`, seção 3): todos existem no painel de hoje. Também
  "Precisa de você" e "Atendendo só no teste".
- **Links de e-mail:**
  - nenhum workflow escreve mais `autoedicao.html`;
  - os e-mails do banco passam todos pela `rx_email_moldura`, que troca o endereço sem `?t=` por
    `rxsync.com.br/painel/`;
  - os e-mails da jornada (workflow 25) levam a `rxsync.com.br/painel/`.
- **Funções redefinidas duas vezes na rodada** (comparei cada cópia com a versão anterior, linha por linha):
  - `rx_limpeza_prazos` (062 → 065 → 067): a do 067 mantém os 5 anos do cadastro e o resto;
  - `rx_painel_acao_nivel` (060 → 066 → 067): a do 067 mantém as duas ações do desfazer;
  - `rx_recursos` (046 → 068): só entra o teste novo;
  - `rx_email_moldura` (064 → 065): só entra a troca do endereço.
- **Gestão liberado no teste:**
  - os workflows 10, 11, 13, 14 e 24 decidem pela `rx_recursos` (nenhum pelo nome do plano), então o teste ganha o
    Gestão em todos e o perde no fim;
  - o que a clínica Essencial ligar no teste fica gravado depois, mas nenhum workflow usa sem a `rx_recursos`;
  - o painel salva só o campo que mudou, então nada trava ao salvar depois do teste.

## Os problemas

### 1. A exclusão do paciente a pedido dele não apagava os chamados de "Precisa de você" (corrigido)

- **O que acontece:**
  - a clínica exclui um paciente a pedido dele (Pacientes › o paciente › Excluir, LGPD);
  - o cadastro, a lista de espera e os documentos dele são apagados;
  - mas o chamado de "Precisa de você" com o nome, o telefone e o motivo continuava até 30 dias no banco, e até 48 horas
    visível em Hoje › Precisa de você.
- **Para quem:** o paciente (dado que devia ter saído) e a clínica (que atendeu o pedido e continua vendo o nome).
- **Como reproduzir:**
  1. Um paciente pede uma pessoa no WhatsApp, e o chamado aparece em Hoje.
  2. A clínica exclui esse paciente.
  3. O chamado continua lá.
- **A prova:**
  - a `rx_paciente_excluir` (`sql/026`, a única versão) apaga `respostas_preconsulta`, `relacionamento_envios`,
    `fila_espera`, `documentos_recebidos` e `pacientes_juntados`;
  - a tabela `atendimento_chamados` nasceu depois, no `sql/067`, e ficou de fora.
- **O que foi feito:**
  - o `sql/069` copia a função e acrescenta uma linha: os chamados do telefone do paciente saem junto, com a mesma regra
    dos documentos (só quando nenhum outro paciente da clínica usa o mesmo telefone);
  - cenário novo `24_paciente_excluir_chamado`: falha sem o `sql/069` (o chamado fica) e passa com ele (sai o do
    paciente, fica o de outro telefone).

Nada mais conta como problema. Não ficou nada grande para a #203.

## Para o Adminer (4 consultas)

Elas só confirmam o que o código promete com os dados reais. Se alguma vier diferente do esperado, me mande o resultado.

1. **Nenhuma clínica seria limpa hoje pelos 5 anos.** Esperado: nenhuma linha (a RXSync tem menos de 5 anos de
   clínicas encerradas).
   ```sql
   SELECT cliente_id, status, expurgo_em FROM cadastro
    WHERE btrim(COALESCE(status, '')) = 'Dados apagados'
      AND rx_data_segura(btrim(expurgo_em)) - 15 <= (now() AT TIME ZONE 'America/Sao_Paulo')::date - interval '5 years';
   ```
2. **Toda clínica com os dados apagados tem a data do apagamento** (sem ela, os 5 anos nunca chegam). Esperado: 0.
   ```sql
   SELECT count(*) FROM cadastro
    WHERE btrim(COALESCE(status, '')) = 'Dados apagados' AND rx_data_segura(btrim(expurgo_em)) IS NULL;
   ```
3. **A data a partir da qual o teste libera o Gestão foi gravada pelo `sql/068`.** Esperado: 1 linha, com a hora do
   Merge do #211.
   ```sql
   SELECT valor, atualizado_em FROM estado_workflows WHERE workflow = 'teste_gestao';
   ```
4. **Quem já estava em teste não ganhou o Gestão.** Esperado:
   - `teste_gestao = false` em todas as clínicas que aceitaram antes do Merge;
   - `true` só nas que aceitaram depois.
   ```sql
   SELECT c.cliente_id, c.plano, c.status, c.data_aceite, rx_recursos(c) ->> 'teste_gestao' AS teste_gestao
     FROM cadastro c WHERE lower(btrim(COALESCE(c.modalidade, ''))) = 'teste' ORDER BY c.data_aceite;
   ```

## O que conferir no iPad depois do Merge

1. **GitHub › Actions › "Publicar no banco e no n8n":** verde no Merge deste PR (aplica o `sql/069`).
2. **Adminer:** rodar as 4 consultas acima.
3. **Na clínica interna:**
   1. Crie um paciente de teste com um telefone que nenhum outro paciente use.
   2. Do WhatsApp desse telefone, peça para falar com uma pessoa. O chamado aparece em Hoje › Precisa de você.
   3. Exclua o paciente em Pacientes › o paciente › Excluir. O chamado some de Hoje ao abrir o painel de novo.
