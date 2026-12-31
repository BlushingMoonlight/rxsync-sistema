# Aparecer no ChatGPT, no Gemini e no Perplexity (GEO)

Para o Jean. O que o site já faz para ser encontrado pelos assistentes de IA, o que fazer uma vez (Bing) e o que conferir
todo mês. Decisão: [DEC-210](decisoes.md#dec-210).

## O que o site já faz

- **`robots.txt`:** os buscadores (Googlebot, Bingbot, Applebot), as buscas dos assistentes (OAI-SearchBot, ChatGPT-User,
  PerplexityBot, Perplexity-User, Claude-SearchBot, Claude-User) e os robôs de treino (GPTBot, ClaudeBot, Google-Extended,
  Applebot-Extended, CCBot, Meta-ExternalAgent) estão escritos pelo nome, liberados. O Bytespider fica barrado. As
  páginas de uso (o painel, a Central, a contratação, a conexão do WhatsApp, a exclusão da conta e o
  formulário de configuração) ficam fora para todos.
- **`sitemap.xml`:** cada página com a data da última mudança. O `verificar_site.mjs` trava o PR que muda uma página sem
  mudar a data, e a página indexável que ficou fora do sitemap.
- **Aviso ao Bing (IndexNow):** quando uma página pública muda ou nasce, o site avisa o Bing sozinho depois do Merge
  (`rxsync` #309). O Google não usa esse aviso.
- **Dados estruturados da página inicial:** uma oferta para cada preço (mensal, anual em 12 vezes e anual à vista de
  cada plano, e a Implantação completa à parte), conferidas com o `precos_oficiais.json` a cada PR; e as Dúvidas
  (FAQPage), que começam por "O que é a RXSync?", "Para quem é?", "Quanto custa?" e "Como funciona?", com a resposta
  na primeira frase.
- **Guias:** cada um começa por uma frase que responde ao título (a mudança de texto vai num PR por guia).
- **O `llms.txt`:** o site tem (DEC-408, a pedido do Jean); ninguém espera efeito. **Não fazemos:** texto escondido, página
  feita só para robô ou qualquer outro truque.

## Uma vez só: o Bing Webmaster Tools

O Copilot usa o índice do Bing, e o ChatGPT também se apoia nele. O site já está no Google Search Console; o Bing copia
de lá.

1. No iPad, abra bing.com/webmasters e entre com a sua conta Microsoft (a mesma do Outlook ou do Hotmail; se não tiver,
   crie uma).
2. Na primeira tela, toque em "Importar" no quadro "Importar seus sites do Google Search Console".
3. Toque em "Continuar" e entre com a conta Google do Search Console. Autorize o acesso.
4. Marque rxsync.com.br e toque em "Importar".
5. Em "Sitemaps", no menu à esquerda, confira que aparece `https://rxsync.com.br/sitemap.xml`. Se não aparecer, toque
   em "Enviar sitemap" e cole esse endereço.

Leva alguns dias para o Bing ler as páginas. Depois, em "Pesquisar desempenho", aparecem as buscas que mostraram o site.

## Todo mês: as 8 perguntas

Abra o ChatGPT, o Gemini e o Perplexity, sem entrar na conta (ou numa conversa nova), e faça estas perguntas. Anote, para
cada uma e em cada assistente, **sim ou não** (a RXSync aparece?) e **o link citado**, se houver.

1. "secretária virtual WhatsApp para clínica"
2. "assistente de IA que marca consulta no WhatsApp"
3. "como reduzir faltas no consultório com lembrete no WhatsApp"
4. "IA no WhatsApp da clínica pode, pelo CFM?"
5. "quanto custa uma assistente virtual para clínica"
6. "alternativa a secretária para responder WhatsApp de consultório"
7. "agendamento automático pelo WhatsApp para dentista"
8. "o que é a RXSync"

Um modelo de anotação (copie para as Notas):

| Mês | Pergunta | ChatGPT | Gemini | Perplexity | Link citado |
|---|---|---|---|---|---|
| nov/2026 | 1 | não | não | sim | /guias/paciente-sem-resposta-whatsapp/ |

Se uma resposta disser algo errado sobre a RXSync (preço, plano, o que ela faz), anote e me mande: quase sempre é uma
página do site que precisa dizer aquilo mais claro.

## No Analytics: as visitas que vêm desses chats

Ver uma vez:

1. No Google Analytics, abra Relatórios › Aquisição › Aquisição de tráfego.
2. Troque a primeira coluna para "Origem/mídia da sessão".
3. Na busca da tabela, procure por cada uma destas origens: `chatgpt.com`, `perplexity.ai`, `gemini.google.com`,
   `copilot.microsoft.com` e `claude.ai`.

Para não refazer a busca todo mês, crie o canal "IA" uma vez só:

1. Toque em Administrador (a engrenagem, embaixo à esquerda) › Exibição de dados › Grupos de canais.
2. Toque em "Criar novo grupo de canais" e dê o nome "Canais com IA".
3. Toque em "Adicionar novo canal", com o nome "IA", e a condição "Origem da sessão" › "corresponde à regex" ›
   `chatgpt\.com|perplexity\.ai|gemini\.google\.com|copilot\.microsoft\.com|claude\.ai`.
4. Salve o canal e arraste "IA" para o **topo** da lista (o Analytics usa o primeiro canal que bate; embaixo, essas
   visitas iam cair em "Referência").
5. Salve o grupo. Em Relatórios › Aquisição › Aquisição de tráfego, troque a primeira coluna para o grupo "Canais com
   IA": a linha "IA" mostra as visitas desses chats.

O grupo novo vale também para as visitas de antes. Só conta quem aceitou os cookies no site (o Analytics só liga com
o "Aceitar").
