-- RXSync: tira de novo o apóstrofo da frente de CPF, CNPJ, telefone e número do WhatsApp no cadastro.
-- O 002 já tinha limpado, mas o workflow 23 (Conexão e go-live) não foi publicado junto e continuou
-- gravando o número do WhatsApp com apóstrofo. Este arquivo vai junto com a publicação dele.
-- Usado pelos workflows que leem o cadastro (20 a 25, 30 e 31): eles esperam só dígitos.
-- Pode rodar de novo sem problema: só mexe no que ainda começa com apóstrofo.

UPDATE cadastro SET representante_cpf = substr(representante_cpf, 2) WHERE representante_cpf LIKE '''%';  -- CPF do representante
UPDATE cadastro SET cnpj = substr(cnpj, 2) WHERE cnpj LIKE '''%';                                        -- CNPJ da clínica
UPDATE cadastro SET telefone = substr(telefone, 2) WHERE telefone LIKE '''%';                            -- telefone de contato
UPDATE cadastro SET numero_whatsapp = substr(numero_whatsapp, 2) WHERE numero_whatsapp LIKE '''%';       -- WhatsApp conectado no go-live
