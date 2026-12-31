extends RefCounted
## Réception : courrier « Désignation arbitrale » en FICHE D'ARBITRE (maquette A choisie le 07/12/2026). Remplace la
## lettre : portrait, bilan avec nous, quatre habitudes en jauges avec la moyenne de ses collègues en repère, quatre
## derniers matchs avec nous (saison en cours : le moteur ne garde pas les précédentes). Données : `clubLife.arbitreFiche` (native/engine/arbitre-fiche.cjs), lecture seule ;
## sans fiche pour ce courrier, la lettre ordinaire reste. Les réponses du courrier restent sous la fiche.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Identity = preload("res://ui/player_identity.gd")
const VisageManager = preload("res://ui/visage_manager.gd")

const TYPE := "arbitre"
const VERT := Color("7fbf7a")
const BLEU := Color("5b9bd5")
const ROUGE := Color("d9634f")
const JAUNE := Color("e9c84a")
const AXES := [["rucks", "Rucks", "ball"], ["melee", "Mêlée", "people"], ["horsJeu", "Hors-jeu", "flag"], ["cartons", "Cartons", "warning"]]
## Pastilles d'habitude marquée : [axe, texte quand il siffle beaucoup, texte quand il laisse faire].
const MARQUES := [["cartons", "Carton rapide", "Carton rare"], ["rucks", "Rucks surveillés", "Rucks libres"], ["melee", "Mêlée surveillée", "Mêlée libre"], ["horsJeu", "Hors-jeu surveillé", "Hors-jeu toléré"]]
const PAYS := {"FR": "France", "GB": "Royaume-Uni", "IE": "Irlande", "IT": "Italie", "NZ": "Nouvelle-Zélande", "ZA": "Afrique du Sud", "AU": "Australie", "AR": "Argentine", "JP": "Japon", "GE": "Géorgie"}
## Hauteur de la fiche (unités du gabarit) : titre, portrait et habitudes, matchs.
const HAUTEUR := 636.0
## Sans match avec nous cette saison : titre, portrait et habitudes seulement.
const HAUTEUR_SANS_MATCH := 520.0
## Petite fenêtre (1280 : le pied du courrier y prend plus de place en unités) : fiche resserrée pour tenir sans défilement.
const HAUTEUR_COMPACTE := 540.0
const HAUTEUR_SANS_MATCH_COMPACTE := 440.0
const DENSITE_COMPACTE := 0.7

static func compacte() -> bool:
	return C.density < DENSITE_COMPACTE

## Fiche du courrier ouvert, ou null (autre courrier, ou arbitre inconnu).
static func fiche(app: Control, mail: Variant) -> Dictionary:
	if not mail is Dictionary or str(mail.get("type", "")) != TYPE: return {}
	var vie: Variant = app.model.get("clubLife")
	if not vie is Dictionary or not vie.get("arbitreFiche") is Dictionary: return {}
	var f: Variant = vie.arbitreFiche.get(str(mail.get("id", "")))
	return f if f is Dictionary and f.get("arbitre") is Dictionary else {}

## « Tolérant » (1-2), « Neutre » (3) ou « Strict » (4-5), et sa couleur.
static func lecture(niveau: int) -> Array:
	if niveau >= 4: return ["Strict", ROUGE]
	if niveau <= 2: return ["Tolérant", VERT]
	return ["Neutre", BLEU]

static func bloc_mail(app: Control, mail: Variant, largeur: float, sujet: String, echeance: String, urgent: bool) -> Control:
	var f := fiche(app, mail)
	if f.is_empty(): return null
	var bloc := Control.new()
	bloc.name = "InboxArbitre"
	# Sans rencontre avec nous cette saison, la rangée des matchs n'est pas dessinée : la fiche s'arrête sous les cartes.
	var avec_matchs := not (f.get("derniers", []) as Array).is_empty()
	var petite := compacte()
	var hauteur := (HAUTEUR_COMPACTE if petite else HAUTEUR) if avec_matchs else (HAUTEUR_SANS_MATCH_COMPACTE if petite else HAUTEUR_SANS_MATCH)
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(hauteur))
	bloc.set_meta("hauteur_px", float(C.px(hauteur)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	_titre(app, bloc, f, largeur, sujet, echeance, urgent)
	var carte_largeur := 360.0
	var haut := 360.0 if petite else 440.0
	_portrait(app, bloc, f, Rect2(0, 76, carte_largeur, haut))
	_habitudes(app, bloc, f, Rect2(carte_largeur + 32, 76, largeur - carte_largeur - 32, haut))
	_avec_nous(app, bloc, f, Rect2(0, 76 + haut + (12 if petite else 16), largeur, 100))
	return bloc

static func _titre(app: Control, bloc: Control, f: Dictionary, largeur: float, sujet: String, echeance: String, urgent: bool) -> void:
	var match_: Dictionary = f.match
	var nous := _club(app, app.model.get("club", {}).get("id"))
	if nous.is_empty(): nous = app.model.get("club", {})
	var eux := _club(app, match_.adversaire)
	var sigle := str(G.identity(nous).get("abbr", "XV"))
	var nom_eux := G.club_name(eux) if not eux.is_empty() else "Adversaire"
	var quand: String = load("res://ui/immersive08/reception_canvas.gd")._short_date(str(match_.date), "", true)
	var detail := "· " + quand + (" · J%d" % int(match_.journee) if _entier(match_.get("journee")) else "")
	# Affiche à droite : nos deux blasons, « contre », la date et la journée.
	var l_sigle := R.largeur(sigle, 23, 800) + 4.0
	var l_contre := R.largeur("contre", 19, 600) + 4.0
	var l_nom := minf(R.largeur(nom_eux, 23, 800) + 4.0, 330.0)
	var l_detail := R.largeur(detail, 18, 500) + 4.0
	var l := 18.0 + 36 + 10 + l_sigle + 12 + l_contre + 12 + 36 + 10 + l_nom + 10 + l_detail + 18
	var x := largeur - l
	var affiche := D.rect(bloc, Rect2(x, 6, l, 54), Charte.PANNEAU_2, 27)
	affiche.name = "ArbitreAffiche"
	var cx := 18.0
	_blason(affiche, nous, Rect2(cx, 9, 36, 36)); cx += 46
	D.text(affiche, cx, 35, sigle, 23, Charte.IVOIRE, 800, l_sigle); cx += l_sigle + 12
	D.text(affiche, cx, 34, "contre", 19, Charte.IVOIRE_3, 600, l_contre); cx += l_contre + 12
	_blason(affiche, eux, Rect2(cx, 9, 36, 36)); cx += 46
	D.text(affiche, cx, 35, nom_eux, 23, Color("8fd3c8"), 800, l_nom); cx += l_nom + 10
	D.text(affiche, cx, 34, detail, 18, Charte.IVOIRE_3, 500, l_detail)
	var l_pilule := 0.0
	var mot := ""
	if not echeance.is_empty():
		mot = "À FAIRE · " + echeance.to_upper()
		l_pilule = 12.0 + 22.0 + 7.0 + R.largeur(mot, 20) + 2.0 + 12.0
	var taille := 52
	# Trop long même au plus petit corps : l'affiche, à droite, dit déjà « contre » qui ; puis le titre le plus court.
	for court: String in [_sans_adversaire(sujet, nom_eux), "Désignation arbitrale", "Arbitre"]:
		if R.largeur(sujet.to_upper(), 22, 800) <= x - l_pilule - 32.0: break
		sujet = court
	while taille > 22 and R.largeur(sujet.to_upper(), taille, 800) > x - l_pilule - 32.0: taille -= 2
	var l_titre := minf(R.largeur(sujet.to_upper(), taille, 800) + 6.0, x - l_pilule - 32.0)
	var titre := D.text(bloc, 0, 50, sujet.to_upper(), taille, Charte.IVOIRE, 800, l_titre)
	titre.name = "InboxTitle"
	if not mot.is_empty():
		R.pastille(bloc, l_titre + 16.0, 40, mot, ROUGE if urgent else Color("e0a04a"), "clock", "ArbitreEcheance", 20)

## Objet sans le nom d'en face (club-mail-routine.json, « arbitre ») : « … contre X », « … avant X », « X : … ».
static func _sans_adversaire(sujet: String, adversaire: String) -> String:
	var court := sujet.trim_prefix(adversaire + " : ")
	for lien: String in [" contre ", " avant "]: court = court.get_slice(lien, 0)
	return court

## Visage de chaque arbitre dans la banque d'adultes de la création du manager (tenues sobres, 30 à 59 ans : 01 à 24),
## du genre de l'arbitre et choisi d'après son nom. Ni le staff ni les joueurs ne se servent de cette banque.
const VISAGES := {"castaing": "h06", "dubernet": "h18", "peyregne": "h22", "saint-criq": "h23", "larrouturou": "h05",
	"coustal": "h03", "bergeyre": "h11", "arrouy": "h10", "mazars": "h16", "soubiron": "h19", "pritchard": "h01", "furlong": "h09",
	"whitcombe": "h17", "ferrandi": "h24", "rawiri": "h02", "oosthuysen": "h15", "pettigrew": "h07", "morishima": "h08",
	"iturraspe": "h13", "kiknavelidze": "h14", "hallworth": "h21", "escaich": "f05", "claverie": "f14", "strachan": "f09"}

## Identifiant du visage d'un arbitre. Le manager a pris le sien (ou arbitre sans visage attitré) : le premier visage
## du même genre que personne ne porte, pour qu'aucun doublon n'apparaisse.
static func visage_arbitre(model: Dictionary, a: Dictionary) -> String:
	var identite: Variant = model.get("meta", {}).get("identiteManager")
	var manager := str(identite.get("visage", {}).get("id", "")) if identite is Dictionary and identite.get("visage") is Dictionary else ""
	var genre := "f" if bool(a.get("femme", false)) else "h"
	var attitre := str(VISAGES.get(str(a.get("id", "")), ""))
	if attitre.begins_with(genre) and "manager-" + attitre != manager: return "manager-" + attitre
	for age: int in [30, 40, 50]:
		for id: String in VisageManager.visages(genre, age):
			if id != manager and not id.trim_prefix("manager-") in VISAGES.values(): return id
	return ""

static func _portrait(app: Control, bloc: Control, f: Dictionary, zone: Rect2) -> void:
	var a: Dictionary = f.arbitre
	var carte := D.rect(bloc, zone, Charte.PANNEAU_2, 16)
	carte.name = "ArbitreCarte"
	var milieu := zone.size.x / 2.0
	var petite := compacte()
	var cote := 120.0 if petite else 190.0
	var dy := cote - 190.0
	var cadre := D.rect(carte, Rect2(milieu - cote / 2.0, 18, cote, cote), Charte.PANNEAU_3, 999)
	cadre.name = "ArbitrePortrait"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var visage := visage_arbitre(app.model, a)
	var portrait := VisageManager.banque(visage)
	if portrait == null:
		# Banque absente : initiales sur fond neutre, jamais le visage d'une autre personne.
		var initiales := ""
		for morceau: String in str(a.nom).split(" ", false).slice(0, 2): initiales += morceau.left(1).to_upper()
		D.text(cadre, cote / 2.0, cote / 2.0 + 24, initiales, 68, Charte.IVOIRE_2, 800, cote, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitreInitiales"
	else:
		var image := VisageManager.vue(portrait, "ArbitreVisage")
		image.set_meta("visage", visage)
		cadre.add_child(image)
		D.place(image, Rect2(0, 0, cote, cote))
	var bague := D.rect(carte, Rect2(milieu - cote / 2.0, 18, cote, cote), Color.TRANSPARENT, 999, VERT)
	(bague.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(2, C.px(5)))
	bague.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var drapeau := Identity.flag_texture(str(a.pays).to_lower())
	if drapeau != null:
		var fanion := TextureRect.new()
		fanion.name = "ArbitreDrapeau"
		fanion.texture = drapeau
		fanion.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fanion.stretch_mode = TextureRect.STRETCH_SCALE
		carte.add_child(fanion)
		var fl := 40.0 if petite else 52.0
		var fh := 28.0 if petite else 36.0
		D.place(fanion, Rect2(milieu + cote / 2.0 - (fl - 1.0), 18.0 + cote - fh - 2.0, fl, fh))
	var nom := str(a.nom).to_upper()
	var taille := 38
	while taille > 24 and R.largeur(nom, taille, 800) > zone.size.x - 24: taille -= 2
	D.text(carte, milieu, 252 + dy, nom, taille, Charte.IVOIRE, 800, zone.size.x - 16, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitreNom"
	D.text(carte, milieu, 282 + dy, "%s · %s" % ["Arbitre", PAYS.get(str(a.pays), str(a.pays))], 21, Charte.IVOIRE_2, 600, zone.size.x - 16, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitrePays"
	var b: Dictionary = f.bilan
	var tuiles := [[b.matchs, "MATCHS", Charte.IVOIRE, "ArbitreMatchs"], [b.gagnes, "GAGNÉS", VERT, "ArbitreGagnes"]]
	if int(b.nuls) > 0: tuiles.append([b.nuls, "NULS", BLEU, "ArbitreNuls"])
	tuiles.append([b.perdus, "PERDUS", ROUGE, "ArbitrePerdus"])
	var pas := (zone.size.x - 40.0 + 10.0) / tuiles.size()
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var couleur: Color = t[2]
		var case_ := D.rect(carte, Rect2(20 + i * pas, 300 + dy, pas - 10.0, 78), Color(couleur, .12), 12)
		D.text(case_, (pas - 10.0) / 2.0, 42, str(int(t[0])), 36, couleur, 800, pas - 12.0, HORIZONTAL_ALIGNMENT_CENTER).name = t[3]
		D.text(case_, (pas - 10.0) / 2.0, 66, t[1], 17, Charte.IVOIRE_2 if couleur == Charte.IVOIRE else couleur, 700, pas - 12.0, HORIZONTAL_ALIGNMENT_CENTER)
	var total := int(b.jaunes) + int(b.rouges)
	var libelle := "CARTONS REÇUS" if total > 0 else "AUCUN CARTON REÇU"
	if int(b.matchs) == 0: libelle = "AUCUN MATCH CETTE SAISON"
	var l_libelle := R.largeur(libelle, 18, 700) + 4.0
	var montres := mini(total, 8)
	var reste := "+%d" % (total - montres) if total > montres else ""
	var l := l_libelle + (10.0 + montres * 21.0 if montres > 0 else 0.0) + (R.largeur(reste, 18, 700) + 6.0 if not reste.is_empty() else 0.0)
	var x := milieu - l / 2.0
	D.text(carte, x, 414 + dy, libelle, 18, Charte.IVOIRE_2, 700, l_libelle).name = "ArbitreCartonsTitre"
	x += l_libelle + 10.0
	for i in montres:
		D.rect(carte, Rect2(x, 396 + dy, 16, 23), JAUNE if i < int(b.jaunes) else ROUGE, 3).name = "ArbitreCarton%d" % i
		x += 21.0
	if not reste.is_empty(): D.text(carte, x, 414 + dy, reste, 18, Charte.IVOIRE_2, 700, 50)

static func _habitudes(app: Control, bloc: Control, f: Dictionary, zone: Rect2) -> void:
	var a: Dictionary = f.arbitre
	var l := zone.size.x
	var panneau := Control.new()
	panneau.name = "ArbitreHabitudes"
	bloc.add_child(panneau)
	D.place(panneau, zone)
	D.text(panneau, 0, 22, "SES HABITUDES", 20, Charte.IVOIRE_2, 800, 260)
	# Légende à droite : trait = moyenne de ses collègues, puis les deux couleurs.
	var x := l
	for mot: Array in [["STRICT", ROUGE], ["TOLÉRANT", VERT], ["MOYENNE DES ARBITRES", Charte.IVOIRE_2]]:
		var lm := R.largeur(str(mot[0]), 17, 700) + 4.0
		x -= lm
		D.text(panneau, x, 22, mot[0], 17, mot[1], 700, lm)
		x -= 18.0
	D.rect(panneau, Rect2(x + 7, 4, 3, 22), Color(Charte.IVOIRE, .6), 0)
	var moyennes: Dictionary = f.moyennes
	var petite := compacte()
	var pas_ligne := 60.0 if petite else 84.0
	var d := (pas_ligne - 84.0) / 2.0
	var pastille_l := 48.0 if petite else 58.0
	for i in AXES.size():
		var axe: Array = AXES[i]
		var y := 38.0 + i * pas_ligne
		var niveau := clampi(int(a.get(axe[0], 3)), 1, 5)
		var vu := lecture(niveau)
		var couleur: Color = vu[1]
		D.line(panneau, Vector2(0, y), Vector2(l, y), Color(Charte.IVOIRE, .10))
		var pastille := D.rect(panneau, Rect2(4, y + (pas_ligne - pastille_l) / 2.0, pastille_l, pastille_l), Color(couleur, .15), 14)
		var icone_l := 28.0 if petite else 32.0
		var icone := C.icon(axe[2], int(icone_l), couleur)
		pastille.add_child(icone)
		D.place(icone, Rect2((pastille_l - icone_l) / 2.0, (pastille_l - icone_l) / 2.0, icone_l, icone_l))
		D.text(panneau, 80, y + 52 + d, axe[1], 26 if petite else 29, Charte.IVOIRE, 800, 180)
		var jauge_x := 270.0
		var jauge_l := l - jauge_x - 190.0
		var cran := (jauge_l - 4 * 6.0) / 5.0
		for k in 5:
			var segment := D.rect(panneau, Rect2(jauge_x + k * (cran + 6.0), y + 31 + d, cran, 22), couleur if k < niveau else Color(Charte.IVOIRE, .10), 5)
			segment.name = "ArbitreCran_%s_%d" % [axe[0], k]
		# Repère : la moyenne, au milieu du cran qu'elle atteint (une moyenne de 3 tombe au bout du troisième).
		var moyenne := clampf(float(moyennes.get(axe[0], 3.0)), 0.0, 5.0)
		var repere := D.rect(panneau, Rect2(jauge_x + moyenne * (cran + 6.0) - 6.0, y + 22 + d, 3, 40), Color(Charte.IVOIRE, .65), 0)
		repere.name = "ArbitreMoyenne_" + str(axe[0])
		var mot: String = str(vu[0]).to_upper()
		var lm := R.largeur(mot, 21) + 28.0
		R.pastille(panneau, l - lm, y + 49 + d, mot, couleur, "", "ArbitreMot_" + str(axe[0]), 21)
	var bas := 38.0 + AXES.size() * pas_ligne
	D.line(panneau, Vector2(0, bas), Vector2(l, bas), Color(Charte.IVOIRE, .10))
	var px := 0.0
	var poses := 0
	for marque: Array in MARQUES:
		var niveau := int(a.get(marque[0], 3))
		if niveau == 3 or poses >= 3: continue
		var texte: String = str(marque[1] if niveau > 3 else marque[2]).to_upper()
		var couleur: Color = ROUGE if niveau > 3 else VERT
		var posee := R.pastille(panneau, px, bas + 40, texte, couleur, "", "ArbitreMarque%d" % poses, 21)
		px += posee.size.x / C.density + 10.0
		poses += 1

static func _avec_nous(app: Control, bloc: Control, f: Dictionary, zone: Rect2) -> void:
	var derniers: Array = f.derniers
	if derniers.is_empty(): return
	var panneau := Control.new()
	panneau.name = "ArbitreMatchsAvecNous"
	bloc.add_child(panneau)
	D.place(panneau, zone)
	D.text(panneau, 0, 20, "AVEC NOUS CETTE SAISON", 20, Charte.IVOIRE_2, 800, 360)
	var l := (zone.size.x - 3 * 14.0) / 4.0
	for i in mini(4, derniers.size()):
		var m: Dictionary = derniers[i]
		var couleur: Color = {"V": VERT, "D": ROUGE}.get(str(m.issue), BLEU)
		var carte := D.rect(panneau, Rect2(i * (l + 14.0), 32, l, 68), Charte.PANNEAU_2, 12)
		carte.name = "ArbitreMatch%d" % i
		D.rect(carte, Rect2(0, 8, 5, 52), couleur, 2)
		var club := _club(app, m.adversaire)
		_blason(carte, club, Rect2(16, 14, 40, 40))
		var score := "%s %d-%d" % [m.issue, int(m.pour), int(m.contre)]
		var ls := R.largeur(score, 22) + 24.0
		var nom := G.club_name(club) if not club.is_empty() else "Adversaire"
		D.text(carte, 66, 29, nom, 21, Charte.IVOIRE, 700, l - 74.0).name = "ArbitreMatchNom%d" % i
		var saison := ""
		if _entier(m.get("saison")): saison = G.season_label(int(m.saison))
		if saison.length() == 9: saison = saison.substr(0, 5) + saison.substr(7)
		var quand := saison + (" · J%d" % int(m.journee) if _entier(m.get("journee")) else "")
		D.text(carte, 66, 56, quand, 17, Charte.IVOIRE_3, 500, l - 74.0 - ls)
		R.pastille(carte, l - ls - 10.0, 57, score, couleur, "", "ArbitreScore%d" % i, 22)
		var n := mini(3, int(m.jaunes) + int(m.rouges))
		for k in n:
			D.rect(carte, Rect2(l - ls - 18.0 - (n - k) * 15.0, 40, 11, 17), JAUNE if k < int(m.jaunes) else ROUGE, 2)
		var ouvrir := R.cliquable(carte, func(): app.navigation_controller.open_entity({"kind": "club", "id": str(int(m.adversaire))}), "ArbitreMatchOuvrir%d" % i, "Fiche · " + nom)
		ouvrir.tooltip_text = ""

static func _entier(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))

static func _blason(parent: Control, club: Dictionary, zone: Rect2) -> void:
	if club.is_empty(): return
	var blason := G.crest(club, C.px(zone.size.x))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(blason)
	D.place(blason, zone)

static func _club(app: Control, id: Variant) -> Dictionary:
	if not _entier(id): return {}
	var cle := int(id)
	var sources: Array = []
	for ligue: Variant in app.model.get("leagues", []):
		if ligue is Dictionary: sources.append_array(ligue.get("rows", []))
	sources.append_array(app.model.get("league", []))
	sources.append_array(app.model.get("meta", {}).get("catalogue", []))
	for club: Variant in sources:
		if club is Dictionary and _entier(club.get("id")) and int(club.id) == cle: return club
	return {}
