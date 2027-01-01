extends RefCounted
## Recrutement quand il n'y a encore rien à montrer (accord de Léo du 01/01/2027) : pistes aux postes à renforcer, postes à renforcer
## avec nos joueurs en face et une recherche en un clic (coût sur le bouton), recruteurs en visage, recherche en attente.
## Lecture seule : besoins du club (`decisions.recruitment.needs`), marché des libres, liste de suivi. Un joueur jamais observé
## n'a aucune note (« — ») et l'ordre des pistes ne lit que ce que l'écran montre déjà (suivi, observation, salaire demandé).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/game_skin.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const T = preload("res://ui/immersive08/transfert_kit.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Tenue = preload("res://ui/tenue_club.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Observation = preload("res://ui/player_observation.gd")
const ECART := 16.0

# ---------------------------------------------------------------- données

## Postes à renforcer, le plus pressant d'abord (ordre du club), un par nom de poste.
static func besoins(app: Control, n: int) -> Array:
	var vus: Array = []
	var out: Array = []
	for b: Variant in app.model.get("decisions", {}).get("recruitment", {}).get("needs", []):
		if not b is Dictionary or b.get("slot") == null or str(b.get("pos", "")) in vus: continue
		vus.append(str(b.get("pos", "")))
		out.append(b)
		if out.size() == n: break
	return out

## « Postes à renforcer », ou « à surveiller » quand aucun n'est pressant (mêmes mots que les besoins du Recrutement).
static func titre_besoins(app: Control) -> String:
	return "Postes à renforcer" if besoins(app, 4).any(func(b: Dictionary) -> bool: return bool(b.get("need", false))) else "Postes à surveiller"

## Raisons d'un besoin en mots courts : [[mot, couleur]], comptées sur nos joueurs montrés en face (le moteur donne un total de club).
static func raisons(app: Control, b: Dictionary, gens: Array) -> Array:
	var out: Array = []
	var saison := int(app.model.get("meta", {}).get("season", 0))
	var blesses := gens.filter(func(p: Dictionary) -> bool: return float(p.get("injury", 0)) > 0.0).size()
	var fins := gens.filter(func(p: Dictionary) -> bool: return str(p.get("pos", "")) == str(b.pos) and p.get("contractEnd") != null and int(p.contractEnd) <= saison).size()
	if gens.size() - blesses == 1: out.append(["Un seul joueur apte", B.ORANGE])
	elif gens.size() > 0 and gens.size() == blesses: out.append(["Personne d’apte", Charte.PERTE])
	if blesses > 0: out.append(["%d blessé%s" % [blesses, "s" if blesses > 1 else ""], Charte.PERTE])
	if fins > 0: out.append(["%d fin%s de contrat" % [fins, "s" if fins > 1 else ""], B.ORANGE])
	for r: Variant in b.get("reasons", []):
		var mot := str(r)
		if mot.contains("relève contractuelle"): out.append(["Relève à assurer", Charte.IVOIRE])
		elif mot == "titulaire expérimenté": out.append(["Titulaire expérimenté", Charte.IVOIRE])
		elif mot == "niveau à renforcer": out.append(["Niveau à renforcer", B.ORANGE])
	if out.is_empty() and not gens.is_empty(): out.append(["%d joueur%s au poste" % [gens.size(), "s" if gens.size() > 1 else ""], Charte.IVOIRE])
	return out

static func nom_famille(p: Dictionary) -> String:
	var mots := Kit.casse(str(p.get("name", ""))).split(" ", false)
	return mots[-1] if not mots.is_empty() else ""

## Nos joueurs confirmés à ce maillot, la meilleure lettre d'abord.
static func nos_joueurs(app: Control, maillot: int) -> Array:
	var liste: Array = (app.model.get("squad", []) as Array).filter(func(p: Variant) -> bool: return p is Dictionary and Familiarite.niveau(p, maillot) >= Familiarite.CONFIRME)
	var notes := {}
	for p: Dictionary in liste: notes[str(p.id)] = int(Notation.lettre_niveau(app.model, p, true).bas)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if notes[str(a.id)] != notes[str(b.id)]: return notes[str(a.id)] > notes[str(b.id)]
		return str(a.name) < str(b.name))
	return liste

static func observe(p: Dictionary) -> bool:
	return p.get("knowledge") is Dictionary and str(p.knowledge.get("stage", "")) in ["observed", "deep"]

## Joueurs libres aux postes à renforcer : [{p, maillot}], un par poste puis un deuxième tour. D'abord les suivis, puis les observés, puis
## ceux dont le salaire tient dans le budget, le plus gros salaire en tête. `a_observer` : seulement les jamais observés.
static func pistes(app: Control, n: int, a_observer: bool = false) -> Array:
	var suivis: Array = app.management_ui.shortlist
	var salaires := Budget.salaries(app.model)
	var libre := float(salaires.get("reste", INF)) if not salaires.is_empty() else INF
	var rang := func(p: Dictionary) -> int:
		return (4 if str(p.id) in suivis else 0) + (2 if observe(p) else 0) + (1 if float(p.get("salary", 0)) <= libre else 0)
	var files: Array = []
	for b: Dictionary in besoins(app, 8):
		var file: Array = (app.model.get("market", []) as Array).filter(func(p: Variant) -> bool:
			return p is Dictionary and p.get("id") != null and str(p.get("pos", "")) == str(b.pos) and bool(p.get("available", false)) and not (a_observer and observe(p)))
		file.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
			var rx: int = rang.call(x)
			var ry: int = rang.call(y)
			if rx != ry: return rx > ry
			if float(x.get("salary", 0)) != float(y.get("salary", 0)): return float(x.get("salary", 0)) > float(y.get("salary", 0))
			return str(x.get("name", "")) < str(y.get("name", "")))
		if not file.is_empty(): files.append([int(b.slot) + 1, file])
	var out: Array = []
	for tour in 3:
		for f: Array in files:
			if out.size() < n and (f[1] as Array).size() > tour: out.append({"p": f[1][tour], "maillot": f[0]})
	return out

## Nos joueurs mis en vente, puis ceux dont le contrat finit cette saison (le mieux noté d'abord).
static func partants(app: Control, n: int) -> Array:
	var saison := int(app.model.get("meta", {}).get("season", 0))
	var en_vente := func(p: Dictionary) -> bool: return p.get("sale") is Dictionary and bool(p.sale.get("listed", false))
	var liste: Array = (app.model.get("squad", []) as Array).filter(func(p: Variant) -> bool:
		return p is Dictionary and not p.get("calledUp", false) and (en_vente.call(p) or (p.get("contractEnd") != null and int(p.contractEnd) == saison)))
	var notes := {}
	for p: Dictionary in liste: notes[str(p.id)] = int(Notation.lettre_niveau(app.model, p, true).bas) + (100 if en_vente.call(p) else 0)
	liste.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if notes[str(a.id)] != notes[str(b.id)]: return notes[str(a.id)] > notes[str(b.id)]
		return str(a.name) < str(b.name))
	return liste.slice(0, n).map(func(p: Dictionary) -> Dictionary: return {"p": p, "maillot": maxi(1, Familiarite.principal(p)), "notre": true, "en_vente": en_vente.call(p)})

# ---------------------------------------------------------------- pièces

## Bouton de page : doré (un seul par écran) ou à contour.
static func bouton(parent: Control, zone: Rect2, libelle: String, id: String, principal: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.text = libelle
	b.clip_text = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = libelle
	if principal: C.style_bouton_ivoire_plein(b, 27)
	else: C.style_bouton_contour(b, 26)
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

static func maillot(app: Control, parent: Control, zone: Rect2, numero: int) -> void:
	var image: TextureRect = Tenue.maillot(G.identity(app.model.get("club", {})))
	if image == null: D.rect(parent, zone.grow(-zone.size.x * .12), Charte.VERT_FRANC, 999)
	else:
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		parent.add_child(image)
		D.place(image, zone)
	var taille := int(zone.size.x * .36)
	var chiffre := B.texte(parent, zone.get_center().x, zone.get_center().y + taille * .42, str(numero), taille, Color.WHITE, 800, zone.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	chiffre.add_theme_color_override("font_outline_color", Color(0, 0, 0, .85))
	chiffre.add_theme_constant_override("outline_size", maxi(3, C.px(8)))

static func etiquette(parent: Control, x: float, y: float, mot: String, couleur: Color) -> float:
	var large := B.largeur(mot, 24) + 36.0
	var fond := D.rect(parent, Rect2(x, y, large, 42), Charte.PANNEAU_3.lerp(couleur, .16), 21)
	B.texte(fond, large / 2.0, 30, mot, 24, couleur, 700, large, HORIZONTAL_ALIGNMENT_CENTER)
	return large

static func pastille(app: Control, parent: Control, centre: Vector2, p: Dictionary, notre: bool, taille: float, id: String) -> void:
	if notre or observe(p): Notation.pastille_centree(parent, centre.x, centre.y, Notation.lettre_niveau(app.model, p, notre), taille, id)
	else: B.texte(parent, centre.x, centre.y + 16, "—", 46, Charte.IVOIRE_3, 900, 130, HORIZONTAL_ALIGNMENT_CENTER).name = id

## Visages côte à côte : nom de famille dessous, lettre en coin. Rend le bord droit.
static func visages(app: Control, parent: Control, x: float, y: float, cote: float, pas: float, joueurs: Array, maximum: int, prefixe: String) -> float:
	for i in mini(maximum, joueurs.size()):
		var p: Dictionary = joueurs[i]
		var cx := x + pas * (i + .5)
		Visuel.portrait(parent, Rect2(cx - cote / 2.0, y, cote, cote), p, Charte.VERT_CLAIR, true)
		pastille(app, parent, Vector2(cx + cote * .40, y + cote * .84), p, true, 46, "%sNiveau_%d" % [prefixe, i])
		B.texte(parent, cx, y + cote + 32, nom_famille(p), 25, Charte.IVOIRE, 700, pas - 8, HORIZONTAL_ALIGNMENT_CENTER)
	var fin := x + pas * mini(maximum, joueurs.size())
	if joueurs.size() > maximum:
		B.texte(parent, fin + 6, y + cote / 2.0 + 10, "+%d" % (joueurs.size() - maximum), 28, Charte.IVOIRE_2, 800, 60)
		fin += 66.0
	return fin

# ---------------------------------------------------------------- lignes de joueurs

## Une carte par joueur : maillot du poste, visage, nom, club, niveau, prix et un geste. `geste` : approcher, observer ou fiche.
static func lignes_joueurs(app: Control, parent: Control, zone: Rect2, liste: Array, geste: String) -> void:
	if liste.is_empty(): return
	var h := minf(216.0, (zone.size.y - ECART * (liste.size() - 1)) / liste.size())
	for i in liste.size(): _ligne_joueur(app, parent, Rect2(zone.position.x, zone.position.y + i * (h + ECART), zone.size.x, h), liste[i], i, geste)

static func _ligne_joueur(app: Control, parent: Control, zone: Rect2, entree: Dictionary, i: int, geste: String) -> void:
	var p: Dictionary = entree.p
	var id := str(p.get("id", ""))
	var notre := bool(entree.get("notre", false))
	var h := zone.size.y
	var m := h / 2.0
	var carte := B.zone_ligne(parent, zone, "PisteLigne_%d" % i, str(p.get("name", "")) + " · fiche joueur", func(): T.ouvrir_fiche(app, id), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.set_meta("player_id", id)
	var cote := minf(h - 28.0, 150.0)
	maillot(app, carte, Rect2(20, m - cote / 2.0, cote, cote), int(entree.maillot))
	Visuel.portrait(carte, Rect2(cote + 44, m - cote / 2.0, cote, cote), p, Charte.VERT_CLAIR if notre else Charte.DORE, true)
	var x := cote * 2.0 + 72.0
	var nom := Kit.casse(str(p.get("name", "")))
	var large_nom := Charte.TITRE_GRAS.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(C.plancher, C.px(40))).x / C.density + 12.0
	T.nom(app, carte, Rect2(x, m - 58, minf(large_nom, 620.0), 54), nom, id, "PisteNom_%d" % i, 40, Charte.IVOIRE, Charte.TITRE_GRAS)
	B.texte(carte, x, m + 38, "%s ans · %s" % [G.n(p.get("age", "—")), str(p.get("pos", "")).to_lower()], 27, Charte.IVOIRE_2, 600, 620)
	var droite := zone.size.x - 300.0
	if notre:
		if entree.get("en_vente", false): etiquette(carte, 1060, m - 21, "En vente", B.VERT)
		else: etiquette(carte, 1060, m - 21, "Fin de contrat " + G.contract_year(p.get("contractEnd")), B.ORANGE)
	else:
		var suivi: bool = id in app.management_ui.shortlist
		etiquette(carte, 1060, m - 21, "★  Suivi" if suivi else "Libre", B.ORANGE if suivi else B.VERT)
	B.texte(carte, 1430, m - 44, "Niveau", 24, Charte.IVOIRE_2, 700, 150, HORIZONTAL_ALIGNMENT_CENTER)
	pastille(app, carte, Vector2(1430, m + 18), p, notre, 74, "PisteNiveau_%d" % i)
	B.texte(carte, droite - 24, m - 4, G.salary(p.get("salary", 0)), 36, Charte.DORE if not notre else Charte.IVOIRE, 800, 340, HORIZONTAL_ALIGNMENT_RIGHT)
	var prix := ""
	if notre: prix = "valeur " + G.euros(p.sale.get("value", 0)) if p.get("sale") is Dictionary and p.sale.get("value") != null else ""
	else: prix = "prime " + G.euros(int(p.get("fee", 0))) if int(p.get("fee", 0)) > 0 else "sans prime"
	B.texte(carte, droite - 24, m + 38, prix, 25, Charte.IVOIRE_2, 600, 340, HORIZONTAL_ALIGNMENT_RIGHT)
	var place := Rect2(droite + 8, m - 34, 268, 68)
	match geste:
		"observer": _observer(app, carte, place, p, i)
		"approcher": bouton(carte, place, "Approcher", "PisteApprocher_%d" % i, false, func(): T.approcher(app, id))
		_: bouton(carte, place, "Voir la fiche", "PisteFiche_%d" % i, false, func(): T.ouvrir_fiche(app, id))

## « Observer · 5 000 € » : le prix est sur le bouton, le clic envoie le recruteur (même commande que la fiche).
static func _observer(app: Control, carte: Control, place: Rect2, p: Dictionary, i: int) -> void:
	var scouting: Dictionary = p.get("scouting", {}) if p.get("scouting") is Dictionary else {}
	var en_cours := bool(scouting.get("pending", false))
	var b := bouton(carte, place, "En observation" if en_cours else "Observer · " + G.euros(int(scouting.get("cost", 0))), "PisteObserver_%d" % i, i == 0 and not en_cours, func():
		app.management_ui.market.focus = "PisteObserver_%d" % i
		Observation.request(app, p))
	var refus := str(Observation.reason(app, p))
	Ferme.si(b, not en_cours and not app.waiting and not refus.is_empty(), "match" if not app._live().is_empty() else "saison_finie" if refus.contains("aison terminée") else "complet" if refus.contains("Quatre missions") else "tresorerie" if refus.contains("résorerie") else "indisponible", refus)
	Ferme.occupe(b, en_cours or not refus.is_empty())

# ---------------------------------------------------------------- recherches

static func _recherches() -> Script:
	return load("res://ui/immersive08/recrutement_recherches_page.gd")

## Un poste par carte : maillot, pourquoi, nos joueurs en face, « Lancer » (recherche standard, coût sur le bouton) ou « Régler ».
static func lignes_besoins(app: Control, parent: Control, zone: Rect2, maximum: int = 4) -> int:
	var liste := besoins(app, maximum)
	if liste.is_empty(): return 0
	var h := minf(226.0, (zone.size.y - ECART * (liste.size() - 1)) / liste.size())
	for i in liste.size(): _ligne_besoin(app, parent, Rect2(zone.position.x, zone.position.y + i * (h + ECART), zone.size.x, h), liste[i], i)
	return liste.size()

static func _ligne_besoin(app: Control, parent: Control, zone: Rect2, b: Dictionary, i: int) -> void:
	var R := _recherches()
	var numero := int(b.slot) + 1
	var h := zone.size.y
	var m := h / 2.0
	var carte := D.rect(parent, zone, Charte.PANNEAU_2, Charte.RAYON_CARTE)
	carte.name = "BesoinLigne_%d" % i
	carte.set_meta("maillot", numero)
	var cote := minf(h - 40.0, 140.0)
	maillot(app, carte, Rect2(20, m - cote / 2.0, cote, cote), numero)
	var x := cote + 48.0
	B.texte(carte, x, m - 12, str(b.pos), 40, Charte.IVOIRE, 800, 430)
	var px := x
	var gens := nos_joueurs(app, numero)
	for r: Array in raisons(app, b, gens):
		if px + B.largeur(str(r[0]), 24) + 36.0 > 650.0 and px > x: break
		px += etiquette(carte, px, m + 14, r[0], r[1]) + 8.0
	if gens.is_empty(): B.texte(carte, 690, m + 10, "Personne à ce poste", 28, Charte.IVOIRE_2, 700, 400)
	else: visages(app, carte, 660, m - 78, 112, 140, gens, 3, "Besoin%d" % i)
	var cout := int(R.donnees(app).get("cout", 5000))
	var bx := zone.size.x - 324.0
	# Onglets du Recrutement : aucun aplat doré (seul « Continuer » l'est), l'action principale est ivoire pleine.
	var lancer := B.pilule(carte, Rect2(bx, m - 76, 300, 72), "Lancer · " + G.euros(cout), "BesoinLancer_%d" % i, func():
		app.management_ui.market.immersive_tab = load("res://ui/immersive08/recrutement_onglets.gd").RECHERCHES
		R._envoyer(app, R.brouillon_neuf(app, {"maillot": numero})), i == 0, 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	lancer.accessibility_name = "Lancer une recherche · %s · %s" % [b.pos, G.euros(cout)]
	var phase := str(app.model.get("meta", {}).get("phase", ""))
	var ferme: bool = not bool(R.donnees(app).get("disponible", true)) or R.pleine(app) or not app._live().is_empty()
	var caisse := float(app.model.get("club", {}).get("cash", 0))
	Ferme.si(lancer, ferme and not app.waiting, "match" if not app._live().is_empty() else "saison_finie" if phase == "ended" else "tresorerie" if caisse < cout else "complet")
	Ferme.occupe(lancer, app.waiting)
	bouton(carte, Rect2(bx, m + 12, 300, 60), "Régler", "BesoinRegler_%d" % i, false, func(): R.ouvrir_fenetre(app, {"maillot": numero, "depuis": str(b.pos)}))

## Ce que rapporte la recherche lancée d'un clic : durée, nombre de joueurs, date de retour.
static func annonce(app: Control) -> String:
	var R := _recherches()
	var mots := str(R._priorite("standard")[3])
	var retour: Variant = (R.donnees(app).get("previsions", {}) as Dictionary).get("standard")
	return mots + (" · retour le " + R.date_courte(retour) if retour != null else "")

static func _gens(app: Control) -> Array:
	var niveaux := {}
	var bruts: Variant = _recherches().donnees(app).get("recruteurs")
	if bruts is Array:
		for r: Dictionary in bruts: niveaux[str(r.get("id", ""))] = r.get("niveau")
	return _recherches().recruteurs(app).map(func(r: Dictionary) -> Dictionary:
		var membre: Dictionary = load("res://ui/immersive08/recherche_ciblee.gd")._membre(app, r).duplicate(true)
		membre["portraitRole"] = "staff"
		return {"id": str(r.id), "nom": str(r.nom), "niveau": niveaux.get(str(r.id), membre.get("level")), "membre": membre})

## Recruteurs du club en cartes : visage, niveau, libre ou en mission. Clic : sa fiche. `colonnes` : côte à côte, sinon empilés.
static func recruteurs(app: Control, parent: Control, zone: Rect2, colonnes: bool) -> void:
	var gens := _gens(app)
	if gens.is_empty():
		var vide := D.rect(parent, Rect2(zone.position, Vector2(zone.size.x if not colonnes else 720.0, minf(zone.size.y, 180.0))), Charte.PANNEAU, Charte.RAYON_CARTE)
		B.texte(vide, 24, 62, "Aucun recruteur au club", 32, Charte.IVOIRE, 800, 600)
		bouton(vide, Rect2(24, 88, 300, 60), "Voir le staff", "RecruteurStaff", false, func(): app._navigate("Staff"))
		return
	var n := mini(3, gens.size())
	var large := minf(720.0, (zone.size.x - ECART * (n - 1)) / n) if colonnes else zone.size.x
	var haut := zone.size.y if colonnes else clampf((zone.size.y - ECART * (n - 1)) / n, 130.0, 260.0)
	for i in n:
		var g: Dictionary = gens[i]
		var place := Rect2(zone.position.x + i * (large + ECART), zone.position.y, large, haut) if colonnes else Rect2(zone.position.x, zone.position.y + i * (haut + ECART), large, haut)
		var carte := B.zone_ligne(parent, place, "RecruteurCarte_%d" % i, str(g.nom) + " · fiche du recruteur", func(): app.navigation_controller.open_entity({"kind": "staff", "id": str(g.id)}), Charte.PANNEAU_2 if colonnes else Charte.PANNEAU, Charte.RAYON_CARTE)
		var cote := minf(haut - 24.0, 200.0)
		Visuel.portrait(carte, Rect2(20, (haut - cote) / 2.0, cote, cote), g.membre, Charte.VERT_CLAIR, true)
		var x := cote + 48.0
		B.texte(carte, x, haut / 2.0 - 8, str(g.nom), 36 if not colonnes else 32, Charte.IVOIRE, 800, large - x - 116)
		var parti: bool = _recherches()._occupe(app, str(g.id))
		B.texte(carte, x, haut / 2.0 + 36, "En mission" if parti else "Libre", 27, B.ORANGE if parti else B.VERT, 800, large - x - 116)
		if g.niveau != null: Notation.pastille_centree(carte, large - 64, haut / 2.0, load("res://ui/conversation_fiche.gd").lettre_staff(g.niveau), 70, "RecruteurNiveau_%d" % i)

## Recherche sans joueur trouvé : qui est parti et quand il revient, puis nos joueurs au poste (ceux que la recrue devra pousser).
static func attente(app: Control, parent: Control, zone: Rect2, r: Dictionary) -> void:
	var R := _recherches()
	var finie := str(r.get("statut", "")) == "terminee"
	var haut := floorf((zone.size.y - ECART) * .42)
	var rond := minf(haut - 80.0, 280.0)
	var carte := D.rect(parent, Rect2(zone.position.x, zone.position.y, zone.size.x, haut), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	var partis: Array = r.get("criteres", {}).get("scouts", [])
	var x := 28.0
	var noms: Array[String] = []
	for g: Dictionary in _gens(app):
		if not g.id in partis: continue
		Visuel.portrait(carte, Rect2(x, (haut - rond) / 2.0, rond, rond), g.membre, Charte.VERT_CLAIR if finie else Charte.DORE, true)
		noms.append(str(g.nom))
		x += rond + 16.0
	x += 16.0
	B.texte(carte, x, haut / 2.0 - 4, "Personne pour l’instant" if not finie else "Personne", 44, Charte.IVOIRE, 800, zone.size.x - x - 340).name = "RechercheSansResultat"
	B.texte(carte, x, haut / 2.0 + 46, " et ".join(noms), 29, Charte.IVOIRE_2, 700, zone.size.x - x - 340)
	var quand: Variant = r.get("recu") if finie else r.get("retour")
	if quand != null:
		B.texte(carte, zone.size.x - 40, haut / 2.0 - 22, "Reçu le" if finie else "Retour le", 29, Charte.IVOIRE_2, 700, 300, HORIZONTAL_ALIGNMENT_RIGHT)
		B.texte(carte, zone.size.x - 40, haut / 2.0 + 48, R.date_courte(quand), 60, Charte.DORE if not finie else Charte.IVOIRE, 900, 320, HORIZONTAL_ALIGNMENT_RIGHT)
	var numero := maxi(1, int(r.get("maillot", 1)))
	var gens := nos_joueurs(app, numero)
	var y := zone.position.y + haut + ECART
	var reste := zone.end.y - y
	var nous := D.rect(parent, Rect2(zone.position.x, y, zone.size.x, reste), Charte.PANNEAU_2, Charte.RAYON_CARTE)
	nous.name = "RechercheNosJoueurs"
	B.intertitre(nous, 28, 48, "Tes joueurs au poste")
	var milieu := (reste + 48.0) / 2.0
	var cote := minf(reste - 190.0, 220.0)
	maillot(app, nous, Rect2(28, milieu - cote / 2.0, cote, cote), numero)
	if gens.is_empty():
		B.texte(nous, cote + 76, milieu + 12, "Personne à ce poste", 34, Charte.IVOIRE_2, 800, 700)
		return
	var haut_visage := milieu - cote / 2.0 - 32.0
	visages(app, nous, cote + 60.0, haut_visage, cote, 276, gens, 4, "RechercheNous")
	for i in mini(4, gens.size()):
		var fin := " · fin " + G.contract_year(gens[i].get("contractEnd")) if gens[i].get("contractEnd") != null else ""
		B.texte(nous, cote + 60.0 + 276.0 * (i + .5), haut_visage + cote + 68, "%s ans%s" % [G.n(gens[i].get("age", "—")), fin], 25, Charte.IVOIRE_2, 600, 268, HORIZONTAL_ALIGNMENT_CENTER)
