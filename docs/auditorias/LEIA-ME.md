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
| 21/10/2026 | [2026-10-21-cruzamento.md](2026-10-21-cruzamento.md) (cruzamento depois dos pacotes 1 a 3; acréscimo de 22/10 com o catálogo de funcionalidades) | `rxsync-sistema` e819b4e, `rxsync` def6ed8 (acréscimo: b319696 e ed9f3d7) | 24 corrigidos, 1 em parte (M-07), 34 continuam; novos N-05 a N-10 (21/10) e N-11 a N-17 (22/10) | — | #167, #168, #169, #183, #184; comentários na #158 e na #160 |
| 22/10/2026 | [2026-10-22-cruzamento.md](2026-10-22-cruzamento.md) (cruzamento depois do #185 e do `rxsync` #76; acréscimo de 23/10) | `rxsync-sistema` 9241756, `rxsync` ed9f3d7 e o #76 | N-18 a N-32 (N-18 P2; o resto P3 e P4) | — | #157, #158, #162 fechadas; comentários na #71, #98, #101, #105 e #139 |
| 23/10/2026 | [2026-10-23-auditoria-completa.md](2026-10-23-auditoria-completa.md) (auditoria completa em 5 partes: código e testes, documentos, site e Enterprise, Política e Termos × código, Issues e plano; cópia da #189) | `rxsync-sistema` 1d6d585, `rxsync` 8ba566b, `rxsync-enterprise-evoluir` b6696cc | N-33 a N-76 | o plano de correção em 5 PRs está na #191 (PR 0, A, B, C e D); o que cada um corrigiu, nas páginas do mapa ("Saíram da lista") | #189, #191 |
| 26/10/2026 | [2026-10-26-pente-fino-rebranding.md](2026-10-26-pente-fino-rebranding.md) (pente fino dos documentos depois do rebranding, DEC-156; sem n8n nem banco) | `rxsync-sistema` 1ccde53, `rxsync` 060198f | P-01 a P-14, todos corrigidos no mesmo lote; 2 decisões do Jean (S14 e o nome "Painel de Configuração") | — | nenhuma (corrigido no PR do pente fino) |
| 26/10/2026 | [2026-10-26-landing-page.md](2026-10-26-landing-page.md) (a página inicial contra a P7, P8, P9 e P6, no celular) | `rxsync` d55c237, `rxsync-sistema` 630d58c | 3 frases corrigidas, 3 chamadas viraram 1, ordem e planos pela P7, 157 → 123 KB; 3 decisões do Jean | — | o que sobrou, na #203 |
| 27/10/2026 | [2026-10-27-pente-fino-semana.md](2026-10-27-pente-fino-semana.md) (a semana de ponta a ponta: painel, Central, demonstração, e-mails, página inicial e a rodada de 27/10; testes no Chrome e no WebKit) | `rxsync-sistema` 31c484c, `rxsync` c68adf9 | 1 problema (a exclusão do paciente não apagava os chamados de "Precisa de você"), corrigido no `sql/069`; 6 falhas do próprio teste no WebKit, explicadas | — | nenhuma (corrigido no PR do pente fino) |
| 27/10/2026 | [2026-10-27-telas-celular.md](2026-10-27-telas-celular.md) (todas as páginas do site no Android de 360 a 412 px, com a letra de 130% e o escurecimento automático, no iPhone, no iPad e no computador) | `rxsync` c68adf9, `rxsync-sistema` 88a6c1a | 6 problemas (o topo cortado do print do S26, a letra maior, os Termos, o 404, o escuro forçado e o gráfico da Central), todos corrigidos | — | nenhuma (corrigido no `rxsync` #90) |
| 27/10/2026 | [2026-10-27-emails-escuro-teclado.md](2026-10-27-emails-escuro-teclado.md) (os 34 e-mails no Gmail e no Outlook do celular, o escuro escolhido na Central, o painel como app da Tela de Início e o teclado aberto nos formulários) | `rxsync-sistema` b122385, `rxsync` 61cff4b | 2 problemas no painel como app (a conversa do assistente embaixo da barra do iPhone e o trilho embaixo do entalhe com o celular deitado), corrigidos; e-mails, escuro e teclado ok | — | nenhuma (corrigido no `rxsync` #91) |
