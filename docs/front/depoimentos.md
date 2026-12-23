# O molde dos depoimentos da página inicial

Para quem for pôr o primeiro depoimento no site. O bloco ficava escondido na `index.html` do `rxsync`, com textos de
exemplo que qualquer robô lia; saiu de lá em 23/12/2026 (DEC-481) e mora aqui.

- **Só depoimento real,** com autorização por escrito de quem fala. Inventado engana e o CDC proíbe.
- **Sóbrio,** sobre a agenda e o tempo da equipe, sem número e sem resultado clínico (DEC-167, DEC-240).
- **Onde entra:** entre os planos e as dúvidas. Depois, grave a referência do SEO (`node scripts/seo.mjs --gravar`).

A seção:

```html
<section> abaixo e troque os textos.
     Não publique depoimento inventado: além de enganar, isso é proibido pelo CDC. -->
<section class="sec" id="depoimentos" aria-labelledby="titulo-depo">
  <div class="wrap">
    <div class="sec-head">
      <span class="eyebrow">Quem usa</span>
      <h2 class="h2" id="titulo-depo">O que dizem as clínicas que já usam.</h2>
    </div>
    <div class="depo">
      <figure><blockquote>“TEXTO DO DEPOIMENTO, COM AS PALAVRAS DA PESSOA.”</blockquote><figcaption><b>Nome e sobrenome</b>Especialidade · Cidade/UF</figcaption></figure>
      <figure><blockquote>“TEXTO DO DEPOIMENTO.”</blockquote><figcaption><b>Nome e sobrenome</b>Especialidade · Cidade/UF</figcaption></figure>
      <figure><blockquote>“TEXTO DO DEPOIMENTO.”</blockquote><figcaption><b>Nome e sobrenome</b>Especialidade · Cidade/UF</figcaption></figure>
    </div>
  </div>
</section>
```

O estilo, no `<style>` da página:

```css
.depo { display: grid; gap: 20px; }
@media (min-width: 900px) { .depo { grid-template-columns: repeat(3, 1fr); } }
.depo figure { margin: 0; background: var(--superficie); border: 1px solid var(--borda); border-radius: var(--r-cartao); padding: 28px; }
.depo blockquote { margin: 0; color: var(--texto); }
.depo figcaption { margin-top: 18px; font-size: var(--t-2); color: var(--texto-2); }
.depo figcaption b { display: block; color: var(--texto); }
```
