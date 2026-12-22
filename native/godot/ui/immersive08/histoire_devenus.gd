extends RefCounted
## Club › Histoire › Anciens et recrues, maquette C validée par Léo (07/12/2026) : saison par saison, les arrivés (temps de
## jeu, coût, Niveau) et les partis (où ils sont aujourd'hui, Niveau connu), solde des transferts. Barre de couleur =
## verdict. Données : model.devenusClub (contrat docs/devenus-contrat.md). « – » = inconnu. Le Niveau est la lettre du
## staff (jamais le chiffre). Un joueur encore dans le jeu ouvre sa fiche ; la page ne défile pas, seule la liste défile.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const V = preload("res://ui/immersive08/histoire_visuels.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const Legendes = preload("res://ui/immersive08/histoire_legendes.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Competition = preload("res://ui/immersive08/competition_canvas.gd")
const Notation = preload("res://ui/notation_staff.gd")
const EntityLink = preload("res://ui/entity_link.gd")
const Dossier = preload("res://ui/dossier_adverse.gd")

## Saison montrée seule ("" = toutes).
const FILTRE := "club_devenus_saison"
const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const ENTETE_H := 66.0
const SAISON_X := 24.0
const ARR_X := 166.0
const COTE_W := 930.0
const MIL_X := 1106.0
const PAR_X := 1118.0
const SOLDE_DROITE := 2224.0
const SOLDE_W := 164.0
const TUILE_H := 84.0
const ECART := 10.0
const MARGE := 14.0
## Hauteur d'une saison étirée quand la liste ne remplit pas la page.
const RANGEE_MAX := 190.0
const JAUNE := Color("e8bd4f")
const VIOLET := Color("b08cff")
## [libellé, couleur, tracé du pictogramme] par verdict.
const VERDICTS := {
	"bonnePioche": ["Bonne pioche", Charte.GAIN, "M6 15l6-6 6 6"],
	"correct": ["Correct", JAUNE, "M5 12.5l4.5 4.5L19 7.5"],
	"rate": ["Raté", Charte.PERTE, "M6 6l12 12M18 6L6 18"],
	"regrette": ["Regretté", Records.ORANGE, "M12 5v9M12 18.5v.5"],
}
const MOTIFS := {"vente": "Vente", "finContrat": "Fin de contrat", "retraite": "Retraite", "depart": "Départ"}
const ENTREE := "M10 17l5-5-5-5M15 12H3M14 3h5a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2h-5"
const SORTIE := "M16 17l5-5-5-5M21 12H9M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"
const MEDAILLE := Legendes.MEDAILLE

static func data(app: Control) -> Dictionary:
	return app.model.get("devenusClub") if app.model.get("devenusClub") is Dictionary else {}

static func construire(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ClubFormer"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 214, LARGEUR, HAUTEUR))
	var carte := V.panneau(page, Rect2(0, 0, LARGEUR, HAUTEUR), "ClubFormerTable")
	var saisons: Array = data(app).get("saisons", [])
	var choix := str(app.management_ui.get(FILTRE, ""))
	var vues := saisons.filter(func(s: Dictionary) -> bool: return str(s.saison) == choix)
	if vues.is_empty():
		vues = saisons
		choix = ""
	_entete(app, carte, saisons, choix)
	if vues.is_empty():
		V.ecrire(carte, 0, HAUTEUR / 2.0 + 20, "–", 44, Charte.IVOIRE_3, 700, LARGEUR, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubFormerEmpty"
		return
	_liste(app, carte, vues)

static func _entete(app: Control, carte: Control, saisons: Array, choix: String) -> void:
	D.rect(carte, Rect2(0, 0, LARGEUR, ENTETE_H), Charte.BANDEAU_ENTETE, 24)
	D.rect(carte, Rect2(0, ENTETE_H / 2.0, LARGEUR, ENTETE_H / 2.0), Charte.BANDEAU_ENTETE, 0)
	V.ecrire(carte, SAISON_X, 42, "SAISON", 19, Charte.IVOIRE_3, 700, 124)
	var x := _titre(carte, ARR_X, ENTREE, "ARRIVÉS", Charte.GAIN)
	for cle: String in ["bonnePioche", "correct", "rate"]: x = _legende(carte, x, cle)
	x = _titre(carte, PAR_X, SORTIE, "PARTIS · OÙ ILS SONT", Records.ORANGE)
	_legende(carte, x, "regrette")
	V.ecrire(carte, SOLDE_DROITE, 42, "TRANSFERTS", 19, Charte.IVOIRE_3, 700, SOLDE_W, HORIZONTAL_ALIGNMENT_RIGHT)
	if saisons.size() > 1: _filtre(app, carte, saisons, choix)

## Titre d'une colonne ; rend l'abscisse libre à sa droite.
static func _titre(carte: Control, x: float, trace: String, texte: String, couleur: Color) -> float:
	V.trait_svg(carte, Rect2(x, 22, 22, 22), trace, couleur)
	var l := V.largeur_texte(texte, 19) + 4
	V.ecrire(carte, x + 30, 42, texte, 19, couleur, 700, l)
	return x + 30 + l + 18

static func _legende(carte: Control, x: float, cle: String) -> float:
	var v: Array = VERDICTS[cle]
	var texte := str(v[0]).to_upper()
	var l := V.largeur_texte(texte, 18) + 18 + 8 + 28
	var puce := D.rect(carte, Rect2(x, 16, l, 34), Color(v[1], .16), 999)
	puce.name = "ClubFormerLegend_" + cle
	V.trait_svg(puce, Rect2(13, 8, 18, 18), str(v[2]), v[1])
	V.ecrire(puce, 39, 24, texte, 18, v[1], 700, l - 46)
	return x + l + 8

## « Toutes les saisons ▾ » : la liste s'ouvre sous le bouton, un clic choisit.
static func _filtre(app: Control, carte: Control, saisons: Array, choix: String) -> void:
	var texte := "Toutes les saisons" if choix.is_empty() else choix
	var l := V.largeur_texte(texte, 19) + 70
	var zone := Rect2(PAR_X + COTE_W - l, 12, l, 42)
	var bouton := V.zone_cliquable(carte, zone, "ClubFormerFilter", "Saison", 999)
	V.styler(bouton, Charte.PANNEAU_3, Color(Charte.IVOIRE, .16), 999, 1)
	V.ecrire(bouton, 22, 28, texte, 19, Charte.IVOIRE, 700, l - 66)
	V.trait_svg(bouton, Rect2(l - 40, 12, 18, 18), "M6 9l6 6 6-6", Charte.IVOIRE)
	var menu := PopupMenu.new()
	menu.name = "ClubFormerSeasons"
	menu.add_theme_font_override("font", C.BOLD)
	menu.add_theme_font_size_override("font_size", C.font_px(20))
	menu.add_theme_stylebox_override("panel", C.box(Charte.PANNEAU_3, Color(Charte.IVOIRE, .16), 12, 8))
	menu.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .12), Color.TRANSPARENT, 6, 8))
	for cle: String in ["font_color", "font_hover_color"]: menu.add_theme_color_override(cle, Charte.IVOIRE)
	var valeurs: Array[String] = [""]
	menu.add_radio_check_item("Toutes les saisons", 0)
	for s: Dictionary in saisons:
		menu.add_radio_check_item(str(s.saison), valeurs.size())
		valeurs.append(str(s.saison))
	for i in valeurs.size(): menu.set_item_checked(i, valeurs[i] == choix)
	menu.id_pressed.connect(func(id: int):
		app.management_ui[FILTRE] = valeurs[id]
		app._render.call_deferred())
	bouton.add_child(menu)
	bouton.pressed.connect(func():
		var cadre := bouton.get_global_rect()
		var origine := Vector2i(cadre.position.x, cadre.end.y + 4)
		if not bouton.get_viewport().gui_embed_subwindows: origine += bouton.get_window().position
		menu.popup(Rect2i(origine, Vector2i(int(cadre.size.x), 0))))

## Tuiles par ligne : deux quand le plancher de lecture grossit les textes (petites fenêtres), trois sinon.
static func par_ligne() -> int:
	return 2 if C.px(18) < C.plancher else 3

static func hauteur_saison(s: Dictionary) -> float:
	var n := maxi(s.get("arrives", []).size(), s.get("partis", []).size())
	var lignes := maxi(1, ceili(n / float(par_ligne())))
	return MARGE * 2 + lignes * TUILE_H + (lignes - 1) * ECART

static func _liste(app: Control, carte: Control, saisons: Array) -> void:
	var place := HAUTEUR - ENTETE_H - 12.0
	var hauteurs: Array[float] = []
	var total := 0.0
	for s: Dictionary in saisons:
		hauteurs.append(hauteur_saison(s))
		total += hauteurs[-1]
	var bonus := maxf(0.0, (place - total) / saisons.size())
	total = 0.0
	for i in hauteurs.size():
		hauteurs[i] = maxf(hauteurs[i], minf(RANGEE_MAX, hauteurs[i] + bonus))
		total += hauteurs[i]
	var fond := Legendes._liste(carte, Rect2(0, ENTETE_H, LARGEUR - 4, place), "ClubFormerList", total)
	var y := 0.0
	for i in saisons.size():
		_saison(app, fond, i, y, hauteurs[i], saisons[i])
		y += hauteurs[i]

static func _saison(app: Control, fond: Control, i: int, y: float, h: float, s: Dictionary) -> void:
	var rangee := D.rect(fond, Rect2(12, y, LARGEUR - 28, h), Color.TRANSPARENT, 0)
	rangee.name = "ClubFormerSeason_%d" % i
	load("res://ui/survol_ligne.gd").rayer_ligne(rangee, i)
	rangee.mouse_filter = Control.MOUSE_FILTER_PASS
	rangee.set_meta("saison", str(s.saison))
	D.line(fond, Vector2(24, y), Vector2(LARGEUR - 24, y), Charte.FILET)
	D.rect(rangee, Rect2(MIL_X - 12, 8, 2, h - 16), Charte.FILET)
	V.ecrire(rangee, SAISON_X - 12, h / 2.0 + 11, str(s.saison), V.taille_pour(str(s.saison), 30, 132, 800), Charte.IVOIRE, 800, 134).name = "ClubFormerYear"
	_cote(app, rangee, ARR_X - 12, h, s.get("arrives", []), true, i)
	_cote(app, rangee, PAR_X - 12, h, s.get("partis", []), false, i)
	var solde: Variant = s.get("solde")
	var texte := "–"
	var couleur := Charte.IVOIRE_3
	if solde != null:
		texte = Pastilles.euros_courts(solde)
		if float(solde) > 0.0:
			texte = "+" + texte
			couleur = Charte.GAIN
		elif float(solde) < 0.0: couleur = Charte.PERTE
		else: couleur = Charte.IVOIRE_2
	V.ecrire(rangee, SOLDE_DROITE - 12, h / 2.0 + 10, texte, V.taille_pour(texte, 28, SOLDE_W, 800), couleur, 800, SOLDE_W, HORIZONTAL_ALIGNMENT_RIGHT).name = "ClubFormerBalance"

static func _cote(app: Control, rangee: Control, x: float, h: float, joueurs: Array, arrivee: bool, saison: int) -> void:
	var sens := "In" if arrivee else "Out"
	if joueurs.is_empty():
		V.ecrire(rangee, x, h / 2.0 + 10, "–", 28, Charte.IVOIRE_3, 700, 40).name = "ClubFormerNone" + sens
		return
	var n := par_ligne()
	var largeur := (COTE_W - ECART * (n - 1)) / n
	var lignes := ceili(joueurs.size() / float(n))
	var haut := (h - lignes * TUILE_H - (lignes - 1) * ECART) / 2.0
	for j in joueurs.size():
		var zone := Rect2(x + (j % n) * (largeur + ECART), haut + floori(j / float(n)) * (TUILE_H + ECART), largeur, TUILE_H)
		_tuile(app, rangee, zone, "ClubFormer%s_%d_%d" % [sens, saison, j], joueurs[j], arrivee)

static func _personne(app: Control, source: String, id: String) -> Dictionary:
	for p: Variant in app.model.get(source, []):
		if p is Dictionary and str(p.get("id", "")) == id: return p
	return {}

## Lettre du staff (jamais le chiffre) : la même que l'Effectif ou la fiche quand le joueur y est, sinon l'estimation tirée
## de la valeur connue ; {} = inconnu.
static func lettre(app: Control, l: Dictionary, arrivee: bool) -> Dictionary:
	var id := str(l.get("id", ""))
	var ici := bool(l.get("auClub", false)) if arrivee else bool(l.get("ou", {}).get("revenu", false))
	var note := {}
	if ici:
		var notre := _personne(app, "squad", id)
		if not notre.is_empty(): note = Notation.lettre_niveau(app.model, notre, true)
	var valeur: Variant = null
	if note.is_empty() and arrivee: valeur = l.get("niveau")
	elif note.is_empty():
		var libre := _personne(app, "market", id)
		if not libre.is_empty(): note = Notation.lettre_niveau(app.model, libre, false)
		if int(note.get("bas", -1)) < 0 and l.get("niveauActuel") is Dictionary: valeur = l.niveauActuel.get("valeur")
	if valeur != null: note = Notation.lettre_note(app.model, {"id": id}, float(valeur), false, "niveau")
	return note if int(note.get("bas", -1)) >= 0 else {}

## « 220 k€ », « Libre », « Formé », « – ».
static func cout(l: Dictionary) -> String:
	if str(l.get("origine", "")) == "formation": return "Formé"
	if str(l.get("origine", "")) == "libre": return "Libre"
	return Pastilles.euros_courts(l.montant) if l.get("montant") != null else "–"

static func _tuile(app: Control, parent: Control, zone: Rect2, id: String, l: Dictionary, arrivee: bool) -> void:
	var verdict := str(l.get("verdict")) if l.get("verdict") != null else ""
	var ou: Dictionary = l.get("ou", {})
	var retraite := not arrivee and bool(ou.get("retraite", false))
	var couleur: Color = VERDICTS[verdict][1] if VERDICTS.has(verdict) else (VIOLET if retraite else Records.GRIS)
	var tuile := D.rect(parent, zone, Charte.PANNEAU_2, 12)
	tuile.name = id
	tuile.set_meta("verdict", verdict)
	tuile.set_meta("joueur", str(l.get("id", "")))
	tuile.mouse_filter = Control.MOUSE_FILTER_PASS
	D.rect(tuile, Rect2(0, 8, 6, zone.size.y - 16), couleur, 999)
	Legendes.portrait(app, tuile, Rect2(14, (zone.size.y - 54) / 2.0, 54, 54), l, Color.TRANSPARENT)
	var note := lettre(app, l, arrivee)
	var pastille := 38.0
	var avec_note := not retraite
	var x := 78.0
	var place := zone.size.x - x - (pastille + 14 if avec_note else 8.0)
	var nom := Legendes.court(Legendes.txt(l.get("nom")), 22, place, 18.0)
	if nom.is_empty(): nom = "–"
	V.ecrire(tuile, x, 36, nom, V.taille_pour(nom, 22, place, 700, 12), Charte.IVOIRE, 700, place).name = "ClubFormerName"
	if arrivee: _detail_arrivee(tuile, x, place, l, couleur)
	else: _detail_depart(app, tuile, x, place, ou)
	if avec_note:
		if note.is_empty(): V.ecrire(tuile, zone.size.x - pastille - 10, zone.size.y / 2.0 + 9, "–", 24, Charte.IVOIRE_3, 700, pastille, HORIZONTAL_ALIGNMENT_CENTER).name = "ClubFormerNoLevel"
		else: Notation.pastille_note(tuile, zone.size.x - pastille - 10, zone.size.y / 2.0, note, pastille, "ClubFormerLevel")
	var bulle: Array[String] = [Legendes.txt(l.get("nom"))]
	if not Legendes.txt(l.get("poste")).is_empty(): bulle.append(Legendes.txt(l.get("poste")))
	if not arrivee:
		bulle.append(str(MOTIFS.get(str(l.get("motif", "")), "Départ")))
		if l.get("montant") != null and float(l.montant) > 0.0: bulle.append(Pastilles.euros_courts(l.montant))
		if ou.get("club") is Dictionary and ou.club.get("nom") != null: bulle.append(str(ou.club.nom))
	if VERDICTS.has(verdict): bulle.append(str(VERDICTS[verdict][0]))
	tuile.tooltip_text = " · ".join(bulle)
	var joueur := Legendes.txt(l.get("id"))
	var fiche := not joueur.is_empty() and EntityLink.available(app, "player", joueur)
	# Joueur d'un autre club : son dossier, comme depuis la page de ce club.
	if fiche or (not retraite and Dossier.disponible(app, joueur)):
		var lien := V.zone_cliquable(tuile, Rect2(Vector2.ZERO, zone.size), id + "_lien", tuile.tooltip_text, 12)
		if fiche: EntityLink.bind(lien, app, EntityLink.target("player", joueur), Legendes.txt(l.get("nom")))
		else: lien.pressed.connect(func(): Dossier.ouvrir(app, joueur, Legendes.txt(l.get("nom"))))

static func _detail_arrivee(tuile: Control, x: float, place: float, l: Dictionary, couleur: Color) -> void:
	var temps := "%d %%" % int(l.tempsJeu) if l.get("tempsJeu") != null else "–"
	var reste := "· " + cout(l)
	var t := V.taille_pour(temps + "  " + reste, 18, place, 600, 12)
	var w := V.largeur_texte(temps, t) + 4
	V.ecrire(tuile, x, 64, temps, t, couleur if l.get("verdict") != null else Charte.IVOIRE_2, 700, w).name = "ClubFormerPlayed"
	V.ecrire(tuile, x + w + 4, 64, reste, t, Charte.IVOIRE_2, 600, place - w - 4).name = "ClubFormerCost"

## Où il est aujourd'hui : son club (blason), de retour chez nous, libre, à la retraite ou « – ».
static func _detail_depart(app: Control, tuile: Control, x: float, place: float, ou: Dictionary) -> void:
	var texte := "–"
	var club := {}
	var couleur := Charte.IVOIRE_2
	if bool(ou.get("retraite", false)):
		texte = "Retraite"
		couleur = VIOLET
		V.trait_svg(tuile, Rect2(x, 48, 20, 20), MEDAILLE, VIOLET)
		x += 26
		place -= 26
	elif bool(ou.get("revenu", false)):
		texte = "De retour"
		couleur = Charte.GAIN
		club = app.model.get("club", {})
	elif ou.get("club") is Dictionary:
		club = Competition._target_club(app, str(int(ou.club.get("id", -1))))
		texte = str(ou.club.nom) if ou.club.get("nom") != null else (G.club_name(club) if not club.is_empty() else "–")
	elif bool(ou.get("libre", false)): texte = "Libre"
	if not club.is_empty():
		# Écusson de 22 : sans initiales (elles débordent sur le nom).
		var ecusson := G.crest(club, C.px(22), 1.0e8)
		ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ecusson.custom_minimum_size = Vector2.ZERO
		tuile.add_child(ecusson)
		D.place(ecusson, Rect2(x, 47, 22, 22))
		x += 28
		place -= 28
	var t := V.taille_pour(texte, 18, place, 600, 12)
	# Nom de club trop long pour la tuile : son sigle (nom entier dans l'infobulle).
	if V.largeur_texte(texte, t, 600) > place and not club.is_empty(): texte = G.club_abbr(club)
	V.ecrire(tuile, x, 64, texte, t, couleur, 600, place).name = "ClubFormerWhere"
