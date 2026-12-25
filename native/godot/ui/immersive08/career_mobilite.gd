extends RefCounted
## Carrière › « Mobilité et recrutement » (choix 48 de Léo, maquette validée le 07/12/2026 :
## captures/melanges-20261207/carriere-mobilite.html). À gauche la carte du monde en points, déplaçable
## (carte_points.gd) : un écusson par club, taille et couleur selon l'affinité, regroupés en pastille chiffrée quand ils
## se touchent ; légende des pays, encart du pays lointain, mini-carte. À droite : candidatures (interrupteur, état,
## réputation, semaines), postes ouverts (tous les clubs, triés par affinité ; la liste seule défile) et « Construire la
## suite » (plan sur trois saisons, un profil du carnet). Un clic choisit et valide : club (carte ou liste) = choisi et
## amené en vue ; Postuler = candidature envoyée ; Offre = prise de poste en petite fenêtre (confirmer ou refuser).
## Règle de Léo « postuler comme FM » : rien ne garantit une offre ; avant de postuler, aucun club ne se distingue (ni
## motif, ni compteur d'intéressés) ; le motif d'un refus vient dans la réponse, après la candidature.
## Carte : clubs français à leur ville (champ `city`), Nationale et Japon à leur région (`region`), clubs de l'URC à leur
## nation (`shield`) ; ailleurs le club est posé au centre de sa nation, sans ville prétendue.
## Le jeu n'a pas : le visage du manager (le blason du club le remplace), la ville des clubs hors de France, la lettre de
## potentiel d'un profil sans rapport.
## Coordonnées en unités du gabarit (toile 2248 × 1244).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const V = preload("res://ui/immersive08/centre_visuel.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pastilles = preload("res://ui/immersive08/pastilles_club.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Link = preload("res://ui/entity_link.gd")
const Views = preload("res://ui/club_views.gd")
const Identite = preload("res://ui/player_identity.gd")
const Manager = preload("res://ui/manager_career_view.gd")
const Selections = preload("res://ui/international_view.gd")
const CartePoints = preload("res://ui/carte_points.gd")
const Ferme = preload("res://ui/ferme.gd")

const KEY := "immersive08_career_tab"
const ETAT := "immersive08_career_mobilite"
const LARGEUR := 2248.0
const HAUT := 1244.0
const Y_ONGLETS := 146.0
const Y0 := 210.0
const X_DROITE := 1362.0
const L_CARTE := 1346.0
const LIGNE := 62.0

## Affinité : 85 et plus vert, 75 et plus citron, sinon orange (légende de la maquette).
const AFF_HAUTE := Color("5fd690")
const AFF_MOYENNE := Color("d8df5c")
const AFF_BASSE := Color("f4a24c")

## Pays de la carte : [nom, couleur, drapeau].
const PAYS := {
	"en": ["Angleterre", Color("f0705f"), "gb-eng"], "sc": ["Écosse", Color("5b9bd5"), "gb-sct"], "wa": ["Pays de Galles", Color("e0605a"), "gb-wls"],
	"ie": ["Irlande", Color("7fbf7a"), "ie"], "fr": ["France", Color("64aefc"), "fr"], "it": ["Italie", Color("4fb3a9"), "it"],
	"ge": ["Géorgie", Color("d9634f"), "ge"], "pt": ["Portugal", Color("7fbf7a"), "pt"], "za": ["Afrique du Sud", Color("a88bd6"), "za"],
	"jp": ["Japon", Color("ff86b9"), "jp"], "au": ["Australie", Color("e0a04a"), "au"], "nz": ["Nouvelle-Zélande", Color("abb7b1"), "nz"],
	"fj": ["Fidji", Color("4fb3a9"), "fj"],
}

## Candidature envoyée : un mot, une icône, une couleur.
const ETATS := {
	"offer": ["Offre", "check", Charte.DORE],
	"stable": ["Technicien", "shield", Charte.IVOIRE_2],
	"finances": ["Finances", "warning", Color("d9634f")],
	"reputation": ["Exigeant", "warning", Color("e0a04a")],
	"declined": ["Refusée", "lock", Charte.IVOIRE_3],
	"cancelled": ["Annulée", "lock", Charte.IVOIRE_3],
	"expired": ["Expirée", "hourglass", Charte.IVOIRE_3],
	"completed": ["Effectuée", "check", Color("7fbf7a")],
}

static func aff_couleur(a: float) -> Color:
	return AFF_HAUTE if a >= 85.0 else AFF_MOYENNE if a >= 75.0 else AFF_BASSE

static func _etat(app: Control) -> Dictionary:
	if not app.management_ui.get(ETAT) is Dictionary: app.management_ui[ETAT] = {}
	return app.management_ui[ETAT]

# --- Données ------------------------------------------------------------------------------------------------------------

## Villes des clubs français (champ `city` du catalogue du jeu de base) : coordonnées écrites ici, aucune donnée externe.
const VILLES := {
	"Toulouse": Vector2(1.44, 43.60), "Bordeaux": Vector2(-0.58, 44.84), "La Rochelle": Vector2(-1.15, 46.16),
	"Toulon": Vector2(5.93, 43.12), "Pau": Vector2(-0.37, 43.30), "Bayonne": Vector2(-1.47, 43.49),
	"Clermont-Ferrand": Vector2(3.09, 45.78), "Lyon": Vector2(4.84, 45.76), "Montpellier": Vector2(3.88, 43.61),
	"Castres": Vector2(2.24, 43.61), "Nanterre": Vector2(2.21, 48.89), "Paris": Vector2(2.35, 48.86),
	"Perpignan": Vector2(2.90, 42.70), "Vannes": Vector2(-2.76, 47.66), "Béziers": Vector2(3.22, 43.34),
	"Biarritz": Vector2(-1.56, 43.48), "Brive-la-Gaillarde": Vector2(1.53, 45.16), "Colomiers": Vector2(1.34, 43.61),
	"Grenoble": Vector2(5.72, 45.19), "Nice": Vector2(7.26, 43.70), "Oyonnax": Vector2(5.66, 46.26),
	"Aix-en-Provence": Vector2(5.45, 43.53), "Narbonne": Vector2(3.00, 43.18), "Agen": Vector2(0.62, 44.20),
	"Angoulême": Vector2(0.16, 45.65), "Aurillac": Vector2(2.44, 44.93), "Dax": Vector2(-1.05, 43.71),
	"Montauban": Vector2(1.35, 44.02), "Nevers": Vector2(3.16, 46.99), "Valence": Vector2(4.89, 44.93),
}
## Lieux nommés dans le nom du club (catalogue du jeu de base : « Londres Tamise XV », « Tourbillons du Kyushu ») :
## le nom dit la ville, le club y est posé. Coordonnées écrites ici, aucune donnée externe.
const LIEUX := {
	"Bath": Vector2(-2.36, 51.38), "Bristol": Vector2(-2.59, 51.45), "Exeter": Vector2(-3.53, 50.72),
	"Gloucester": Vector2(-2.24, 51.86), "Londres": Vector2(-0.12, 51.51), "Leicester": Vector2(-1.13, 52.64),
	"Newcastle": Vector2(-1.61, 54.97), "Northampton": Vector2(-0.90, 52.24), "Manchester": Vector2(-2.24, 53.48),
	"Dublin": Vector2(-6.26, 53.35), "Limerick": Vector2(-8.63, 52.66), "Belfast": Vector2(-5.93, 54.60),
	"Galway": Vector2(-9.05, 53.27), "Glasgow": Vector2(-4.25, 55.86), "Édimbourg": Vector2(-3.19, 55.95),
	"Cardiff": Vector2(-3.18, 51.48), "Newport": Vector2(-3.00, 51.58), "Swansea": Vector2(-3.94, 51.62),
	"Llanelli": Vector2(-4.16, 51.68), "Trévise": Vector2(12.24, 45.67), "Parme": Vector2(10.33, 44.80),
	"Le Cap": Vector2(18.42, -33.92), "Pretoria": Vector2(28.19, -25.75), "Durban": Vector2(31.03, -29.86),
	"Johannesburg": Vector2(28.05, -26.20), "Bloemfontein": Vector2(26.21, -29.12), "Tbilissi": Vector2(44.79, 41.72),
	"Kyushu": Vector2(130.6, 33.2),
}
## Régions du catalogue (champ `region`) : Nationale française, Japon, Championship anglais.
const REGIONS := {
	"nat-sud-ouest": Vector2(0.3, 43.9), "nat-alpes": Vector2(5.9, 45.4), "nat-nord": Vector2(2.9, 49.9), "nat-atlantique": Vector2(-1.2, 46.9),
	"kanto": Vector2(139.6, 35.8), "kansai": Vector2(135.5, 34.7), "chubu": Vector2(137.1, 35.3), "ouest": Vector2(132.4, 34.0),
}
## Centre de chaque nation, quand le jeu ne dit rien de plus (aucune ville prétendue).
const CENTRES := {
	"en": Vector2(-1.4, 52.6), "wa": Vector2(-3.6, 52.1), "sc": Vector2(-3.9, 56.4), "ie": Vector2(-8.0, 53.2), "ni": Vector2(-6.5, 54.6),
	"fr": Vector2(2.4, 46.6), "it": Vector2(12.3, 43.0), "ge": Vector2(43.6, 42.1), "pt": Vector2(-8.2, 39.6), "za": Vector2(25.5, -29.5),
	"jp": Vector2(138.4, 36.3), "au": Vector2(147.0, -31.0), "nz": Vector2(175.2, -39.8), "fj": Vector2(178.0, -17.8),
}
## Écusson de l'URC (champ `shield` du catalogue) : nation des clubs britanniques.
const ECUS := {"wales": "wa", "scotland-italy": "sc", "ireland": "ni"}

## Nation de carte d'un club (catalogue : pays, championnat, écusson URC) ; vide s'il n'est pas sur la carte.
## « ni » (Irlande du Nord) se peint et se pavoise avec l'Irlande.
static func pays_de(entree: Dictionary) -> String:
	var pays := str(entree.get("country", "")).to_upper()
	var ligue := str(entree.get("leagueId", entree.get("division", "")))
	match pays:
		"FR": return "fr"
		"GB":
			if ligue == "urc": return str(ECUS.get(str(entree.get("shield", "")), ""))
			return "en"
		"IE": return "ie"
		"IT": return "it"
		"GE": return "ge"
		"PT": return "pt"
		"ZA": return "za"
		"JP": return "jp"
		"AU": return "au"
		"NZ": return "nz"
		"FJ": return "fj"
	return ""

## Code de teinte et de drapeau d'une nation de carte.
static func teinte(code: String) -> String: return "ie" if code == "ni" else code

## Ancrage d'un club : sa ville (clubs français), sinon le lieu que dit son nom, sinon sa région (Nationale, Japon),
## sinon le centre de sa nation.
## Plusieurs clubs sur un même ancrage s'écartent en tournesol serré autour de lui (rang dans l'ancrage).
static func ancrage(entree: Dictionary, code: String) -> Array:
	var ville := str(entree.get("city", ""))
	if code == "fr" and VILLES.has(ville): return ["ville:" + ville, VILLES[ville]]
	var nom := " " + str(entree.get("name", "")) + " "
	if not code.is_empty():
		for lieu: String in LIEUX:
			if nom.contains(" " + lieu + " "): return ["ville:" + lieu, LIEUX[lieu]]
	var region := str(entree.get("region", ""))
	if REGIONS.has(region): return ["region:" + region, REGIONS[region]]
	if CENTRES.has(code): return ["nation:" + code, CENTRES[code]]
	return ["", Vector2.INF]

static func ecart(centre: Vector2, rang: int, pas: float) -> Vector2:
	if rang == 0: return centre
	var a := rang * 2.39996
	var r := pas * sqrt(float(rang))
	return centre + Vector2(cos(a) * r, sin(a) * r)

## Nom d'un joueur : marché et effectif, sinon joueurs observés par nos recruteurs (recherche ciblée, autres clubs).
static func joueur(app: Control, id: String) -> String:
	var nom := Manager._player(app, id)
	if not nom.begins_with("Profil suivi "): return nom
	var rc: Variant = (app.model.get("clubLife", {}) as Dictionary).get("rechercheCiblee")
	if rc is Dictionary:
		for p: Variant in (rc as Dictionary).get("connus", []):
			if p is Dictionary and str(p.get("id")) == id: return str(p.get("nom", nom))
		# Trouvé par une recherche et suivi avant d'avoir été observé : son nom est dans les résultats.
		for r: Variant in (rc as Dictionary).get("recherches", []):
			for x: Variant in (r as Dictionary).get("resultats", []):
				if str((x as Dictionary).get("playerId")) == id: return str(x.get("nom", nom))
	return nom

static func _identite(app: Control, id: int) -> Dictionary:
	for ligue: Dictionary in app.model.get("leagues", []):
		for club: Dictionary in ligue.get("rows", []):
			if int(club.get("id", -1)) == id: return club
	for club: Variant in (app.get("catalogue") if app.get("catalogue") is Array else []):
		if club is Dictionary and int(club.get("id", -1)) == id: return club
	return {}

static func _catalogue(app: Control, id: int) -> Dictionary:
	for club: Variant in (app.get("catalogue") if app.get("catalogue") is Array else []):
		if club is Dictionary and int(club.get("id", -1)) == id: return club
	return {}

## Clubs de la page : {id, nom, ident, ligue, pays, aff, candidature, ll}, triés par affinité.
static func clubs(app: Control, data: Dictionary) -> Array:
	var source: Array = []
	if data.get("window", false): source = data.get("opportunities", [])
	elif data.get("outlook") is Dictionary: source = (data.outlook as Dictionary).get("clubs", [])
	var saison: Variant = (data.get("context", {}) as Dictionary).get("season", null)
	var candidatures := {}
	for a: Dictionary in data.get("applications", []):
		var cle := int(a.get("clubId", -1))
		if candidatures.has(cle) or saison == null or a.get("season") == null or int(a.season) != int(saison): continue
		candidatures[cle] = a
	var liste: Array = []
	var rangs := {}
	var tries: Array = source.filter(func(o: Variant): return o is Dictionary and int(o.get("clubId", -1)) >= 0)
	tries.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.clubId) < int(b.clubId))
	for o: Dictionary in tries:
		var id := int(o.get("clubId", -1))
		var ident := _identite(app, id)
		var cat := _catalogue(app, id)
		var entree: Dictionary = cat if not cat.is_empty() else ident
		var code := pays_de(entree)
		var anc: Array = ancrage(entree, code)
		var ll: Vector2 = anc[1]
		if ll != Vector2.INF:
			var rang := int(rangs.get(anc[0], 0))
			rangs[anc[0]] = rang + 1
			ll = ecart(ll, rang, .12 if str(anc[0]).begins_with("ville:") else .32)
		liste.append({"id": id, "nom": G.club_name(ident) if not ident.is_empty() else Manager._club(app, id), "ident": ident,
			"ligue": str(o.get("leagueId", "")), "pays": teinte(code), "aff": int(o.get("affinity", 0)),
			"candidature": candidatures.get(id), "ll": ll})
	liste.sort_custom(func(a: Dictionary, b: Dictionary):
		if a.aff != b.aff: return a.aff > b.aff
		return str(a.nom) < str(b.nom))
	return liste

# --- Page ---------------------------------------------------------------------------------------------------------------

static func construire(app: Control, canvas: Control, data: Dictionary) -> void:
	var st := _etat(app)
	var liste := clubs(app, data)
	# Club choisi par défaut : le premier poste ouvert (meilleure affinité).
	if not liste.is_empty() and not liste.any(func(c: Dictionary): return c.id == int(st.get("sel", -1))): st.sel = liste[0].id
	var ctx := {"app": app, "canvas": canvas, "data": data, "st": st, "clubs": liste, "context": data.get("context", {})}
	ctx.reconstruire = func():
		if not is_instance_valid(canvas): return
		for enfant in canvas.get_children():
			canvas.remove_child(enfant)
			enfant.queue_free()
		construire(app, canvas, app.model.get("clubLife", {}).get("managerCareer", {}))
	var racine := Control.new()
	racine.name = "CareerMobilite"
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(racine)
	D.place(racine, Rect2(0, 0, LARGEUR, HAUT))
	ctx.racine = racine
	# Sélectionneur seul (retour en club, 14/12/2026) : mêmes postes et mêmes candidatures, sans l'effectif ni le plan
	# de l'ancien club ; la liste prend la place du plan.
	var seul := Selections.nation_only(app.model)
	_entete(ctx)
	if not seul: _onglets(ctx)
	_carte(ctx, Rect2(0, Y0, L_CARTE, HAUT - Y0))
	var dx := X_DROITE
	var lw := LARGEUR - dx
	var h_cand := 78.0
	var h_suite := 70.0 + 3 * 48.0 + 76.0
	_candidatures(ctx, Rect2(dx, Y0, lw, h_cand))
	var y_postes := Y0 + h_cand + 16.0
	_postes(ctx, Rect2(dx, y_postes, lw, HAUT - (0.0 if seul else h_suite + 16.0) - y_postes))
	if not seul: _suite(ctx, Rect2(dx, HAUT - h_suite, lw, h_suite))
	# Petites fenêtres : chaque commande atteint la cible minimale (25 px).
	C.reach_controls(racine)

## En-tête compact : blason, titre, club et championnat, mandat ; chiffres cliquables à droite.
static func _entete(ctx: Dictionary) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var bandeau := D.rect(ctx.racine, Rect2(0, 0, LARGEUR, 130), Charte.BANDEAU, Charte.RAYON_PANNEAU)
	bandeau.name = "CareerHero"
	var seul := Selections.nation_only(app.model)
	var nation: Dictionary = Selections.managed_team(app.model) if seul else {}
	var blason: Control = Selections.nation_badge(nation, C.px(92)) if seul else G.crest(app.model.club, C.px(92))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bandeau.add_child(blason)
	D.place(blason, Rect2(24, 14, 92, 102))
	var titre := D.text(bandeau, 146, 64, preload("res://ui/accord_manager.gd").a(app.model, "LE PARCOURS DU MANAGER", "LE PARCOURS DE LA MANAGER"), 52, Charte.IVOIRE, 800, 900)
	titre.add_theme_font_override("font", Charte.TITRE_FICHE)
	titre.name = "CareerTitre"
	app.heading = titre
	if seul:
		# Sans club : la sélection dirigée tient la place du club (aucun « depuis » : le mandat de club est fini).
		var nom_nation := Selections.nom_poste(app.model)
		V.texte(bandeau, 146, 106, nom_nation, 22, Charte.IVOIRE_2, R.largeur(nom_nation, 22, 700) + 80.0)
	else:
		var nom := G.club_name(app.model.club)
		var lw := R.largeur(nom, 22, 700) + 14.0
		var lien := Link.name_link(app, bandeau, Rect2(146, 80, lw, 36), "club", data.get("clubId", app.model.club.get("id")), nom, 22, Charte.IVOIRE_2, "ManagerCareerClubLien")
		lien.tooltip_text = nom
		var ligue: String = str(P.league_name(app.model))
		var lg := V.largeur("·  " + ligue, 20) + 8.0
		V.texte(bandeau, 146 + lw + 6, 106, "·  " + ligue, 20, Charte.IVOIRE_2, lg)
		var since: Variant = data.get("currentFrom", app.model.meta.get("season", 1))
		R.pastille(bandeau, 146 + lw + 24 + lg, 106, "Depuis " + G.season_label(since), Color("7cc0f5"), "calendar", "ManagerCareerDepuis", 18)
	var carnet: Array = data.get("recruitment", [])
	var tuiles := [
		["Occupees", G.n(data.get("occupied", "—")), "/" + G.n(data.get("capacity", "—")), Charte.MORAL, "people", "Places occupées", func(): app._navigate("Effectif")],
		["Libres", G.n(data.get("places", "—")), "libres", Charte.GAIN, "shield", "Places disponibles", func(): app._navigate("Recrutement")],
		["Candidatures", str(data.get("applications", []).size()), "candidatures", Charte.CONFIANCE, "mail", "Candidatures", func(): fenetre_candidatures(ctx)],
		["Suivis", str(data.get("watch", []).size()), "suivis", Charte.REPOS, "search", "Profils suivis", func(): fenetre_carnet(ctx, true)],
		["Carnet", str(carnet.size()), "carnet", Charte.INTENSIF, "folder", "Carnet du recrutement", func(): fenetre_carnet(ctx, false)],
		["Parcours", str(data.get("history", []).size()), "parcours", Charte.IVOIRE_2, "clock", "Le parcours", func(): fenetre_parcours(ctx)],
	]
	if seul: tuiles = tuiles.filter(func(t: Array): return str(t[0]) in ["Candidatures", "Parcours"])
	var x := LARGEUR - 22.0
	for i in range(tuiles.size() - 1, -1, -1):
		var t: Array = tuiles[i]
		var w := R.largeur(str(t[1]), 30, 800) + R.largeur(str(t[2]).to_upper(), 19, 800) + 74.0
		x -= w
		_compteur(bandeau, Rect2(x, 38, w, 54), t)
		x -= 12.0

## Compteur pilule de l'en-tête : icône, chiffre, mot ; ouvre son écran ou sa petite fenêtre.
static func _compteur(parent: Control, zone: Rect2, t: Array) -> void:
	var couleur: Color = t[3]
	var fond := D.rect(parent, zone, Color(couleur, .16), Charte.RAYON_PILULE)
	fond.name = "CareerCompte" + str(t[0])
	V.icone(fond, Rect2(16, (zone.size.y - 22) / 2.0, 22, 22), str(t[4]), couleur)
	V.chiffre(fond, 48, zone.size.y / 2.0 + 11, t[1], 30, couleur, R.largeur(str(t[1]), 30, 800) + 6)
	V.texte(fond, 54 + R.largeur(str(t[1]), 30, 800), zone.size.y / 2.0 + 7, str(t[2]).to_upper(), 19, couleur, R.largeur(str(t[2]).to_upper(), 19, 800) + 6, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
	R.cliquable(fond, t[6], "CareerMetricLien" + str(t[0]), "%s %s" % [t[5], t[1]])

static func _onglets(ctx: Dictionary) -> void:
	var app: Control = ctx.app
	var x := 0.0
	for o: Array in [["summary", "Synthèse"], ["plan", "Plan sur trois saisons"], ["details", "Mobilité et recrutement"]]:
		var cle: String = o[0]
		var id := "CareerTab_" + cle
		var w := C.font(700).get_string_size(str(o[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(14, C.px(27))).x / C.density + 64.0
		U.tab(ctx.racine, C.reach_rect(Rect2(x, Y_ONGLETS, w, 48)), o[1], cle == "details", func(): U.select(app, KEY, cle, id), id)
		x += w + 12.0

# --- Carte --------------------------------------------------------------------------------------------------------------

## Régions de l'encart : Europe (îles britanniques, France, Italie, Géorgie…) et Japon.
static func europe(ll: Vector2) -> bool: return ll.x > -12.0 and ll.x < 46.0 and ll.y > 34.0
static func japon(ll: Vector2) -> bool: return ll.x > 128.0 and ll.x < 147.0 and ll.y > 30.0

## Largeur (unités) d'un chiffre dans la police des chiffres (Charte.TITRE_EXTRA).
static func largeur_chiffre(t: String, taille: int) -> float:
	return Charte.TITRE_EXTRA.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(taille))).x / C.density

static func _rayon(aff: float) -> float:
	return clampf(20.0 + (aff - 67.0) * .65, 16.0, 34.0)

static func _carte(ctx: Dictionary, zone: Rect2) -> void:
	var st: Dictionary = ctx.st
	var panneau := D.rect(ctx.racine, zone, CartePoints.FOND, Charte.RAYON_PANNEAU)
	panneau.name = "MobiliteCartePanneau"
	panneau.clip_contents = true
	var sur: Array = (ctx.clubs as Array).filter(func(c: Dictionary): return c.ll != Vector2.INF)
	var par_pays := {}
	for c: Dictionary in sur: par_pays[c.pays] = int(par_pays.get(c.pays, 0)) + 1
	var europe: Array = sur.filter(func(c: Dictionary): return europe(c.ll)).map(func(c: Dictionary): return c.ll)
	var choisi: Variant = _choisi(ctx)
	var carte: CartePoints = CartePoints.creer(panneau, Rect2(0, 0, zone.size.x, zone.size.y), {
		"nom": "MobiliteCarte", "pas": 12.4, "rayon": 3.5, "mini": Vector2(214, 100),
		"teintes_fn": func() -> Dictionary:
			var t := {}
			for code: String in par_pays: t[code] = Color(PAYS[code][1], .72)
			return t,
		"vue": func(c) -> Dictionary:
			var pts: Array = europe if not europe.is_empty() else sur.map(func(x: Dictionary): return x.ll)
			if pts.is_empty(): return c.cadre([Vector2(-10, 60), Vector2(30, 36)])
			return c.cadre(pts + [Vector2(-6.5, 57.6), Vector2(7, 43)], {"l": 150.0, "r": 330.0, "t": 110.0, "b": 120.0}),
	}) as CartePoints
	ctx.carte = carte
	var memoire: Variant = st.get("cam")
	if memoire is Dictionary: carte.placer_camera(memoire)
	_legende(ctx, panneau, par_pays)
	_legende_affinite(panneau, zone)
	var encart := _encart(ctx, panneau, zone, sur)
	carte.garde(encart)
	for n: Node in panneau.get_children():
		if n is Control and (str(n.name).begins_with("MobilitePays") or str(n.name) == "MobiliteLegendeAffinite"): carte.garde(n)
	var grappes := {"sig": "", "occupe": false}
	carte.peinte.connect(func():
		st.cam = carte.cam.duplicate()
		if grappes.occupe: return
		_encart_suivre(ctx, encart, sur)
		var g := _grappes(carte, sur, _gardes(carte, panneau))
		var sig := "|".join(g.map(func(x: Array): return ",".join(x.map(func(c: Dictionary): return str(c.id)))))
		if sig != grappes.sig:
			grappes.sig = sig
			grappes.occupe = true
			_poser(ctx, carte, g)
			grappes.occupe = false)
	carte.clic.connect(func(id: String):
		var ids := id.split(",", false)
		if ids.size() > 1:
			var pts: Array = []
			for c: Dictionary in sur:
				if str(c.id) in ids: pts.append(c.ll)
			carte.voler_vers(carte.cadre(pts, {"l": 180.0, "r": 180.0, "t": 150.0, "b": 150.0}))
		elif ids.size() == 1: choisir(ctx, int(ids[0]), false))
	carte.rafraichir()
	if st.get("voler", false):
		st.erase("voler")
		if choisi != null and choisi.ll != Vector2.INF and not carte.dedans(choisi.ll.x, choisi.ll.y, 90.0):
			carte.voler_vers(carte.camera_sur(choisi.ll.x, choisi.ll.y))

## Zones posées sur la carte (légendes, encart), en unités : un club dessous n'a ni écusson ni étiquette ni trait.
static func _gardes(carte: CartePoints, panneau: Control) -> Array:
	var gardes: Array = []
	for n: Node in panneau.get_children():
		if n is Control and (n as Control).visible and n != carte and str(n.name).begins_with("Mobilite"):
			var r := (n as Control).get_rect()
			gardes.append(Rect2(r.position / C.density, r.size / C.density))
	return gardes

## Regroupe les écussons qui se toucheraient à la vue courante : une grappe par case de 92 unités, puis les grappes
## voisines trop proches fusionnent une fois (pas de chaîne qui avale tout un pays).
static func _grappes(carte: CartePoints, sur: Array, gardes: Array = []) -> Array:
	const CASE := 92.0
	var cases := {}
	var ordre: Array = []
	for c: Dictionary in sur:
		var p: Vector2 = carte.pos(c.ll.x, c.ll.y)
		var cle := Vector2i(floori(p.x / CASE), floori(p.y / CASE))
		if not cases.has(cle):
			cases[cle] = {"l": [], "p": Vector2.ZERO}
			ordre.append(cle)
		var g: Dictionary = cases[cle]
		g.p = (g.p * (g.l as Array).size() + p) / float((g.l as Array).size() + 1)
		(g.l as Array).append(c)
	var pts: Array = ordre.map(func(k: Vector2i): return cases[k])
	var i := 0
	while i < pts.size():
		var a: Dictionary = pts[i]
		var j := i + 1
		while j < pts.size():
			var b: Dictionary = pts[j]
			var ra := _rayon_grappe(a.l)
			var rb := _rayon_grappe(b.l)
			if (a.p as Vector2).distance_to(b.p) < ra + rb + 6.0:
				var n: int = (a.l as Array).size()
				var m: int = (b.l as Array).size()
				a.p = (a.p * n + b.p * m) / float(n + m)
				(a.l as Array).append_array(b.l)
				pts.remove_at(j)
			else:
				j += 1
		i += 1
	pts = pts.filter(func(x: Dictionary):
		var r := _rayon_grappe(x.l)
		return not gardes.any(func(g: Rect2): return g.grow(r).has_point(x.p)))
	return pts.map(func(x: Dictionary): return x.l)

static func _rayon_grappe(l: Array) -> float:
	if l.size() == 1: return _rayon(float(l[0].aff)) + 6.0
	return 30.0 + minf(10.0, l.size())

## Pose les repères (un par grappe) sans repeindre à chaque ajout.
static func _poser(ctx: Dictionary, carte: CartePoints, grappes: Array) -> void:
	var sel := int(ctx.st.get("sel", -1))
	carte.set("_pret", false)
	carte.vider()
	grappes.sort_custom(func(a: Array, b: Array):
		var sa := a.any(func(c: Dictionary): return c.id == sel)
		var sb := b.any(func(c: Dictionary): return c.id == sel)
		if sa != sb: return sa
		return a.map(func(c: Dictionary): return c.aff).max() > b.map(func(c: Dictionary): return c.aff).max())
	for g: Array in grappes:
		var seul := g.size() == 1
		var c: Dictionary = g[0]
		var aff: float = g.map(func(x: Dictionary): return x.aff).max()
		var on := g.any(func(x: Dictionary): return x.id == sel)
		var couleur := aff_couleur(aff)
		var r := _rayon_grappe(g)
		var id := ",".join(g.map(func(x: Dictionary): return str(x.id)))
		var ancre := D.rect(carte.calque, Rect2(0, 0, r * 2, r * 2), couleur if on else Color(Charte.NOIR_PANNEAU, .92), Charte.RAYON_PILULE, couleur)
		ancre.name = "MobiliteAncre_" + id.replace(",", "_")
		# Godot renomme un nœud dont le nom est encore pris (ancien repère en cours de suppression) : les clubs se lisent
		# dans la métadonnée, jamais dans le nom.
		ancre.set_meta("clubs", id)
		var style := ancre.get_theme_stylebox("panel") as StyleBoxFlat
		style.set_border_width_all(maxi(2, C.px(3)))
		style.shadow_color = Color(couleur, .5 if on else .22)
		style.shadow_size = C.px(14 if on else 7)
		if seul:
			var blason: Control = G.crest(c.ident, C.px((r - 6.0) * 1.5)) if not (c.ident as Dictionary).is_empty() else null
			if blason != null:
				ancre.add_child(blason)
				D.place(blason, Rect2(r - (r - 6.0) * .75, r - (r - 6.0) * .82, (r - 6.0) * 1.5, (r - 6.0) * 1.64))
		else:
			V.chiffre(ancre, r, r + 11, str(g.size()), 30, Charte.IVOIRE, r * 2, HORIZONTAL_ALIGNMENT_CENTER)
		var etiquette := _etiquette(carte.calque, g, aff, on)
		carte.repere(id, (g.map(func(x: Dictionary): return x.ll.x) as Array).reduce(func(s, v): return s + v, 0.0) / g.size(),
			(g.map(func(x: Dictionary): return x.ll.y) as Array).reduce(func(s, v): return s + v, 0.0) / g.size(), ancre, etiquette, {"couleur": couleur, "rayon": r})
	carte.set("_pret", true)
	carte.rafraichir()

## Étiquette : nom (ou drapeaux d'une grappe), affinité sur fond de sa couleur ; offre reçue = icône contrat.
static func _etiquette(parent: Control, g: Array, aff: float, on: bool) -> Panel:
	var seul := g.size() == 1
	var c: Dictionary = g[0]
	var couleur := aff_couleur(aff)
	var offre: bool = seul and c.candidature is Dictionary and c.candidature.get("status") == "offered"
	var pays: Array = []
	for x: Dictionary in g:
		if not x.pays in pays: pays.append(x.pays)
	var nom := str(c.nom)
	var w_nom := R.largeur(nom, 21, 700) if seul else pays.size() * 34.0
	var w_aff := largeur_chiffre(str(int(aff)), 22) + 16.0
	var w := 14.0 + (28.0 if offre else 0.0) + w_nom + 10.0 + w_aff + 6.0
	var p := D.rect(parent, Rect2(0, 0, w, 40), Color("16262a") if on else Color(Charte.NOIR_PANNEAU, .95), 10, couleur if on else Color(Charte.IVOIRE, .2))
	p.name = "MobiliteEtiquette_" + ",".join(g.map(func(x: Dictionary): return str(x.id))).replace(",", "_")
	(p.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
	var x := 12.0
	if offre:
		V.icone(p, Rect2(x, 10, 20, 20), "folder", Charte.DORE)
		x += 28.0
	if seul:
		V.texte(p, x, 28, nom, 21, Charte.IVOIRE, w_nom + 6, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	else:
		for k: String in pays:
			_drapeau(p, Rect2(x, 10, 30, 20), str(PAYS.get(k, ["", Color.WHITE, ""])[2]))
			x += 34.0
		x -= w_nom
	x += w_nom + 10.0
	D.rect(p, Rect2(x, 7, w_aff, 26), couleur, 6)
	V.chiffre(p, x + w_aff / 2.0, 29, str(int(aff)), 22, Charte.NOIR_PANNEAU, w_aff, HORIZONTAL_ALIGNMENT_CENTER)
	return p

static func _drapeau(parent: Control, zone: Rect2, code: String) -> void:
	var tex := Identite.flag_texture(code)
	if tex == null: return
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	D.place(t, zone)

## Légende des pays (les trois plus fournis, puis « +N ») : un clic amène la carte sur le pays.
static func _legende(ctx: Dictionary, parent: Control, par_pays: Dictionary) -> void:
	var codes: Array = par_pays.keys()
	codes.sort_custom(func(a: String, b: String): return int(par_pays[a]) > int(par_pays[b]))
	var x := 16.0
	for i in mini(3, codes.size()):
		var code: String = codes[i]
		var def: Array = PAYS[code]
		var texte := "%s · %d" % [str(def[0]).to_upper(), int(par_pays[code])]
		var w := R.largeur(texte, 19, 800) + 70.0
		var fond := D.rect(parent, Rect2(x, 16, w, 44), Color(Charte.NOIR_PANNEAU, .95), Charte.RAYON_PILULE, def[1])
		fond.name = "MobilitePays_" + code
		(fond.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
		_drapeau(fond, Rect2(16, 12, 30, 20), str(def[2]))
		V.texte(fond, 54, 29, texte, 19, def[1], w - 56, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
		R.cliquable(fond, func(): _voler_pays(ctx, code), "MobilitePaysLien_" + code, str(def[0]))
		x += w + 10.0
	if codes.size() > 3:
		var reste := 0
		for i in range(3, codes.size()): reste += int(par_pays[codes[i]])
		var t := "+%d" % reste
		var w2 := R.largeur(t, 19, 800) + 30.0
		var plus := D.rect(parent, Rect2(x, 16, w2, 44), Color(Charte.NOIR_PANNEAU, .95), Charte.RAYON_PILULE, Charte.FILET)
		plus.name = "MobilitePaysAutres"
		V.texte(plus, 15, 29, t, 19, Charte.IVOIRE_2, w2, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
		R.cliquable(plus, func(): (ctx.carte as CartePoints).voler_vers((ctx.carte as CartePoints).cadre((ctx.clubs as Array).filter(func(c: Dictionary): return c.ll != Vector2.INF).map(func(c: Dictionary): return c.ll), {"l": 80.0, "r": 80.0, "t": 90.0, "b": 90.0})), "MobilitePaysAutresLien", "Tous les pays")

static func _voler_pays(ctx: Dictionary, code: String) -> void:
	var pts: Array = (ctx.clubs as Array).filter(func(c: Dictionary): return c.pays == code and c.ll != Vector2.INF).map(func(c: Dictionary): return c.ll)
	(ctx.carte as CartePoints).voler_vers((ctx.carte as CartePoints).cadre(pts, {"l": 260.0, "r": 260.0, "t": 200.0, "b": 240.0}))

## Légende de l'affinité, en bas, à droite de la mini-carte.
static func _legende_affinite(parent: Control, zone: Rect2) -> void:
	var defs := [["85+", AFF_HAUTE], ["75+", AFF_MOYENNE], ["<75", AFF_BASSE]]
	var w := R.largeur("AFFINITÉ", 17, 800) + 40.0
	for d: Array in defs: w += 22.0 + R.largeur(str(d[0]), 19, 800) + 14.0
	var fond := D.rect(parent, Rect2(244, zone.size.y - 74, w, 58), Color(Charte.NOIR_PANNEAU, .94), 12, Color(Charte.IVOIRE, .2))
	fond.name = "MobiliteLegendeAffinite"
	V.texte(fond, 16, 36, "AFFINITÉ", 17, Charte.IVOIRE_2, R.largeur("AFFINITÉ", 17, 800) + 6, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
	var x := 24.0 + R.largeur("AFFINITÉ", 17, 800)
	for d: Array in defs:
		D.rect(fond, Rect2(x, 22, 16, 16), d[1], Charte.RAYON_PILULE)
		x += 22.0
		V.texte(fond, x, 37, d[0], 19, Charte.IVOIRE, R.largeur(str(d[0]), 19, 800) + 6, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
		x += R.largeur(str(d[0]), 19, 800) + 14.0

## Encart du pays lointain (Japon vu d'Europe, Europe vue du Japon) : petite carte figée ; un clic y amène la vue.
static func _encart(ctx: Dictionary, parent: Control, zone: Rect2, sur: Array) -> Control:
	var w := 380.0
	var h := 290.0
	var cadre := D.rect(parent, Rect2(zone.size.x - w - 16, zone.size.y - h - 16, w, h), Color("091113"), 14, Color(PAYS.jp[1], .55))
	cadre.name = "MobiliteEncart"
	(cadre.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
	cadre.clip_contents = true
	cadre.set_meta("cible", "")
	cadre.visible = sur.any(func(c: Dictionary): return japon(c.ll)) and sur.any(func(c: Dictionary): return europe(c.ll))
	return cadre

static func _encart_suivre(ctx: Dictionary, cadre: Control, sur: Array) -> void:
	if not cadre.visible: return
	var carte: CartePoints = ctx.carte
	var cible := "eu" if float(carte.cam.x) > 90.0 else "jp"
	if str(cadre.get_meta("cible", "")) == cible: return
	cadre.set_meta("cible", cible)
	(cadre.get_theme_stylebox("panel") as StyleBoxFlat).border_color = Color(PAYS.jp[1], .55) if cible == "jp" else Color(Charte.IVOIRE, .35)
	for enfant in cadre.get_children():
		cadre.remove_child(enfant)
		enfant.queue_free()
	var membres: Array = sur.filter(func(c: Dictionary): return japon(c.ll) if cible == "jp" else europe(c.ll))
	var pts: Array = membres.map(func(c: Dictionary): return c.ll)
	var sz := cadre.size / C.density
	var petite: CartePoints = CartePoints.creer(cadre, Rect2(0, 0, sz.x, sz.y), {
		"nom": "MobiliteEncartCarte", "pas": 9.0, "rayon": 2.6, "boutons": false, "deplacable": false,
		"teintes": {"jp": Color(PAYS.jp[1], .6), "en": Color(PAYS.en[1], .6), "fr": Color(PAYS.fr[1], .6)},
		"vue": func(c) -> Dictionary: return c.cadre(pts, {"l": 60.0, "r": 60.0, "t": 70.0, "b": 50.0}),
	}) as CartePoints
	petite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c: Dictionary in membres:
		var point := D.rect(petite.calque, Rect2(0, 0, 16, 16), aff_couleur(c.aff), Charte.RAYON_PILULE, Charte.NOIR_PANNEAU)
		(point.get_theme_stylebox("panel") as StyleBoxFlat).set_border_width_all(maxi(1, C.px(2)))
		petite.repere(str(c.id), c.ll.x, c.ll.y, point, null, {"rayon": 8.0})
	var titre := "JAPON" if cible == "jp" else "EUROPE"
	var tw := R.largeur(titre, 18, 800) + 60.0
	var tete := D.rect(cadre, Rect2(12, 12, tw, 34), Color(Charte.NOIR_PANNEAU, .95), 8)
	tete.name = "MobiliteEncartTitre"
	_drapeau(tete, Rect2(10, 8, 27, 18), "jp" if cible == "jp" else "fr")
	V.texte(tete, 44, 24, titre, 18, PAYS.jp[1] if cible == "jp" else Charte.IVOIRE, tw - 44, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
	var vue := V.zone_cliquable(cadre, Rect2(0, 0, sz.x, sz.y), func():
		var autres: Array = (ctx.clubs as Array).filter(func(c: Dictionary): return c.ll != Vector2.INF and (japon(c.ll) if cible == "jp" else europe(c.ll))).map(func(c: Dictionary): return c.ll)
		carte.voler_vers(carte.cadre(autres, {"l": 260.0, "r": 260.0, "t": 220.0, "b": 220.0}), .7), "MobiliteEncartLien", "Japon" if cible == "jp" else "Europe", 14)
	vue.custom_minimum_size = Vector2.ZERO

# --- Choix d'un club ----------------------------------------------------------------------------------------------------

static func _choisi(ctx: Dictionary) -> Variant:
	var sel := int(ctx.st.get("sel", -1))
	for c: Dictionary in ctx.clubs:
		if c.id == sel: return c
	return null

## Choisit un club : la ligne s'allume, la carte l'amène en vue s'il en est loin ; depuis la carte, la liste le montre.
static func choisir(ctx: Dictionary, id: int, voler: bool = true) -> void:
	ctx.st.sel = id
	ctx.st.voler = voler
	ctx.st.montrer = true
	(ctx.reconstruire as Callable).call()

# --- Colonne de droite --------------------------------------------------------------------------------------------------

## Candidatures : interrupteur (activer), état ouvert/fermé, réputation, semaines, clubs ; prise de poste en attente.
static func _candidatures(ctx: Dictionary, zone: Rect2) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var context: Dictionary = ctx.context
	var p := D.rect(ctx.racine, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	p.name = "MobiliteCandidatures"
	var actif: bool = data.get("active", false)
	var ouvert: bool = actif and data.get("window", false)
	var cy := zone.size.y / 2.0
	var bascule := D.rect(p, Rect2(24, cy - 17, 62, 34), Charte.GAIN if actif else Charte.PANNEAU_3, Charte.RAYON_PILULE, Color.TRANSPARENT if actif else Charte.FILET)
	bascule.name = "MobiliteBascule"
	D.rect(bascule, Rect2(34 if actif else 4, 4, 26, 26), Charte.NOIR_PANNEAU if actif else Charte.IVOIRE_2, Charte.RAYON_PILULE)
	if not actif:
		var b := R.cliquable(bascule, func(): app._command("manager_career_activate", {"context": context}), "ManagerCareerActivate", "Activer les candidatures")
		Ferme.si(b, not data.get("available", false), Ferme.periode(app), "", Ferme.ECRAN)
		b.custom_minimum_size = Vector2(C.px(C.reach(34)), C.px(C.reach(34)))
	V.texte(p, 98, cy + 9, "Candidatures", 24, Charte.IVOIRE, 190, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
	var x := 98.0 + R.largeur("Candidatures", 24, 800) + 16.0
	var etat := R.pastille(p, x, cy + 7, "Ouvertes" if ouvert else "Fermées", Charte.GAIN if ouvert else Color("d9634f"), "check" if ouvert else "lock", "ManagerCareerOuvertes" if ouvert else "ManagerCareerFermees", 18)
	x += etat.size.x / C.density + 12.0
	if not actif and not data.get("available", false):
		# L'interrupteur ne répond pas : la raison est écrite une fois, à côté de l'état.
		var motif := Ferme.etiquette(p, Rect2(x, cy - 17, 0, 34), Ferme.periode(app), "MobiliteBasculeFermee")
		x += motif.size.x / C.density + 12.0
	var droite := zone.size.x - 18.0
	var pending: Variant = data.get("pending")
	if pending is Dictionary:
		var annuler := V.pilule(p, 0, cy - 20, "Annuler", Color("d9634f"), false, func(): app._command("manager_career_cancel", {"context": context}), "ManagerCareerCancel", "", data.get("window", false))
		var bouton := p.find_child("ManagerCareerCancel", false, false) as Control
		Ferme.si(bouton as BaseButton, not data.get("window", false), "trop_tard")
		droite -= annuler
		D.place(bouton, Rect2(droite, cy - 20, annuler, 40))
		# Prise de poste en attente : « Prochaine saison » puis le club ; place comptée depuis « Ouvertes », sans chevauchement.
		var club := Manager._club(app, pending.get("toClub"))
		var libre := droite - 10.0 - x
		var prochaine := "Lundi" if pending.get("renvoi", false) else "Prochaine saison"
		var wp := R.largeur(prochaine, 17, 700) + 52.0
		var nom := club
		var w := R.largeur(nom, 19, 700) + 20.0
		var complet := wp + 6.0 + w <= libre
		if not complet:
			wp = 40.0
			if wp + 6.0 + w > libre:
				nom = G.club_abbr(_identite(app, int(pending.get("toClub"))))
				w = R.largeur(nom, 19, 700) + 20.0
		droite -= w + 10.0
		var lien := Link.name_link(app, p, Rect2(droite, cy - 18, w, 36), "club", pending.get("toClub"), nom, 19, Charte.GAIN, "ManagerCareerProchainClub")
		lien.tooltip_text = club
		droite -= wp + 6.0
		if complet: R.pastille(p, droite, cy + 7, prochaine, Charte.GAIN, "flag", "ManagerCareerProchaine", 17)
		else:
			var dr := D.rect(p, Rect2(droite, cy - 17, 34, 34), Color(Charte.GAIN, .14), Charte.RAYON_PILULE)
			dr.name = "ManagerCareerProchaine"
			dr.tooltip_text = prochaine
			V.icone(dr, Rect2(7, 7, 20, 20), "flag", Charte.GAIN)
		return
	var vue: Variant = data.get("outlook")
	var pastilles: Array = []
	if vue is Dictionary:
		pastilles = [["VitrineReputation", str(int(vue.get("reputation", 0))), Charte.CONFIANCE, "star", "Réputation", func(): app._navigate("Classements")],
			["VitrineSemaines", "%d sem." % int(vue.get("weeksLeft", 0)), Charte.REPOS, "hourglass", "Semaines avant l'ouverture", func(): app._navigate("Calendrier")]]
	elif not (data.get("opportunities", []) as Array).is_empty():
		var o: Dictionary = data.opportunities[0]
		pastilles = [["VitrineReputation", str(int(o.get("reputation", 0))), Charte.CONFIANCE, "star", "Réputation", func(): app._navigate("Classements")]]
	for i in range(pastilles.size() - 1, -1, -1):
		var d: Array = pastilles[i]
		var w := R.largeur(str(d[1]), 21, 700) + 26.0 + (30.0 if not str(d[3]).is_empty() else 0.0)
		droite -= w
		if droite < x: break
		var pas := R.pastille(p, droite, cy + 8, d[1], d[2], d[3], str(d[0]) + "Texte", 21)
		pas.name = str(d[0]) + "Pastille"
		# Sélectionneur seul : le classement des clubs lui est fermé, la pastille Réputation n'ouvre rien (pas de porte morte).
		if not (Selections.nation_only(app.model) and str(d[0]) == "VitrineReputation"):
			var b := R.cliquable(pas, d[5], str(d[0]), str(d[4]))
			b.custom_minimum_size = Vector2.ZERO
		droite -= 8.0

## Postes ouverts : tous les clubs, triés par affinité ; la liste seule défile.
static func _postes(ctx: Dictionary, zone: Rect2) -> void:
	var p := V.panneau(ctx.racine, zone, "Postes ouverts", "flag", "MobilitePostes")
	V.texte(p, zone.size.x - 24, 40, "AFFINITÉ ▼", 17, Charte.DORE, 160, HORIZONTAL_ALIGNMENT_RIGHT, 800, false)
	var liste: Array = ctx.clubs
	if liste.is_empty():
		R.pastille(p, 24, 110, "Aucun club", Charte.IVOIRE_2, "search", "MobiliteAucun", 18)
		return
	var defile := ScrollContainer.new()
	defile.name = "MobiliteDefile"
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(defile)
	var hl := zone.size.y - 66.0 - 10.0
	D.place(defile, Rect2(10, 66, zone.size.x - 20, hl))
	var colonne := VBoxContainer.new()
	colonne.name = "MobiliteLignes"
	colonne.add_theme_constant_override("separation", 0)
	colonne.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defile.add_child(colonne)
	var lh := C.reach(LIGNE)
	var sel := int(ctx.st.get("sel", -1))
	var rang_sel := -1
	for i in liste.size():
		var c: Dictionary = liste[i]
		if c.id == sel: rang_sel = i
		colonne.add_child(_ligne(ctx, c, zone.size.x - 20, lh, i))
	var memoire := float(ctx.st.get("defile", 0.0))
	var montrer: bool = ctx.st.get("montrer", false)
	ctx.st.erase("montrer")
	var cible := memoire
	if montrer and rang_sel >= 0:
		var y := rang_sel * lh * C.density
		var vis := hl * C.density
		if y < memoire or y + lh * C.density > memoire + vis: cible = maxf(0.0, y - vis / 2.0)
	(func():
		if is_instance_valid(defile): defile.scroll_vertical = int(cible)).call_deferred()
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): ctx.st.defile = v)

static func _ligne(ctx: Dictionary, c: Dictionary, w: float, h: float, rang: int) -> Control:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var on: bool = c.id == int(ctx.st.get("sel", -1))
	var ligne := Panel.new()
	ligne.name = "MobiliteLigne_%d" % c.id
	ligne.custom_minimum_size = Vector2(0, C.px(h))
	var fond := V.plat(Charte.VOILE_DORE if on else Color.TRANSPARENT, Color.TRANSPARENT, 0, 6)
	ligne.add_theme_stylebox_override("panel", fond)
	load("res://ui/survol_ligne.gd").rayer_ligne(ligne, rang)
	ligne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var choix := V.zone_cliquable(ligne, Rect2(0, 0, w, h), func(): choisir(ctx, c.id), "MobiliteChoisir_%d" % c.id, str(c.nom), 6)
	choix.custom_minimum_size = Vector2.ZERO
	if on: D.rect(ligne, Rect2(0, 0, 4, h), Charte.DORE, 0)
	D.line(ligne, Vector2(0, 0), Vector2(w, 0), Charte.FILET)
	var cy := h / 2.0
	# Blason : fiche du club.
	if not (c.ident as Dictionary).is_empty():
		var blason := G.crest(c.ident, C.px(38))
		blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ligne.add_child(blason)
		D.place(blason, Rect2(12, cy - 21, 38, 42))
		if Link.available(app, "club", c.id):
			var fiche := V.zone_cliquable(ligne, Rect2(8, cy - 24, 46, 48), Callable(), "MobiliteFiche_%d" % c.id, "Fiche du club", 8)
			fiche.custom_minimum_size = Vector2.ZERO
			Link.bind(fiche, app, Link.target("club", c.id), str(c.nom))
	var x_aff := w - 150.0 - 180.0
	var nom_w := x_aff - 66.0 - 12.0
	# Petites fenêtres : le plancher de 12 px grossit le championnat (police du corps) ; le nom (condensé) grossit aussi
	# pour rester au-dessus.
	var nom_l := V.texte(ligne, 64, cy - 1, c.nom, 23 if C.density >= .75 else 31, Charte.IVOIRE, nom_w, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	nom_l.name = "Nom"
	var def: Array = PAYS.get(c.pays, ["", Charte.IVOIRE_2, ""])
	_drapeau(ligne, Rect2(64, cy + 6, 24, 16), str(def[2]))
	var ch := V.texte(ligne, 94, cy + 20, Views.competition_name(str(c.ligue), app.model), 17, Charte.IVOIRE_2, nom_w - 30)
	ch.name = "Championnat"
	var couleur := aff_couleur(c.aff)
	D.rect(ligne, Rect2(x_aff, cy - 4, 96, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE)
	D.rect(ligne, Rect2(x_aff, cy - 4, 96.0 * clampf(c.aff / 100.0, .04, 1.0), 8), couleur, Charte.RAYON_PILULE)
	V.chiffre(ligne, x_aff + 104, cy + 12, str(c.aff), 30, couleur, 48)
	_action(ctx, ligne, Rect2(w - 174, cy - 21, 166, 42), c)
	return ligne

## Action d'une ligne : Postuler, Offre (petite fenêtre), réponse à une candidature, ou Postuler verrouillé.
static func _action(ctx: Dictionary, ligne: Control, zone: Rect2, c: Dictionary) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var context: Dictionary = ctx.context
	var pending: Variant = data.get("pending")
	var ouvert: bool = data.get("active", false) and data.get("window", false)
	var cand: Variant = c.candidature
	if pending is Dictionary and int(pending.get("toClub", -1)) == c.id:
		_pastille_action(ligne, zone, "Prochaine", "flag", Charte.GAIN, "MobiliteEtat_%d" % c.id)
		return
	if cand is Dictionary:
		if cand.get("status") == "offered" and ouvert and pending == null:
			_bouton(ligne, zone, "Offre", "folder", true, func(): _offre(ctx, cand), "ManagerCareerAccept_%d" % c.id)
			return
		var e: Array = ETATS.get(str(cand.get("reason", "")), [str(cand.get("status", "—")), "info", Charte.IVOIRE_2])
		if cand.get("status") == "offered": e = ["Offre", "check", Charte.DORE]
		_pastille_action(ligne, zone, e[0], e[1], e[2], "ManagerCareerEtat_%d" % c.id)
		return
	if ouvert and pending == null:
		_bouton(ligne, zone, "Postuler", "mail", false, func(): app._command("manager_career_apply", {"context": context, "clubId": c.id}), "ManagerCareerApply_%d" % c.id)
		return
	# Candidatures fermées : le même verrou pour tous, l'intérêt d'un club ne se lit qu'en postulant.
	Ferme.etiquette(ligne, zone, "signe" if pending is Dictionary else "a_activer" if not data.get("active", false) else "trop_tot", "MobiliteFerme_%d" % c.id)

## Suivi du carnet fermé : plus de place pro dans l'effectif, sinon la période (match en cours, saison finie).
static func _motif_suivi(app: Control, data: Dictionary) -> String:
	var periode := Ferme.periode(app)
	return periode if periode != "ferme" or int(data.get("places", 0)) > 0 else "complet"

static func _pastille_action(parent: Control, zone: Rect2, texte: String, icone: String, couleur: Color, id: String) -> void:
	var fond := D.rect(parent, zone, Color(couleur, .12), Charte.RAYON_PILULE)
	fond.name = id
	var tw := R.largeur(texte.to_upper(), 17, 800)
	var x := (zone.size.x - tw - (26.0 if not icone.is_empty() else 0.0)) / 2.0
	if not icone.is_empty():
		V.icone(fond, Rect2(x, zone.size.y / 2.0 - 9, 18, 18), icone, couleur)
		x += 26.0
	V.texte(fond, x, zone.size.y / 2.0 + 7, texte.to_upper(), 17, couleur, tw + 6, HORIZONTAL_ALIGNMENT_LEFT, 800, false)

static func _bouton(parent: Control, zone: Rect2, texte: String, icone: String, principal: bool, action: Callable, id: String) -> void:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = texte
	var fond := Charte.DORE if principal else Color.TRANSPARENT
	for etat: String in ["normal", "hover", "pressed", "focus"]:
		var s := V.plat(fond if etat != "hover" else (Charte.OR_VIF if principal else Charte.PANNEAU_3), Color.TRANSPARENT if principal else (Charte.IVOIRE_2 if etat == "hover" else Charte.FILET), 0 if principal else 1, Charte.RAYON_PILULE)
		if etat == "focus":
			s = V.plat(Color.TRANSPARENT, Charte.IVOIRE, 2, Charte.RAYON_PILULE)
			s.set_expand_margin_all(2)
		b.add_theme_stylebox_override(etat, s)
	parent.add_child(b)
	D.place(b, zone)
	var encre := Charte.NOIR_PANNEAU if principal else Charte.IVOIRE
	var tw := R.largeur(texte, 20, 700)
	var x := (zone.size.x - tw - 28.0) / 2.0
	V.icone(b, Rect2(x, zone.size.y / 2.0 - 10, 20, 20), icone, encre)
	V.texte(b, x + 28, zone.size.y / 2.0 + 8, texte, 20, encre, tw + 6, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	b.pressed.connect(action)

## Offre reçue : prise de poste (fenêtre commune), avec « Refuser l'offre ».
static func _offre(ctx: Dictionary, offre: Dictionary) -> void:
	var app: Control = ctx.app
	var context: Dictionary = ctx.context
	Manager._confirm(app, context, offre, func(): app._command("manager_career_decline", {"context": context, "offerId": offre.id}))

## Construire la suite : trois saisons (postes couverts, masse salariale, postes fragiles), un profil du carnet.
static func _suite(ctx: Dictionary, zone: Rect2) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var carnet: Array = data.get("recruitment", [])
	var p := V.panneau(ctx.racine, zone, "Construire la suite", "calendar", "MobiliteSuite")
	var ct := str(carnet.size())
	var cw := R.largeur(ct, 20, 800) + 58.0
	var compte := D.rect(p, Rect2(zone.size.x - cw - 24, 14, cw, 36), Color(Charte.INTENSIF, .16), Charte.RAYON_PILULE)
	compte.name = "MobiliteCarnetCompte"
	V.icone(compte, Rect2(14, 8, 20, 20), "folder", Charte.INTENSIF)
	V.chiffre(compte, 40, 27, ct, 20, Charte.INTENSIF, cw - 40)
	R.cliquable(compte, func(): fenetre_carnet(ctx, false), "MobiliteCarnet", "Carnet du recrutement")
	var y := 66.0
	var lw := zone.size.x - 40.0
	for annee: Dictionary in data.get("plan", []).slice(0, 3):
		var covered := int(annee.get("covered", 0))
		var plein := covered >= 15
		var couleur := Charte.GAIN if plein else Charte.INTENSIF
		var cy := y + 24.0
		V.chiffre(p, 24, cy + 10, G.season_label(annee.get("year")), 24, Charte.IVOIRE, 130)
		# De droite à gauche : postes fragiles, masse salariale, postes couverts, puis la barre.
		var fx := lw - 62.0
		var mx := fx - 18.0
		var masse := Pastilles.euros_courts(annee.get("payroll"))
		var mw := largeur_chiffre(masse, 22) + 8.0
		V.chiffre(p, mx, cy + 10, masse, 22, Charte.IVOIRE, mw, HORIZONTAL_ALIGNMENT_RIGHT)
		var bm := V.zone_cliquable(p, Rect2(mx - 132, cy - 20, 136, 40), func(): app._navigate("Finances"), "ManagerCareerMasse" + G.n(annee.get("year")), "Salaires joueurs", 8)
		bm.custom_minimum_size = Vector2.ZERO
		bm.tooltip_text = "%d sem." % int(annee.get("payments", 0))
		var cx := mx - 150.0
		var couverts := "%d/15" % covered
		V.chiffre(p, cx, cy + 10, couverts, 24, couleur, largeur_chiffre(couverts, 24) + 8.0, HORIZONTAL_ALIGNMENT_RIGHT)
		var xb := 160.0
		var wb := cx - 100.0 - xb
		D.rect(p, Rect2(xb, cy - 5, wb, 10), Charte.PANNEAU_3, Charte.RAYON_PILULE)
		D.rect(p, Rect2(xb, cy - 5, wb * clampf(covered / 15.0, .03, 1.0), 10), couleur, Charte.RAYON_PILULE)
		var couv := V.zone_cliquable(p, Rect2(xb - 6, cy - 20, cx - xb + 10, 40), func(): U.select(app, KEY, "plan", "CareerTab_plan"), "ManagerCareerCouverts" + G.n(annee.get("year")), "Postes couverts", 8)
		couv.custom_minimum_size = Vector2.ZERO
		var fragiles := int(annee.get("thin", 0))
		var fz := D.rect(p, Rect2(fx, cy - 17, 82, 34), Color(Charte.INTENSIF if fragiles > 0 else Charte.GAIN, .16), 8)
		fz.name = "ManagerCareerFragilesFond" + G.n(annee.get("year"))
		V.icone(fz, Rect2(12 if fragiles > 0 else 31, 8, 18, 18), "warning" if fragiles > 0 else "check", Charte.INTENSIF if fragiles > 0 else Charte.GAIN)
		if fragiles > 0: V.chiffre(fz, 36, 25, str(fragiles), 20, Charte.INTENSIF, 40)
		R.cliquable(fz, func(): app._navigate("Recrutement"), "ManagerCareerFragiles" + G.n(annee.get("year")), "Postes fragiles %d" % fragiles)
		y += 48.0
	D.line(p, Vector2(24, y + 6), Vector2(zone.size.x - 24, y + 6), Charte.FILET)
	_profil(ctx, p, Rect2(24, y + 12, lw, 62))

## Un profil du carnet (le premier suivi, sinon le premier) : nom (fiche), poste, note du dernier rapport, Suivre.
static func _profil(ctx: Dictionary, parent: Control, zone: Rect2) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var carnet: Array = data.get("recruitment", [])
	var cy := zone.position.y + zone.size.y / 2.0
	if carnet.is_empty():
		R.pastille(parent, zone.position.x, cy + 7, "Aucun profil", Charte.IVOIRE_2, "search", "ManagerCarnetVide", 18)
		return
	var index := clampi(int(ctx.st.get("profil", -1)), -1, carnet.size() - 1)
	if index < 0:
		index = 0
		for i in carnet.size():
			if carnet[i].get("watched", false):
				index = i
				break
	var pr: Dictionary = carnet[index]
	var x := zone.position.x
	# ‹ › : profil précédent / suivant du carnet.
	for sens: int in [-1, 1]:
		var bx := x if sens < 0 else x + 40.0
		var b := V.zone_cliquable(parent, Rect2(bx, cy - 18, 36, 36), func():
			ctx.st.profil = posmod(index + sens, carnet.size())
			(ctx.reconstruire as Callable).call(), "MobiliteProfil" + ("Precedent" if sens < 0 else "Suivant"), "Profil précédent" if sens < 0 else "Profil suivant", 8)
		V.texte(b, 18, 26, "‹" if sens < 0 else "›", 28, Charte.IVOIRE_2, 36, HORIZONTAL_ALIGNMENT_CENTER, 800, false)
	x += 86.0
	var nom := joueur(app, str(pr.playerId))
	var droite := zone.end.x
	var suivi: bool = pr.get("watched", false)
	var lib := "Suivi" if suivi else "Suivre"
	var ferme: bool = not data.get("recruitmentAvailable", false)
	var bw := R.largeur(Ferme.mot(_motif_suivi(app, data)), 18, 700) + 44.0 if ferme else R.largeur(lib, 20, 700) + 64.0
	droite -= bw
	var bouton := D.rect(parent, Rect2(droite, cy - 21, bw, 42), Color(Charte.REPOS, .2) if suivi and not ferme else Color.TRANSPARENT, Charte.RAYON_PILULE, Color.TRANSPARENT if suivi or ferme else Charte.FILET)
	bouton.name = "ManagerRecruitmentWatchFond"
	if not ferme:
		V.icone(bouton, Rect2(16, 11, 20, 20), "check" if suivi else "search", Charte.REPOS if suivi else Charte.IVOIRE)
		V.texte(bouton, 44, 28, lib, 20, Charte.REPOS if suivi else Charte.IVOIRE, bw - 44, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
	var bs := R.cliquable(bouton, func(): app._command("manager_recruitment_watch", {"context": ctx.context, "playerId": pr.playerId}), "ManagerRecruitmentWatch", lib)
	Ferme.si(bs, ferme, _motif_suivi(app, data))
	# Note et potentiel du dernier rapport daté, s'il existe (le moteur range les rapports du plus récent au plus ancien).
	var rapport := {}
	for r: Dictionary in data.get("reports", []):
		if str(r.get("playerId")) == str(pr.playerId):
			rapport = r
			break
	for cle: String in ["potential", "grade"]:
		var v: Variant = rapport.get(cle)
		if v == null or str(v).is_empty(): continue
		droite -= 46.0
		var boite := D.rect(parent, Rect2(droite, cy - 18, 38, 36), Color(Charte.GAIN if cle == "potential" else Charte.DORE, .16), 6, Charte.GAIN if cle == "potential" else Charte.DORE)
		boite.name = "MobiliteNote_" + cle
		V.chiffre(boite, 19, 27, str(v), 22, Charte.GAIN if cle == "potential" else Charte.DORE, 38, HORIZONTAL_ALIGNMENT_CENTER)
	var poste := str(pr.get("pos", ""))
	var pw := R.largeur(poste, 17, 700) + 26.0
	droite -= pw + 12.0
	R.pastille(parent, droite, cy + 7, poste, Charte.GAIN, "", "ManagerRecruitmentPoste", 17)
	var lien := Link.name_link(app, parent, Rect2(x, cy - 20, droite - x - 12.0, 40), "player", pr.playerId, nom, 22, Charte.IVOIRE, "ManagerRecruitmentLien")
	lien.tooltip_text = nom

# --- Petites fenêtres ---------------------------------------------------------------------------------------------------

static func _page(ctx: Dictionary) -> Control:
	return ctx.canvas

## Toutes les candidatures (saison, club, état) : l'ancienne liste « Offres et candidatures ».
static func fenetre_candidatures(ctx: Dictionary) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var liste: Array = data.get("applications", [])
	var fond := Fenetre.ouvrir(_page(ctx), "MobiliteFenetreCandidatures", "CANDIDATURES", "mail", 900, 200 + clampi(liste.size(), 1, 9) * 58)
	if liste.is_empty():
		R.pastille(fond, 32, 120, "Aucune candidature", Charte.IVOIRE_2, "mail", "ManagerCareerAucune", 20)
		return
	var lignes := _defile(fond, Rect2(24, 86, 852, clampi(liste.size(), 1, 9) * 58 + 4))
	for a: Dictionary in liste:
		var l := _ligne_fenetre(lignes, 852, 58)
		R.pastille(l, 10, 37, G.season_label(a.get("season")), Charte.MORAL, "calendar", "", 17)
		var club := Manager._club(app, a.get("clubId"))
		Link.name_link(app, l, Rect2(190, 9, 420, 40), "club", a.get("clubId"), club, 21, Charte.IVOIRE, "")
		var e: Array = ETATS.get(str(a.get("reason", "")), [str(a.get("status", "—")), "info", Charte.IVOIRE_2])
		if a.get("status") == "offered": e = ["Offre", "check", Charte.DORE]
		R.pastille(l, 630, 37, e[0], e[2], e[1], "ManagerCareerEtat_" + str(a.get("clubId")), 17)

## Le parcours : prises de poste, archives des clubs, archives des saisons du Japon.
static func fenetre_parcours(ctx: Dictionary) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var histoire: Array = data.get("history", [])
	var archives: Array = data.get("archives", [])
	var n := histoire.size() + archives.size()
	var japon: bool = (app.model.get("archives", {}).get("seasons", []) as Array).any(func(year: Dictionary): return year.get("japan") is Dictionary and not year.japan.get("pairs", []).is_empty())
	var fond := Fenetre.ouvrir(_page(ctx), "MobiliteFenetreParcours", "LE PARCOURS", "clock", 1000, 220 + clampi(n, 1, 9) * 58 + (70 if japon else 0))
	var lignes := _defile(fond, Rect2(24, 86, 952, clampi(n, 1, 9) * 58 + 4))
	if n == 0: R.pastille(fond, 32, 120, "Premier mandat", Charte.IVOIRE_2, "flag", "MobiliteParcoursVide", 20)
	for h: Dictionary in histoire:
		var l := _ligne_fenetre(lignes, 952, 58)
		R.pastille(l, 10, 37, G.season_label(h.get("arrivalSeason")), Charte.MORAL, "calendar", "", 17)
		Link.name_link(app, l, Rect2(190, 9, 320, 40), "club", h.get("fromClub"), Manager._club(app, h.get("fromClub")), 21, Charte.IVOIRE, "")
		V.icone(l, Rect2(520, 17, 24, 24), "arrow", Charte.IVOIRE_2)
		Link.name_link(app, l, Rect2(560, 9, 380, 40), "club", h.get("toClub"), Manager._club(app, h.get("toClub")), 21, Charte.IVOIRE, "")
	for a: Dictionary in archives:
		var l := _ligne_fenetre(lignes, 952, 58)
		R.pastille(l, 10, 37, G.season_label(a.get("season")), Charte.IVOIRE_2, "folder", "", 17)
		Link.name_link(app, l, Rect2(190, 9, 380, 40), "club", a.get("clubId"), Manager._club(app, a.get("clubId")), 21, Charte.IVOIRE, "")
		R.pastille(l, 600, 37, "%d écritures" % (a.get("ledger", []) as Array).size(), Charte.MORAL, "money", "ManagerCareerEcritures_" + str(a.get("clubId")), 17)
		R.pastille(l, 790, 37, "%d bilans" % (a.get("boardHistory", []) as Array).size(), Charte.CONFIANCE, "rating", "ManagerCareerBilans_" + str(a.get("clubId")), 17)
	if japon:
		var y := 86.0 + clampi(n, 1, 9) * 58 + 20
		var b := D.button(fond, Rect2(24, y, 952, 54), "Archives des saisons · barrages du Japon", func():
			Fenetre.fermer(_page(ctx), "MobiliteFenetreParcours")
			app.ClubViews.season_archives(app), false, "", false, Color("176e49"), "CareerJapanSeasonArchives")
		C.style_bouton_contour(b, 21)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER

## Carnet du recrutement : liste des profils (suivis seulement si `suivis`) ; un profil = son devis par durée.
static func fenetre_carnet(ctx: Dictionary, suivis: bool) -> void:
	var app: Control = ctx.app
	var data: Dictionary = ctx.data
	var tous: Array = data.get("recruitment", [])
	var liste: Array = tous.filter(func(p: Dictionary): return p.get("watched", false)) if suivis else tous
	var fond := Fenetre.ouvrir(_page(ctx), "MobiliteFenetreCarnet", "PROFILS SUIVIS" if suivis else "CARNET DU RECRUTEMENT", "search", 1500, 900)
	_rapports(ctx, fond, Rect2(24, 500, 812, 380))
	if liste.is_empty():
		R.pastille(fond, 32, 120, "Aucun profil", Charte.IVOIRE_2, "search", "ManagerCarnetVide", 20)
		return
	var choisi := {"i": 0}
	var detail := Control.new()
	detail.name = "MobiliteDevis"
	fond.add_child(detail)
	D.place(detail, Rect2(860, 86, 616, 790))
	var dessiner := func(i: int) -> void:
		for e in detail.get_children():
			detail.remove_child(e)
			e.queue_free()
		var p: Dictionary = liste[i]
		var nom := joueur(app, str(p.playerId))
		Link.name_link(app, detail, Rect2(0, 0, 600, 44), "player", p.playerId, nom, 28, Charte.IVOIRE, "ManagerRecruitmentLienDevis")
		R.pastille(detail, 0, 84, str(p.get("pos", "")), Charte.GAIN, "", "", 18)
		var suivi: bool = p.get("watched", false)
		var b := D.button(detail, Rect2(0, 110, 600, 54), "Retirer du suivi" if suivi else "Suivre ce profil", func():
			Fenetre.fermer(_page(ctx), "MobiliteFenetreCarnet")
			app._command("manager_recruitment_watch", {"context": ctx.context, "playerId": p.playerId}), false, "", false, Color("176e49"), "ManagerRecruitmentWatchDevis")
		C.style_bouton_contour(b, 21)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		Ferme.si(b, not data.get("recruitmentAvailable", false), _motif_suivi(app, data))
		var y := 190.0
		for t: Dictionary in p.get("terms", []):
			var x := 0.0
			for d: Array in [["%d %s" % [int(t.years), "an" if int(t.years) <= 1 else "ans"], "durée", Charte.IVOIRE, 100.0], [str(int(t.payments)), "sem.", Charte.IVOIRE, 84.0], [G.salary(t.salary), "salaire", Charte.GAIN, 150.0], [Pastilles.euros_courts(t.fee), "prime", Charte.IVOIRE, 100.0], [Pastilles.euros_courts(t.knownCommitment), "engagement", Charte.INTENSIF, 112.0]]:
				# Largeur au texte réel (plancher des petites polices à 1280 compris) : jamais de libellé coupé.
				var w := maxf(float(d[3]), maxf(R.largeur(str(d[1]).to_upper(), 15, 700), largeur_chiffre(str(d[0]), 24)) + 28.0)
				var tu := D.rect(detail, Rect2(x, y, w - 8, 92), Charte.PANNEAU_3, 12)
				tu.name = "ManagerTerm_" + str(d[1]).validate_node_name()
				V.chiffre(tu, 10, 44, d[0], 24, d[2], w - 20)
				V.texte(tu, 10, 76, str(d[1]).to_upper(), 15, Charte.IVOIRE_2, w - 20, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
				x += w
			y += 104.0
	var lignes := _defile(fond, Rect2(24, 86, 812, 396))
	for i in liste.size():
		var p: Dictionary = liste[i]
		var l := _ligne_fenetre(lignes, 812, 58)
		var z := V.zone_cliquable(l, Rect2(0, 0, 812, 58), func(): dessiner.call(i), "MobiliteCarnetLigne_%d" % i, joueur(app, str(p.playerId)), 6)
		z.custom_minimum_size = Vector2.ZERO
		if p.get("watched", false): V.icone(l, Rect2(12, 19, 20, 20), "star", Charte.DORE)
		V.texte(l, 44, 37, joueur(app, str(p.playerId)), 21, Charte.IVOIRE, 420, HORIZONTAL_ALIGNMENT_LEFT, 700, false)
		R.pastille(l, 480, 37, str(p.get("pos", "")), Charte.GAIN, "", "", 17)
		V.chiffre(l, 800, 38, G.salary(p.get("salary", 0)), 20, Charte.IVOIRE_2, 160, HORIZONTAL_ALIGNMENT_RIGHT)
	dessiner.call(choisi.i)

## Rapports datés : les huit derniers (joueur, saison et semaine, note) ; le moteur les range déjà du plus récent au
## plus ancien (recherche-ciblee.cjs : unshift).
static func _rapports(ctx: Dictionary, parent: Control, zone: Rect2) -> void:
	var app: Control = ctx.app
	var bloc := Control.new()
	bloc.name = "MobiliteRapports"
	parent.add_child(bloc)
	D.place(bloc, zone)
	V.icone(bloc, Rect2(0, 6, 22, 22), "calendar", Charte.DORE)
	V.texte(bloc, 32, 25, "RAPPORTS DATÉS", 18, Charte.DORE, 400, HORIZONTAL_ALIGNMENT_LEFT, 800, false)
	var rapports: Array = (ctx.data.get("reports", []) as Array).slice(0, 8)
	if rapports.is_empty():
		R.pastille(bloc, 0, 76, "Aucun rapport", Charte.IVOIRE_2, "search", "ManagerRapportsVide", 18)
		return
	var h := 42.0
	for i in rapports.size():
		var r: Dictionary = rapports[i]
		var y := 40.0 + i * h
		D.line(bloc, Vector2(0, y), Vector2(zone.size.x, y), Charte.FILET)
		var nom := joueur(app, str(r.get("playerId", "")))
		Link.name_link(app, bloc, Rect2(0, y + 3, 430, h - 6), "player", r.get("playerId"), nom, 19, Charte.IVOIRE, "ManagerRapportJoueur_%d" % i)
		var quand := "%s · S%d" % [G.season_label(r.get("season", 0)), int(r.get("week", 0))]
		var q := R.pastille(bloc, 450, y + h / 2.0 + 6, quand, Charte.REPOS, "calendar", "ManagerRapportDate_%d" % i, 16)
		q.name = "ManagerRapportQuand_%d" % i
		var note := str(r.get("grade")) if r.get("grade") != null else "—"
		var n := V.chiffre(bloc, zone.size.x - 8, y + h / 2.0 + 9, note, 24, Charte.IVOIRE, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		n.name = "ManagerRapportNote_%d" % i

static func _defile(parent: Control, zone: Rect2) -> VBoxContainer:
	var d := ScrollContainer.new()
	d.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(d)
	D.place(d, zone)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_child(v)
	return v

static func _ligne_fenetre(parent: Control, w: float, h: float) -> Control:
	var l := Control.new()
	l.custom_minimum_size = Vector2(0, C.px(h))
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(l)
	D.line(l, Vector2(0, h - 1), Vector2(w, h - 1), Charte.FILET)
	return l
