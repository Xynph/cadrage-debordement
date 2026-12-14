/* En-tête, semaine et pied de la fenêtre d'arrêt, identiques au jeu ; le motif et le corps viennent de la page. */
function arret(motifTitre,motifDetail,corps,pied){
  var semaine=[["LUN.",10,"s"],["MAR.",11,"s"],["MER.",12,"m"],["JEU.",13,"c"],["VEN.",14,""],["SAM.",15,"m"],["DIM.",16,""]];
  var jours=semaine.map(function(j,i){return '<div class="jour'+(i===3?' now':'')+'">'+j[0]+'<b>'+j[1]+'</b><span class="pt">'+(j[2]?'<i class="'+j[2]+'"></i>':'')+'</span></div>';}).join("");
  document.querySelector(".ecran").insertAdjacentHTML("beforeend",
  '<div class="voile"></div><div class="carte">'
  +'<div class="entete"><span style="color:var(--dore);font-size:20px">▦</span><span class="k">TRAITEMENT</span><span class="sem">Semaine du 10 mai</span><span class="mois">Mai</span><span class="vide"></span>'
  +'<span class="cpt"><b style="color:var(--gain)">1</b><i>Séance</i></span><span class="cpt"><b style="color:var(--perte)">0</b><i>Blessé</i></span><span class="cpt"><b style="color:#a88bd6">2</b><i>Courriers</i></span><span class="heure">09:00</span><span class="croix">✕</span></div>'
  +'<div class="semaine">'+jours+'</div>'
  +'<div class="motif"><div class="ti">'+motifTitre+'</div><div class="de">'+motifDetail+'</div></div>'
  +'<div class="corps">'+corps+'</div>'
  +'<div class="pied-carte"><span class="big focus">Plus tard <kbd>Échap</kbd></span>'+pied+'<span class="rang">jeu. 13</span></div></div>');
}
