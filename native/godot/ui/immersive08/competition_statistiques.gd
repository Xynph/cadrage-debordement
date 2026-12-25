extends RefCounted
## Compétitions › Statistiques (choix de Léo du 07/12/2026 : les trois maquettes A, B et C, « exploitées dans différents
## domaines pour faire plein de stats ») : trois sous-onglets, sans défilement.
##  - JOUEURS (maquette A) : bandeau du club et chiffres de la ligue, trois classements individuels côte à côte (visage,
##    poste, blason, barre ; ton club surligné), chaque colonne au choix parmi toutes les statistiques mesurées, familles
##    en pastilles ; derniers résultats, meilleure attaque / défense ; colonne de droite des autres onglets.
##  - CLUBS (maquette B) : nuage des blasons avec zones, paire d'axes au choix, chiffres clés du club avec rang, meilleurs
##    joueurs, derniers résultats.
##  - SAISON (maquette C) : journées du club, trajectoire du rang journée par journée, barres par domaine contre la
##    moyenne de la ligue, grande liste triable par pastilles avec « Mon club ».
## Données : commande moteur en lecture seule `competition_stats` (native/engine/stats-competition.cjs), gardée par
## championnat et instant de carrière. Joueurs : toutes compétitions, matchs au moteur complet ; aucune valeur inventée
## (vieille carrière : « — »). Coordonnées du gabarit 2248 × 1240 ; page posée par competition_canvas.gd.

const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Link = preload("res://ui/entity_link.gd")
const Survol = preload("res://ui/survol_ligne.gd")
const Postes = preload("res://ui/squad_views_socle.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Socle = preload("res://ui/immersive08/competition_socle.gd")
const Gardees = preload("res://ui/immersive08/recherches_gardees.gd")
const GardeesRangee = preload("res://ui/immersive08/gardees_rangee.gd")
const PastilleAction = preload("res://ui/immersive08/pastille_action.gd")
const EtoileSuivi = preload("res://ui/immersive08/etoile_suivi.gd")
## Largeur (unités) de l'étoile de suivi dans la marge de gauche d'une ligne de joueur.
const ETOILE_LIGNE := 28.0

const W := 2248.0
const HAUT := 150.0
## Bas de la page : 1230 au moins, plus bas si la fenêtre le permet (pas de bande vide sous les panneaux).
static var BAS := 1230.0
const CONTENU := 212.0

const VUES := [["joueurs", "Joueurs"], ["clubs", "Clubs"], ["saison", "Saison"]]

## Statistiques individuelles mesurées : [clé, libellé, court, couleur, famille]. Aucune autre (cartons, passes
## décisives : non conservés par le jeu).
const JOUEUR := [
	["points", "Points", "PTS", Color("f2a04a"), "attaque"], ["essais", "Essais", "ESS.", Color("4fcb78"), "attaque"],
	["metres", "Mètres gagnés", "M", Color("a8d878"), "attaque"], ["franchissements", "Franchissements", "FRANCH.", Color("4fb3a9"), "attaque"],
	["passes", "Passes", "PASS.", Color("5b9bd5"), "attaque"],
	["plaquages", "Plaquages", "PLAQ.", Color("d4e35c"), "defense"], ["recuperations", "Ballons grattés", "GRATT.", Color("3debb4"), "defense"],
	["plaquagesManques", "Plaquages manqués", "MANQ.", Color("d9634f"), "defense"],
	["buts", "Buts réussis", "BUTS", Color("e2bc77"), "buteurs"], ["reussite", "Réussite au but", "% BUT", Color("d7aa5a"), "buteurs"],
	["note", "Note moyenne", "NOTE", Color("a88bd6"), "forme"], ["hommeDuMatch", "Homme du match", "HDM", Color("d7aa5a"), "forme"],
	["forme", "Forme", "FORME", Color("b6d6b6"), "forme"], ["minutes", "Minutes", "MIN", Color("abb7b1"), "forme"],
	["matchs", "Matchs", "MJ", Color("abb7b1"), "forme"]]
const FAMILLES := [["attaque", "Attaque", ["points", "essais", "metres"]], ["defense", "Défense", ["plaquages", "recuperations", "plaquagesManques"]],
	["buteurs", "Buteurs", ["buts", "reussite", "points"]], ["forme", "Forme · notes", ["note", "hommeDuMatch", "forme"]]]

## Statistiques de club : [clé, libellé, couleur, sens (+1 : plus = mieux), format]. « pm » = par match, « pc » = %.
const CLUB := [
	["pour", "Points marqués", Color("f2a04a"), 1, "pm"], ["contre", "Points encaissés", Color("5b9bd5"), -1, "pm"],
	["essais", "Essais marqués", Color("4fcb78"), 1, "pm"], ["essaisContre", "Essais encaissés", Color("4fb3a9"), -1, "pm"],
	["possession", "Possession", Color("a8d878"), 1, "pc"], ["territoire", "Territoire", Color("3debb4"), 1, "pc"],
	["touches", "Touches gagnées", Color("5bc8e6"), 1, "pc"], ["melees", "Mêlées gagnées", Color("d4e35c"), 1, "pc"],
	["penalites", "Pénalités concédées", Color("a88bd6"), -1, "pm"], ["jaunes", "Cartons jaunes", Color("e2bc77"), -1, "n"],
	["transformations", "Transformations", Color("d7aa5a"), 1, "pc"], ["butsPenalite", "Pénalités réussies", Color("f2a04a"), 1, "pc"]]
## Paires d'axes du nuage : [libellé, axe horizontal, axe vertical].
const PAIRES := [["Attaque · défense", "pour", "contre"], ["Essais", "essais", "essaisContre"], ["Conquête", "touches", "melees"],
	["Discipline", "penalites", "jaunes"], ["Possession · territoire", "possession", "territoire"]]

# ---------------------------------------------------------------- données

static func _n(v: Variant) -> float:
	return float(v) if v is int or v is float else 0.0

static func _etat(page) -> Dictionary:
	var st: Dictionary = page.state
	if not st.get("stats_vue") is String or not str(st.stats_vue) in ["joueurs", "clubs", "saison"]: st.stats_vue = "joueurs"
	if not st.get("stats_colonnes") is Array or st.stats_colonnes.size() != 3: st.stats_colonnes = ["points", "essais", "plaquages"]
	if not st.get("stats_paire") is int: st.stats_paire = 0
	if not st.get("stats_tri") is String: st.stats_tri = "points"
	if not st.get("stats_page") is int: st.stats_page = 0
	return st

## Projection du moteur pour le championnat affiché ; demandée une fois par instant de carrière.
static func donnees(page) -> Dictionary:
	var app: Control = page.app
	var ligue := str(page.league.get("id", ""))
	var moment := "%s|%s" % [ligue, ClubSheet.stamp(app)]
	var cache: Variant = app.get_meta("competition_stats_cache", {})
	var frais: Variant = app.model.get("competitionStats")
	# Seule la réponse à notre propre demande, pour ce même instant, est gardée (jamais une projection restée d'avant).
	var notre_reponse: bool = str(app.get("last_command")) == "competition_stats" and app.get_meta("competition_stats_demande", "") == moment and not bool(app.get("waiting"))
	if notre_reponse and frais is Dictionary and str(frais.get("league", "")) == ligue and not (cache is Dictionary and cache.get("cle") == moment):
		cache = {"cle": moment, "donnees": frais}
		app.set_meta("competition_stats_cache", cache)
	if cache is Dictionary and cache.get("cle") == moment: return cache.donnees
	if app.get_meta("competition_stats_demande", "") != moment and "waiting" in app and not app.waiting and app.has_method("_command"):
		app.set_meta("competition_stats_demande", moment)
		app.call_deferred("_command", "competition_stats", {"league": ligue})
	return {}

static func valeur_joueur(j: Dictionary, cle: String, minimum_matchs: int) -> Variant:
	match cle:
		"reussite":
			var t := _n(j.get("butsTentes"))
			return roundf(100.0 * _n(j.get("buts")) / t) if j.get("butsTentes") != null and t >= 6 else null
		"note":
			var m := _n(j.get("matchs"))
			return roundf(_n(j.get("notes")) / m) / 10.0 if j.get("notes") != null and m >= minimum_matchs and m > 0 else null
		"forme":
			var f: Array = j.get("forme", [])
			if f.size() < 3: return null
			var s := 0.0
			for x: Variant in f: s += _n(x)
			return roundf(s / f.size() * 10.0) / 10.0
	var v: Variant = j.get(cle)
	return v if v is int or v is float else null

static func texte_joueur(cle: String, v: Variant) -> String:
	if v == null: return "—"
	if cle in ["note", "forme"]: return ("%.1f" % float(v)).replace(".", ",")
	if cle == "reussite": return "%d %%" % int(v)
	return G.n(int(v)) if absf(float(v)) >= 1000 else str(int(v))

static func valeur_club(c: Dictionary, cle: String) -> Variant:
	var m := _n(c.get("matchs"))
	var par := func(total: String, n: String) -> Variant: return _n(c.get(total)) / _n(c.get(n)) if _n(c.get(n)) > 0 else null
	match cle:
		"pour": return _n(c.pour) / m if m > 0 else null
		"contre": return _n(c.contre) / m if m > 0 else null
		"essais": return par.call("essais", "matchsEssais")
		"essaisContre": return par.call("essaisContre", "matchsEssais")
		"possession": return 100.0 * _n(c.possession) / _n(c.possessionN) if _n(c.get("possessionN")) > 0 else null
		"territoire": return 100.0 * _n(c.territoire) / _n(c.territoireN) if _n(c.get("territoireN")) > 0 else null
		"touches": return 100.0 * _n(c.touchesGagnees) / _n(c.touches) if _n(c.get("touches")) > 0 else null
		"melees": return 100.0 * _n(c.meleesGagnees) / _n(c.melees) if _n(c.get("melees")) > 0 else null
		"penalites": return par.call("penalites", "penalitesN")
		"jaunes": return _n(c.jaunes) if _n(c.get("jaunesN")) > 0 else null
		"transformations": return 100.0 * _n(c.transformations) / _n(c.transformationsTentees) if _n(c.get("transformationsTentees")) > 0 else null
		"butsPenalite": return 100.0 * _n(c.butsPenalite) / _n(c.butsPenaliteTentes) if _n(c.get("butsPenaliteTentes")) > 0 else null
	return null

static func texte_club(format: String, v: Variant) -> String:
	if v == null: return "—"
	match format:
		"pc": return "%d %%" % roundi(float(v))
		"n": return str(roundi(float(v)))
	return ("%.1f" % float(v)).replace(".", ",")

static func _spec(liste: Array, cle: String) -> Array:
	for s: Array in liste:
		if s[0] == cle: return s
	return liste[0]

## Joueurs classés sur une statistique (valeur connue seulement), du meilleur au moins bon ; égalité : moins de matchs, nom.
static func classement_joueurs(joueurs: Array, cle: String, minimum_matchs: int, club: Variant = null) -> Array:
	var lignes: Array = []
	for j: Dictionary in joueurs:
		if club != null and int(_n(j.get("club"))) != int(club): continue
		var v: Variant = valeur_joueur(j, cle, minimum_matchs)
		if v == null or float(v) <= 0.0: continue
		lignes.append([j, float(v)])
	lignes.sort_custom(func(a: Array, b: Array) -> bool:
		if a[1] != b[1]: return a[1] > b[1]
		if _n(a[0].get("matchs")) != _n(b[0].get("matchs")): return _n(a[0].get("matchs")) < _n(b[0].get("matchs"))
		return str(a[0].get("name", "")) < str(b[0].get("name", "")))
	return lignes

## Rang d'un club sur une statistique de club (1 = meilleur selon le sens), et moyenne de la ligue.
static func rang_club(clubs: Array, id: Variant, cle: String, sens: int) -> Dictionary:
	var vals: Array = []
	var mien: Variant = null
	for c: Dictionary in clubs:
		var v: Variant = valeur_club(c, cle)
		if v == null: continue
		vals.append(float(v))
		if int(_n(c.id)) == int(_n(id)): mien = float(v)
	if vals.is_empty(): return {"rang": 0, "moyenne": null, "valeur": null, "min": 0.0, "max": 0.0}
	var somme := 0.0
	for v: float in vals: somme += v
	var rang := 0
	if mien != null:
		rang = 1
		for v: float in vals:
			if (v > mien if sens > 0 else v < mien): rang += 1
	return {"rang": rang, "moyenne": somme / vals.size(), "valeur": mien, "min": vals.min(), "max": vals.max()}

static func _minimum_matchs(st: Dictionary) -> int:
	return maxi(1, ceili(_n(st.get("jouees")) / 2.0))

# ---------------------------------------------------------------- page

static func construire(page) -> float:
	var etat := _etat(page)
	var st := donnees(page)
	BAS = 1230.0
	var app: Control = page.app
	if is_instance_valid(app.get("body_scroll")) and app.body_scroll.size.y > 0:
		var haut_page: float = app.body_scroll.size.y
		if page is Control and (page as Control).is_inside_tree() and app.body_scroll.is_inside_tree():
			haut_page = app.body_scroll.get_global_rect().end.y - (page as Control).get_global_rect().position.y
		BAS = clampf(haut_page / maxf(C.density, 0.01) - 16.0, 1230.0, 1400.0)
		page.set_meta("stats_bas", BAS)
	var bas: float
	match str(etat.stats_vue):
		"clubs": bas = _vue_clubs(page, st, etat)
		"saison": bas = _vue_saison(page, st, etat)
		_: bas = _vue_joueurs(page, st, etat)
	# Sous-onglets et menu du championnat posés en dernier : la liste déroulante passe au-dessus des panneaux,
	# pour l'affichage comme pour les clics (l'ordre des enfants décide des clics, pas z_index).
	_bandeau_vues(page, etat)
	return bas

static func _rerendre(page) -> void:
	var app: Control = page.app
	app._render(false)

## Sous-onglets, choix du championnat et journée.
static func _bandeau_vues(page, etat: Dictionary) -> void:
	var x := 0.0
	for v: Array in VUES:
		var b := _pilule(page, Rect2(x, HAUT, 190, 46), str(v[1]).to_upper(), etat.stats_vue == v[0], Charte.IVOIRE, "StatsVue_" + str(v[0]))
		var cle: String = v[0]
		b.pressed.connect(func():
			etat.stats_vue = cle
			etat.stats_page = 0
			_rerendre(page))
		x += 198
	page._division_menu(page, x + 16, HAUT + 2, 520)
	_gardees(page, etat, x + 16 + 520 + 24)

## Recherches gardées (même rangée que le Recrutement) : « Garder » puis une pastille par vue gardée, à droite du menu du
## championnat ; un clic la rappelle, la croix la retire. Fichier de profil, jamais la carrière.
static func _gardees(page, etat: Dictionary, x: float) -> void:
	var app: Control = page.app
	var recherches := Gardees.liste(app, Gardees.STATS)
	var courante := Gardees.criteres(etat, Gardees.STATS)
	var active := recherches.find(courante)
	var pleine := recherches.size() >= Gardees.maximum(Gardees.STATS)
	var garder := PastilleAction.creer(page, x, HAUT + 6.0, "Garder %d/%d" % [recherches.size(), recherches.size()] if pleine else "Garder", "save", "StatsGarder", Charte.IVOIRE_2, func():
		Gardees.garder(app, etat, Gardees.STATS)
		etat.focus = "SavedSearch_%d" % (Gardees.liste(app, Gardees.STATS).size() - 1)
		_rerendre(page), false, false, true)
	garder.accessibility_name = "Garder cette vue"
	garder.disabled = Gardees.vierge(courante, Gardees.STATS) or active >= 0 or pleine
	if not recherches.is_empty():
		_rangee_gardees(page, etat, recherches, active, x + garder.size.x / C.density + 12.0)
	_focus_gardees(page, etat)

## Focus clavier et manette : la pastille posée ou rappelée (ou « Garder ») reprend le focus au rendu suivant.
static func _focus_gardees(page, etat: Dictionary) -> void:
	var voulu := str(etat.get("focus", ""))
	if not (voulu.begins_with("SavedSearch") or voulu == "StatsGarder"): return
	etat.focus = ""
	for nom: String in [voulu, "StatsGarder", "SavedSearch_0"]:
		var cible := page.find_child(nom, true, false) as Button
		if cible != null and not cible.disabled:
			cible.grab_focus.call_deferred()
			return

static func _rangee_gardees(page, etat: Dictionary, recherches: Array, active: int, x: float) -> void:
	var app: Control = page.app
	GardeesRangee.poser(page, Gardees.STATS, "StatsSavedSearches", x, W - 8.0, HAUT + 6.0, active,
		func(c: Dictionary, i: int):
			Gardees.appliquer(etat, c, Gardees.STATS)
			etat.focus = "SavedSearch_%d" % i
			_rerendre(page),
		func(i: int):
			Gardees.supprimer(app, i, Gardees.STATS)
			etat.focus = "StatsGarder"
			_rerendre(page),
		true)

## Pilule cliquable (sous-onglet, famille, tri) ; allumée = aplat de sa couleur.
static func _pilule(parent: Node, zone: Rect2, texte: String, allumee: bool, teinte: Color, id: String, taille: int = 21) -> Button:
	var b := Button.new()
	b.name = id
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("immersive_style_applied", true)
	b.set_meta("allumee", allumee)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for look in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = teinte if allumee else (Charte.PANNEAU_3 if look == "hover" else Charte.PANNEAU_2)
		style.border_color = Charte.OR if look == "focus" else Color(teinte, .55)
		style.set_border_width_all(2 if look == "focus" else (0 if allumee else 1))
		style.set_corner_radius_all(Charte.RAYON_PILULE)
		style.content_margin_left = C.px(12)
		style.content_margin_right = C.px(12)
		b.add_theme_stylebox_override(look, style)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(key, Charte.NOIR_PANNEAU if allumee else teinte)
	b.add_theme_font_override("font", C.BOLD)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(taille)))
	b.clip_text = true
	parent.add_child(b)
	D.place(b, zone)
	return b

static func _titre(parent: Node, x: float, y: float, texte: String, largeur: float, taille: int = 30) -> Label:
	var l := D.text(parent, x, y, texte.to_upper(), taille, C.IVORY, 800, largeur)
	l.add_theme_font_override("font", Charte.TITRE_GRAS)
	return l

static func _panneau(page, zone: Rect2, titre: String, id: String) -> Panel:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = id
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	if not titre.is_empty(): _titre(p, 24, 44, titre, zone.size.x - 300).name = "CardTitle"
	return p

static func _club(page, id: Variant) -> Dictionary:
	var cle: Variant = int(_n(id))
	if page.identities.has(cle): return page.identities[cle]
	for k: Variant in page.identities.keys():
		if int(_n(k)) == int(cle): return page.identities[k]
	return {"id": cle, "name": "Club"}

static func _est_nous(page, id: Variant) -> bool:
	return page.own.has("id") and int(_n(page.own.id)) == int(_n(id))

static func _nom_court(nom: String) -> String:
	var parts := nom.strip_edges().split(" ", false)
	if parts.size() < 2: return nom
	return parts[0].substr(0, 1) + ". " + " ".join(parts.slice(1))

static func _rang_texte(r: int) -> String:
	return "—" if r <= 0 else ("1er" if r == 1 else "%de" % r)

## Ligne cliquable (joueur → sa fiche, sinon son club ; club → sa fiche) avec survol commun et ton club mis en avant.
static func _ligne(page, parent: Node, zone: Rect2, rang: int, nous: bool, cible: Dictionary, legende: String, id: String) -> Button:
	var app: Control = page.app
	var b := Button.new()
	b.name = id
	b.set_meta("immersive_style_applied", true)
	b.set_meta("nous", nous)
	Survol.appliquer(b, nous, Color.TRANSPARENT, app.accent).rang_fixe = rang
	# Ton joueur, ton club : la ligne entière en doré (maquettes A et C).
	if nous: D.rect(b, Rect2(0, 0, zone.size.x, zone.size.y), Color(Charte.OR, .2), 6, Color(Charte.OR, .7)).name = "StatsNous"
	var ok := false
	if is_instance_valid(app.get("navigation_controller")) and app.navigation_controller.has_method("entity_available"):
		ok = app.navigation_controller.entity_available(cible)
	if ok: Link.bind(b, app, cible, legende)
	else:
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(b)
	D.place(b, zone)
	return b

## Cible d'une ligne de joueur : sa fiche si le jeu la connaît, sinon la fiche de son club.
static func _cible_joueur(page, j: Dictionary) -> Dictionary:
	var app: Control = page.app
	var cible := {"kind": "player", "id": str(j.get("id", ""))}
	if is_instance_valid(app.get("navigation_controller")) and app.navigation_controller.has_method("entity_available") and app.navigation_controller.entity_available(cible): return cible
	return {"kind": "club", "id": str(int(_n(j.get("club"))))}

static func _portrait(parent: Node, j: Dictionary, zone: Rect2) -> void:
	var p := G.portrait(int(_n(j.get("portraitIndex"))), C.px(zone.size.x), j)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	D.place(p, zone)

static func _barre(parent: Node, zone: Rect2, part: float, teinte: Color) -> void:
	D.rect(parent, zone, Charte.PANNEAU_3, 3)
	if part > 0.0: D.rect(parent, Rect2(zone.position, Vector2(maxf(6.0, zone.size.x * clampf(part, 0.0, 1.0)), zone.size.y)), teinte, 3)

## Poste en quelques lettres (colonnes étroites des classements).
static func _poste_court(pos: String) -> String:
	var plein := Postes.position_label(pos)
	return {"Pilier gauche": "Pilier", "Pilier droit": "Pilier", "Talonneur": "Talon.", "Deuxième ligne": "2e ligne", "Troisième ligne aile": "3e l. aile",
		"Troisième ligne centre": "N° 8", "Demi de mêlée": "Mêlée", "Demi d’ouverture": "Ouvreur", "Demi d'ouverture": "Ouvreur"}.get(plein, Postes.position_label(pos, true))

## Nom de club réduit jusqu'à tenir sur une ligne, sans points de suspension.
static func _nom_club(parent: Node, x: float, base: float, club: Variant, taille: int, couleur: Color, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := D.text(parent, x, base, G.club_name(club), taille, couleur, 700, largeur, align)
	l.tooltip_text = G.club_name(club)
	if not _ajuste(l, 13):
		l.text = _nom_court_club(club)
		_ajuste(l, 13)
	return l

## Réduit la police d'un libellé d'une ligne jusqu'à ce qu'il tienne (plancher `mini`) ; vrai s'il tient.
static func _ajuste(l: Label, mini: int) -> bool:
	var police: Font = l.get_theme_font("font")
	var taille := l.get_theme_font_size("font_size")
	var plancher := mini(taille, maxi(C.plancher, C.px(mini)))
	while taille > plancher and police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x > l.size.x:
		taille -= 1
	if taille != l.get_theme_font_size("font_size"): l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	return police.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x <= l.size.x + 0.5

## Nom court d'un club : celui du jeu, sinon le premier mot (deux après « La », « Le »…).
static func _nom_court_club(club: Variant) -> String:
	var court := str(G.identity(club).get("shortName", "")).strip_edges() if club is Dictionary else ""
	if not court.is_empty(): return court
	var mots := G.club_name(club).split(" ", false)
	if mots.is_empty(): return ""
	return mots[0] + (" " + mots[1] if mots.size() > 1 and mots[0] in ["La", "Le", "Les", "Saint", "St", "Mont"] else "")

## Ligne de joueur d'un classement : rang, visage, nom et poste, blason, barre, valeur.
static func _ligne_joueur(page, parent: Node, y: float, largeur: float, hauteur: float, rang: int, j: Dictionary, valeur: float, maxi_v: float, cle: String, teinte: Color, id: String) -> void:
	var nous := _est_nous(page, j.get("club"))
	var club := _club(page, j.get("club"))
	var ligne := _ligne(page, parent, Rect2(0, y, largeur, hauteur - 2), rang - 1, nous, _cible_joueur(page, j), "%s · %s" % [str(j.get("name", "")), G.club_name(club)], id)
	var mi := hauteur / 2.0
	# Étoile de suivi dans la marge de gauche (catégorie « adversaires ») : rien ne se décale, le rang est centré à droite d'elle.
	var id_joueur := str(j.get("id", ""))
	if not id_joueur.is_empty():
		EtoileSuivi.poser(page.app, ligne, id_joueur, str(j.get("name", "")), "adversaires", Rect2(0, 0, ETOILE_LIGNE, hauteur - 2))
	D.text(ligne, 22, mi + 8, str(rang), 21, Charte.OR if nous else C.MUTED, 800, 34, HORIZONTAL_ALIGNMENT_CENTER)
	var face := minf(hauteur - 6, 34.0)
	_portrait(ligne, j, Rect2(42, mi - face / 2.0, face, face))
	var x_nom := 42 + face + 10
	var reste := largeur - x_nom - 214
	# En 1280, les trois colonnes sont trop étroites pour le poste : le nom prend toute la place (poste au survol).
	var avec_poste := C.density >= 0.6 or reste * 0.32 >= 120.0
	var part_nom := 0.68 if avec_poste else 1.0
	# Grande liste (ligne large) : nom, poste, blason et barre se suivent, sans trou au milieu (maquette C).
	var large := reste > 560.0
	var l_nom := 300.0 if large else reste * part_nom
	var l_poste := 150.0 if large else reste * 0.32 - 6
	var nom := D.text(ligne, x_nom, mi + 7, _nom_court(str(j.get("name", ""))), 20, C.IVORY, 700, l_nom)
	nom.name = "StatsNom"
	_ajuste(nom, 14)
	if avec_poste: D.text(ligne, x_nom + l_nom + 6, mi + 7, _poste_court(str(j.get("pos", ""))), 15, C.MUTED, 500, l_poste)
	else: nom.tooltip_text = "%s · %s" % [str(j.get("name", "")), Postes.position_label(str(j.get("pos", "")))]
	var x_blason := x_nom + l_nom + l_poste + 18 if large else largeur - 206
	page._crest(ligne, club, Rect2(x_blason, mi - 13, 26, 26))
	var x_barre := x_blason + 40 if large else largeur - 170
	_barre(ligne, Rect2(x_barre, mi - 4, (largeur - 84 - x_barre) if large else 96.0, 8), valeur / maxi_v if maxi_v > 0 else 0.0, teinte)
	var v := D.text(ligne, largeur - 8, mi + 9, texte_joueur(cle, valeur), 24, teinte, 800, 64, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_theme_font_override("font", Charte.TITRE_GRAS)
	v.name = "StatsValeur"

## Menu d'une colonne : toutes les statistiques mesurées, par famille ; un clic choisit.
static func _menu_colonne(page, bouton: Button, index: int, etat: Dictionary) -> void:
	var menu := PopupMenu.new()
	menu.name = "StatsMenuColonne_%d" % index
	var cadre := StyleBoxFlat.new()
	cadre.bg_color = Charte.PANNEAU_3
	cadre.border_color = Charte.FILET
	cadre.set_border_width_all(1)
	cadre.set_corner_radius_all(Charte.RAYON_CARTE)
	cadre.set_content_margin_all(C.px(8))
	menu.add_theme_stylebox_override("panel", cadre)
	var survol := StyleBoxFlat.new()
	survol.bg_color = Charte.PANNEAU_2
	survol.set_corner_radius_all(Charte.RAYON_PETIT)
	menu.add_theme_stylebox_override("hover", survol)
	menu.add_theme_font_override("font", C.BOLD)
	menu.add_theme_font_size_override("font_size", maxi(13, C.px(22)))
	menu.add_theme_font_override("font_separator", C.BOLD)
	menu.add_theme_font_size_override("font_separator_size", maxi(C.plancher, C.px(16)))
	menu.add_theme_color_override("font_color", Charte.IVOIRE)
	menu.add_theme_color_override("font_hover_color", Charte.OR)
	menu.add_theme_color_override("font_separator_color", Charte.IVOIRE_3)
	var cles: Array = []
	for f: Array in FAMILLES:
		menu.add_separator(str(f[1]).to_upper())
		for s: Array in JOUEUR:
			if s[4] != f[0] or s[0] in cles: continue
			cles.append(s[0])
			menu.add_item(s[1], cles.size() - 1)
	menu.id_pressed.connect(func(n: int):
		etat.stats_colonnes[index] = cles[n]
		_rerendre(page))
	bouton.add_child(menu)
	bouton.pressed.connect(func():
		menu.position = Vector2i(bouton.get_screen_position() + Vector2(0, bouton.size.y))
		menu.popup())

# ---------------------------------------------------------------- A · JOUEURS

static func _vue_joueurs(page, st: Dictionary, etat: Dictionary) -> float:
	var L := float(Socle.LEFT)
	_bandeau_club(page, Rect2(0, CONTENU, L, 96), st)
	var y := CONTENU + 96 + 20
	var hauteur := 548.0
	var panel := _panneau(page, Rect2(0, y, L, hauteur), "Classements individuels", "StatsClassements")
	var fx := 410.0
	for f: Array in FAMILLES:
		var cles: Array = f[2]
		var allumee: bool = etat.stats_colonnes == cles
		var w := 40.0 + str(f[1]).length() * 12.0
		var b := _pilule(panel, Rect2(fx, 18, w, 38), str(f[1]).to_upper(), allumee, Charte.IVOIRE_2, "StatsFamille_" + str(f[0]), 18)
		b.pressed.connect(func():
			etat.stats_colonnes = cles.duplicate()
			_rerendre(page))
		fx += w + 10
	D.text(panel, L - 24, 44, _etiquette_journee(st), 17, C.MUTED, 600, 360, HORIZONTAL_ALIGNMENT_RIGHT).name = "StatsJournee"
	var largeur := (L - 48 - 2 * 20) / 3.0
	var lignes := 8 if C.density < 0.6 else 10
	var corps_y := 132.0
	var h_ligne := (hauteur - corps_y - 14) / lignes
	var joueurs: Array = st.get("joueurs", [])
	for i in 3:
		var cle := str(etat.stats_colonnes[i])
		var spec := _spec(JOUEUR, cle)
		var x := 24 + i * (largeur + 20)
		var colonne := Control.new()
		colonne.name = "StatsColonne_%d" % i
		colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(colonne)
		D.place(colonne, Rect2(x, 72, largeur, hauteur - 72))
		var tete := Button.new()
		tete.name = "StatsColonneChoix_%d" % i
		tete.set_meta("immersive_style_applied", true)
		tete.set_meta("statistique", cle)
		tete.focus_mode = Control.FOCUS_ALL
		tete.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tete.tooltip_text = "Changer de statistique"
		for look in ["normal", "hover", "pressed", "focus"]:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(spec[3], .22 if look == "hover" else .14)
			style.border_color = Charte.OR if look == "focus" else Color(spec[3], .5)
			style.set_border_width_all(2 if look == "focus" else 1)
			style.set_corner_radius_all(Charte.RAYON_CARTE)
			tete.add_theme_stylebox_override(look, style)
		colonne.add_child(tete)
		D.place(tete, Rect2(0, 0, largeur, 48))
		_titre(tete, 16, 34, str(spec[1]), largeur - 70, 24).add_theme_color_override("font_color", spec[3])
		D.text(tete, largeur - 16, 33, "▾", 22, spec[3], 800, 30, HORIZONTAL_ALIGNMENT_RIGHT)
		_menu_colonne(page, tete, i, etat)
		var liste := classement_joueurs(joueurs, cle, _minimum_matchs(st))
		var maxi_v: float = liste[0][1] if not liste.is_empty() else 0.0
		for r in mini(lignes, liste.size()):
			_ligne_joueur(page, colonne, corps_y - 72 + r * h_ligne, largeur, h_ligne, r + 1, liste[r][0], liste[r][1], maxi_v, cle, spec[3], "StatsJoueur_%d_%d" % [i, r])
		# Ton meilleur joueur hors du classement affiché : dernière ligne à son rang réel.
		var mien := liste.find_custom(func(l: Array) -> bool: return _est_nous(page, l[0].get("club")))
		if mien >= lignes:
			var bas := corps_y - 72 + (lignes - 1) * h_ligne
			for n: Node in colonne.get_children():
				if n.name == "StatsJoueur_%d_%d" % [i, lignes - 1]: n.queue_free()
			_ligne_joueur(page, colonne, bas, largeur, h_ligne, mien + 1, liste[mien][0], liste[mien][1], maxi_v, cle, spec[3], "StatsJoueurNous_%d" % i)
		if liste.is_empty(): _vide(colonne, Rect2(0, 70, largeur, 60), st, page)
	y += hauteur + 20
	_bas(page, y, BAS, st)
	_colonne_droite(page)
	return BAS

## Colonne de droite des autres onglets (ta place, prochain rendez-vous, calendrier du club), calendrier ramené à la
## hauteur restante pour tenir sans défilement.
static func _colonne_droite(page) -> void:
	var x := float(Socle.LEFT + Socle.GAP)
	var R := float(Socle.RIGHT)
	var y := float(HAUT)
	y = page._ta_place(y) + Socle.GAP
	y = page._prochain(y) + Socle.GAP
	var h := BAS - y
	var carte: Panel = page._carte(page, Rect2(x, y, R, h), "CALENDRIER DU CLUB", "CompetitionCalendarPreview")
	var a_venir: Array = page.fixtures.filter(func(f: Dictionary) -> bool: return not f.get("played", false))
	var n := mini(a_venir.size(), int((h - 100) / 34.0))
	page._lien(carte, Rect2(R - 264, h - 44, 250, 36), "Toute la saison →", func(): page._switch("calendar"), "OpenFullCalendar", 20, false, HORIZONTAL_ALIGNMENT_RIGHT)
	if a_venir.is_empty():
		_pastille(carte, Rect2(24, 76, 260, 40), "AUCUN RENDEZ-VOUS")
		return
	for e: Array in [[14, "J."], [74, "DATE"], [206, "ADVERSAIRE"], [444, "LIEU"], [546, "RANG"]]:
		D.text(carte, e[0], 78, e[1], 14, C.MUTED, 700, 150)
	for i in n: page._calendar_row(carte, a_venir[i], 88 + i * 34, R, true)

static func _etiquette_journee(st: Dictionary) -> String:
	if st.is_empty(): return "…"
	return "TOUTES COMPÉTITIONS · J%d" % int(_n(st.get("jouees"))) if int(_n(st.get("jouees"))) > 0 else "TOUTES COMPÉTITIONS"

## État pauvre : pastille d'un mot (chargement, consultation de loin, rien joué).
static func _vide(parent: Node, zone: Rect2, st: Dictionary, page) -> void:
	var texte := "…" if st.is_empty() else ("CONSULTATION" if page._followed_from_afar() else ("AUCUN MATCH" if int(_n(st.get("jouees"))) == 0 and st.get("joueurs", []).is_empty() else "AUCUNE MESURE"))
	var w := 60.0 + texte.length() * 13.0
	var p := D.rect(parent, Rect2(zone.position.x + (zone.size.x - w) / 2.0, zone.position.y, w, 40), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	p.name = "StatsVide"
	D.text(p, w / 2.0, 27, texte, 18, C.MUTED, 700, w - 10, HORIZONTAL_ALIGNMENT_CENTER)

## Bandeau du club : blason, nom, rang, bilan, forme ; chiffres de la ligue à droite.
static func _bandeau_club(page, zone: Rect2, st: Dictionary) -> void:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "StatsBandeauClub"
	var row := _ligne_classee(page, page.own.get("id"))
	var x := 24.0
	if not row.is_empty():
		page._crest(p, page.own, Rect2(20, 14, 68, 68))
		_titre(p, 100, 46, G.club_name(page.own), 330, 30).name = "StatsBandeauNom"
		D.text(p, 100, 76, "%s · %s pts · %s J" % [_rang_texte(int(_n(row.get("rank")))) if int(_n(row.get("played"))) > 0 else "—", G.n(_n(row.get("points"))), G.n(_n(row.get("played")))], 18, C.MUTED, 600, 330)
		x = 446
		for i in 3:
			var code: String = ["V", "N", "D"][i]
			page._result_badge(p, Rect2(x + i * 62, 30, 54, 34), code, "%d %s" % [int(_n(row.get(["won", "drawn", "lost"][i]))), code])
		page._recent_form(p, row.get("form"), x + 200, 34)
		x += 400
	else:
		_titre(p, 24, 58, page._league_short(page.league), 420, 30)
		x = 460
	var chiffres := _chiffres_ligue(page, st)
	var w := (zone.size.x - x - 16) / chiffres.size()
	for i in chiffres.size():
		var cx := x + i * w
		D.line(p, Vector2(cx, 20), Vector2(cx + 1, zone.size.y - 20), Charte.FILET)
		var v := D.text(p, cx + 16, 58, str(chiffres[i][1]), 38, chiffres[i][2], 800, w - 20)
		v.add_theme_font_override("font", Charte.TITRE_EXTRA)
		v.name = "StatsLigue_" + str(chiffres[i][3])
		var intitule := D.text(p, cx + 16, 80, str(chiffres[i][0]), 15, C.MUTED, 700, w - 20)
		# Intitulé plus large que sa case (12 px réels en 1280 × 720) : le mot seul, il ne touche plus le filet voisin.
		if " · " in intitule.text and intitule.get_theme_font("font").get_string_size(intitule.text, HORIZONTAL_ALIGNMENT_LEFT, -1, intitule.get_theme_font_size("font_size")).x > (w - 28) * C.density:
			intitule.text = intitule.text.get_slice(" · ", 1)

## Chiffres de la ligue : matchs, points, essais, points par match (calculés du classement, rien d'inventé).
static func _chiffres_ligue(page, st: Dictionary) -> Array:
	var rows: Array = page.league.get("rows", [])
	var matchs := 0.0
	var points := 0.0
	for r: Dictionary in rows:
		matchs += _n(r.get("played"))
		points += _n(r.get("pf"))
	matchs /= 2.0
	var essais := 0.0
	var connus := 0.0
	for c: Dictionary in st.get("clubs", []):
		essais += _n(c.get("essais"))
		connus += _n(c.get("matchsEssais"))
	return [["LIGUE · MATCHS", G.n(matchs), C.IVORY, "matchs"], ["POINTS", G.n(points), Color("f2a04a"), "points"],
		["ESSAIS", G.n(essais) if connus > 0 else "—", Color("4fcb78"), "essais"],
		["PTS / MATCH", ("%.1f" % (points / matchs)).replace(".", ",") if matchs > 0 else "—", Charte.OR, "moyenne"]]

static func _ligne_classee(page, id: Variant) -> Dictionary:
	for r: Dictionary in page.league.get("rows", []):
		if int(_n(r.get("id"))) == int(_n(id)): return r
	return {}

## Bas de la page : derniers résultats et meilleure attaque / défense, sur la hauteur restante.
static func _bas(page, y: float, fin: float, st: Dictionary) -> void:
	var L := float(Socle.LEFT)
	var h := fin - y
	var gauche := L * 0.62
	_resultats(page, Rect2(0, y, gauche, h))
	_meilleurs(page, Rect2(gauche + 20, y, L - gauche - 20, h))

static func _resultats(page, zone: Rect2) -> void:
	var p := _panneau(page, zone, "Derniers résultats", "StatsResultats")
	var ligue := str(page.league.get("id", ""))
	var res: Array = page.season_results.filter(func(r: Dictionary) -> bool: return page._competition_id(r, ligue) == ligue and r.get("pair") is Array and r.get("score") is Array)
	var n := mini(res.size(), int((zone.size.y - 70) / 38.0))
	var milieu := zone.size.x / 2.0
	for i in n:
		var r: Dictionary = res[i]
		var clubs: Array = page._matchup(r)
		var nous := _est_nous(page, clubs[0].get("id")) or _est_nous(page, clubs[1].get("id"))
		var fixture := str(r.get("fixtureId", ""))
		var l := _ligne(page, p, Rect2(12, 64 + i * 38, zone.size.x - 24, 36), i, nous, {"kind": "fixture", "id": fixture}, "%s %s %s" % [G.club_name(clubs[0]), page._score(r), G.club_name(clubs[1])], "StatsResultat_%d" % i)
		if not page.target_available(page.app, "fixture", fixture):
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nom_club(l, milieu - 92, 25, clubs[0], 20, C.IVORY, milieu - 110, HORIZONTAL_ALIGNMENT_RIGHT)
		page._crest(l, clubs[0], Rect2(milieu - 86, 5, 26, 26))
		var score := D.text(l, milieu - 12, 25, page._score(r), 21, C.IVORY, 800, 96, HORIZONTAL_ALIGNMENT_CENTER)
		score.add_theme_font_override("font", Charte.TITRE_GRAS)
		page._crest(l, clubs[1], Rect2(milieu + 50, 5, 26, 26))
		_nom_club(l, milieu + 84, 25, clubs[1], 20, C.IVORY, milieu - 110)
	if res.is_empty(): _pastille(p, Rect2(24, 74, 220, 40), "AUCUN RÉSULTAT")

static func _pastille(parent: Node, zone: Rect2, texte: String) -> void:
	var p := D.rect(parent, zone, Charte.PANNEAU_3, Charte.RAYON_PILULE)
	p.name = "StatsVide"
	D.text(p, zone.size.x / 2.0, zone.size.y / 2.0 + 7, texte, 18, C.MUTED, 700, zone.size.x - 10, HORIZONTAL_ALIGNMENT_CENTER)

## Meilleure attaque, meilleure défense (points du classement), cliquables vers le club.
static func _meilleurs(page, zone: Rect2) -> void:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "StatsMeilleurs"
	var demi := zone.size.y / 2.0
	for k in 2:
		var cle: String = ["pf", "pa"][k]
		var best: Dictionary = {}
		for r: Dictionary in page.league.get("rows", []):
			if _n(r.get("played")) <= 0: continue
			if best.is_empty() or (_n(r[cle]) > _n(best[cle]) if k == 0 else _n(r[cle]) < _n(best[cle])): best = r
		var y := k * demi
		var teinte: Color = Color("f2a04a") if k == 0 else Color("5b9bd5")
		D.text(p, 24, y + 38, ["MEILLEURE ATTAQUE", "MEILLEURE DÉFENSE"][k], 16, teinte, 800, 300)
		if best.is_empty():
			D.text(p, 24, y + 76, "—", 26, C.MUTED, 700, 200)
			continue
		var club := _club(page, best.id)
		page._crest(p, club, Rect2(24, y + 52, 40, 40))
		_nom_club(p, 74, y + 80, club, 22, C.IVORY, zone.size.x - 210)
		var v := D.text(p, zone.size.x - 24, y + 88, G.n(_n(best[cle])), 52, teinte, 800, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		v.add_theme_font_override("font", Charte.TITRE_EXTRA)
		v.name = "StatsMeilleur_" + cle
		page._entity_area(p, Rect2(12, y + 20, zone.size.x - 24, demi - 30), {"kind": "club", "id": str(best.id)}, "StatsMeilleurLien_" + cle, G.club_name(club))

# ---------------------------------------------------------------- B · CLUBS

static func _vue_clubs(page, st: Dictionary, etat: Dictionary) -> float:
	_bandeau_prochain(page, Rect2(0, CONTENU, W, 90))
	var y := CONTENU + 90 + 20
	var h := BAS - y
	_nuage(page, Rect2(0, y, 980, h), st, etat)
	_chiffres_club(page, Rect2(1000, y, 600, h), st)
	_meilleurs_joueurs(page, Rect2(1620, y, W - 1620, h * 0.62), st)
	_resultats_compacts(page, Rect2(1620, y + h * 0.62 + 20, W - 1620, h * 0.38 - 20))
	return BAS

## Bandeau : ta place (rang, points, écart) et prochain match du club.
static func _bandeau_prochain(page, zone: Rect2) -> void:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "StatsBandeauProchain"
	var row := _ligne_classee(page, page.own.get("id"))
	D.text(p, 24, 52, "TA PLACE", 16, C.MUTED, 800, 100)
	var r := D.text(p, 118, 64, _rang_texte(int(_n(row.get("rank")))) if not row.is_empty() and _n(row.get("played")) > 0 else "—", 54, Charte.OR, 800, 0)
	r.add_theme_font_override("font", Charte.TITRE_EXTRA)
	r.name = "StatsBandeauRang"
	var x := 118 + r.size.x / C.density + 16
	if not row.is_empty():
		D.text(p, x, 44, "%s pts" % G.n(_n(row.get("points"))), 26, C.IVORY, 800, 140)
		D.text(p, x, 72, "%dV · %dN · %dD" % [int(_n(row.won)), int(_n(row.drawn)), int(_n(row.lost))], 16, C.MUTED, 600, 160)
	x += 190
	D.line(p, Vector2(x, 18), Vector2(x + 1, zone.size.y - 18), Charte.FILET)
	x += 24
	var nf: Dictionary = page.next_fixture
	if nf.is_empty():
		# Hors jour de match : même repli que la colonne de droite (prochaine rencontre, semaine exempte, préparation).
		var info: Dictionary = page._rendez_vous_sans_match() if page.has_method("_rendez_vous_sans_match") else {}
		var puce := str(info.get("chip", ""))
		D.text(p, x, 56, (puce if not puce.is_empty() else "PROCHAIN"), 16, C.MUTED, 800, 220).name = "StatsBandeauPuce"
		var titre := D.text(p, x + 230, 46, str(info.get("title", "")), 24, C.IVORY, 800, 760)
		titre.name = "StatsBandeauProchainTitre"
		D.text(p, x + 230, 74, str(info.get("when", "")), 17, Charte.OR, 700, 760).name = "StatsBandeauProchainQuand"
		return
	D.text(p, x, 56, "PROCHAIN", 16, C.MUTED, 800, 100)
	x += 110
	var dom: Dictionary = nf.get("home", {})
	var ext: Dictionary = nf.get("away", {})
	page._crest(p, dom, Rect2(x, 22, 46, 46))
	_nom_club(p, x + 56, 56, dom, 24, C.IVORY, 300)
	x += 380
	var date := D.text(p, x, 56, page._date(nf), 24, Charte.OR, 800, 330, HORIZONTAL_ALIGNMENT_CENTER)
	date.name = "StatsBandeauDate"
	x += 180
	page._crest(p, ext, Rect2(x, 22, 46, 46))
	_nom_club(p, x + 56, 56, ext, 24, C.IVORY, 300)
	page._entity_area(p, Rect2(x - 560 - 10, 14, 360, 62), {"kind": "club", "id": str(dom.get("id", ""))}, "StatsBandeauDomicile", G.club_name(dom))
	page._entity_area(p, Rect2(x - 4, 14, 360, 62), {"kind": "club", "id": str(ext.get("id", ""))}, "StatsBandeauExterieur", G.club_name(ext))
	var app: Control = page.app
	var live: bool = app.has_method("_live") and not app._live().is_empty()
	page._principal(p, Rect2(zone.size.x - 280, 20, 256, 50), ("Rejoindre" if live else "Préparation").to_upper() + "  →", func(): app._navigate("Match" if live else "Préparation"), "StatsPreparation")

## Nuage des clubs : chaque blason placé selon la paire d'axes choisie ; mieux = vers le haut et la droite ;
## zones verte (au-dessus des deux moyennes) et rouge (en dessous des deux) ; ton club cerclé d'or.
static func _nuage(page, zone: Rect2, st: Dictionary, etat: Dictionary) -> void:
	var p := _panneau(page, zone, "", "StatsNuage")
	var paire: Array = PAIRES[clampi(int(etat.stats_paire), 0, PAIRES.size() - 1)]
	var sx := _spec(CLUB, paire[1])
	var sy := _spec(CLUB, paire[2])
	_titre(p, 24, 44, "%s · %d clubs" % [paire[0], st.get("clubs", []).size()], zone.size.x - 48)
	var px := 24.0
	for i in PAIRES.size():
		var w := 34.0 + str(PAIRES[i][0]).length() * 11.0
		var b := _pilule(p, Rect2(px, 62, w, 36), str(PAIRES[i][0]).to_upper(), i == int(etat.stats_paire), Charte.IVOIRE_2, "StatsPaire_%d" % i, 16)
		var n := i
		b.pressed.connect(func():
			etat.stats_paire = n
			_rerendre(page))
		px += w + 8
	var cadre := Rect2(84, 124, zone.size.x - 120, zone.size.y - 124 - 70)
	D.rect(p, cadre, Charte.PANNEAU_2, Charte.RAYON_CARTE).name = "StatsNuageCadre"
	var points: Array = []
	for c: Dictionary in st.get("clubs", []):
		var vx: Variant = valeur_club(c, sx[0])
		var vy: Variant = valeur_club(c, sy[0])
		if vx == null or vy == null: continue
		points.append([c, float(vx), float(vy)])
	D.text(p, cadre.position.x + cadre.size.x / 2.0, zone.size.y - 24, "%s  →" % str(sx[1]).to_upper() + ("" if int(sx[3]) > 0 else "  (MOINS = MIEUX)"), 17, sx[2], 800, cadre.size.x, HORIZONTAL_ALIGNMENT_CENTER).name = "StatsAxeX"
	var axe_y := D.text(p, 16, cadre.position.y + 4, "↑  " + str(sy[1]).to_upper(), 17, sy[2], 800, 400)
	axe_y.name = "StatsAxeY"
	axe_y.position.y = C.px(cadre.position.y - 30)
	axe_y.position.x = C.px(cadre.position.x)
	if points.size() < 2:
		_pastille(p, Rect2(cadre.position.x + cadre.size.x / 2.0 - 130, cadre.position.y + cadre.size.y / 2.0 - 20, 260, 40), "…" if st.is_empty() else "AUCUN MATCH")
		return
	var xs: Array = points.map(func(q: Array) -> float: return q[1])
	var ys: Array = points.map(func(q: Array) -> float: return q[2])
	var mx := 0.0
	var my := 0.0
	for q: Array in points:
		mx += q[1]
		my += q[2]
	mx /= points.size()
	my /= points.size()
	var bx := Vector2(xs.min(), xs.max())
	var by := Vector2(ys.min(), ys.max())
	var marge := 34.0
	var pos := func(vx: float, vy: float) -> Vector2:
		var tx := 0.5 if bx.y == bx.x else (vx - bx.x) / (bx.y - bx.x)
		var ty := 0.5 if by.y == by.x else (vy - by.x) / (by.y - by.x)
		if int(sx[3]) < 0: tx = 1.0 - tx
		if int(sy[3]) < 0: ty = 1.0 - ty
		return Vector2(cadre.position.x + marge + tx * (cadre.size.x - 2 * marge), cadre.position.y + marge + (1.0 - ty) * (cadre.size.y - 2 * marge))
	var moyen: Vector2 = pos.call(mx, my)
	var droite: float = cadre.end.x - moyen.x
	D.rect(p, Rect2(moyen.x, cadre.position.y, droite, moyen.y - cadre.position.y), Color(Charte.VERT_FRANC, .35), 0).name = "StatsZoneForte"
	D.rect(p, Rect2(cadre.position.x, moyen.y, moyen.x - cadre.position.x, cadre.end.y - moyen.y), Color(Charte.PERTE, .14), 0).name = "StatsZoneFaible"
	D.line(p, Vector2(moyen.x, cadre.position.y), Vector2(moyen.x + 1, cadre.end.y), Charte.IVOIRE_3)
	D.line(p, Vector2(cadre.position.x, moyen.y), Vector2(cadre.end.x, moyen.y + 1), Charte.IVOIRE_3)
	# Repères posés sur les données : moyenne de la ligue au pied et à gauche des deux lignes médianes.
	if moyen.x - cadre.position.x > 110 and cadre.end.x - moyen.x > 110:
		D.text(p, moyen.x, cadre.end.y + 24, texte_club(sx[4], mx), 15, Charte.IVOIRE_2, 800, 100, HORIZONTAL_ALIGNMENT_CENTER).name = "StatsMoyenneX"
	if moyen.y - cadre.position.y > 40 and cadre.end.y - moyen.y > 40:
		D.text(p, cadre.position.x - 8, moyen.y + 6, texte_club(sy[4], my), 15, Charte.IVOIRE_2, 800, 70, HORIZONTAL_ALIGNMENT_RIGHT).name = "StatsMoyenneY"
	for k in 2:
		var bornes := bx if k == 0 else by
		var spec := sx if k == 0 else sy
		var bas_texte := texte_club(spec[4], bornes.x)
		var haut_texte := texte_club(spec[4], bornes.y)
		if k == 0:
			D.text(p, cadre.position.x + 4, cadre.end.y + 24, bas_texte if int(sx[3]) > 0 else haut_texte, 15, C.MUTED, 600, 100)
			D.text(p, cadre.end.x - 4, cadre.end.y + 24, haut_texte if int(sx[3]) > 0 else bas_texte, 15, C.MUTED, 600, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			D.text(p, cadre.position.x - 8, cadre.end.y - 6, bas_texte if int(sy[3]) > 0 else haut_texte, 15, C.MUTED, 600, 70, HORIZONTAL_ALIGNMENT_RIGHT)
			D.text(p, cadre.position.x - 8, cadre.position.y + 20, haut_texte if int(sy[3]) > 0 else bas_texte, 15, C.MUTED, 600, 70, HORIZONTAL_ALIGNMENT_RIGHT)
	var taille := 44.0 if points.size() <= 16 else 34.0
	for q: Array in points:
		var c: Dictionary = q[0]
		var club := _club(page, c.id)
		var centre: Vector2 = pos.call(q[1], q[2])
		var nous := _est_nous(page, c.id)
		if nous:
			var halo := D.rect(p, Rect2(centre - Vector2(taille, taille) * 0.68, Vector2(taille, taille) * 1.36), Color(Charte.OR, .18), Charte.RAYON_PILULE, Charte.OR)
			halo.name = "StatsNuageNous"
		var zone_c := Rect2(centre - Vector2(taille, taille) / 2.0, Vector2(taille, taille))
		page._crest(p, club, zone_c)
		var lien: Button = page._entity_area(p, zone_c, {"kind": "club", "id": str(c.id)}, "StatsNuageClub_%d" % int(_n(c.id)), "%s · %s %s · %s %s" % [G.club_name(club), sx[1], texte_club(sx[4], q[1]), sy[1], texte_club(sy[4], q[2])])
		if lien != null:
			lien.set_meta("x", q[1])
			lien.set_meta("y", q[2])
	_etiquettes_nuage(page, p, cadre, points, pos, taille)

## Noms courts des clubs à côté des blasons (maquette B) : dessous, dessus, à droite ou à gauche, la première place libre
## dans le cadre ; sans place libre, le nom reste au survol du blason. Ton club passe en premier.
static func _etiquettes_nuage(page, p: Node, cadre: Rect2, points: Array, pos: Callable, taille: float) -> void:
	var police: Font = C.font(800)
	var pixels := maxi(C.plancher, C.px(15))
	var dens := maxf(C.density, 0.01)
	var pris: Array[Rect2] = []
	var ordre: Array = []
	for q: Array in points:
		var centre: Vector2 = pos.call(q[1], q[2])
		pris.append(Rect2(centre - Vector2(taille, taille) / 2.0, Vector2(taille, taille)).grow(2))
		if _est_nous(page, q[0].id): ordre.push_front([q, centre])
		else: ordre.append([q, centre])
	for e: Array in ordre:
		var c: Dictionary = e[0][0]
		var centre: Vector2 = e[1]
		var club := _club(page, c.id)
		var nous := _est_nous(page, c.id)
		var court := _nom_court_club(club)

		var w := police.get_string_size(court, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x / dens + 6
		var h := police.get_height(pixels) / dens
		var demi := taille / 2.0
		var essais: Array[Rect2] = [Rect2(centre.x - w / 2.0, centre.y + demi + 1, w, h), Rect2(centre.x - w / 2.0, centre.y - demi - h - 1, w, h),
			Rect2(centre.x + demi + 4, centre.y - h / 2.0, w, h), Rect2(centre.x - demi - 4 - w, centre.y - h / 2.0, w, h)]
		if nous:
			# Ton club ne reste jamais sans nom : places plus loin (sous le halo, en diagonale).
			for dy: float in [demi * 0.4 + 2, demi * 0.9, demi * 1.4]:
				essais.append(Rect2(centre.x - w / 2.0, centre.y + demi + dy, w, h))
				essais.append(Rect2(centre.x - w / 2.0, centre.y - demi - h - dy, w, h))
				essais.append(Rect2(centre.x + demi * 0.6, centre.y + demi + dy, w, h))
				essais.append(Rect2(centre.x - demi * 0.6 - w, centre.y + demi + dy, w, h))
		for r: Rect2 in essais:
			if not cadre.encloses(r): continue
			var libre := true
			for autre: Rect2 in pris:
				if autre.intersects(r) and autre != Rect2(centre - Vector2(taille, taille) / 2.0, Vector2(taille, taille)).grow(2):
					libre = false
					break
			if not libre: continue
			var l := D.text(p, r.position.x + 3, r.position.y + h * 0.78, court, 15, Charte.OR if nous else C.IVORY, 800, w - 6)
			l.name = "StatsNuageNom_%d" % int(_n(c.id))
			pris.append(r)
			break

## Chiffres clés du club (ou du premier du championnat si ton club n'y joue pas) : valeur, rang, barre contre la ligue.
static func _chiffres_club(page, zone: Rect2, st: Dictionary) -> void:
	var cible: Variant = _club_suivi(page)
	var club := _club(page, cible)
	var p := _panneau(page, zone, "", "StatsChiffresClub")
	page._crest(p, club, Rect2(20, 16, 56, 56))
	_titre(p, 88, 54, G.club_name(club), zone.size.x - 110, 30)
	var lignes := _lignes_club(st)
	var h := (zone.size.y - 96 - 12) / maxf(1.0, lignes.size())
	for i in lignes.size():
		_barre_domaine(page, p, Rect2(16, 92 + i * h, zone.size.x - 32, h), lignes[i], st, cible, false, "StatsChiffre_" + str(lignes[i][0]))

## Lignes de club affichées : toutes les mesures connues dans ce championnat (cartons rouges jamais inventés).
static func _lignes_club(st: Dictionary) -> Array:
	var sortie: Array = []
	for s: Array in CLUB:
		var connu := false
		for c: Dictionary in st.get("clubs", []):
			if valeur_club(c, s[0]) != null: connu = true
		if connu or st.is_empty(): sortie.append(s)
	return sortie

static func _club_suivi(page) -> Variant:
	if not _ligne_classee(page, page.own.get("id")).is_empty(): return page.own.id
	var rows: Array = page.league.get("rows", [])
	return rows[0].id if not rows.is_empty() else -1

## Ligne de domaine : icône de couleur, libellé, barre (valeur entre le minimum et le maximum de la ligue), repère de la
## moyenne, valeur, rang.
static func _barre_domaine(page, parent: Node, zone: Rect2, spec: Array, st: Dictionary, club_id: Variant, repere: bool, id: String) -> void:
	var r := rang_club(st.get("clubs", []), club_id, spec[0], int(spec[3]))
	var ligne := Control.new()
	ligne.name = id
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ligne)
	D.place(ligne, zone)
	var mi := zone.size.y / 2.0
	D.rect(ligne, Rect2(8, mi - 6, 12, 12), spec[2], 3)
	D.text(ligne, 24, mi + 7, str(spec[1]), 19, C.IVORY, 700, zone.size.x * 0.36)
	var bx := zone.size.x * 0.38
	var bw := zone.size.x * 0.36
	var echelle_max: float = r.max if spec[4] != "pc" else 100.0
	var part := 0.0 if r.valeur == null or echelle_max <= 0 else float(r.valeur) / echelle_max
	_barre(ligne, Rect2(bx, mi - 5, bw, 10), part, spec[2])
	if repere and r.moyenne != null and echelle_max > 0:
		D.rect(ligne, Rect2(bx + bw * clampf(float(r.moyenne) / echelle_max, 0, 1) - 1.5, mi - 13, 3, 26), Charte.IVOIRE, 1).name = "StatsMoyenne"
	var v := D.text(ligne, zone.size.x - 70, mi + 9, texte_club(spec[4], r.valeur), 26, spec[2], 800, 110, HORIZONTAL_ALIGNMENT_RIGHT)
	v.add_theme_font_override("font", Charte.TITRE_GRAS)
	v.name = "StatsValeur"
	var rang := D.text(ligne, zone.size.x - 4, mi + 8, _rang_texte(int(r.rang)), 19, C.MUTED, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	rang.name = "StatsRang"
	ligne.set_meta("valeur", r.valeur)
	ligne.set_meta("rang", r.rang)
	ligne.set_meta("moyenne", r.moyenne)

## Les trois meilleurs joueurs du championnat sur trois mesures.
static func _meilleurs_joueurs(page, zone: Rect2, st: Dictionary) -> void:
	var p := _panneau(page, zone, "", "StatsMeilleursJoueurs")
	var bloc := (zone.size.y - 20) / 3.0
	var joueurs: Array = st.get("joueurs", [])
	for k in 3:
		var cle: String = ["points", "essais", "plaquages"][k]
		var spec := _spec(JOUEUR, cle)
		var y := 12 + k * bloc
		D.text(p, 24, y + 30, str(spec[1]).to_upper(), 18, spec[3], 800, 300)
		var liste := classement_joueurs(joueurs, cle, 1)
		var h := (bloc - 42) / 3.0
		for r in mini(3, liste.size()):
			_ligne_joueur(page, p, y + 40 + r * h, zone.size.x - 16, h, r + 1, liste[r][0], liste[r][1], liste[0][1], cle, spec[3], "StatsTop_%s_%d" % [cle, r])
		if liste.is_empty(): _vide(p, Rect2(0, y + 44, zone.size.x, 40), st, page)

static func _resultats_compacts(page, zone: Rect2) -> void:
	_resultats(page, zone)

# ---------------------------------------------------------------- C · SAISON

static func _vue_saison(page, st: Dictionary, etat: Dictionary) -> float:
	_bandeau_journees(page, Rect2(0, CONTENU, W, 100), st)
	var y := CONTENU + 100 + 20
	var gauche := 1180.0
	var haut := 600.0
	_trajectoire(page, Rect2(0, y, gauche, haut), st)
	_bas_saison(page, Rect2(0, y + haut + 20, gauche, BAS - y - haut - 20))
	_grande_liste(page, Rect2(gauche + 20, y, W - gauche - 20, BAS - y), st, etat)
	return BAS

## Journées du club dans ce championnat : adversaire et résultat de chaque journée, la prochaine en or.
static func _bandeau_journees(page, zone: Rect2, st: Dictionary) -> void:
	var p := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "StatsJournees"
	var cible: Variant = _club_suivi(page)
	var row := _ligne_classee(page, cible)
	var rang := D.text(p, 24, 70, _rang_texte(int(_n(row.get("rank")))) if not row.is_empty() and _n(row.get("played")) > 0 else "—", 60, Charte.OR, 800, 0)
	rang.add_theme_font_override("font", Charte.TITRE_EXTRA)
	rang.name = "StatsJourneesRang"
	var x0 := 24 + rang.size.x / C.density + 14
	D.text(p, x0, 46, "%s pts" % G.n(_n(row.get("points"))), 24, C.IVORY, 800, 150)
	D.text(p, x0, 74, "%dV · %dN · %dD" % [int(_n(row.get("won"))), int(_n(row.get("drawn"))), int(_n(row.get("lost")))], 15, C.MUTED, 600, 150)
	var ligue := str(page.league.get("id", ""))
	var siens: Array = []
	var source: Array = page.fixtures if _est_nous(page, cible) else []
	for f: Dictionary in source:
		if page._competition_id(f, ligue) == ligue and str(f.get("phase", "league")) == "league": siens.append(f)
	var x := x0 + 170
	if siens.is_empty():
		_pastille(p, Rect2(x, 30, 260, 40), "J%d / %d" % [int(_n(st.get("jouees"))), int(_n(st.get("journees")))] if not st.is_empty() else "…")
		return
	var pas := minf(76.0, (zone.size.x - x - 16) / siens.size())
	var prochain := true
	for i in siens.size():
		var f: Dictionary = siens[i]
		var dom: Dictionary = f.get("home", {})
		var adv: Dictionary = f.get("away", {}) if _est_nous(page, dom.get("id")) else dom
		var cx := x + i * pas
		var joue: bool = f.get("played", false)
		var a_venir := not joue and prochain
		if a_venir:
			prochain = false
			D.rect(p, Rect2(cx + 2, 8, pas - 4, zone.size.y - 16), Color(Charte.OR, .14), Charte.RAYON_CARTE, Charte.OR).name = "StatsJourneeProchaine"
		D.text(p, cx + pas / 2.0, 26, "J%d" % (i + 1), 14, Charte.OR if a_venir else C.MUTED, 800, pas, HORIZONTAL_ALIGNMENT_CENTER)
		var crest := minf(32.0, pas - 14)
		var case := Control.new()
		case.name = "StatsJournee_%d" % i
		case.mouse_filter = Control.MOUSE_FILTER_IGNORE
		case.modulate.a = 1.0 if joue or a_venir else 0.55
		p.add_child(case)
		D.place(case, Rect2(cx, 0, pas, zone.size.y))
		page._crest(case, adv, Rect2((pas - crest) / 2.0, 34, crest, crest))
		if joue:
			var code: String = page._fixture_outcome(f)
			page._result_badge(case, Rect2((pas - 22) / 2.0, 72, 22, 22), code)
		elif a_venir:
			D.text(case, pas / 2.0, 90, page._short_date(f), 13, Charte.OR, 700, pas, HORIZONTAL_ALIGNMENT_CENTER)
		page._entity_area(case, Rect2(0, 0, pas, zone.size.y), {"kind": "fixture", "id": str(f.get("id", ""))}, "StatsJourneeLien_%d" % i, "J%d · %s" % [i + 1, G.club_name(adv)])

## Trajectoire du rang (journée par journée, classement officiel) et barres par domaine contre la moyenne de la ligue.
static func _trajectoire(page, zone: Rect2, st: Dictionary) -> void:
	var cible: Variant = _club_suivi(page)
	var club := _club(page, cible)
	var p := _panneau(page, zone, "", "StatsTrajectoire")
	page._crest(p, club, Rect2(20, 14, 40, 40))
	_titre(p, 72, 46, G.club_name(club) + " · trajectoire", zone.size.x - 360, 28)
	D.text(p, zone.size.x - 24, 44, "│ MOYENNE DE LA LIGUE", 15, C.MUTED, 700, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	var n_clubs := maxi(2, page.league.get("rows", []).size())
	if bool(st.get("coupe", false)):
		# Coupe à poules : rang dans la poule.
		n_clubs = 2
		for poule: Variant in st.get("poules", []):
			if poule is Array: n_clubs = maxi(n_clubs, poule.size())
	var total := maxi(int(_n(st.get("journees"))), 1)
	var rangs: Array = st.get("trajectoires", {}).get(str(int(_n(cible))), [])
	var g := Rect2(80, 74, zone.size.x - 110, 170)
	D.rect(p, g, Charte.PANNEAU_2, Charte.RAYON_CARTE).name = "StatsCourbe"
	var point := func(j: int, r: float) -> Vector2:
		var tx := 0.0 if total <= 1 else float(j) / (total - 1)
		return Vector2(g.position.x + 16 + tx * (g.size.x - 32), g.position.y + 14 + (r - 1.0) / (n_clubs - 1) * (g.size.y - 28))
	for r: int in [1, (n_clubs + 1) / 2, n_clubs]:
		D.text(p, g.position.x - 10, point.call(0, r).y + 6, _rang_texte(r), 14, C.MUTED, 700, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	var reperes: Array[int] = []
	for j: int in [0, total / 4, total / 2, 3 * total / 4, total - 1]:
		if not reperes.has(j) and (reperes.is_empty() or j - reperes[-1] >= maxi(1, total / 8)): reperes.append(j)
	for j: int in reperes:
		D.text(p, point.call(j, 1).x, g.end.y + 22, "J%d" % (j + 1), 14, C.MUTED, 700, 60, HORIZONTAL_ALIGNMENT_CENTER)
	var trace := Line2D.new()
	trace.name = "StatsTrajectoireTrace"
	trace.width = maxf(2.0, 4.0 * C.density)
	trace.default_color = Charte.OR
	trace.antialiased = true
	for j in rangs.size(): trace.add_point(point.call(j, float(rangs[j])) * C.density)
	p.add_child(trace)
	if not rangs.is_empty():
		var fantome := Line2D.new()
		fantome.name = "StatsTrajectoireFantome"
		fantome.width = maxf(1.0, 2.0 * C.density)
		fantome.default_color = Color(Charte.IVOIRE_3, .5)
		var dernier: Vector2 = point.call(rangs.size() - 1, float(rangs[-1]))
		var fin: Vector2 = point.call(total - 1, float(rangs[-1]))
		var pas := 14.0
		var k := 0.0
		while dernier.x + k + pas * 0.5 < fin.x:
			fantome.add_point(Vector2(dernier.x + k, dernier.y) * C.density)
			fantome.add_point(Vector2(dernier.x + k + pas * 0.5, dernier.y) * C.density)
			k += pas
		if fantome.get_point_count() > 0:
			var pointilles := Line2D.new()
			pointilles.name = fantome.name
			pointilles.width = fantome.width
			pointilles.default_color = fantome.default_color
			# Un trait par paire de points : pointillés.
			for i in range(0, fantome.get_point_count(), 2):
				var seg := Line2D.new()
				seg.width = fantome.width
				seg.default_color = fantome.default_color
				seg.add_point(fantome.get_point_position(i))
				seg.add_point(fantome.get_point_position(i + 1))
				pointilles.add_child(seg)
			p.add_child(pointilles)
		fantome.free()
		for j in rangs.size():
			var c: Vector2 = point.call(j, float(rangs[j]))
			D.rect(p, Rect2(c - Vector2(5, 5), Vector2(10, 10)), Charte.OR if j == rangs.size() - 1 else Charte.IVOIRE_2, 5)
	else:
		_pastille(p, Rect2(g.position.x + g.size.x / 2.0 - 120, g.position.y + g.size.y / 2.0 - 20, 240, 40), "…" if st.is_empty() else "AUCUNE JOURNÉE")
	var lignes := _lignes_club(st)
	var y := g.end.y + 40
	# Deux colonnes de barres (six domaines chacune) : des lignes assez hautes pour se lire en 1280.
	var colonnes := 2 if lignes.size() > 7 else 1
	var par_colonne := ceili(lignes.size() / float(colonnes))
	var lc := (zone.size.x - 32 - 24 * (colonnes - 1)) / colonnes
	var h := (zone.size.y - y - 10) / maxf(1.0, par_colonne)
	for i in lignes.size():
		var col := i / par_colonne
		_barre_domaine(page, p, Rect2(16 + col * (lc + 24), y + (i % par_colonne) * h, lc, h), lignes[i], st, cible, true, "StatsDomaine_" + str(lignes[i][0]))

static func _bas_saison(page, zone: Rect2) -> void:
	var gauche := zone.size.x * 0.6
	_resultats(page, Rect2(zone.position.x, zone.position.y, gauche, zone.size.y))
	_meilleurs(page, Rect2(zone.position.x + gauche + 20, zone.position.y, zone.size.x - gauche - 20, zone.size.y))

## Grande liste de joueurs : pastilles de tri (une par mesure), « Mon club », pages.
static func _grande_liste(page, zone: Rect2, st: Dictionary, etat: Dictionary) -> void:
	var p := _panneau(page, zone, "Meilleurs joueurs", "StatsGrandeListe")
	D.text(p, zone.size.x - 24, 44, _etiquette_journee(st), 16, C.MUTED, 600, 360, HORIZONTAL_ALIGNMENT_RIGHT)
	var cles := ["points", "essais", "metres", "franchissements", "passes", "plaquages", "recuperations", "buts", "reussite", "note", "hommeDuMatch", "forme"]
	var x := 24.0
	var y := 64.0
	for cle: String in cles:
		var spec := _spec(JOUEUR, cle)
		var w := 28.0 + str(spec[1]).length() * (10.0 if C.density >= 0.6 else 12.0)
		if x + w > zone.size.x - 24:
			x = 24.0
			y += 44
		var b := _pilule(p, Rect2(x, y, w, 36), str(spec[1]), etat.stats_tri == cle, spec[3], "StatsTri_" + cle, 16)
		b.pressed.connect(func():
			etat.stats_tri = cle
			etat.stats_page = 0
			_rerendre(page))
		x += w + 8
	var mon := bool(etat.get("stats_mon_club", false))
	var a_nous := not _ligne_classee(page, page.own.get("id")).is_empty()
	if a_nous:
		if x + 150 > zone.size.x - 24:
			x = 24.0
			y += 44
		var b := _pilule(p, Rect2(x, y, 150, 36), "MON CLUB", mon, Charte.OR, "StatsMonClub", 16)
		b.pressed.connect(func():
			etat.stats_mon_club = not mon
			etat.stats_page = 0
			_rerendre(page))
	y += 52
	var cle := str(etat.stats_tri)
	var spec := _spec(JOUEUR, cle)
	var liste := classement_joueurs(st.get("joueurs", []), cle, _minimum_matchs(st), page.own.id if mon and a_nous else null)
	var hauteur := 40.0
	var place := int((zone.size.y - y - 56) / hauteur)
	var pages := maxi(1, ceili(float(liste.size()) / place))
	etat.stats_page = clampi(int(etat.stats_page), 0, pages - 1)
	var debut := int(etat.stats_page) * place
	var maxi_v: float = liste[0][1] if not liste.is_empty() else 0.0
	for r in range(debut, mini(liste.size(), debut + place)):
		_ligne_joueur(page, p, y + (r - debut) * hauteur, zone.size.x - 16, hauteur, r + 1, liste[r][0], liste[r][1], maxi_v, cle, spec[3], "StatsListe_%d" % (r - debut))
	if liste.is_empty(): _vide(p, Rect2(0, y + 20, zone.size.x, 40), st, page)
	if pages > 1:
		var bas := zone.size.y - 50
		var avant := func() -> void:
			etat.stats_page = int(etat.stats_page) - 1
			_rerendre(page)
		var apres := func() -> void:
			etat.stats_page = int(etat.stats_page) + 1
			_rerendre(page)
		var prec: Button = page._lien(p, Rect2(24, bas, 170, 36), "← Précédents", avant, "StatsListePrecedent", 19)
		prec.disabled = int(etat.stats_page) == 0
		D.text(p, zone.size.x / 2.0, bas + 26, "%d – %d / %d" % [debut + 1, mini(liste.size(), debut + place), liste.size()], 17, C.MUTED, 700, 240, HORIZONTAL_ALIGNMENT_CENTER).name = "StatsListePages"
		var suiv: Button = page._lien(p, Rect2(zone.size.x - 194, bas, 170, 36), "Suivants →", apres, "StatsListeSuivant", 19, false, HORIZONTAL_ALIGNMENT_RIGHT)
		suiv.disabled = int(etat.stats_page) >= pages - 1
