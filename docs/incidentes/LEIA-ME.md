# Incidentes

Para o Jean e para quem mexe no sistema: o registro de cada vez que a RXSync errou com uma clínica cliente de verdade, o
que aconteceu, a causa, o conserto e como saber que não volta. Um arquivo por incidente, com a data no nome
(`AAAA-MM-DD-assunto.md`), e uma DEC no `docs/decisoes.md`.

- **Sem dado de paciente.** Nem nome, nem telefone, nem horário de uma consulta ligado a uma pessoa: só contagens, horários
  soltos e códigos (o código da clínica, o número da consulta).
- **O que se sabe e o que não se sabe.** Número que não foi medido fica escrito como "a medir", com o jeito de medir.
- **Cada incidente termina com:** a causa, o conserto (os PRs e a ordem do Merge), a correção dos dados, o teste que prova,
  o que muda para as outras clínicas e o recado para a clínica.

| Data | Incidente | Clínica | DEC | Situação |
|---|---|---|---|---|
| 07/12/2026 | [A agenda do Reservio parada: lembretes de consultas que já não existiam](2026-12-07-reservio-agenda-parada.md) | CLI-904 | [DEC-311](../decisoes.md#dec-311), [DEC-312](../decisoes.md#dec-312), [DEC-313](../decisoes.md#dec-313) | o que sai consertado (`sql/158`, workflows 11 e 12); o que entra continuou e foi consertado em 08/12 (`sql/159`, workflow 12); a revisão independente de 08/12 consertada (`sql/160`, workflows 11 e 12); fecha com o critério de religar do registro (a contagem igual duas vezes, o número da clínica, os próximos 2 dias pelo banco e o teste com a clínica) |
