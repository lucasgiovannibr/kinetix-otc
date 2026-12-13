// Busca e filtro do index.html. Arquivo escrito a mao; o gerador copia para dentro de cada pagina.
(function () {
  var busca = document.getElementById('busca');
  var estado = document.getElementById('filtro-estado');
  if (!busca || !estado) return;
  var itens = document.querySelectorAll('[data-busca]');
  var vazio = document.getElementById('vazio');

  function filtrar() {
    var texto = busca.value.trim().toLowerCase();
    var visiveis = 0;
    itens.forEach(function (el) {
      var ok = !texto || el.dataset.busca.indexOf(texto) !== -1;
      // o filtro de estado so vale para as fichas de tela
      if (ok && estado.value && el.dataset.estado !== undefined) ok = el.dataset.estado === estado.value;
      el.hidden = !ok;
      if (ok) visiveis++;
    });
    vazio.hidden = visiveis > 0;
  }

  busca.addEventListener('input', filtrar);
  estado.addEventListener('change', filtrar);
})();
