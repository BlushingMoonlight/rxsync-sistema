# A cópia do banco e a volta

Uma cópia do banco `rxsync` e do banco do n8n **a cada 2 dias**, feita por um contêiner ao lado do Postgres (DEC-511 e DEC-512). O código
é o [`instalacao/copia.sh`](../instalacao/copia.sh) e os `sql/289` e `sql/292`. Os testes: `node scripts/testar_copia.mjs` (roda na CI) e, com o Docker de
verdade, `node scripts/testar_copia_docker.mjs` (à mão, quando o trecho do Compose mudar).

**Onde mora:** no projeto `rxsync` do Dokploy, serviço `n8n`, junto do `rxsync-pg` e do `rxsync-n8n`, desde 30/12/2026. As cópias feitas antes
ficaram na pasta do serviço antigo e saem com ele, em até 10 dias.

## Como funciona

```mermaid
flowchart LR
  D[Compose do Dokploy<br/>o trecho da cópia] -->|traz o copia.sh| S[contêiner rxsync-copia<br/>roda de hora em hora]
  S -->|pg_dump, pela rede do projeto| R[(rxsync-pg)]
  S -->|a cada hora| L[apagados.tsv<br/>só códigos, 40 dias]
  S -->|a cada 2 dias| C[rxsync-AAAAMMDD.dump<br/>n8n-AAAAMMDD.dump]
  L --- V[(pasta ../files/rxsync-copias<br/>/copias)]
  C --- V
  S -->|sinal, boa ou falha| B[(copias_banco)]
  W[44, a cada minuto] -->|rx_copia_aviso| B
  W -->|atrasou ou parou| A[02: Alertas na Central e<br/>e-mail de emergência do 01<br/>um por dia]
```

- **Quando:** a tarefa roda de hora em hora e só copia quando a última cópia tem 2 dias. A que falhou tenta de novo na hora seguinte.
  O dia é o de Brasília. **Nunca é diária:** a Cláusula 6.5 dos Termos v19 diz "Não há cópia diária", e isso continua verdade.
- **O que entra:** o banco `rxsync` inteiro e o do n8n sem as execuções (elas podem ter dado de paciente e se apagam em 7 dias).
- **Guarda:** 8 dias, contados pelo nome do arquivo, mesmo que a cópia nova falhe. Somados aos até 20 dias das cópias da Hostinger, que levam
  esta pasta junto, cabem nos 30 dias da Política (seção 8) e da Cláusula 19.3.
- **Cópia boa:** o arquivo só ganha o nome de cópia depois de terminar e de ser lido inteiro. O `pg_dump` é o do contêiner, da mesma
  imagem do banco. Precisa sobrar no disco o tamanho dos bancos e mais 2 GB; sem isso, nem
  a cópia nem a volta começam.
- **Acesso:** os arquivos (0600) e a pasta (0700) são só do root. O `rxsync-copia` entra no banco com a mesma variável de senha que o Postgres e o
  n8n já usam no Compose; nenhuma senha nova.
- **Sem atrapalhar:** até meia CPU e 256 MB. Se ele falha ou para, o Postgres e o n8n seguem; se o banco reinicia ou é recriado, ele espera e
  volta sozinho. Parado no meio, não deixa cópia pela metade, e o banco da prova é apagado na hora ou na rodada seguinte.
- **Log:** só o resultado e as contagens; o erro do Postgres, que pode citar uma linha do banco, fica de fora. Para vê-lo, rode a tarefa à mão no
  terminal do `rxsync-copia`: `sh /copia.sh`.
- **Aviso:** em Alertas na Central e pelo e-mail de emergência do 01 (DEC-520), um por dia, se a última cópia boa passou de 60 horas (com o motivo), se a
  tarefa não dá sinal há 6 horas, se a prova da volta falhou (até uma prova passar) ou se um banco de uma volta ficou esquecido por 7 dias (com o nome dele). Antes da primeira rodada, nada avisa.

## Quem foi apagado não volta

A volta apaga de novo, antes de o banco ser usado, cada paciente (`pacientes_exclusoes`) e cada clínica (`clinicas_exclusoes`) apagados depois
da cópia (`rx_copia_tirar`), também o paciente que tinha sido juntado ao que se apagou. A lista vem do banco atual; se ele não responde, do `apagados.tsv`, de até 1 hora antes. A clínica volta como
"Excluir agora", e o 31 termina. Se a clínica foi apagada antes da cópia e voltou com dados novos, eles ficam.

O que as rotinas apagam por prazo sai de novo sozinho, na primeira rodada delas.

## O que a volta não resolve

- O que foi registrado depois da cópia se perde: até 2 dias.
- Voltam também ao que eram, desses 2 dias. Confira e refaça:
  - a pessoa da equipe removida do painel e o contato de lead apagado a pedido;
  - as chaves e os tokens trocados (`config_segredos`, a chave do Asaas e a da API de cada clínica): vale o valor de agora, não o que voltou;
  - o documento que a clínica apagou;
  - o número de WhatsApp trocado e a caixa dele: a clínica precisa conectar de novo ou ter o número corrigido;
  - **a clínica que pediu para sair e voltou a contratar depois da cópia aparece como "Excluir agora":** corrija a situação dela **antes** de
    religar o 31, que terminaria a exclusão no WhatsApp e no Chatwoot.
- **A clínica que assinou depois da cópia fica sem a assinatura no banco**, e religar a cobrança criaria uma segunda no Asaas.
- O lembrete e a cobrança enviados depois da cópia aparecem como não enviados e sairiam de novo.
- A cópia mora no mesmo servidor. Se a máquina inteira se perder, vale a cópia semanal da Hostinger: a lista dos apagados volta velha junto, e
  a exclusão feita depois daquele dia precisa ser refeita.
- As credenciais do n8n voltam criptografadas: só abrem com a mesma `N8N_ENCRYPTION_KEY`.

## Ligar, mudar e desfazer

Tudo pelo Compose do serviço `n8n` (feito a partir do modelo "n8n with Postgres"), sem comando e sem parar o sistema. O trecho é o
[`instalacao/copia.compose.yml`](../instalacao/copia.compose.yml), gerado do `copia.sh` por `node scripts/copia_compose.mjs --gravar`
(o `verificar.mjs` confere que os dois batem).

**Ligar**

1. Guarde o Compose de agora. Confira nele: o tipo é "docker-compose"; o `rxsync-pg` usa `postgres:17-alpine` e as variáveis `POSTGRES_USER`,
   `POSTGRES_PASSWORD` e `POSTGRES_DB`; e o n8n entra no banco com essas mesmas (é a prova de que a senha vale).
2. Cole o arquivo inteiro **logo antes da linha `volumes:`** do fim (a que começa na primeira coluna), sem mudar mais nada. "Save" e "Deploy".
3. No log do `rxsync-copia`, em poucos minutos: "Cópia feita" e "A volta funciona". A primeira cópia boa é provada sozinha, uma vez; se a prova
   falhar, sai o aviso em Alertas, e a cópia seguinte é provada também.
4. Os contêineres `rxsync-pg` e `rxsync-n8n` continuam com o mesmo id. Eles só seriam recriados por outro motivo, que já valeria para qualquer Deploy:
   a opção de baixar as imagens ligada, uma imagem `17-alpine` mais nova já baixada no servidor ou o Dokploy atualizado desde o último Deploy.
   Nesse caso o banco para por cerca de 1 minuto, sem perder nada.

**Mudou o `copia.sh`:** troque o trecho inteiro, do COMEÇO ao FIM, pelo arquivo novo, e "Deploy". Só o `rxsync-copia` é recriado. O mesmo se
a versão do Postgres subir: a imagem do trecho acompanha a do `rxsync-pg`.

**Desfazer:** tire do COMEÇO ao FIM, com as duas linhas, e "Deploy". O Compose volta a ser o de antes, letra por letra; o `rxsync-copia` some, e o
Postgres e o n8n nem reiniciam. As cópias ficam na pasta, **e sem a tarefa ninguém as apaga no prazo**. Se for para não ter mais a cópia:
antes de tirar o trecho, no terminal do `rxsync-copia`, `rm -f /copias/*.dump /copias/apagados.tsv /copias/.prova`; e, no do `rxsync-pg`, apague a linha da
`copias_banco`, para o 44 não avisar que a tarefa parou.

**Nunca apague o serviço no Dokploy** com cópia que se queira guardar: a pasta `../files` vai junto.

**Nunca ligue o "Web Server Backup" do Dokploy** sem tirar antes essa pasta dele: ele copia a `/etc/dokploy` inteira, com as cópias do banco dentro.

## É uma adaptação: o jeito oficial e como trocar

- **Por que é adaptação:** o conector do Dokploy não tem Schedules nem terminal. Por isso a tarefa roda num contêiner próprio, com o relógio dele.
- **O jeito oficial:** Schedules do Dokploy, com o mesmo `copia.sh`.
- **Quando o conector tiver Schedules**, sem perder as cópias (elas ficam na mesma pasta), à noite, porque o banco para por cerca de 1 minuto:
  1. Tire o trecho, do COMEÇO ao FIM, e ponha no `rxsync-pg` o volume `../files/rxsync-copias:/copias`.
  2. Entregue o `copia.sh` nessa pasta (`/copias/copia.sh`), por um File Mount do Dokploy, e "Deploy".
  3. Crie a tarefa: Service `rxsync-pg`, `23 * * * *`, Shell `sh`, Command `CALADO=1 sh /copias/copia.sh`. Rode uma vez e, depois,
     `CALADO=1 sh /copias/copia.sh provar`.
  4. No mesmo PR: saem o trecho, o `scripts/copia_compose.mjs`, o `scripts/testar_copia_docker.mjs` e o `laco` do `copia.sh`.

## Voltar uma cópia

Nunca às pressas e nunca o Jean sozinho: com o orquestrador, nesta ordem. `sh …` é no terminal do contêiner `rxsync-copia` (sem Deploy no meio).

1. `sh /copia.sh listar`: as cópias que existem.
2. `sh /copia.sh voltar` (ou `voltar 20261231`): põe a cópia num banco novo e mostra os números dela e os de agora. O atual não muda.
   Se aparecer "ATENÇÃO", o banco atual tem uma permissão ou um ajuste que não veio: refaça antes de seguir.
3. **No n8n, desligue os 14 que cobram ou mandam algo para fora por agenda ou fila: 11, 12, 13, 14, 21, 23, 25, 27, 28, 30, 31, 32, 44 e 47.**
   Anote os que já estavam desligados.
   - **À clínica e ao paciente:** 11 (lembretes, vagas e pesquisa), 12 (pendência do Reservio), 13 (o resumo do dia), 14 (relacionamento), 21 (o
     e-mail do link), 23 (no ar e WhatsApp caído; também desconecta número), 25 (o teste, que também apaga dados), 28 (a fila de mensagens) e 47
     (põe na fila da Maria a conta que não conectou o WhatsApp).
   - **Cobrança:** 30, 31 (que também apaga dados) e 32.
   - **A outro sistema:** 27 (os avisos ao sistema da clínica) e 44 (a Maria).
   - **Enquanto isso:** a clínica não conecta o WhatsApp nem usa o assistente de gestão, e o Reservio não sincroniza. Faça à noite.
   - **Ficam ligados:** 01, 02, 03, 05, 09 e 41, que por agenda só avisam a equipe, leem ou limpam; e os que só agem quando alguém pede.
4. `sh /copia.sh usar rxsync_volta_…`, com o nome que apareceu: troca os dois bancos. O n8n reconecta sozinho, com a mesma
   credencial. O de antes fica guardado como `rxsync_antes_…`. Se a troca for interrompida, rode o mesmo comando de novo: ela recomeça.
5. No GitHub, rode a Action "Publicar no banco e no n8n", **sem marcar "todos"** (marcado, ela religa tudo): aplica os SQL que entraram
   depois da cópia. Confira que os do passo 3 continuam desligados.
6. **O Asaas, com a cobrança ainda desligada:** compare as assinaturas e os pagamentos com o banco pela referência externa (o código da
   clínica, `CLI-…`, ou `taxa:CLI-…`). A que só está no Asaas é de depois da cópia: grave no cadastro dela o que existe lá, em vez de criar outra.
7. Refaça o que voltou ao que era (a lista de cima), a clínica em "Excluir agora" primeiro.
8. Religue os 14 do passo 3, menos os que já estavam desligados. Antes, veja o que voltou esperando nas filas (`api_envios`, `avisos_saida` e
   `maria_saida`): pode já ter saído, e religar manda de novo. Depois, confira no Asaas se a fila do webhook não ficou parada.
9. Conferido o sistema, em até 7 dias: `sh /copia.sh apagar rxsync_antes_…`. É o banco de antes que mostra o que entrou depois da cópia.

Num Postgres novo, crie antes os usuários `rxsync_n8n` e `rx_leitura`. O banco do n8n volta com o `pg_restore` do arquivo `n8n-…`, com o n8n
parado; os workflows estão também no git.

## Por que não os outros jeitos

- **O contêiner da cópia dentro da rede do Postgres (`network_mode: service:rxsync-pg`), sem senha:** quando o Postgres reinicia, ele fica preso na
  rede antiga; e, num Compose com o "Isolated Deployment" do Dokploy, o Deploy inteiro é recusado, porque o Dokploy põe uma rede em cada serviço.
- **O volume com nome:** pede uma linha em outro lugar do Compose, e o trecho deixaria de ser um bloco só. A pasta `../files` é a do Dokploy.
- **Backups e Volume Backups do Dokploy:** só mandam para um destino S3, que seria conta nova e dado de paciente em mais um fornecedor. O
  Volume Backups ainda copia os arquivos do banco: ou para o banco, ou arrisca uma cópia torta.
- **Pelo n8n ou pelo GitHub:** os dados sairiam do servidor, ou o n8n precisaria do superusuário do banco.
- **Chatwoot e Evolution ficam de fora**, na cópia semanal da Hostinger. No Chatwoot estão as conversas, e lá não há lista de quem foi
  apagado: a conversa voltaria. Na Evolution, a sessão antiga do WhatsApp pode pedir o QR de novo: a cópia pouparia pouco.
