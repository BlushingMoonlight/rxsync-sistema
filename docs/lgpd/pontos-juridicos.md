# Pontos jurídicos (decididos sem advogado em 26/10/2026)

Lista dos pontos que esperavam um advogado. **Em 26/10/2026 o Jean decidiu seguir sem advogado por enquanto (DEC-167):**
cada ponto foi decidido pelo caminho mais cuidadoso que o código já cumpre ou que dá para cumprir **sem mudar a
Política v19 nem os Termos v7**, e fica marcado para rever com um advogado no futuro. Nada aqui é parecer. Artigos e
resoluções citados de memória: **conferir no texto oficial** antes de usar.

Para rever com um advogado, leve esta página, o `docs/lgpd/prospeccao-balanceamento.md`, o `docs/lgpd/promessas.md` e
as DEC-157 a DEC-169.

1. **Relatório de impacto à proteção de dados (RIPD).** Dado de saúde em escala, IA e transferência internacional.
   Avaliar se e quando fazer, e quem pode pedir (LGPD, arts. 5º, XVII, e 38; a ANPD pode exigir). Também a quem cabe:
   à clínica (controladora), com ajuda da RXSync (Anexo II, item 6(v)).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** não fazer o relatório agora. A base, se a ANPD ou uma clínica pedir, já existe: o registro das operações
   (`operadora.md` e `controladora.md`) e o balanceamento da prospecção. Para os dados de pacientes, quem faz é a
   clínica, com a ajuda da RXSync (Anexo II, item 6(v)).
2. **Pequeno porte.** A RXSync é ME. Avaliar se a Resolução CD/ANPD nº 2/2022 (agentes de tratamento de pequeno porte)
   se aplica, já que ela exclui tratamento de alto risco, e dado de saúde pode entrar nesse conceito. Isso muda o
   registro simplificado, os prazos e a indicação do encarregado.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** a RXSync **não** se apoia no regime de pequeno porte: mantém o encarregado indicado (Política, seção 1), o
   registro completo das operações e os prazos comuns. É o caminho mais cuidadoso e já é o que existe.
3. **Contrato de operador com cada clínica.** O Anexo II dos Termos faz esse papel, aceito "em ato próprio e distinto"
   (cláusula 1.1). Avaliar se cobre o art. 39 (instruções do controlador) e os arts. 42 a 44 (responsabilidade do
   operador). Lembrar que não há fluxo de aceite das versões novas por quem já é cliente (#74).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** o Anexo II dos Termos v7 é o contrato de operador: papéis e instruções documentadas do controlador (item 1;
   art. 39), obrigações da operadora (item 6), segurança (item 7), suboperadores (item 9), retenção (item 10) e
   incidentes (Cláusula 13.4). O fluxo de aceite das versões novas por quem já é cliente existe desde a DEC-113
   (`termos_estado`, `sql/050`), e a troca para os Termos v7 seguiu por ele (aviso de 30 dias, DEC-150).
4. **Transferência internacional (OpenAI, Resend, Google, GitHub, Meta; o Telegram saiu em 01/11/2026, DEC-184).** A Política e o Anexo II citam o
   art. 33 e as cláusulas-padrão da Resolução CD/ANPD nº 19/2024. Avaliar se os contratos com cada fornecedor trazem as
   cláusulas e se o prazo de adaptação da resolução já terminou.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** o texto da Política e do Anexo II fica como está. Quando der, o Jean guarda a cópia do acordo de dados (DPA)
   de cada fornecedor que tiver um (OpenAI, Resend, Google, GitHub), num lugar só, para mostrar numa auditoria (Anexo
   II, item 12).
5. **Meta e Evolution/Baileys.** A Meta está na lista de suboperadores, mas o WhatsApp é ligado por um cliente não
   oficial, sem contrato com a Meta. Avaliar como descrever isso e o risco dos termos do WhatsApp (#104; DEC-029).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** continua o WhatsApp não oficial (DEC-162) e o texto como está; o site nunca diz "API oficial" nem "sem
   risco de bloqueio" (P6). O risco de banimento fica escrito na P10 e aceito.
6. **Registro de uso da demonstração (datalog).** Uma pessoa identificada é monitorada (IP, aparelho, telas,
   perguntas) sem aviso na Política. Avaliar base legal (art. 7º), transparência (art. 9º) e prazo (#99).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** já cumprido: a Política (desde a v18) descreve o registro, a demonstração mostra um aviso curto na entrada, o
   IP fica só resumido e o registro sai 90 dias depois do último uso (`sql/059`, DEC-134; #99 fechada). O projeto do
   Dr. André saiu por inteiro em 30/11/2026 (DEC-221, #267): sem a página e fora da Política desde a v25; os dados foram apagados sem exportar no `sql/107`.
7. **Execuções do n8n.** Cópias de dados de clínicas e de pacientes sem prazo. Avaliar o prazo e se a guarda, como
   operadora, cabe nas instruções do Anexo II (art. 6º, III; art. 16; #98).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** já cumprido: as execuções que dão certo não ficam (33 de 33 workflows, contados em 14/11/2026) e as com erro ficam 7 dias (J-39); o
   Anexo II, item 10, da v7 descreve isso.
8. **Plano de incidente.** Os Termos prometem avisar a clínica em até 24 horas (cláusula 13.4); como controladora, a
   RXSync comunica a ANPD e os titulares (LGPD, art. 48; Resolução CD/ANPD nº 15/2024, prazo a conferir). Falta o plano:
   quem detecta, quem decide, modelo de aviso, registro do incidente.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** o plano curto está em [`rotinas.md`](rotinas.md), seção 1 (quem detecta, quem decide, o aviso às clínicas em
   24 horas, a comunicação à ANPD e o registro). Cumpre a Cláusula 13.4 sem mudar o texto.
9. **Canal do titular.** contato@rxsync.com.br com assunto "Privacidade" e resposta em 15 dias (Política, seção 11; art.
   19, II). Falta a rotina: onde se anota o pedido, como confirmar identidade, como encaminhar à clínica um pedido de
   paciente (Anexo II, item 6(iv), 5 dias úteis).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** a rotina está em [`rotinas.md`](rotinas.md), seção 2 (onde anotar, como confirmar a identidade, o prazo de 15
   dias e o encaminhamento à clínica em até 5 dias úteis).
10. **Indicação formal do encarregado.** Jean é o encarregado (Política, seção 1). Avaliar se a Resolução CD/ANPD nº
    18/2024 pede um ato formal da empresa titular do CNPJ, e como fica o conflito de interesses de um fundador que
    acumula a função.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** o Jean continua o encarregado. O modelo de um ato de indicação, para o titular do CNPJ assinar e guardar,
   está em [`rotinas.md`](rotinas.md), seção 3. O conflito de interesses fica anotado para o advogado.
11. **Marco Civil da Internet, art. 15.** Guarda de registros de acesso a aplicações por 6 meses. Avaliar se vale para a
    RXSync (forma jurídica e se o painel é "aplicação de internet") (#102).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** já cumprido pelo caminho mais longo: os registros de acesso do painel e da Central ficam 12 meses (mais que os
   6 meses do art. 15).
12. **Cookies e medição de audiência.** O Google Analytics é carregado ao abrir o site, com base no legítimo interesse
    (Política, seção 9). Avaliar se é preciso aviso ou consentimento (guia da ANPD sobre cookies, a conferir).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** já cumprido pelo caminho mais cuidadoso: o Google Analytics só carrega depois de "Aceitar" no aviso de
   cookies (consentimento; `assets/consentimento.js`), e a Política v19 diz isso.
13. **Dado de saúde incidental.** O paciente pode contar dados de saúde na conversa, e a IA lê fotos e PDFs (pedidos e
    resultados de exames). Avaliar o art. 11 e se o Anexo II, item 4 ("incidentalmente"), descreve bem o que acontece.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** fica como está: a leitura é só administrativa, a assistente nunca interpreta conteúdo clínico, no Essencial ela
   não abre anexos, e a base legal do tratamento dos pacientes é da clínica (Cláusula 7.9).
14. **Cadastro guardado sem prazo final.** A Política fala em "em regra, 5 anos" depois do contrato; o sistema nunca
    apaga o `cadastro`. Avaliar o prazo certo (fiscal e prescrição) e a rotina.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** 5 anos do fim do contrato ou do teste; depois, saem os dados pessoais e ficam o código, as datas, o plano e os
   aceites (DEC-168; rotina no 03 pelo `sql/065`; #190).
15. **Exportação no fim do contrato.** Prometida (Política, seção 8; cláusula 19) e inexistente (#67). Avaliar o risco
    contratual e a portabilidade (art. 18, V).
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** já cumprido: nos 15 dias do fim, o painel só baixa a agenda e os pacientes, e as conversas vão por e-mail a
   pedido (DEC-131; #67 fechada).
16. **Números agregados de pacientes na Central RXSync.** Contagens e médias por clínica (pacientes, consultas, lista
    de espera, documentos, pré-consulta, nota da pesquisa, mensagens de relacionamento) para a gestão da própria RXSync.
    Avaliar se isso é dado anonimizado (art. 12) ou tratamento de dado da clínica (controladora) para finalidade da
    RXSync, que o Anexo II não prevê. A tela está pronta e **desligada** (DEC-057); só liga por SQL num PR depois desta
    análise.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** a tela **continua desligada**. Só liga por SQL depois de um advogado dizer que os números são anonimizados.
17. **Prospecção ativa pelo WhatsApp** (DEC-069 a DEC-079). Avaliar: o legítimo interesse (art. 7º, IX, e art. 10) e o
    teste de balanceamento ([prospeccao-balanceamento.md](prospeccao-balanceamento.md)); o dado "tornado manifestamente
    público" (art. 7º, § 4º) e a compatibilidade da finalidade; o texto da Política v10
    ([politica-v10-rascunho.md](politica-v10-rascunho.md)); a classificação das conversas guardada 25 meses sem
    telefone (pseudonimizada, não anônima); a IA analista da fase 2; o Código de Defesa do Consumidor e normas do setor
    sobre oferta ativa; os Termos do WhatsApp (opt-in antes da mensagem da empresa; Evolution não oficial; mesmo IP das
    clínicas, DEC-071) e os do Google (o SerpApi raspa o Google, DEC-077); o escopo amplo (negócios que atendem com hora
    marcada, inclusive fora da saúde). **Situação (15/10/2026):** a v10 foi publicada e o teste de balanceamento assinado
    pelo Jean **sem a revisão jurídica** (DEC-083); as chaves da Política e do balanceamento estão ligadas e o disparo
    só sai quando o Jean ligar pela Central. Esta análise continua pendente.
   **Decidido sem advogado em 26/10/2026; rever com um advogado no futuro (DEC-167):** o legítimo interesse fica decidido, com a RXSync mandando a primeira mensagem (DEC-163) e as travas como foram
   construídas. A revisão de 27/10/2026 do [balanceamento](prospeccao-balanceamento.md) diz o que falta. Nenhuma chave
   é ligada: quem liga é o Jean, pela Central. A revisão de 18/10 (J-27) era só do "Sugerir
   melhorias", que saiu em 11/11/2026 sem nunca ter sido ligado (DEC-211).
