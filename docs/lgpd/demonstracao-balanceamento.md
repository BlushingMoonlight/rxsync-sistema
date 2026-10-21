# Demonstração por link: teste de balanceamento do legítimo interesse (APROVADO NO MERGE DO `sql/057`)

> **Aprovado pelo Jean (encarregado) ao fazer o Merge do PR do `sql/057`.** Não é parecer. Revisão jurídica: não feita.
> Montado a partir do plano aprovado em 21/10/2026, do `sql/056` e do workflow 43 (DEC-125), no molde do
> [teste da prospecção](prospeccao-balanceamento.md). Base: LGPD, art. 7º, IX, e art. 10; guia da ANPD sobre legítimo
> interesse (**conferir a versão oficial**).
> Os links só abrem com a chave `demo_links` ligada, e ela só liga depois da Política de Privacidade v17 publicada
> (chave `demo_politica_v17`, só por SQL), que o `sql/057` liga. A Política v17 (seção 3.2) descreve este tratamento.

## 0. O tratamento em uma frase

A RXSync cria, na Central, um link de demonstração para um médico ou uma clínica que já conversa com ela (ou que ela
vai abordar). O link abre o app e a central de exemplo com o nome e a cor da clínica e registra se foi aberto, o que
foi visto, o que foi marcado no escopo e se o médico pediu para conversar, para o Jean saber como continuar a conversa.

## 1. Finalidade legítima

- **Interesse da RXSync:** apresentar o próprio serviço a quem pode contratá-lo e entender o que interessa a cada
  clínica (contato comercial entre empresas, antes de um contrato).
- **É concreto e atual:** o link só existe para uma clínica com quem o Jean está conversando ou vai conversar, e só é
  mandado por ele, um a um (não há envio em massa).
- **É lícito:** não há proibição de mostrar o próprio produto e medir o interesse de quem o recebe.
- **Finalidades incluídas:** (a) mostrar a demonstração com o nome da clínica; (b) saber se ela foi aberta e o que
  interessou (telas, toques, perguntas nos chats de exemplo); (c) receber o escopo marcado e o pedido "Quero conversar";
  (d) avisar o Jean no Telegram para ele responder na hora certa.
- **Fora:** decisão automática sobre o médico, venda ou repasse dos dados, uso em outra campanha, perfil fora desta
  conversa comercial.

## 2. Necessidade (só o mínimo)

| Dado | Por que é necessário | O que NÃO guardamos |
|---|---|---|
| Nome da clínica, "Dr./Dra." e nome do médico, especialidade, cidade (opcional), cor | Personalizar a demonstração e o escopo; o Jean saber de quem é o link | Telefone, e-mail, CPF, CRM, endereço |
| Anotação do Jean e a mensagem do WhatsApp | Lembrar o contexto da conversa (só a Central vê) | — |
| Código do lead da prospecção (PX-…), opcional | Ligar a demonstração ao contato que já existe | O telefone do lead (fica só na prospecção) |
| Visita: códigos aleatórios do aparelho e da aba, início e fim, tipo de aparelho e família do navegador | Saber se abriu, quantas vezes e em quantos aparelhos | O navegador completo (user agent) e o modelo do aparelho |
| Resumo do IP (md5 com sal) | Os limites contra abuso (visitas por IP, códigos errados por hora) | O IP |
| Eventos: página, tela, ação, segundos na tela e o texto do botão tocado | Saber o que interessou | Movimento do mouse, teclas, gravação de tela |
| Perguntas digitadas nos chats de exemplo e o texto do "Quero conversar" | Saber a dúvida e responder | — (a página pede para não escrever dado de paciente) |
| Escolhas do escopo (quero, não preciso, dúvida) e as anotações | O escopo que o médico montou | — |

## 3. Balanceamento (expectativa do titular, riscos e salvaguardas)

**Quem é o titular:** o médico (pessoa natural) e, às vezes, a clínica com o nome dele. Quem abre o link pode ser outra
pessoa da clínica (secretária, sócio): o registro é por aparelho, sem identificar quem tocou.

**Expectativa razoável:** quem recebe um link de demonstração do fornecedor, com o nome da própria clínica, espera que o
fornecedor saiba que ele abriu e o que marcou no escopo para mandar a ele. Pode não esperar que as telas e os toques
fiquem registrados um a um.

**Riscos para o titular:** sensação de vigilância ("sabem tudo o que eu toquei"); um link repassado ou vazado mostrar o
nome da clínica a outra pessoa; dado de paciente escrito num chat de exemplo; o registro guardado tempo demais; o nome do
médico circular no Telegram.

**Salvaguardas (no banco e no workflow 43, DEC-125):**

1. **Transparência:** a página de entrada avisa que a demonstração registra o uso (telas, toques e o que for escrito)
   para a RXSync entender o que interessou, com o link para a Política v17, que descreve isto com estas palavras.
2. **Sem dado de paciente:** a demonstração usa só pacientes fictícios; os chats de exemplo não chamam IA nenhuma (a
   resposta é pronta) e avisam para não escrever dado de paciente. O texto fica só no banco da RXSync.
3. **Código difícil de adivinhar:** 16 letras sorteadas (cerca de 73 bits); 30 códigos errados por IP por hora travam
   aquele IP. O link inexistente, desativado ou vencido dá a mesma resposta ("não está mais ativo"), sem dizer de quem é.
4. **O site recebe só o que aparece na tela** (clínica, médico, especialidade, cidade, cor e o escopo marcado), nunca a
   anotação, a mensagem, o lead nem o uso. O `verificar.mjs` confere.
5. **Validade:** 60 dias por padrão (o Jean muda, até 365); desativar é um toque na Central; apagar o link apaga todo o
   uso dele.
6. **Telegram sem o médico:** o aviso leva só o nome da clínica e o número do link (DEM-N), nunca o nome do médico, o
   código nem o texto que ele escreveu. O `verificar.mjs` confere.
7. **Limites:** 50 visitas novas por IP por dia, 600 eventos por visita, 5.000 por link por dia e 50 por envio; "Quero
   conversar" avisa no máximo 1 vez a cada 6 horas; o escopo, 1 vez a cada 10 minutos.
8. **Prazos, apagados sozinhos (workflow 03):** o uso (visitas, eventos, escopo e envios) 180 dias depois do último acesso
   (ou da criação, se nunca abriu); o link inteiro quando também já venceu há 180 dias; os contadores de código errado
   em 2 horas.
9. **Sem cópias:** o workflow 43 não guarda execuções; o IP vira resumo antes de gravar; a Central mostra só os 6
   primeiros caracteres do código do aparelho.
10. **"Ver como o médico vê"** (Central): um código de 15 minutos, guardado só como resumo, que abre a demonstração sem
    registrar nada e sem avisar.
11. **Canal do titular:** contato@rxsync.com.br, assunto "Privacidade", para saber o que foi registrado e pedir para
    apagar (o Jean apaga o link na Central, nível 3).

## 4. Conclusão

- [x] O interesse é legítimo e não prevalecem os direitos do titular, com as salvaguardas acima.
- [ ] Revisado pelo jurídico. **Revisão jurídica: não feita.**
- [x] Revisão a cada 12 meses ou quando a demonstração mudar (novo dado, novo fornecedor, IA de verdade nos chats).

Assinado: **Jean Duarte Cavalheiro** (encarregado), ao fazer o Merge do PR do `sql/057` (a data é a do Merge). Depois
disso, a `demo_links` pode ser ligada pela Central (nível 2).
