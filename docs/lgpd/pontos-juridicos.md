# Pontos para análise jurídica (RASCUNHO)

Lista para o Jean analisar. **Nada aqui está decidido**, e nada é parecer. Artigos e resoluções citados de memória:
**conferir no texto oficial** antes de usar.

1. **Relatório de impacto à proteção de dados (RIPD).** Dado de saúde em escala, IA e transferência internacional.
   Avaliar se e quando fazer, e quem pode pedir (LGPD, arts. 5º, XVII, e 38; a ANPD pode exigir). Também a quem cabe:
   à clínica (controladora), com ajuda da RXSync (Anexo II, item 6(v)).
2. **Pequeno porte.** A RXSync é ME. Avaliar se a Resolução CD/ANPD nº 2/2022 (agentes de tratamento de pequeno porte)
   se aplica, já que ela exclui tratamento de alto risco, e dado de saúde pode entrar nesse conceito. Isso muda o
   registro simplificado, os prazos e a indicação do encarregado.
3. **Contrato de operador com cada clínica.** O Anexo II dos Termos faz esse papel, aceito "em ato próprio e distinto"
   (cláusula 1.1). Avaliar se cobre o art. 39 (instruções do controlador) e os arts. 42 a 44 (responsabilidade do
   operador). Lembrar que não há fluxo de aceite das versões novas por quem já é cliente (#74).
4. **Transferência internacional (OpenAI, Resend, Telegram, Google, GitHub, Meta).** A Política e o Anexo II citam o
   art. 33 e as cláusulas-padrão da Resolução CD/ANPD nº 19/2024. Avaliar se os contratos com cada fornecedor trazem as
   cláusulas e se o prazo de adaptação da resolução já terminou.
5. **Meta e Evolution/Baileys.** A Meta está na lista de suboperadores, mas o WhatsApp é ligado por um cliente não
   oficial, sem contrato com a Meta. Avaliar como descrever isso e o risco dos termos do WhatsApp (#104; DEC-029).
6. **Registro de uso da demonstração (datalog).** Uma pessoa identificada é monitorada (IP, aparelho, telas,
   perguntas) sem aviso na Política. Avaliar base legal (art. 7º), transparência (art. 9º) e prazo (#99).
7. **Execuções do n8n.** Cópias de dados de clínicas e de pacientes sem prazo. Avaliar o prazo e se a guarda, como
   operadora, cabe nas instruções do Anexo II (art. 6º, III; art. 16; #98).
8. **Plano de incidente.** Os Termos prometem avisar a clínica em até 24 horas (cláusula 13.4); como controladora, a
   RXSync comunica a ANPD e os titulares (LGPD, art. 48; Resolução CD/ANPD nº 15/2024, prazo a conferir). Falta o plano:
   quem detecta, quem decide, modelo de aviso, registro do incidente.
9. **Canal do titular.** contato@rxsync.com.br com assunto "Privacidade" e resposta em 15 dias (Política, seção 11; art.
   19, II). Falta a rotina: onde se anota o pedido, como confirmar identidade, como encaminhar à clínica um pedido de
   paciente (Anexo II, item 6(iv), 5 dias úteis).
10. **Indicação formal do encarregado.** Jean é o encarregado (Política, seção 1). Avaliar se a Resolução CD/ANPD nº
    18/2024 pede um ato formal da empresa titular do CNPJ, e como fica o conflito de interesses de um fundador que
    acumula a função.
11. **Marco Civil da Internet, art. 15.** Guarda de registros de acesso a aplicações por 6 meses. Avaliar se vale para a
    RXSync (forma jurídica e se o painel é "aplicação de internet") (#102).
12. **Cookies e medição de audiência.** O Google Analytics é carregado ao abrir o site, com base no legítimo interesse
    (Política, seção 9). Avaliar se é preciso aviso ou consentimento (guia da ANPD sobre cookies, a conferir).
13. **Dado de saúde incidental.** O paciente pode contar dados de saúde na conversa, e a IA lê fotos e PDFs (pedidos e
    resultados de exames). Avaliar o art. 11 e se o Anexo II, item 4 ("incidentalmente"), descreve bem o que acontece.
14. **Cadastro guardado sem prazo final.** A Política fala em "em regra, 5 anos" depois do contrato; o sistema nunca
    apaga o `cadastro`. Avaliar o prazo certo (fiscal e prescrição) e a rotina.
15. **Exportação no fim do contrato.** Prometida (Política, seção 8; cláusula 19) e inexistente (#67). Avaliar o risco
    contratual e a portabilidade (art. 18, V).
16. **Números agregados de pacientes na Central RXSync.** Contagens e médias por clínica (pacientes, consultas, lista
    de espera, documentos, pré-consulta, nota da pesquisa, mensagens de relacionamento) para a gestão da própria RXSync.
    Avaliar se isso é dado anonimizado (art. 12) ou tratamento de dado da clínica (controladora) para finalidade da
    RXSync, que o Anexo II não prevê. A tela está pronta e **desligada** (DEC-057); só liga por SQL num PR depois desta
    análise.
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
