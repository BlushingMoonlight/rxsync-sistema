-- =====================================================================================================================
-- sql/243 · O áudio no GPT-Transcribe (DEC-434; decisão do Jean de 21/12/2026). O whisper-1 sai do ar em 26/02/2027.
-- O que é:
--   1) o preço do GPT-Transcribe na central_config, no padrão do sql/240 (ia_preco_<modelo>_minuto): 0,0045 dólar por
--      minuto de áudio. Fonte oficial de 21/12/2026: developers.openai.com/api/docs/models/gpt-transcribe. O preço do
--      whisper-1 fica, para as linhas da ia_uso de antes da troca;
--   2) o comentário da ia_uso.audio_segundos (de onde vêm os segundos agora).
-- Quem usa: o workflow 10 ("Registrar o uso (áudio)") e a Central › Métricas (a rx_ia_custo_mes lê o preço).
-- Não depende do sql/242 (o GPT-6 Luna), que pode entrar depois. Pode rodar de novo: sim. Apaga dado: não.
-- Revert: o do workflow 10; o preço pode ficar.
-- =====================================================================================================================
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '60s';

INSERT INTO central_config (chave, valor, descricao, fase, so_por_sql) VALUES
  ('ia_preco_gpt-transcribe_minuto', '0.0045', 'GPT-Transcribe (o áudio do 10): dólares por minuto de áudio (DEC-434)', 1, true)
ON CONFLICT (chave) DO NOTHING;

COMMENT ON COLUMN ia_uso.audio_segundos IS 'Segundos de áudio transcrito (o gpt-transcribe, como o whisper-1 antes, cobra por minuto): o usage.seconds da OpenAI ou, sem ele, a duração medida no arquivo pelo "Medir o áudio" do 10. 0 nos modelos de texto (sql/240, DEC-430; sql/243, DEC-434).';
