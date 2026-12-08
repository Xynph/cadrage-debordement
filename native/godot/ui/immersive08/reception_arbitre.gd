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
const BanqueImages = preload("res://ui/banque_images.gd")
const RegenPortrait = preload("res://ui/regen_portrait.gd")
const Conseil = preload("res://ui/contextual/board_discussion.gd")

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
const HAUTEUR := 668.0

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
	bloc.custom_minimum_size = Vector2(C.px(largeur), C.px(HAUTEUR))
	bloc.set_meta("hauteur_px", float(C.px(HAUTEUR)))
	bloc.mouse_filter = Control.MOUSE_FILTER_PASS
	_titre(app, bloc, f, largeur, sujet, echeance, urgent)
	var carte_largeur := 360.0
	_portrait(app, bloc, f, Rect2(0, 76, carte_largeur, 440))
	_habitudes(app, bloc, f, Rect2(carte_largeur + 32, 76, largeur - carte_largeur - 32, 440))
	_avec_nous(app, bloc, f, Rect2(0, 532, largeur, 132))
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
	while taille > 30 and R.largeur(sujet.to_upper(), taille, 800) > x - l_pilule - 32.0: taille -= 2
	var l_titre := minf(R.largeur(sujet.to_upper(), taille, 800) + 6.0, x - l_pilule - 32.0)
	var titre := D.text(bloc, 0, 50, sujet.to_upper(), taille, Charte.IVOIRE, 800, l_titre)
	titre.name = "InboxTitle"
	if not mot.is_empty():
		R.pastille(bloc, l_titre + 16.0, 40, mot, ROUGE if urgent else Color("e0a04a"), "clock", "ArbitreEcheance", 20)

## Portraits d'hommes de la banque des joueurs, jamais celle du staff : [planche, case, colonnes]. 128 visages, pris de
## cinq en cinq pour que deux arbitres voisins ne se ressemblent pas.
static func cases() -> Array:
	var sortie: Array = []
	for k in 128:
		var n := 32 + (k * 5) % 128
		sortie.append(["res://art/regen-bank-v2/players-%02d.png" % (n / 16), n % 16, 4])
	return sortie

## Visages déjà portés au club (effectif, staff en poste, candidats, direction) : clés « planche:case ».
static func visages_pris(model: Dictionary) -> Dictionary:
	var personnes: Array = []
	var club := str(int(model.club.id)) if model.get("club") is Dictionary and _entier(model.club.get("id")) else ""
	for equipe: Variant in model.get("staff", {}).get("teams", []):
		if equipe is Dictionary and _entier(equipe.get("id")) and str(int(equipe.id)) == club: personnes.append_array(equipe.get("members", []))
	var vie: Variant = model.get("clubLife")
	if vie is Dictionary: personnes.append_array(vie.get("staffCareer", {}).get("candidates", []))
	var pris := {}
	for p: Variant in model.get("squad", []):
		if p is Dictionary: pris[_cle_visage(p)] = true
	for p: Variant in personnes:
		if not p is Dictionary: continue
		var identite: Dictionary = p.duplicate()
		identite["portraitRole"] = "staff"
		pris[_cle_visage(identite)] = true
	for v: Dictionary in Conseil.visages(Conseil.personnes(model), club).values(): pris[_cle_visage(v)] = true
	return pris

static func _cle_visage(identite: Dictionary) -> String:
	var d := RegenPortrait.describe(identite)
	return "%s:%d" % [d.get("assetPath", "res://art/regen-staff-atlas.png"), int(d.get("assetCell", d.get("cell", 0)))]

## Visage d'un arbitre : {cle, texture}, ou {} (initiales). Un seul portrait de femme arbitre : il va à la première.
## Les hommes ont chacun leur case ; celui dont la case est portée au club prend la première restée libre.
static func visage_arbitre(model: Dictionary, a: Dictionary) -> Dictionary:
	var rang := int(a.get("rang", 0))
	if bool(a.get("femme", false)):
		var photo: Texture2D = BanqueImages.texture("arbitre") if rang == 0 else null
		return {"cle": "arbitre", "texture": photo} if photo != null else {}
	var toutes := cases()
	var occupe := visages_pris(model)
	var attribution := {}
	var collegues := int(a.get("collegues", rang + 1))
	for r in mini(collegues, toutes.size()):
		var cle := "%s:%d" % [toutes[r][0], toutes[r][1]]
		if not occupe.has(cle):
			attribution[r] = toutes[r]
			occupe[cle] = true
	for r in collegues:
		if attribution.has(r): continue
		for case_: Array in toutes:
			var cle := "%s:%d" % [case_[0], case_[1]]
			if occupe.has(cle): continue
			attribution[r] = case_
			occupe[cle] = true
			break
	if not attribution.has(rang) or not ResourceLoader.exists(attribution[rang][0]): return {}
	var choisie: Array = attribution[rang]
	var planche := load(choisie[0]) as Texture2D
	if planche == null: return {}
	var colonnes: int = choisie[2]
	var cellule := planche.get_size() / Vector2(colonnes, 4)
	var texture := AtlasTexture.new()
	texture.atlas = planche
	texture.region = Rect2(Vector2(int(choisie[1]) % colonnes, int(choisie[1]) / colonnes) * cellule, cellule)
	texture.filter_clip = true
	return {"cle": "%s:%d" % [choisie[0], choisie[1]], "texture": texture}
static func _portrait(app: Control, bloc: Control, f: Dictionary, zone: Rect2) -> void:
	var a: Dictionary = f.arbitre
	var carte := D.rect(bloc, zone, Charte.PANNEAU_2, 16)
	carte.name = "ArbitreCarte"
	var milieu := zone.size.x / 2.0
	var cote := 190.0
	var cadre := D.rect(carte, Rect2(milieu - cote / 2.0, 18, cote, cote), Charte.PANNEAU_3, 999)
	cadre.name = "ArbitrePortrait"
	cadre.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	var visage := visage_arbitre(app.model, a)
	if visage.is_empty():
		# Plus de portrait libre : initiales sur fond neutre, jamais le visage d'une autre personne.
		var initiales := ""
		for morceau: String in str(a.nom).split(" ", false).slice(0, 2): initiales += morceau.left(1).to_upper()
		D.text(cadre, cote / 2.0, cote / 2.0 + 24, initiales, 68, Charte.IVOIRE_2, 800, cote, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitreInitiales"
	else:
		var image := TextureRect.new()
		image.name = "ArbitreVisage"
		image.texture = visage.texture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		D.place(fanion, Rect2(milieu + 44, 170, 52, 36))
	var nom := str(a.nom).to_upper()
	var taille := 38
	while taille > 24 and R.largeur(nom, taille, 800) > zone.size.x - 24: taille -= 2
	D.text(carte, milieu, 252, nom, taille, Charte.IVOIRE, 800, zone.size.x - 16, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitreNom"
	D.text(carte, milieu, 282, "%s · %s" % ["Arbitre", PAYS.get(str(a.pays), str(a.pays))], 21, Charte.IVOIRE_2, 600, zone.size.x - 16, HORIZONTAL_ALIGNMENT_CENTER).name = "ArbitrePays"
	var b: Dictionary = f.bilan
	var tuiles := [[b.matchs, "MATCHS", Charte.IVOIRE, "ArbitreMatchs"], [b.gagnes, "GAGNÉS", VERT, "ArbitreGagnes"]]
	if int(b.nuls) > 0: tuiles.append([b.nuls, "NULS", BLEU, "ArbitreNuls"])
	tuiles.append([b.perdus, "PERDUS", ROUGE, "ArbitrePerdus"])
	var pas := (zone.size.x - 40.0 + 10.0) / tuiles.size()
	for i in tuiles.size():
		var t: Array = tuiles[i]
		var couleur: Color = t[2]
		var case_ := D.rect(carte, Rect2(20 + i * pas, 300, pas - 10.0, 78), Color(couleur, .12), 12)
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
	D.text(carte, x, 414, libelle, 18, Charte.IVOIRE_2, 700, l_libelle).name = "ArbitreCartonsTitre"
	x += l_libelle + 10.0
	for i in montres:
		D.rect(carte, Rect2(x, 396, 16, 23), JAUNE if i < int(b.jaunes) else ROUGE, 3).name = "ArbitreCarton%d" % i
		x += 21.0
	if not reste.is_empty(): D.text(carte, x, 414, reste, 18, Charte.IVOIRE_2, 700, 50)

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
	for i in AXES.size():
		var axe: Array = AXES[i]
		var y := 38.0 + i * 84.0
		var niveau := clampi(int(a.get(axe[0], 3)), 1, 5)
		var vu := lecture(niveau)
		var couleur: Color = vu[1]
		D.line(panneau, Vector2(0, y), Vector2(l, y), Color(Charte.IVOIRE, .10))
		var pastille := D.rect(panneau, Rect2(4, y + 13, 58, 58), Color(couleur, .15), 14)
		var icone := C.icon(axe[2], 32, couleur)
		pastille.add_child(icone)
		D.place(icone, Rect2(13, 13, 32, 32))
		D.text(panneau, 80, y + 52, axe[1], 29, Charte.IVOIRE, 800, 180)
		var jauge_x := 270.0
		var jauge_l := l - jauge_x - 190.0
		var cran := (jauge_l - 4 * 6.0) / 5.0
		for k in 5:
			var segment := D.rect(panneau, Rect2(jauge_x + k * (cran + 6.0), y + 31, cran, 22), couleur if k < niveau else Color(Charte.IVOIRE, .10), 5)
			segment.name = "ArbitreCran_%s_%d" % [axe[0], k]
		# Repère : la moyenne, au milieu du cran qu'elle atteint (une moyenne de 3 tombe au bout du troisième).
		var moyenne := clampf(float(moyennes.get(axe[0], 3.0)), 0.0, 5.0)
		var repere := D.rect(panneau, Rect2(jauge_x + moyenne * (cran + 6.0) - 6.0, y + 22, 3, 40), Color(Charte.IVOIRE, .65), 0)
		repere.name = "ArbitreMoyenne_" + str(axe[0])
		var mot: String = str(vu[0]).to_upper()
		var lm := R.largeur(mot, 21) + 28.0
		R.pastille(panneau, l - lm, y + 49, mot, couleur, "", "ArbitreMot_" + str(axe[0]), 21)
	var bas := 38.0 + AXES.size() * 84.0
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
	D.text(panneau, 0, 22, "AVEC NOUS CETTE SAISON", 20, Charte.IVOIRE_2, 800, 360)
	var l := (zone.size.x - 3 * 14.0) / 4.0
	for i in mini(4, derniers.size()):
		var m: Dictionary = derniers[i]
		var couleur: Color = {"V": VERT, "D": ROUGE}.get(str(m.issue), BLEU)
		var carte := D.rect(panneau, Rect2(i * (l + 14.0), 36, l, 90), Charte.PANNEAU_2, 12)
		carte.name = "ArbitreMatch%d" % i
		D.rect(carte, Rect2(0, 10, 5, 70), couleur, 2)
		var club := _club(app, m.adversaire)
		_blason(carte, club, Rect2(16, 25, 40, 40))
		var score := "%s %d-%d" % [m.issue, int(m.pour), int(m.contre)]
		var ls := R.largeur(score, 22) + 24.0
		var nom := G.club_name(club) if not club.is_empty() else "Adversaire"
		D.text(carte, 66, 36, nom, 21, Charte.IVOIRE, 700, l - 74.0).name = "ArbitreMatchNom%d" % i
		var saison := ""
		if _entier(m.get("saison")): saison = G.season_label(int(m.saison))
		if saison.length() == 9: saison = saison.substr(0, 5) + saison.substr(7)
		var quand := saison + (" · J%d" % int(m.journee) if _entier(m.get("journee")) else "")
		D.text(carte, 66, 70, quand, 17, Charte.IVOIRE_3, 500, l - 74.0 - ls)
		R.pastille(carte, l - ls - 10.0, 71, score, couleur, "", "ArbitreScore%d" % i, 22)
		var n := mini(3, int(m.jaunes) + int(m.rouges))
		for k in n:
			D.rect(carte, Rect2(l - ls - 18.0 - (n - k) * 15.0, 55, 11, 17), JAUNE if k < int(m.jaunes) else ROUGE, 2)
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
