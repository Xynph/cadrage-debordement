extends RefCounted
## Club › Histoire › Souvenirs, variante C « la ligne dans la mémoire du club » : un bandeau de quatre chiffres, puis une ligne
## par défaite ou beau moment qui a laissé une histoire (fil en pastille, écusson de l'adversaire, libellé, score, joueur concerné, date).
## Données : clubLife.memoireClub.souvenirs (memoire-club.cjs). Sans souvenir, les cinq fils possibles sont listés à zéro.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const G = preload("res://ui/game_skin.gd")
const Recit = preload("res://ui/immersive08/recit_defaite.gd")
const Records = preload("res://ui/immersive08/histoire_records.gd")
const Kit = preload("res://ui/immersive08/transfert_kit.gd")
const GrandMoment = preload("res://ui/contextual/grand_moment_memoire.gd")

const LARGEUR := 2248.0
const HAUTEUR := 1112.0
const TUILE_H := 124.0
const LIGNE_H := 104.0
## Tout ce que la mémoire du club garde : 40 défaites et 60 beaux moments ; huit lignes visibles, le reste défile.
const LIGNES_MAX := 100
const ORDRE := ["rival", "suspense", "lourde", "blessure", "serie"]
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]

## Aller sur la page (courrier, clic).
static func viser(app: Control) -> void:
	app.management_ui[load("res://ui/immersive08/club_socle.gd").KEY] = "history"
	app.management_ui.club_tab = 1
	app.management_ui.erase("club_page")
	app.management_ui[Records.KEY] = "souvenirs"

static func date_courte(iso: String) -> String:
	var p := iso.split("-")
	if p.size() != 3: return ""
	return "%d %s" % [int(p[2]), MOIS[clampi(int(p[1]) - 1, 0, 11)]]

## Saison en cours : le jour ; saison passée : le mois et l'année.
static func _date_ligne(app: Control, s: Dictionary) -> String:
	var iso := str(s.get("date", ""))
	if bool(s.get("sans_jour", false)): return G.season_label(s.get("saison", 1))
	var m: Variant = app.model.get("clubLife", {}).get("memoireClub")
	if iso.length() < 10 or not m is Dictionary or int(s.get("saison", 0)) >= int(m.get("saison", 0)): return date_courte(iso)
	return "%s %s" % [MOIS[clampi(int(iso.substr(5, 2)) - 1, 0, 11)], iso.substr(0, 4)]

static func construire(app: Control, canvas: Control) -> void:
	var page := Control.new()
	page.name = "ClubSouvenirs"
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(page)
	D.place(page, Rect2(0, 214, LARGEUR, HAUTEUR))
	var liste := Recit.souvenirs(app.model)
	var compte := {}
	for g: String in ORDRE: compte[g] = 0
	for s: Variant in liste:
		if s is Dictionary: compte[str(s.get("genre", ""))] = int(compte.get(str(s.get("genre", "")), 0)) + 1
	# Beaux moments mêlés aux défaites, du plus récent au plus ancien.
	var beaux := Recit.moments(app.model)
	# Finales perdues : la scène s'ajoute à la ligne de la défaite si elle y est déjà, sinon une ligne à elle.
	var finales: Array = []
	for f: Dictionary in GrandMoment.finales_perdues(app):
		var deja := -1
		for i in liste.size():
			var x: Variant = liste[i]
			if x is Dictionary and int(x.get("saison", 0)) == int(f.saison) and x.get("pour") == f.pour and x.get("contre") == f.contre and x.get("adversaire") is Dictionary and f.adversaire is Dictionary and str(int(x.adversaire.get("id", -1))) == str(int(f.adversaire.get("id", -2))): deja = i
		if deja < 0: finales.append(f)
		else:
			liste = liste.duplicate()
			liste[deja] = (liste[deja] as Dictionary).merged({"fiche": f.fiche})
	if not beaux.is_empty() or not finales.is_empty():
		liste = liste + beaux + finales
		liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a.get("date", "")) > str(b.get("date", "")))
	var total := Recit.souvenirs(app.model).size() + beaux.size() + finales.size()
	var dernier: Dictionary = liste[0] if not liste.is_empty() and liste[0] is Dictionary else {}
	var tuiles := [
		["Souvenirs", str(total), Charte.CREME],
		["Beaux moments", str(beaux.size()), Charte.GAIN if not beaux.is_empty() else Charte.GRIS_VERT],
		["Derbys à rendre", str(compte.rival), Charte.DORE if compte.rival > 0 else Charte.GRIS_VERT],
		["Perdus d’un rien", str(compte.suspense), Charte.INTENSIF if compte.suspense > 0 else Charte.GRIS_VERT],
		["Dernier", date_courte(str(dernier.get("date", ""))) if not dernier.is_empty() else "–", Charte.CREME],
	]
	# Quatre tuiles : « Beaux moments » prend la place de « Perdus d’un rien » dès qu'il y en a.
	tuiles.remove_at(1 if beaux.is_empty() else 3)
	var l := (LARGEUR - 3.0 * 24.0) / 4.0
	for k in 4: _tuile(page, Rect2(k * (l + 24.0), 0, l, TUILE_H), tuiles[k][0], tuiles[k][1], tuiles[k][2], k)
	var panneau := D.rect(page, Rect2(0, TUILE_H + 24.0, LARGEUR, HAUTEUR - TUILE_H - 24.0), Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "SouvenirsPanneau"
	# En-têtes de colonnes.
	for e: Array in [["FIL", 28.0], ["ADVERSAIRE", 232.0], ["SCORE", 1280.0], ["AVEC", 1560.0], ["DATE", 2000.0]]:
		D.text(panneau, e[1], 50, e[0], 20, Charte.IVOIRE_3, 700, 190)
	if liste.is_empty():
		_ligne_vide(panneau, 72.0, ORDRE[0])
	else:
		var defile := ScrollContainer.new()
		defile.name = "SouvenirsDefile"
		defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panneau.add_child(defile)
		D.place(defile, Rect2(0, 72.0, LARGEUR, LIGNE_H * 8.0))
		var contenu := Control.new()
		contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		contenu.custom_minimum_size.y = C.px(LIGNE_H * mini(liste.size(), LIGNES_MAX))
		defile.add_child(contenu)
		for i in mini(liste.size(), LIGNES_MAX):
			if liste[i] is Dictionary: _ligne(app, contenu, i * LIGNE_H, liste[i], i)
	Recit.sans_infobulle(page)

static func _tuile(page: Control, zone: Rect2, libelle: String, valeur: String, couleur: Color, k: int) -> void:
	var t := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_CARTE)
	t.name = "SouvenirsTuile%d" % k
	D.text(t, 28, 44, libelle.to_upper(), 21, Charte.GRIS_VERT, 700, zone.size.x - 56)
	D.text(t, 28, 104, valeur, 60, couleur, 800, zone.size.x - 56).name = "SouvenirsValeur%d" % k

static func _filet(panneau: Control, y: float) -> void:
	D.rect(panneau, Rect2(24, y - 1.0, LARGEUR - 48.0, 2), Charte.FILET)

static func _ligne(app: Control, panneau: Control, y: float, s: Dictionary, i: int) -> void:
	var genre := str(s.get("genre", "lourde"))
	var rang := D.rect(panneau, Rect2(14, y, LARGEUR - 28.0, LIGNE_H - 4.0), Color.TRANSPARENT, Charte.RAYON_CARTE)
	rang.name = "SouvenirLigne%d" % i
	var base := LIGNE_H / 2.0 + 10.0
	Recit.pastille(rang, Rect2(14, LIGNE_H / 2.0 - 22.0, 176, 40), genre, "SouvenirFil%d" % i)
	var adv: Dictionary = s.get("adversaire", {}) if s.get("adversaire") is Dictionary else {}
	var moment := genre in Recit.BEAUX
	var club: Dictionary = app.model.get("club", {})
	# Titre sans finale, montée, sélection : pas d'adversaire, l'écusson est le nôtre.
	var ecu := Recit.ecusson(app, rang, Rect2(218, (LIGNE_H - 62.0) / 2.0 - 2.0, 62, 62), adv.get("id", club.get("id")), str(adv.get("nom", club.get("name", ""))))
	ecu.name = "SouvenirEcusson%d" % i
	D.text(rang, 304, base - 14.0, str(s.get("libelle", "")), 30, Charte.CREME, 800, 900).name = "SouvenirLibelle%d" % i
	D.text(rang, 304, base + 18.0, "face à " + str(adv.get("nom", "")) if not adv.is_empty() else str(club.get("name", "")), 22, Charte.GRIS_VERT, 600, 900)
	if s.get("pour") != null and s.get("contre") != null: Recit.score(rang, 1520.0, base + 4.0, s.pour, s.contre, 44, "", Charte.GAIN if moment else Charte.PERTE)
	var j: Variant = s.get("joueur")
	if j is Dictionary:
		Recit.visage(app, rang, Rect2(1560, (LIGNE_H - 56.0) / 2.0 - 2.0, 56, 56), str(j.get("id", "")), "SouvenirVisage%d" % i)
		D.text(rang, 1634, base, str(j.get("nom", "")), 26, Charte.CREME, 700, 340).name = "SouvenirJoueur%d" % i
	D.text(rang, 2200.0 - 28.0, base, _date_ligne(app, s), 24, Charte.GRIS_VERT, 600, 200, HORIZONTAL_ALIGNMENT_RIGHT)
	# Ligne cliquable : le joueur (sa fiche) sinon l'adversaire (sa fiche de club) ; sans bulle ni son.
	var b := Button.new()
	b.name = "SouvenirOuvrir%d" % i
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	for look: String in ["normal", "focus"]: b.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", C.box(Color(Charte.CREME, 0.06), Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	b.add_theme_stylebox_override("pressed", C.box(Color(Charte.CREME, 0.1), Color.TRANSPARENT, Charte.RAYON_CARTE, 0))
	rang.add_child(b)
	D.place(b, Rect2(0, 0, LARGEUR - 28.0, LIGNE_H - 4.0))
	if j is Dictionary and not str(j.get("id", "")).is_empty(): b.pressed.connect(Recit.ouvrir_fiche.bind(app, str(j.get("id", ""))))
	elif adv.get("id") != null: b.pressed.connect(Kit.ouvrir_club.bind(app, adv.get("id")))
	# Titre, montée ou finale perdue : la scène se revoit d'ici (à la place du joueur, qui garde la ligne).
	var fiche := GrandMoment.souvenir(app, s)
	if not fiche.is_empty():
		var revoir := D.button(rang, Rect2(1560 if not j is Dictionary else 1290, (LIGNE_H - 60.0) / 2.0 - 2.0, 250, 56), "Revoir", app.contextual_director.revoir_moment.bind(fiche), false, "play", true, Color.WHITE, "SouvenirRevoir%d" % i)
		C.style_bouton_contour(revoir, 22)
	_filet(panneau, y + LIGNE_H - 2.0)

## Sans souvenir : les cinq fils possibles, à zéro, en gris lisible (la même ligne qu'un souvenir, sans adversaire).
static func _ligne_vide(panneau: Control, y: float, genre: String) -> void:
	var rang := D.rect(panneau, Rect2(14, y, LARGEUR - 28.0, LIGNE_H - 4.0), Color.TRANSPARENT, Charte.RAYON_CARTE)
	rang.name = "SouvenirVide_" + genre
	Recit.pastille(rang, Rect2(14, LIGNE_H / 2.0 - 22.0, 176, 40), genre)
	D.text(rang, 304, LIGNE_H / 2.0 + 10.0, "–", 30, Charte.GRIS_VERT, 800, 200)
	_filet(panneau, y + LIGNE_H - 2.0)
