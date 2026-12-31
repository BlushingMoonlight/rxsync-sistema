# LGPD: registro das operações de tratamento (RASCUNHO)

> **Rascunho para análise do Jean (encarregado).** Não é parecer jurídico e não decide nada. Foi montado a partir do
> código, do mapa (`docs/mapa/`), da Política de Privacidade v7 e dos Termos de Uso v3, em 14/10/2026. Onde está
> **"a analisar"**, a resposta é análise jurídica. Onde está **"a conferir"**, falta um dado de fora do repositório.

## Por que existe

- **LEI:** LGPD, art. 37 (controlador e operador mantêm registro das operações de tratamento). Conferir no texto
  oficial, inclusive a regra simplificada para agente de pequeno porte (Resolução CD/ANPD nº 2/2022, A CONFIRMAR se vale
  para quem trata dado de saúde).
- **CONTRATO:** os Termos v3, Anexo II, item 6(iii), prometem às clínicas "manter registro das operações de tratamento".
  O item 12 deixa a clínica pedir provas uma vez por ano.

## Os dois papéis (já publicados; não se decide de novo aqui)

Política v7, seção 2, e Termos v3, Anexo II, item 1:

| Quem são os titulares | Papel da RXSync | Arquivo |
|---|---|---|
| Visitantes do site, quem pede demonstração ou faz o mini teste, clínicas e profissionais que contratam ou testam, seus representantes, responsáveis técnicos e usuários do painel | **controladora** | [controladora.md](controladora.md) |
| Pacientes e potenciais pacientes das clínicas | **operadora** (a clínica é a controladora) | [operadora.md](operadora.md) |

O que a RXSync promete e o que existe de prova: [promessas.md](promessas.md).
Os pontos jurídicos, decididos sem advogado em 26/10/2026 (DEC-167; rever com um advogado no futuro):
[pontos-juridicos.md](pontos-juridicos.md). Rotinas de incidente, de pedidos de titulares e do encarregado:
[rotinas.md](rotinas.md). Modelo do termo de confidencialidade para colaboradores (hoje só o Jean trata os dados):
[termo-confidencialidade.md](termo-confidencialidade.md).
A prospecção ativa deixou de existir em 01/12/2026 (DEC-224): o tratamento parou, a Política v26 não a descreve mais e os
dados saíram no `sql/112`, sem exportar (os contatos saem também das cópias da Hostinger em até 20 dias depois do Merge
do sql/112); o rascunho da Política v10 e o teste de balanceamento dela saíram (ver [controladora.md](controladora.md),
C15).
Demonstração por link: saiu em 13/11/2026 (DEC-214), com o teste de balanceamento dela; a Política v23 não a descreve
mais.
O lembrete do cadastro por e-mail (o CP-6, DEC-303) nunca foi ligado e saiu em 31/12/2026 (DEC-528), com o teste de balanceamento dele; a Política v45
não o descreve mais.
O andamento do contato da Maria com o lead (a C17, DEC-341) tem o teste de balanceamento dele em
[lead-maria-balanceamento.md](lead-maria-balanceamento.md).

## Onde o código foge do que foi publicado

Pontos em que o código trata dados de um jeito que a Política ou os Termos não descrevem. Cada um tem Issue.

1. **Registro de uso da demonstração (datalog).** A RXSync, como controladora, registra IP, aparelho, sessões, telas e
   perguntas digitadas de uma pessoa identificada (o antigo cliente Enterprise). **Resolvido:** a Política descreveu o registro da v18 à v24, com o IP só resumido e o registro apagado 90 dias depois do último uso (`sql/059`, DEC-134; #99 fechada). **Encerrado em 30/11/2026 (DEC-221, #267):** a página saiu do site e da Política (v25), o workflow 42 saiu e as tabelas `demo_*` saíram no `sql/107`, sem exportar os dados; o tratamento não existe mais.
2. **Execuções do n8n** (resolvido em 22/10/2026, #98). Nenhum workflow guarda as execuções que dão certo (#185, DEC-134);
   as com erro ficam 7 dias (`EXECUTIONS_DATA_PRUNE=true`, `EXECUTIONS_DATA_MAX_AGE=168`, no Dokploy, J-39); a Política
   v18 (seção 8) diz o prazo.
3. **Fornecedores fora da lista** (BrasilAPI, sslip.io, unpkg, Tailwind, Anthropic) e a Meta listada como suboperadora
   sem contrato, com WhatsApp não oficial (#104). O sslip.io fica como fornecedor com risco aceito pelo Jean
   (DEC-052: o n8n fica no `…sslip.io` em definitivo). Desde a Política v18 a lista cita a BrasilAPI e o sslip.io, e as fontes e bibliotecas ficam no próprio site (DEC-117); a #104 está fechada.
4. **Pedidos de demonstração e chat do site.** Desde a Política v9, o pedido tem prazo de 180 dias: fica só em
   `pedidos_demonstracao` (Central RXSync), apagada nesse prazo pelo 03; a Central › Avisos recebe só um aviso sem dados e o 41
   não guarda execuções que dão certo (DEC-061). O chat do site no Chatwoot saiu do site (DEC-288, Política v38): o chat do site é o da Maria (DEC-266), e a caixa do Chatwoot foi apagada pelo Jean em 12/12/2026 (DEC-358).
5. **Cadastro da clínica.** A Política diz "durante o contrato e, depois dele, pelo prazo necessário (em regra, 5
   anos)". O `cadastro` nunca é apagado por nenhuma rotina, nem depois desse prazo. **Decidido sem advogado em
   26/10/2026 (DEC-168):** 5 anos do fim do contrato ou do teste, saem os dados pessoais e ficam o código, as datas, o
   plano e os aceites; a rotina é do `sql/065` (workflow 03, #190 fechada).
6. **Ambiente de testes.** A clínica de teste e as tabelas da demo estão no banco de produção (DEC-020, DEC-050); a
   promessa de produção separada de testes saiu dos Termos na v7 (DEC-151).

## Como manter

- Função nova que trata dado pessoal: o PR acrescenta a linha em `controladora.md` ou `operadora.md` (regra do mapa,
  DEC-008).
- Fornecedor novo: entra aqui, na Política (seção 6) e, se tratar dado de paciente, no Anexo II, item 9 (30 dias de aviso
  às clínicas).
- Revisão completa uma vez por ano, ou quando uma clínica pedir provas (Anexo II, item 12).
