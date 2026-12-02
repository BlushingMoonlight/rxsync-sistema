# Rotinas de LGPD da RXSync (incidente, pedidos de titulares e encarregado)

> Escritas em 27/10/2026 para cumprir, sem mudar a Política v19 nem os Termos v7, os pontos 8, 9 e 10 do
> [`pontos-juridicos.md`](pontos-juridicos.md). Decididas sem advogado em 26/10/2026; rever com um advogado no futuro
> (DEC-167). Hoje só o Jean (encarregado) trata os dados: cada passo abaixo é dele. Nada aqui é parecer; conferir os
> artigos e as resoluções no texto oficial.
>
> Nunca escreva neste repositório o conteúdo de um pedido, o nome de um paciente ou dados de um incidente: o registro
> fica num lugar só do Jean (por exemplo, uma nota protegida por senha no iPad), e aqui só o modelo.

## 1. Incidente de segurança (Termos, Cláusula 13.4; Anexo II, item 11; LGPD, art. 48)

**O que é:** acesso indevido, vazamento, perda ou alteração de dados pessoais (de pacientes, das clínicas ou da própria
RXSync). Exemplos: uma credencial vazada (token, chave, senha), um painel aberto por quem não devia, um e-mail com dados
mandado para a pessoa errada, um servidor invadido.

**Quem detecta:** qualquer aviso da Central › Avisos (Alertas: tentativas recusadas no 00 e no 02, entradas na Central, assinatura
errada no 10), uma clínica, um paciente ou o próprio Jean.

**Passo a passo (o Jean decide e faz):**
1. **Conter na hora:** trocar a credencial envolvida (roteiros no README e na #94), desligar a chave da Central que
   dá acesso, encerrar as sessões (Central › Clientes › (a clínica) › Ações, "Encerrar todos os acessos"), pausar o workflow afetado.
2. **Anotar** no registro do Jean: quando foi visto, o que aconteceu, quais clínicas e que tipo de dado, o que foi feito.
3. **Confirmar** se houve dado pessoal envolvido. A partir da confirmação, contam os prazos abaixo.
4. **Avisar cada clínica afetada em até 24 horas** da confirmação (Cláusula 13.4), por e-mail, com: o que aconteceu, que
   dados, quantos pacientes (se souber), o que já foi feito e o contato do encarregado. A clínica é a controladora dos
   dados dos pacientes e decide se comunica a ANPD e os pacientes.
5. **Comunicar a ANPD e os titulares** quando a RXSync for a controladora (dados das clínicas e do site) e o
   incidente puder causar risco ou dano relevante, pelo formulário da ANPD, no prazo da Resolução CD/ANPD nº 15/2024
   (conferir o prazo no texto oficial).
6. **Depois:** anotar a causa e o que mudou para não repetir; se a correção for no código, um PR com o achado.

**Modelo do aviso à clínica (e-mail):**
> Assunto: Aviso de incidente de segurança na RXSync
>
> Olá, [nome do responsável]. Em [data], confirmamos [o que aconteceu, em uma frase]. Os dados envolvidos foram [tipo de
> dado], de [quantidade ou "não sabemos ainda"] pacientes da sua clínica. Já fizemos: [medidas]. Como a clínica é a
> controladora desses dados, cabe a ela avaliar a comunicação à ANPD e aos pacientes; nós ajudamos com o que precisar.
> Encarregado: contato@rxsync.com.br (assunto "Privacidade").

## 2. Pedidos de titulares (Política, seção 11; Anexo II, item 6(iv); LGPD, arts. 18 e 19)

**Por onde chega:** contato@rxsync.com.br com o assunto "Privacidade" (Política, seção 11), ou por qualquer outro canal
(o Jean encaminha para lá). O Jean lê o `contato@` direto no Resend, onde ele entra sempre; a Central só mostra o
aviso "Chegou e-mail de alguém @dominio" (DEC-230). Ele responde pelo próprio e-mail.

**Passo a passo:**
1. **Anotar** no registro do Jean: a data, quem pediu, o que pediu, e o prazo.
2. **Quem é o titular?**
   - **Paciente de uma clínica** (a clínica é a controladora): encaminhar o pedido à clínica **em até 5 dias úteis**
     (Anexo II, item 6(iv)) e responder ao paciente que o pedido foi encaminhado. Ajudar a clínica com o que ela pedir
     (ex.: a exclusão pelo painel, em Pacientes › (o paciente), "Excluir a pedido do paciente (LGPD)", que deixa só o registro da exclusão; os dados
     pelo "Baixar meus dados").
   - **Pessoa da clínica ou visitante do site** (a RXSync é a controladora): responder **em até 15 dias** (Política,
     seção 11). Um contato da antiga prospecção (saiu em 01/12/2026, DEC-224): os dados dele saíram no `sql/112`, sem
     exportar; responder que apagamos tudo (as cópias de segurança da Hostinger somem em até 20 dias depois do Merge do
     sql/112).
3. **Confirmar a identidade** antes de mostrar ou apagar qualquer dado: responder só para o e-mail ou o WhatsApp que já
   está no cadastro; se o pedido vier de outro endereço, pedir que confirme pelo canal cadastrado. Nunca mandar dado de
   paciente por e-mail para quem não for a clínica.
4. **Fazer:** acesso (o que temos e de onde veio), correção, exclusão (no limite do que a lei manda guardar, como o
   registro do aceite).
5. **Responder** e anotar a data da resposta.

## 3. Encarregado (Política, seção 1; Resolução CD/ANPD nº 18/2024)

O Jean é o encarregado desde a Política v1. Modelo do ato de indicação, para o titular do CNPJ assinar, datar e guardar
fora do repositório (conferir o texto da Resolução CD/ANPD nº 18/2024 antes de usar):

> **Ato de indicação do encarregado pelo tratamento de dados pessoais**
>
> A empresa [razão social], CNPJ [número], indica como encarregado pelo tratamento de dados pessoais, nos termos do art.
> 41 da Lei nº 13.709/2018, [nome do encarregado], que atende pelo e-mail contato@rxsync.com.br (assunto
> "Privacidade"). O encarregado aceita a indicação e declara conhecer as atividades de tratamento da empresa.
>
> [cidade], [data]. Assinaturas: [titular do CNPJ] e [encarregado].

O conflito de interesses de quem é, ao mesmo tempo, fundador e encarregado fica anotado para o advogado (ponto 10).
