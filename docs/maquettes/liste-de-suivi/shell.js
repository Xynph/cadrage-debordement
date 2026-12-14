/* Coque du jeu (barre latérale, barre haute, pied) posée autour de <main class="corps">. Données inventées. */
(function(){
const ic={
 bureau:'<path d="M3 11l9-7 9 7M5 10v10h14V10"/>',reception:'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 7l9 6 9-6"/>',
 effectif:'<circle cx="9" cy="8" r="3.2"/><path d="M3 20c0-3.6 2.7-6 6-6s6 2.4 6 6"/><path d="M16 5a3 3 0 010 6M18 14c2 .6 3 2.4 3 5"/>',
 tactique:'<path d="M4 4l6 6M10 4L4 10M14 14l6 6M20 14l-6 6M4 20h6M14 4h6"/>',
 recrutement:'<circle cx="10.5" cy="10.5" r="6.5"/><path d="M16 16l5 5"/>',club:'<path d="M12 3l8 3v6c0 5-3.5 8-8 9-4.500-1-8-4-8-9V6z"/><path d="M8.500 12l2.500 2.500 4.500-5"/>',
 finances:'<ellipse cx="12" cy="6" rx="7" ry="3"/><path d="M5 6v6c0 1.700 3 3 7 3s7-1.300 7-3V6M5 12v6c0 1.700 3 3 7 3s7-1.300 7-3v-6"/>',
 competitions:'<path d="M7 4h10v5a5 5 0 01-10 0zM7 6H4v2a3 3 0 003 3M17 6h3v2a3 3 0 01-3 3M12 14v4M8 21h8"/>',
 formation:'<path d="M2 9l10-5 10 5-10 5zM6 11.500V16c0 1.500 3 3 6 3s6-1.500 6-3v-4.500"/>',selections:'<path d="M5 21V4M5 5h13l-3 4 3 4H5"/>',
 suivi:'<path d="M12 3l2.700 5.600 6.100.9-4.400 4.300 1 6.100-5.400-2.900-5.400 2.900 1-6.100L3.200 9.500l6.100-.9z"/>',
 carriere:'<path d="M12 3a9 9 0 109 9M12 7v5l3 2"/>',reglages:'<circle cx="12" cy="12" r="3"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M19 5l-2 2M7 17l-2 2"/>',
 sauver:'<path d="M12 3v12M7 10l5 5 5-5M4 20h16"/>',check:'<path d="M5 12l5 5 9-10"/>'};
const svg=k=>'<svg viewBox="0 0 24 24">'+ic[k]+'</svg>';
window.IC=svg;
const nav=[['bureau','Bureau'],['reception','Réception','13'],['effectif','Effectif'],['tactique','Tactique'],['recrutement','Recrutement'],['suivi','Suivi'],['club','Club'],['finances','Finances'],['competitions','Compétitions'],['formation','Formation'],['selections','Sélections']];
const b=document.body, on=b.dataset.nav, crumb=b.dataset.crumb||'', avecSuivi=b.dataset.suivi!=='non';
const main=document.querySelector('main');
const cadre=document.createElement('div');cadre.className='cadre';
cadre.innerHTML=
'<aside class="sb"><div class="club"><b>Alder Fen XV</b><span>Division d’accession anglaise</span></div><nav>'+
nav.filter(n=>avecSuivi||n[0]!=='suivi').map(n=>'<a class="'+(n[0]===on?'on':'')+'">'+svg(n[0])+n[1]+(n[2]?'<span class="n">'+n[2]+'</span>':'')+'</a>').join('')+
'</nav><div class="bas"><a>'+svg('carriere')+'Carrière</a><a>'+svg('reglages')+'Réglages</a><a>'+svg('sauver')+'Sauvegarder <span class="pil" style="height:16px;padding:0 5px;font-size:11px;margin-left:auto">Ctrl S</span></a><a>'+svg('check')+'18/09</a></div></aside>'+
'<div class="top"><span class="btn fond" style="gap:6px">☰ Menu <span class="faint" style="font-weight:500">Échap</span></span><span class="btn fond">←</span><span class="btn fond">↗</span><span class="crumb">'+crumb+'</span>'+
'<span class="rech">'+svg('recrutement')+'Rechercher…<kbd>Ctrl K</kbd></span><span class="date"><b>VEN. 18 SEPT. 2026</b>Meadowbridge · Demain</span><span class="heure">09:00</span>'+
'<span class="action">✉ Action à faire<i>Espace</i></span></div>';
main.classList.add('corps');cadre.appendChild(main);
cadre.insertAdjacentHTML('beforeend','<div class="pied"><span>Espace Courrier</span><span>• 1 à 9 Menus</span><span>• Échap Retour</span><span>• Ctrl F Rechercher</span><span>• F1 Aide</span>'+(b.dataset.pied?'<span>• '+b.dataset.pied+'</span>':'')+'<span class="j">Dernières décisions</span></div><div class="etat">Conférence tenue · Moral collectif : 75 → 77 / 100</div>');
b.appendChild(cadre);
const fit=()=>{const s=Math.min(innerWidth/1280,innerHeight/720);cadre.style.transform='scale('+s+')'};fit();addEventListener('resize',fit);
/* données communes aux trois maquettes (inventées) */
const L=['E-','E','E+','D-','D','D+','C-','C','C+','B-','B','B+','A-','A','A+','S-','S','S+'];
const COUL=['5A2020','9C2A2A','E5201F','8A4A1E','CC6A1E','FF7A00','8E7516','D4AA1C','FFD000','245E33','2F9A47','14D24A','1E4780','2A72CC','0A8BFF','45237F','7440CC','9B30FF'];
window.note=(l,cls)=>{const i=L.indexOf(l),c=COUL[i];const enc=[7,8,11].includes(i)?'#15191a':([2,5,14,17].includes(i)?'#fff':'#f2ecdc');return '<span class="note '+(cls||'')+'" style="background:#'+c+';color:'+enc+'">'+l+'</span>'};
window.etoile=p=>'<svg class="etoile'+(p?' p':'')+'" viewBox="0 0 24 24"><path d="M12 3l2.700 5.600 6.100.9-4.400 4.300 1 6.100-5.400-2.900-5.400 2.900 1-6.100L3.200 9.500l6.100-.9z"/></svg>';
const A='../../../native/godot/art/';
window.face=n=>'<img class="f" src="'+A+'immersive08/player-'+String(n).padStart(2,'0')+'.png">';
window.drap=c=>'<img class="d" src="'+A+'flags/'+c+'.svg">';
window.JOUEURS=[
 {id:1,n:'Callum Reith',p:'Demi d’ouverture',a:21,c:'Harrow Vale',pays:'gb-sct',niv:'B+',cat:'Cibles',f:3,ct:'2028',m:'Offre refusée',t:'rouge'},
 {id:2,n:'Dafydd Penry',p:'Talonneur',a:24,c:'Kestrel Bay',pays:'gb-wls',niv:'C+',cat:'Cibles',f:7,ct:'2027',m:'Fin de contrat',t:'or'},
 {id:3,n:'Mateo Brisco',p:'Deuxième ligne',a:27,c:'Stonegate RFC',pays:'ar',niv:'A-',cat:'Cibles',f:12,ct:'2029',m:'Observé',t:'vert'},
 {id:4,n:'Tane Whitu',p:'Centre',a:19,c:'Alder Fen XV',pays:'nz',niv:'D+',cat:'Jeunes',f:1,ct:'2030',m:'Progresse',t:'vert'},
 {id:5,n:'Oscar Pellew',p:'Ailier',a:20,c:'Alder Fen XV',pays:'gb-eng',niv:'C',cat:'Jeunes',f:9,ct:'2029',m:'Blessé 3 sem.',t:'rouge'},
 {id:6,n:'Ruan Strydom',p:'Pilier gauche',a:31,c:'Alder Fen XV',pays:'za',niv:'C',cat:'À vendre',f:5,ct:'2027',m:'En vente',t:'or'},
 {id:7,n:'Jonty Kessler',p:'3e ligne aile',a:29,c:'Alder Fen XV',pays:'za',niv:'B',cat:'À vendre',f:14,ct:'2026',m:'Offre reçue',t:'vert'},
 {id:8,n:'Hugo Valette',p:'Arrière',a:25,c:'Dunmore Park',pays:'fr',niv:'B-',cat:'Adversaires',f:10,ct:'2028',m:'Titulaire samedi',t:'vert'},
 {id:9,n:'Niall Corrigan',p:'Demi de mêlée',a:28,c:'Wexcombe',pays:'ie',niv:'A',cat:'Adversaires',f:6,ct:'2027',m:'Meilleur marqueur',t:'or'},
 {id:10,n:'Pita Vakacegu',p:'Ailier',a:23,c:'Kestrel Bay',pays:'fj',niv:'B+',cat:'Cibles',f:15,ct:'2028',m:'Prolongé ailleurs',t:'rouge'},
 {id:11,n:'Liam Ashdown',p:'3e ligne centre',a:22,c:'Harrow Vale',pays:'gb-eng',niv:'C+',cat:'Jeunes',f:2,ct:'2029',m:'Observé',t:'vert'},
 {id:12,n:'Rhys Garrod',p:'Pilier droit',a:26,c:'Stonegate RFC',pays:'gb-wls',niv:'B-',cat:'Cibles',f:11,ct:'2027',m:'Offre faite',t:'or'}];
window.ligneJ=(j,extra)=>'<span class="j">'+face(j.f%16)+drap(j.pays)+'<b>'+j.n+'</b><span class="i">i</span>'+(extra||'')+'</span>';
})();
