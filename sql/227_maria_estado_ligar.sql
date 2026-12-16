SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';
-- =====================================================================================================================
-- sql/227 · A consulta do estado pela Maria liga (DEC-413, o passo de ligar da DEC-410): a chave maria_estado da
--   central_config passa a SIM.
-- O que é: com a chave ligada, o workflow 49 (POST /webhook/maria/estado) deixa de responder 503 a todos e a
--   rx_maria_estado_pedido (sql/225) passa a conferir a chave de leitura e a responder pela rx_maria_estado, só leitura e
--   com os campos fixos. Nenhuma função muda; a descrição da chave na central_config passa a dizer quando ela ligou.
-- Só entra depois de: o sql/225 e o workflow 49 (o #529), a chave de leitura criada pelo Jean
--   (rx_maria_estado_chave_nova, 16/12/2026) e o lado da Maria pronto e desligado (marialuisa-sistema#260 e o PR da
--   credencial). A Política v40 já cobre esses fatos: a seção 5 diz que a assistente virtual recebe, durante o contrato,
--   a etapa da implantação, o fim do teste, a conexão do WhatsApp e os dias de atraso da mensalidade. Depois do Merge, o
--   Jean liga pela Maria ("liga rxsync.estado").
-- Quem usa: o workflow 49, sem mudar nó (pela função do sql/225).
-- Pode rodar de novo: sim (o mesmo UPDATE). Desligar é outro PR, com a chave vazia de novo (a Maria recebe 503 e segue
--   como antes, sem supor nada).
-- =====================================================================================================================

UPDATE central_config
   SET valor = 'SIM',
       descricao = 'A consulta do estado pela Maria (workflow 49, POST /webhook/maria/estado): vazio = desligada (tudo recebe 503); SIM = liga. Ligada pelo sql/227 (DEC-413), depois da chave de leitura e do lado da Maria (marialuisa-sistema#260); desligar é outro PR, só por SQL'
 WHERE chave = 'maria_estado';
