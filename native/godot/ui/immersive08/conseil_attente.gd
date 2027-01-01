extends RefCounted
## Note du conseil avant le premier bilan (revue des écrans du 01/01/2027, accord de Léo) : le président, la confiance du
## moment placée sur l'échelle des lettres, la date du premier bilan et les domaines jugés avec leur poids. Contenu de la
## petite fenêtre ouverte par conseil_lettre.gd (`fenetre_lettre`) ; dès le premier bilan, elle reprend son histogramme.
## Lecture seule : le conseil rend un bilan tous les trois matchs de championnat (dist/career-integration.js).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Visuel = preload("res://ui/strategy_visuals.gd")
const Office = preload("res://ui/immersive08/office.gd")

const LARGEUR := 1124.0
const HAUTEUR := 590.0
const TOUS_LES := 3
## Pictogramme et couleur des domaines (mêmes couleurs que le panneau « Le conseil »).
const DOMAINES := {"results": ["trophy", Pastilles.BLEU], "finances": ["money", Pastilles.VERT], "youth": ["school", Pastilles.TURQUOISE], "supporters": ["people", Pastilles.ORANGE], "jeu": ["tactic", Pastilles.VIOLET]}

## Rencontre de championnat après laquelle tombe le prochain bilan, et matchs déjà joués depuis le dernier : {match, faits}.
static func prochain_bilan(model: Dictionary) -> Dictionary:
	var faits := int(model.get("club", {}).get("played", 0)) % TOUS_LES
	var venir: Array = model.get("calendar", []).filter(func(f: Variant) -> bool: return f is Dictionary and not f.get("played", false) and str(f.get("phase", "")) == "league")
	var rang := TOUS_LES - faits - 1
	return {"match": venir[rang] if rang < venir.size() else {}, "faits": faits}

static func bloc(app: Control, confiance: Variant, familles: Array, domaines: Array) -> Control:
	var Lettre: Script = load("res://ui/immersive08/conseil_lettre.gd")
	var page := Control.new()
	page.name = "ConseilAttente"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.custom_minimum_size = Vector2(C.px(LARGEUR), C.px(HAUTEUR))
	_president(page, app)
	_note(page, Lettre, confiance, familles)
	_bilan(page, app)
	D.text(page, 0, 412, "CE QU’IL JUGERA", 21, Charte.IVOIRE_2, 700, 500)
	var large := (LARGEUR - 4.0 * 14.0) / 5.0
	for i in domaines.size():
		var dom: Array = domaines[i]
		var style: Array = DOMAINES.get(str(dom[0]), ["info", Charte.IVOIRE_2])
		var carte := D.rect(page, Rect2(i * (large + 14.0), 430, large, 156), Charte.PANNEAU_2, Charte.RAYON_CARTE)
		carte.name = "ConseilAttente_" + str(dom[0])
		var image := Visuel.picto(str(style[0]), 38, style[1])
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(image)
		D.place(image, Rect2(18, 20, 38, 38))
		D.text(carte, large - 18, 54, "%d %%" % int(dom[2]), 38, style[1], 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)
		D.text(carte, 18, 102, str(dom[1]), 26, Charte.IVOIRE, 700, large - 32)
		D.rect(carte, Rect2(18, 124, large - 36, 10), Charte.PANNEAU_3, 5)
		D.rect(carte, Rect2(18, 124, (large - 36) * float(dom[2]) / 50.0, 10), style[1], 5)
	return page

static func _president(page: Control, app: Control) -> void:
	var carte := D.rect(page, Rect2(0, 0, 290, 372), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "ConseilAttentePresident"
	var president: Dictionary = load("res://ui/immersive08/organigramme_donnees.gd").president(app).p.duplicate()
	president["portraitRole"] = "staff"
	load("res://ui/immersive08/office_priorites_groupe.gd")._portrait_cercle(carte, Rect2(55, 20, 180, 180), president, Charte.VERT_CLAIR)
	var nom := str(president.get("name", ""))
	var connu := nom != "Président"
	var ecrit := D.text(carte, 145, 276, Kit.casse(nom) if connu else "Le président", 28, Charte.IVOIRE, 800, 270, HORIZONTAL_ALIGNMENT_CENTER)
	D.fit_title(ecrit, 270, 62)
	if connu: D.text(carte, 145, 312, "Président", 23, Charte.IVOIRE_2, 600, 270, HORIZONTAL_ALIGNMENT_CENTER)

## Lettre et confiance du moment, puis l'échelle de E à A : la famille actuelle en couleur, un repère à la confiance.
static func _note(page: Control, Lettre: Script, confiance: Variant, familles: Array) -> void:
	var x := 306.0
	var large := LARGEUR - x
	var carte := D.rect(page, Rect2(x, 0, large, 216), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "ConseilAttenteNote"
	var teinte: Color = Lettre.couleur(confiance)
	var connue: bool = confiance is int or confiance is float
	var mot: String = "CONFIANCE " + str(Lettre.palier(confiance)).to_upper() if connue else "CONFIANCE"
	D.text(carte, 24, 60, mot, 38, teinte, 800, 520).add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(carte, large - 24, 62, "%s / 100" % G.n(confiance) if connue else "—", 36, Charte.IVOIRE, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	var barre := large - 48.0
	var bas := 0.0
	var triees: Array = familles.duplicate()
	triees.reverse()
	for i in triees.size():
		var debut := float(triees[i][1])
		var fin := float(triees[i + 1][1]) if i + 1 < triees.size() else 100.0
		var actuelle: bool = Lettre.lettre(confiance).begins_with(str(triees[i][0]))
		var ton: Color = teinte if actuelle else Lettre.couleur(int(debut) + 1)
		var zone := Rect2(24 + barre * debut / 100.0 + (2 if i > 0 else 0), 106, barre * (fin - debut) / 100.0 - (2 if i > 0 else 0), 56)
		var part := D.rect(carte, zone, ton if actuelle else Color(ton, .22), Charte.RAYON_PETIT)
		part.name = "ConseilFamille_" + str(triees[i][0])
		D.text(part, zone.size.x / 2.0, 41, Lettre.lettre(confiance) if actuelle else str(triees[i][0]), 34, Lettre.encre(confiance) if actuelle else ton, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if debut > 0.0: D.text(carte, 24 + barre * debut / 100.0, 194, str(int(debut)), 22, Charte.IVOIRE_2, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
		bas = fin
	D.text(carte, 24, 194, "0", 22, Charte.IVOIRE_2, 700, 40)
	D.text(carte, 24 + barre, 194, str(int(bas)), 22, Charte.IVOIRE_2, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	if not connue: return
	var repere := D.rect(carte, Rect2(24 + barre * clampf(float(confiance) / 100.0, 0.0, 1.0) - 3, 96, 6, 76), Charte.IVOIRE, 3)
	repere.name = "ConseilAttenteRepere"

static func _bilan(page: Control, app: Control) -> void:
	var x := 306.0
	var large := LARGEUR - x
	var carte := D.rect(page, Rect2(x, 232, large, 140), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "ConseilAttenteBilan"
	var suite := prochain_bilan(app.model)
	var f: Dictionary = suite.match
	var gauche := 24.0
	if not f.is_empty():
		var adversaire := Office.fixture_opponent(app.model, f)
		var image: Control = G.crest(adversaire, C.px(96), 7.5)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(image)
		D.place(image, Rect2(24, 22, 96, 96))
		gauche = 144.0
		D.text(carte, gauche, 82, load("res://ui/immersive08/transfert_kit.gd").date_courte(f.get("date")).to_upper(), 42, Charte.IVOIRE, 800, 400).add_theme_font_override("font", Charte.TITRE_FICHE)
		D.text(carte, gauche, 116, "après " + G.club_name(adversaire), 24, Charte.IVOIRE_2, 600, 420)
	else: D.text(carte, gauche, 82, "APRÈS 3 MATCHS", 42, Charte.IVOIRE, 800, 500).add_theme_font_override("font", Charte.TITRE_FICHE)
	D.text(carte, gauche, 36, "PREMIER BILAN", 21, Charte.IVOIRE_2, 700, 400)
	# Trois matchs de championnat par bilan : un ballon par match, plein une fois joué.
	D.text(carte, large - 24, 36, "MATCHS JOUÉS", 21, Charte.IVOIRE_2, 700, 220, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in TOUS_LES:
		var joue: bool = i < int(suite.faits)
		var rond := D.rect(carte, Rect2(large - 24 - 56 - (TOUS_LES - 1 - i) * 68.0, 58, 56, 56), Charte.VERT_FRANC if joue else Charte.PANNEAU_3, 28)
		rond.name = "ConseilAttenteMatch%d" % i
		D.text(rond, 28, 38, str(i + 1), 28, Charte.IVOIRE if joue else Charte.IVOIRE_3, 800, 56, HORIZONTAL_ALIGNMENT_CENTER)
