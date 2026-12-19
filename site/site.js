// Menu no celular e troca de captura na galeria. Sem isto, as miniaturas continuam abrindo a imagem.
const abrir = document.querySelector('.abrir');
abrir.addEventListener('click', () => {
  const aberto = abrir.closest('.menu').classList.toggle('aberto');
  abrir.setAttribute('aria-expanded', aberto);
});
document.querySelectorAll('.galeria').forEach(galeria => {
  const imagem = galeria.querySelector('figure img');
  const legenda = galeria.querySelector('figcaption');
  const links = galeria.querySelectorAll('.miniaturas a');
  links.forEach(link => link.addEventListener('click', evento => {
    evento.preventDefault();
    imagem.src = link.getAttribute('href');
    imagem.alt = link.dataset.titulo + ': ' + link.dataset.legenda;
    galeria.querySelector('figure a').href = link.getAttribute('href');
    legenda.querySelector('strong').textContent = link.dataset.titulo + '.';
    legenda.querySelector('span').textContent = link.dataset.legenda;
    links.forEach(outro => outro.removeAttribute('aria-current'));
    link.setAttribute('aria-current', 'true');
  }));
});
// Indice da pagina no menu: fecha o menu no celular e marca a secao que esta na tela.
const indice = [...document.querySelectorAll('.sub a')];
indice.forEach(link => link.addEventListener('click', () => {
  abrir.closest('.menu').classList.remove('aberto');
  abrir.setAttribute('aria-expanded', 'false');
}));
if (indice.length) {
  const secoes = indice.map(link => document.querySelector(link.getAttribute('href')));
  const marcar = () => {
    let atual = -1;
    secoes.forEach((secao, i) => { if (secao.getBoundingClientRect().top < Math.min(innerHeight * 0.35, 160)) atual = i; });
    if (innerHeight + scrollY >= document.documentElement.scrollHeight - 4) atual = secoes.length - 1;
    indice.forEach((link, i) => link.classList.toggle('ativo', i === atual));
  };
  addEventListener('scroll', marcar, { passive: true });
  marcar();
}
