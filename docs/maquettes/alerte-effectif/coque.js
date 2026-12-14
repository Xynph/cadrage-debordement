/* Coque du jeu (rail, barre du haut, pied) : reconstituée d'après les captures réelles. Données inventées. */
(function(){
  if(location.hash==="#1920")document.body.classList.add("z15");
  var e=document.querySelector(".ecran"),d=e.dataset;
  var nav=[["Bureau"],["Réception","54"],["Effectif"],["Tactique"],["Recrutement"],["Club"],["Finances"],["Compétitions"],["Formation"],["-"],["Sélections"]];
  var h='<div class="rail"><div class="club"><b>ALDER FEN XV</b><span>Division d\'accession anglaise · 14e</span></div><ul class="nav">';
  nav.forEach(function(n){h+=n[0]==="-"?'<li class="sep" style="height:1px;padding:0"></li>':'<li'+(n[0]===d.page?' class="on"':'')+'><span class="ico"></span>'+n[0]+(n[1]?'<em>'+n[1]+'</em>':'')+'</li>';});
  h+='</ul><ul class="nav bas"><li><span class="ico"></span>Carrière</li><li><span class="ico"></span>Réglages</li><li><span class="ico"></span>Sauvegarder<kbd>Ctrl S</kbd></li><li style="font-size:11.5px"><span style="width:13px">✓</span>'+d.jour+'</li></ul></div>';
  h+='<div class="haut"><span class="p">☰ Menu <small>Échap</small></span><span class="p">←</span><span class="p">⌁</span><span class="fil">Alder Fen XV &nbsp;/&nbsp; '+(d.fil||'Effectif')+'</span><span class="p" style="width:150px;font-weight:400;color:var(--gris)">⌕ Rechercher… <small style="margin-left:auto">Ctrl K</small></span><span class="date">'+d.dateh+'<b>'+d.datel+'</b></span><span class="p" style="font-family:\'Barlow Condensed\';font-weight:700">09:00</span><span class="avatar"></span><small style="font-size:11px">F1</small><span class="go or"><span>Continuer</span><i>Espace</i></span></div>';
  h+='<div class="pied"><span>Espace Courrier</span><i>·</i><span>1 à 9 Menus</span><i>·</i><span>Échap Retour</span><i>·</i><span>Ctrl F Rechercher</span><i>·</i><span>F1 Aide</span></div>';
  e.insertAdjacentHTML("afterbegin",h);
})();
