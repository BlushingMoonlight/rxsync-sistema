-- RXSync: Política de Privacidade v17 publicada (demonstração por link, DEC-125).
-- O que é: liga a chave demo_politica_v17 (só por SQL). Com ela SIM, a chave demo_links pode ser ligada pela Central
--   (Ajustes da Central › Demonstrações › "Links de demonstração", nível 2); até lá, todo link mostra "não está mais ativo".
--   Este SQL NÃO liga a demo_links: os links continuam fechados até o Jean ligar pela Central.
-- Só entra depois do PR do site com a demonstração (demo/clinica/) e a Política v17 publicado no GitHub Pages, e com o
--   teste de balanceamento (docs/lgpd/demonstracao-balanceamento.md) aprovado pelo Jean no Merge deste PR.
-- Quem usa: workflow 04 (rx_central, ligar_chave da demo_links); workflow 43 (rx_demonstracao_site lê a demo_links).
-- Pode rodar de novo sem problema: só muda a chave se ainda não estiver SIM.
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

UPDATE central_config SET valor = 'SIM', atualizado_em = now() WHERE chave = 'demo_politica_v17' AND valor IS DISTINCT FROM 'SIM';
