# Auditorias

Auditorias de código e de dados da RXSync e o cruzamento de cada uma com o que entrou depois (DEC-118). Nada daqui vai
para o `rxsync`, que é público.

**Como funciona:**
- A auditoria fica como veio, sem mudança (registro histórico).
- Os achados viram Issues **por grupo** (não uma Issue por achado), no modelo `pendencia.md`, e entram no índice da #89.
- Depois de cada pacote que mexe nas áreas auditadas, o cruzamento é refeito: o que foi corrigido, o que continua, o que
  é novo.

| Data | Arquivo | Base | Achados | Cruzamento | Issues |
|---|---|---|---|---|---|
| 19/10/2026 | [2026-10-19-pente-fino.md](2026-10-19-pente-fino.md) | `rxsync-sistema` 10ae9da, `rxsync` 104ace5 | 59 (P1 3, P2 10, P3 27, P4 19) | [2026-10-20-cruzamento.md](2026-10-20-cruzamento.md) (base 4ea5e83): 0 corrigidos, 1 em parte, 58 continuam, 3 novos (N-01 a N-03) | #154 a #162; comentários na #71, #82, #91 e #148 |
