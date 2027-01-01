extends RefCounted
## Recrutement › Recherches (maquettes du 16/12/2026) : mes recherches (avancement, date de retour), les joueurs trouvés
## rattachés à chacune (note estimée une fois observés, rien avant ; conseil, Observer, Approcher, Suivre, Écarter), Modifier / Relancer, et la fenêtre
## « Nouvelle recherche ». Données : clubLife.rechercheCiblee (moteur) ; commandes scout_mission, recherche_ecarter,
## recherche_supprimer, observe_player.
const C = preload("res://ui/immersive08/components.gd")
const Esp = preload("res://ui/espacements.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Ferme = preload("res://ui/ferme.gd")
const G = preload("res://ui/game_skin.gd")
const B = preload("res://ui/immersive08/recrutement_briques.gd")
const Donnees = preload("res://ui/immersive08/recrutement_base_donnees.gd")
const Curseur = preload("res://ui/immersive08/recrutement_curseur.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Etoile = preload("res://ui/immersive08/etoile_suivi.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const PlanPage = preload("res://ui/immersive08/recrutement_plan_page.gd")
const Roles = preload("res://ui/immersive08/fiche_roles.gd")
const Vides = preload("res://ui/immersive08/recrutement_etats_vides.gd")

const LARGEUR := 2248.0
const HAUT := preload("res://ui/immersive08/tableau_commun.gd").Y_BANDE  ## même haut que recrutement_onglets.gd HAUT
const GAUCHE := 720.0
const COMMANDE := "scout_mission"
## [id, mot, couleur, rythme].
const PRIORITES := [["prioritaire", "Prioritaire", Color("ff8c7a"), "1 semaine · 3 joueurs"],
	["standard", "Standard", Color("ffb257"), "2 semaines · 2 joueurs"], ["continue", "Continue", Color("b79cf0"), "1 joueur / 2 semaines"]]
const CONSEILS := {"recommande": ["Recommandé", Color("7fd08a")], "jeune-a-suivre": ["Jeune à suivre", Color("ffb257")],
	"a-observer": ["À observer", Color("f2ecdc")], "complement": ["Complément", Color("b9c2bd")]}
const TYPES := [["transfert", "Transfert"], ["libre", "Libre"], ["pret", "Prêt"], ["joker", "Joker"]]
const ORIGINES := {"toutes": "Toutes", "jiff": "JIFF", "francais": "Français", "etrangers": "Étrangers"}
const MOIS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

# ---------------------------------------------------------------- données

static func donnees(app: Control) -> Dictionary:
	var d: Variant = app.model.get("clubLife", {}).get("rechercheCiblee")
	return d if d is Dictionary else {}

static func recherches(app: Control) -> Array:
	var l: Variant = donnees(app).get("recherches")
	return l if l is Array else []

static func actives(app: Control) -> int:
	return recherches(app).filter(func(r: Dictionary): return str(r.get("statut", "")) != "terminee").size()

static func pleine(app: Control) -> bool:
	return actives(app) >= int(donnees(app).get("maxRecherches", 4))

static func recruteurs(app: Control) -> Array:
	return load("res://ui/immersive08/recherche_ciblee.gd").recruteurs(app)

static func date_courte(iso: Variant) -> String:
	var morceaux := str(iso).split("-")
	if iso == null or morceaux.size() != 3: return "—"
	var mois := clampi(int(morceaux[1]), 1, 12)
	return "%d %s" % [int(morceaux[2]), MOIS[mois - 1]]

static func nom_poste(maillot: int) -> String:
	return str(Plan.POSTES[PlanPage.poste_de(maillot)].nom) if maillot > 0 else "Poste"

static func numeros(maillot: int) -> String:
	return "n° " + " · ".join((Plan.POSTES[PlanPage.poste_de(maillot)].n as Array).map(func(n: int): return str(n)))

static func _priorite(id: String) -> Array:
	for p: Array in PRIORITES:
		if p[0] == id: return p
	return PRIORITES[1]

## Valeur minimale envoyée au moteur pour la lettre `i` (même échelle que la recherche ciblée) ; 0 = pas de seuil.
static func seuil(app: Control, i: int) -> int:
	return load("res://ui/immersive08/recherche_ciblee.gd")._seuil(app, i)

## Lettre du palier envoyé : le palier proposé le plus proche de la valeur (la référence de l'effectif bouge).
static func palier(app: Control, valeur: int, paliers: Array) -> int:
	var proche := -1
	var ecart := INF
	if valeur <= 0: return -1
	for i: int in paliers:
		if i < 0: continue
		var d := absf(float(seuil(app, i) - valeur))
		if d < ecart:
			ecart = d
			proche = i
	return proche

static func _lettre(i: int) -> String:
	return Notation.texte_lettre(i).trim_suffix("-") if i in [4, 7, 13, 16] else Notation.texte_lettre(i)

static func criteres_texte(app: Control, r: Dictionary) -> String:
	var c: Dictionary = r.get("criteres", {})
	var morceaux: Array[String] = []
	var bas := int(c.get("minAge", Donnees.AGE_MIN))
	var haut := int(c.get("maxAge", Donnees.AGE_MAX))
	if bas > Donnees.AGE_MIN and haut < Donnees.AGE_MAX: morceaux.append("%d-%d ans" % [bas, haut])
	elif haut < Donnees.AGE_MAX: morceaux.append("%d ans au plus" % haut)
	elif bas > Donnees.AGE_MIN: morceaux.append("%d ans au moins" % bas)
	var niveau := palier(app, int(c.get("minNote", 0)), Donnees.NIVEAUX)
	if niveau >= 0: morceaux.append("%s au moins" % _lettre(niveau))
	var pot := palier(app, int(c.get("minPotential", 0)), Donnees.POTENTIELS)
	if pot >= 0: morceaux.append("potentiel %s au moins" % _lettre(pot))
	if int(c.get("maxWage", 100000)) < 100000: morceaux.append("salaire ≤ %s" % G.euros(int(c.maxWage)))
	if int(c.get("budget", 10000000)) < 10000000: morceaux.append("prix ≤ %s" % G.euros(int(c.budget)))
	if str(c.get("origine", "toutes")) != "toutes": morceaux.append(str(ORIGINES.get(str(c.origine), c.origine)))
	if c.get("pays") != null and not str(c.get("pays", "")).is_empty(): morceaux.append(str(Donnees.feuille(app).get("nations", {}).get(str(c.pays), c.pays)))
	var types: Array = c.get("types", [])
	var ouverts: int = (donnees(app).get("types", []) as Array).filter(func(t: Dictionary): return bool(t.get("ouvert", false))).size()
	if not types.is_empty() and types.size() < ouverts:
		var noms: Array[String] = []
		for t: Array in TYPES:
			if t[0] in types: noms.append(str(t[1]).to_lower())
		morceaux.append(" ou ".join(noms))
	return " · ".join(morceaux) if not morceaux.is_empty() else "Tous les profils"

static func _trouves(r: Dictionary) -> Array:
	return (r.get("resultats", []) as Array).filter(func(x: Dictionary): return not bool(x.get("ecarte", false)))

static func avancement(r: Dictionary) -> Array:
	var n := _trouves(r).size()
	var joueurs := "%d joueur%s" % [n, "s" if n > 1 else ""]
	var semaine: Dictionary = r.get("semaine", {})
	var total := maxf(1.0, float(semaine.get("total", 1)))
	var cycles := int(r.get("cycles", 1))
	match str(r.get("statut", "")):
		"terminee": return ["Rapport reçu · " + (joueurs if n > 0 else "personne"), 1.0, B.VERT]
		"en-attente": return ["En attente · retour le %s" % date_courte(r.get("retour")), 0.0, Charte.IVOIRE_2]
	if cycles > 1:
		return ["Cycle %d / %d · %s" % [int(r.get("cycle", 1)), cycles, joueurs], clampf((float(r.get("cycle", 1)) - 1.0 + float(semaine.get("faite", 0)) / total) / cycles, 0, 1), Charte.IVOIRE]
	return ["Retour le %s · semaine %d / %d" % [date_courte(r.get("retour")), int(semaine.get("faite", 0)), int(total)], clampf(float(semaine.get("faite", 0)) / total, 0, 1), Charte.IVOIRE]

# ---------------------------------------------------------------- brouillon et commandes

static func brouillon_neuf(app: Control, depuis: Dictionary = {}) -> Dictionary:
	var e := {"maillot": 12, "role": "", "age_min": Donnees.AGE_MIN, "age_max": Donnees.AGE_MAX, "niveau": -1, "pot": -1,
		"salaire": Donnees.SALAIRE_MAX, "prix": Donnees.PRIX_MAX, "types": [], "origine": "toutes", "pays": "", "priorite": "standard", "recruteurs": [], "depuis": ""}
	for t: Variant in donnees(app).get("types", []):
		if t is Dictionary and bool(t.get("ouvert", false)): e.types.append(str(t.id))
	if e.types.is_empty(): e.types = ["transfert", "libre"]
	var libres := recruteurs(app).filter(func(m: Dictionary): return not _occupe(app, str(m.id)))
	var tous := recruteurs(app)
	if not libres.is_empty(): e.recruteurs = [str(libres[0].id)]
	elif not tous.is_empty(): e.recruteurs = [str(tous[0].id)]
	e.merge(depuis, true)
	return e

static func _depuis_recherche(app: Control, r: Dictionary) -> Dictionary:
	var c: Dictionary = r.get("criteres", {})
	var pays: Variant = c.get("pays")
	return {"maillot": int(r.get("maillot", 12)), "role": str(r.get("role", "")), "age_min": int(c.get("minAge", Donnees.AGE_MIN)), "age_max": int(c.get("maxAge", Donnees.AGE_MAX)),
		"niveau": palier(app, int(c.get("minNote", 0)), Donnees.NIVEAUX), "pot": palier(app, int(c.get("minPotential", 0)), Donnees.POTENTIELS),
		"salaire": mini(int(c.get("maxWage", 100000)), Donnees.SALAIRE_MAX), "prix": mini(int(c.get("budget", 10000000)), Donnees.PRIX_MAX),
		"types": (c.get("types", []) as Array).duplicate(), "origine": str(c.get("origine", "toutes")), "pays": "" if pays == null else str(pays),
		"priorite": str(r.get("priorite", "standard")), "recruteurs": (c.get("scouts", []) as Array).duplicate()}

## Charge utile de `scout_mission`.
static func charge(app: Control, e: Dictionary) -> Dictionary:
	var n := int(e.maillot)
	return {"confirmed": true, "family": int(Familiarite.FAMILLES[n - 1]), "position": n, "role": str(e.role),
		"minAge": int(e.age_min), "maxAge": int(e.age_max), "minNote": seuil(app, int(e.niveau)), "minPotential": seuil(app, int(e.pot)),
		"maxWage": 100000 if int(e.salaire) >= Donnees.SALAIRE_MAX else int(e.salaire), "budget": 10000000 if int(e.prix) >= Donnees.PRIX_MAX else int(e.prix),
		"priority": str(e.priorite), "scouts": (e.recruteurs as Array).duplicate(), "types": (e.types as Array).duplicate(),
		"origine": str(e.origine), "pays": null if str(e.pays).is_empty() else str(e.pays),
		"rechercheId": "recherche-" + Crypto.new().generate_random_bytes(16).hex_encode()}

static func envoyable(app: Control, e: Dictionary) -> bool:
	return int(e.maillot) > 0 and not (e.types as Array).is_empty() and not pleine(app) and not app.waiting and app._live().is_empty()

static func _envoyer(app: Control, e: Dictionary) -> void:
	if not envoyable(app, e): return
	var etat: Dictionary = app.management_ui.market
	etat.recherche_fenetre = false
	etat.recherche_id = ""
	etat.focus = "RechercheNouvelle"
	if not app._command(COMMANDE, charge(app, e)): app._render(false)

static func ouvrir_fenetre(app: Control, depuis: Dictionary = {}) -> void:
	var etat: Dictionary = app.management_ui.market
	etat.recherche_brouillon = brouillon_neuf(app, depuis)
	etat.recherche_fenetre = true
	etat.focus = "RechercheFermer"
	app._render(false)

static func _fermer(app: Control) -> void:
	app.management_ui.market.recherche_fenetre = false
	app.management_ui.market.focus = "RechercheNouvelle"
	app._render(false)

static func _occupe(app: Control, id: String) -> bool:
	for r: Dictionary in recherches(app):
		if str(r.get("statut", "")) != "terminee" and id in (r.get("criteres", {}).get("scouts", []) as Array): return true
	return false

# ---------------------------------------------------------------- page

static func construire(page: Control, app: Control) -> void:
	var state: Dictionary = app.management_ui.market
	var toutes := recherches(app)
	var choisie: Dictionary = {}
	for r: Dictionary in toutes:
		if str(r.get("id", "")) == str(state.get("recherche_id", "")): choisie = r
	if choisie.is_empty() and not toutes.is_empty(): choisie = toutes[0]
	var bas := PlanPage.hauteur(app)
	_liste(page, app, choisie, bas)
	_resultats(page, app, choisie, bas)
	if bool(state.get("recherche_fenetre", false)):
		if not state.get("recherche_brouillon") is Dictionary or not (state.recherche_brouillon as Dictionary).has("types"):
			var partiel: Dictionary = state.get("recherche_brouillon", {}) if state.get("recherche_brouillon") is Dictionary else {}
			state.recherche_brouillon = brouillon_neuf(app, partiel)
		_fenetre(page, app, state.recherche_brouillon, bas)

static func _liste(page: Control, app: Control, choisie: Dictionary, bas: float) -> void:
	var state: Dictionary = app.management_ui.market
	var toutes := recherches(app)
	B.intertitre(page, 0, HAUT + 32, "En cours  %d / %d" % [actives(app), int(donnees(app).get("maxRecherches", 4))]).name = "RecherchesCompte"
	var hauteur_nouvelle := 100.0
	var defile := ScrollContainer.new()
	defile.name = "RecherchesDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(defile)
	var zone_liste := minf(bas - HAUT - 56 - hauteur_nouvelle - 16, toutes.size() * 232.0)
	D.place(defile, Rect2(0, HAUT + 56, GAUCHE, zone_liste))
	var corps := Control.new()
	corps.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(corps)
	var large := GAUCHE - (14.0 if toutes.size() * 232.0 > zone_liste else 0.0)
	for i in toutes.size():
		var r: Dictionary = toutes[i]
		var id := str(r.get("id", ""))
		var actif := id == str(choisie.get("id", ""))
		var carte := B.zone_ligne(corps, Rect2(0, i * 232.0, large, 220), "RechercheCarte_%d" % i, nom_poste(int(r.get("maillot", 0))), func():
			state.recherche_id = id
			state.focus = "RechercheCarte_%d" % i
			state.recherche_resultats_scroll = 0
			app._render(false), Color("1f4a34") if actif else Charte.PANNEAU, 18)
		if actif:
			carte.add_theme_stylebox_override("normal", C.box(Color("1f4a34"), Charte.IVOIRE, 18, 0))
		carte.set_meta("recherche", id)
		B.texte(carte, 24, 52, nom_poste(int(r.get("maillot", 0))).to_upper(), 36, Charte.IVOIRE, 900, large - 250)
		B.texte(carte, 24, 86, numeros(maxi(1, int(r.get("maillot", 1)))), 24, Charte.IVOIRE_2, 700, 200)
		var prio := _priorite(str(r.get("priorite", "standard")))
		var etiquette := D.rect(carte, Rect2(large - 194, 20, 170, 42), Charte.PANNEAU_2, 21)
		B.texte(etiquette, 85, 30, prio[1], 24, prio[2], 800, 170, HORIZONTAL_ALIGNMENT_CENTER)
		B.texte(carte, 24, 126, criteres_texte(app, r), 22, Charte.IVOIRE_2, 600, large - 48).clip_text = true
		var etape := avancement(r)
		B.texte(carte, 24, 168, etape[0], 29, etape[2], 800, large - 48).name = "RechercheStatut_%d" % i
		D.rect(carte, Rect2(24, 188, large - 48, 12), Charte.PANNEAU_3, 6)
		if float(etape[1]) > 0.0: D.rect(carte, Rect2(24, 188, (large - 48) * float(etape[1]), 12), etape[2], 6)
	corps.custom_minimum_size = Vector2(0, C.px(toutes.size() * 232.0))
	var y := HAUT + 56 + zone_liste + (4.0 if not toutes.is_empty() else 0.0)
	var nouvelle := B.pilule(page, Rect2(0, y + 8, GAUCHE, 84), "+  Nouvelle recherche", "RechercheNouvelle", func(): ouvrir_fenetre(app), toutes.is_empty() and Vides.besoins(app, 1).is_empty(), 32, Charte.PANNEAU, Charte.IVOIRE, Charte.FILET)
	if Ferme.si(nouvelle, pleine(app), "complet"):
		# Grande commande fermée : le cadenas suit le bord intérieur des cartes, il ne touche pas le cerne de sélection.
		for etat_style in ["normal", "disabled"]: nouvelle.get_theme_stylebox(etat_style).content_margin_left = C.px(Esp.BORD)
	# Sous la liste, la place qui reste montre les recruteurs (jamais rognés : rien si la liste est longue).
	var y_gens := y + 8 + 84 + Esp.SECTION
	if bas - y_gens >= 190.0:
		B.intertitre(page, 0, y_gens + 24, "Tes recruteurs")
		Vides.recruteurs(app, page, Rect2(0, y_gens + 44, GAUCHE, bas - y_gens - 44), false)

static func _resultats(page: Control, app: Control, r: Dictionary, bas: float) -> void:
	var state: Dictionary = app.management_ui.market
	var x := GAUCHE + 24.0
	var zone := Rect2(x, HAUT, LARGEUR - x, bas - HAUT)
	var panneau := D.rect(page, zone, Charte.PANNEAU, Charte.RAYON_PANNEAU)
	panneau.name = "RechercheResultats"
	panneau.mouse_filter = Control.MOUSE_FILTER_PASS
	B.pilule(panneau, Rect2(zone.size.x - 304, zone.size.y - 74, 280, 50), "Anciens rapports", "RechercheRapports", func():
		load("res://ui/immersive08/recrutement_onglets.gd").aller(app, 3, "MarketTab3"), false, 23, Color.TRANSPARENT, Charte.IVOIRE_2, Charte.FILET)
	if r.is_empty():
		var vide := Vides.lignes_besoins(app, panneau, Rect2(Esp.BORD, 136, zone.size.x - 2 * Esp.BORD, zone.size.y - 136 - 96)) == 0
		B.texte(panneau, 24, 66, "Aucune recherche" if vide else Vides.titre_besoins(app).to_upper(), 46, Charte.IVOIRE, 900, 900).name = "RechercheVide"
		if not vide: B.texte(panneau, 24, 108, "Une recherche : " + Vides.annonce(app), 27, Charte.IVOIRE_2, 700, 1300).name = "RechercheAnnonce"
		return
	var id := str(r.get("id", ""))
	B.texte(panneau, 24, 70, nom_poste(int(r.get("maillot", 0))).to_upper(), 46, Charte.IVOIRE, 900, 560).name = "RechercheTitre"
	var statut := str(r.get("statut", ""))
	var sous := "Reçu le %s" % date_courte(r.get("recu")) if r.get("recu") != null else "En attente" if statut == "en-attente" else "Retour le %s" % date_courte(r.get("retour"))
	B.texte(panneau, 24, 110, sous, 26, Charte.IVOIRE_2, 700, 560).name = "RechercheSousTitre"
	var cout := G.euros(int(donnees(app).get("cout", 5000)))
	B.pilule(panneau, Rect2(zone.size.x - 936, 40, 260, 60), "Modifier", "RechercheModifier", func(): ouvrir_fenetre(app, _depuis_recherche(app, r)), false, 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	var relancer := B.pilule(panneau, Rect2(zone.size.x - 664, 40, 360, 60), "Relancer · " + cout, "RechercheRelancer", func():
		_envoyer(app, brouillon_neuf(app, _depuis_recherche(app, r))), false, 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	Ferme.si(relancer, pleine(app), "complet")
	Ferme.occupe(relancer, app.waiting)
	B.pilule(panneau, Rect2(zone.size.x - 292, 40, 268, 60), "✕  Supprimer", "RechercheSupprimer", func():
		state.recherche_id = ""
		app._command("recherche_supprimer", {"id": id}), false, 27, Color.TRANSPARENT, Charte.IVOIRE_2, Charte.FILET)
	var tous: Array = r.get("resultats", [])
	var ecartes := tous.size() - _trouves(r).size()
	var voir := bool(state.get("recherche_ecartes", false)) and ecartes > 0
	var montres: Array = tous.filter(func(q: Dictionary): return bool(q.get("ecarte", false)) == voir)
	if ecartes > 0:
		B.pilule(panneau, Rect2(24, zone.size.y - 74, 300, 50), "‹ Retour" if voir else "Écartés  %d" % ecartes, "RechercheEcartes", func():
			state.recherche_ecartes = not voir
			state.focus = "RechercheEcartes"
			app._render(false), false, 23, Color.TRANSPARENT, Charte.IVOIRE_2, Charte.FILET)
	var defile := ScrollContainer.new()
	defile.name = "RechercheResultatsDefile"
	defile.follow_focus = true
	defile.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panneau.add_child(defile)
	D.place(defile, Rect2(16, 130, zone.size.x - 32, zone.size.y - 130 - 90))
	var corps := Control.new()
	corps.mouse_filter = Control.MOUSE_FILTER_PASS
	defile.add_child(corps)
	var large := zone.size.x - 32 - 14
	var par_id := {}
	for e: Dictionary in Donnees.entrees(app): par_id[e.id] = e
	for i in montres.size():
		_carte(corps, app, r, montres[i], par_id.get(str(montres[i].get("playerId", "")), {}), i, i * 306.0, large)
	corps.custom_minimum_size = Vector2(0, C.px(montres.size() * 306.0))
	if montres.is_empty(): Vides.attente(app, panneau, Rect2(Esp.BORD, 136, zone.size.x - 2 * Esp.BORD, zone.size.y - 136 - 96), r)
	var garde := int(state.get("recherche_resultats_scroll", 0))
	defile.get_v_scroll_bar().value_changed.connect(func(v: float): state.recherche_resultats_scroll = int(v))
	if garde > 0: defile.set_deferred("scroll_vertical", garde)

static func _carte(corps: Control, app: Control, r: Dictionary, q: Dictionary, e: Dictionary, i: int, y: float, large: float) -> void:
	var pid := str(q.get("playerId", ""))
	var carte := D.rect(corps, Rect2(0, y, large, 292), Charte.PANNEAU_2, 16)
	carte.name = "RechercheResultat_%d" % i
	carte.mouse_filter = Control.MOUSE_FILTER_PASS
	carte.set_meta("joueur", pid)
	var p: Dictionary = e.get("p", {"id": pid, "name": q.get("nom", ""), "pos": q.get("poste", "")})
	load("res://ui/immersive08/recruitment_socle.gd")._portrait(carte, Rect2(24, 26, 150, 150), p, pid)
	var nom := B.zone_ligne(carte, Rect2(192, 24, 620, 56), "RechercheFiche_%d" % i, str(q.get("nom", "")), func():
		app.management_ui.market.focus = "RechercheFiche_%d" % i
		load("res://ui/immersive08/transfert_kit.gd").ouvrir_fiche(app, pid))
	B.texte(nom, 6, 42, str(q.get("nom", "")), 40, Charte.IVOIRE, 800, 610)
	var club: Variant = q.get("clubNom")
	B.texte(carte, 198, 116, "%s · %d ans" % ["Libre" if club == null else str(club), int(q.get("age", 0))], 27, Charte.IVOIRE_2, 700, 620)
	var indemnite := int(q.get("indemnite", 0))
	B.texte(carte, 198, 156, "%s /sem.  ·  %s" % [G.euros(int(q.get("salaire", 0))), "libre" if indemnite <= 0 else _argent(indemnite)], 28, Charte.IVOIRE, 800, 620)

	# Jamais observé : aucune note ni comparaison (comme FM, décision de Léo du 17/12/2026) ; observé : l'estimation du
	# staff, la même lettre que dans la Base (le moteur ne donne `noteEstimee` qu'à un observé).
	var niveau := int(e.get("niveau", -1))
	if niveau < 0 and e.is_empty() and q.get("suivi") != null and q.get("noteEstimee") != null:
		niveau = Notation.indice(float(q.noteEstimee), Notation.reference_effectif(app.model))
	B.texte(carte, large - 575, 48, "Niveau", 23, Charte.IVOIRE_2, 800, 130, HORIZONTAL_ALIGNMENT_CENTER)
	if niveau >= 0: Notation.pastille(carte, large - 614, 104, niveau, 78, "RechercheNiveau_%d" % i)
	else: B.texte(carte, large - 575, 122, "—", 52, Charte.IVOIRE_3, 900, 130, HORIZONTAL_ALIGNMENT_CENTER).name = "RechercheSansNote_%d" % i
	B.texte(carte, large - 435, 48, "Potentiel", 23, Charte.IVOIRE_2, 800, 130, HORIZONTAL_ALIGNMENT_CENTER)
	var pot := int(e.get("pot", -1))
	if pot >= 0: Notation.pastille(carte, large - 474, 104, pot, 78, "RecherchePot_%d" % i)
	else: B.texte(carte, large - 435, 122, "—", 52, Charte.IVOIRE_3, 900, 130, HORIZONTAL_ALIGNMENT_CENTER)
	# Une seule note par joueur : verdict et conseil partent de la lettre montrée (estimation du staff), comparée à la meilleure
	# lettre de nos joueurs à ce maillot, comme sur l'onglet Prêts (jamais une autre échelle que celle de la pastille).
	var reference := reference_maillot(app, int(r.get("maillot", 0)))
	var ecart := niveau - reference if niveau >= 0 and reference >= 0 else 0
	if niveau >= 0 and reference >= 0:
		B.texte(carte, large - 350, 116, "▲ MIEUX" if ecart > 0 else "PAREIL" if ecart == 0 else "MOINS BIEN", 27, B.VERT if ecart > 0 else Charte.IVOIRE if ecart == 0 else Plan.ROUGE_FRANC, 800, 150).name = "RechercheMieux_%d" % i
	var conseil: Array = CONSEILS[conseil_lettres(int(q.get("age", 0)), ecart) if niveau >= 0 and reference >= 0 else "a-observer"]
	var boite := D.rect(carte, Rect2(large - 204, 82, 184, 48), Charte.PANNEAU_3, 24)
	B.texte(boite, 92, 33, conseil[0], 23, conseil[1], 800, 184, HORIZONTAL_ALIGNMENT_CENTER).name = "RechercheConseil_%d" % i

	var Observation: Script = load("res://ui/player_observation.gd")
	var scouting: Dictionary = p.get("scouting", {}) if p.get("scouting") is Dictionary else {}
	var observer_texte := "Observer · " + G.euros(int(scouting.get("cost", donnees(app).get("cout", 5000))))
	if bool(scouting.get("pending", false)): observer_texte = "Observation en cours"
	elif q.get("suivi") != null: observer_texte = "Approfondir" if str(q.suivi) == "observed" else "Bien connu"
	var observer := B.pilule(carte, Rect2(192, 212, 380, 60), observer_texte, "RechercheObserver_%d" % i, func():
		app.management_ui.market.focus = "RechercheObserver_%d" % i
		Observation.request(app, p), q.get("suivi") == null and not scouting.get("pending", false), 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	# « Observation en cours » et « Bien connu » se lisent déjà sur le bouton ; sinon cadenas et mot du refus.
	var refus := str(Observation.reason(app, p))
	var dit: bool = bool(scouting.get("pending", false)) or str(q.get("suivi", "")) == "deep"
	Ferme.si(observer, not dit and not app.waiting and (scouting.is_empty() or not refus.is_empty()), "match" if not app._live().is_empty() else "saison_finie" if refus.contains("aison terminée") else "complet" if refus.contains("Quatre missions") else "tresorerie" if refus.contains("résorerie") else "indisponible", refus)
	Ferme.occupe(observer, scouting.is_empty() or not refus.is_empty() or str(q.get("suivi", "")) == "deep")
	var voies: Array = q.get("voies", [])
	var approche := "Approcher" if voies.is_empty() or "transfert" in voies or "libre" in voies else "Demander le prêt" if "pret" in voies else "Joker médical"
	B.pilule(carte, Rect2(588, 212, 290, 60), approche, "RechercheApprocher_%d" % i, func(): _approcher(app, pid, approche), false, 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	var suivi := Etoile.suivi(app, pid)
	var suivre := B.pilule(carte, Rect2(894, 212, 210, 60), "★  Suivi" if suivi else "☆  Suivre", "RechercheSuivre_%d" % i, func():
		app.management_ui.market.focus = "RechercheSuivre_%d" % i
		Etoile.basculer(app, pid, "cibles"), false, 27, Color.TRANSPARENT, Charte.IVOIRE, Charte.FILET)
	if app.waiting: suivre.disabled = true
	else: Ferme.si(suivre, Etoile.bloquee(app, pid), Etoile.motif(app))
	var ecarte := bool(q.get("ecarte", false))
	var ecarter := B.pilule(carte, Rect2(large - 244, 212, 220, 60), "Reprendre" if ecarte else "✕  Écarter", "RechercheEcarter_%d" % i, func():
		app.management_ui.market.focus = "RechercheModifier"
		app._command("recherche_ecarter", {"id": str(r.get("id", "")), "playerId": pid, "ecarte": not ecarte}), false, 27, Color.TRANSPARENT, Charte.IVOIRE_2, Charte.FILET)
	ecarter.disabled = app.waiting

## Notre meilleure lettre de Niveau parmi les joueurs de l'effectif confirmés ou naturels à ce maillot (à défaut corrects) :
## même calcul que la pastille du joueur trouvé (Notation.lettre_niveau). -1 si personne.
static func reference_maillot(app: Control, maillot: int) -> int:
	var meilleur := -1
	for seuil: int in [Familiarite.CONFIRME, Familiarite.CORRECT]:
		for p: Variant in app.model.get("squad", []):
			if p is Dictionary and Familiarite.niveau(p, maillot) >= seuil: meilleur = maxi(meilleur, int(Notation.lettre_niveau(app.model, p, true).bas))
		if meilleur >= 0: return meilleur
	return meilleur

## Conseil d'après l'écart de lettres (crans) : mêmes seuils que le moteur (4, -8 et -3 points de Niveau, un cran = 2 points).
static func conseil_lettres(age: int, ecart: int) -> String:
	if ecart >= 2: return "recommande"
	if age <= 21 and ecart >= -4: return "jeune-a-suivre"
	if ecart >= -1: return "a-observer"
	return "complement"

static func _argent(montant: int) -> String:
	if montant >= 1000000: return ("%.1f M€" % (montant / 1000000.0)).replace(".", ",")
	if montant >= 10000: return "%d k€" % roundi(montant / 1000.0)
	return G.euros(montant)

static func _approcher(app: Control, id: String, voie: String) -> void:
	if voie == "Demander le prêt":
		load("res://ui/immersive08/prets_entrants_page.gd").preparer(app)
		app._render(false)
	elif voie == "Joker médical":
		load("res://ui/immersive08/joker_medical_page.gd").preparer(app, "")
		app._render(false)
	else: load("res://ui/immersive08/transfert_kit.gd").approcher(app, id)

# ---------------------------------------------------------------- fenêtre « Nouvelle recherche »

static func _regler(app: Control, cle: String, valeur: Variant, focus: String) -> void:
	app.management_ui.market.recherche_brouillon[cle] = valeur
	app.management_ui.market.focus = focus
	app._render(false)

static func _fenetre(page: Control, app: Control, e: Dictionary, bas: float) -> void:
	var voile := B.zone_ligne(page, Rect2(0, 0, LARGEUR, bas), "RechercheVoile", "Fermer la fenêtre", _fermer.bind(app), Color(0, 0, 0, .6), 0)
	voile.add_theme_stylebox_override("hover", C.box(Color(0, 0, 0, .6), Color.TRANSPARENT, 0, 0))
	voile.focus_mode = Control.FOCUS_NONE
	var zone := Rect2(130, 8, 1988, bas - 16)
	var fond := D.rect(page, zone, Charte.PANNEAU_2, Charte.RAYON_PANNEAU, Charte.FILET)
	fond.name = "RechercheFenetre"
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	fond.add_child(_Echap.new(_fermer.bind(app)))
	B.texte(fond, 40, 70, "NOUVELLE RECHERCHE", 46, Charte.IVOIRE, 900, 620)
	if not str(e.get("depuis", "")).is_empty():
		var large := B.largeur(str(e.depuis), 25) + 40.0
		var origine := D.rect(fond, Rect2(660, 34, large, 48), Color("1f4a34"), 24)
		B.texte(origine, large / 2.0, 33, str(e.depuis), 25, Charte.IVOIRE, 800, large, HORIZONTAL_ALIGNMENT_CENTER).name = "RechercheDepuis"
	B.pilule(fond, Rect2(zone.size.x - 90, 30, 58, 52), "✕", "RechercheFermer", _fermer.bind(app), false, 28, Color.TRANSPARENT)

	B.intertitre(fond, 40, 130, "Poste")
	var terrain := Rect2(40, 148, 560, 640)
	D.rect(fond, terrain, Color("1f4a34"), 18).name = "RechercheTerrainPostes"
	for k in [.18, .36, .54, .72]: D.rect(fond, Rect2(terrain.position.x + 16, terrain.position.y + terrain.size.y * k, terrain.size.x - 32, 2), Color(1, 1, 1, .14), 0)
	for n: int in PlanPage.PLACES:
		var c: Vector2 = terrain.position + Vector2(PlanPage.PLACES[n]) * terrain.size
		var choisi := n == int(e.maillot)
		var rond := B.pilule(fond, Rect2(c.x - 34, c.y - 34, 68, 68), str(n), "NouvellePoste_%d" % n, func():
			app.management_ui.market.recherche_brouillon.role = ""
			_regler(app, "maillot", n, "NouvellePoste_%d" % n), choisi, 29, Charte.PANNEAU)
		rond.accessibility_name = "Numéro %d, %s" % [n, nom_poste(n)]
	B.intertitre(fond, 40, 826, "Rôle")
	var roles: Array = [["", "", "Peu importe"]]
	if int(e.maillot) > 0: roles += Roles.roles_famille(str(Roles.FAMILLE[int(e.maillot) - 1]))
	var choix: Array = []
	for k in roles.size():
		var role_id := str(roles[k][0])
		choix.append([str(roles[k][2]), "NouvelleRole_%d" % k, str(e.role) == role_id, _regler.bind(app, "role", role_id, "NouvelleRole_%d" % k)])
	B.rangee(fond, 40, 842, 580, choix, 24, 52)

	var x := 660.0
	var large_droite := zone.size.x - x - 40
	_curseur(fond, app, x, 108, large_droite, "Âge", "NouvelleAge", [Donnees.AGE_MIN, Donnees.AGE_MAX, 1, e.age_max, e.age_min],
		func(a: float, b: float): return "Tous" if int(a) <= Donnees.AGE_MIN and int(b) >= Donnees.AGE_MAX else "%d – %d ans" % [int(a), int(b)],
		func(a: float, b: float):
			app.management_ui.market.recherche_brouillon.age_min = int(a)
			app.management_ui.market.recherche_brouillon.age_max = int(b))
	B.intertitre(fond, x, 240, "Niveau au moins · estimé")
	B.rangee(fond, x, 254, large_droite, _paliers(app, e, "niveau", Donnees.NIVEAUX, "NouvelleNiveau_"), 25, 52)
	B.intertitre(fond, x, 350, "Potentiel au moins")
	B.rangee(fond, x, 364, large_droite, _paliers(app, e, "pot", Donnees.POTENTIELS, "NouvellePot_"), 25, 52)
	_curseur(fond, app, x, 436, large_droite - 330, "Salaire /sem. maximum", "NouvelleSalaire", [1000, Donnees.SALAIRE_MAX, 500, e.salaire],
		func(_a: float, b: float): return "Sans limite" if int(b) >= Donnees.SALAIRE_MAX else G.euros(int(b)),
		func(_a: float, b: float): app.management_ui.market.recherche_brouillon.salaire = int(b))
	_curseur(fond, app, x, 534, large_droite - 330, "Indemnité maximale", "NouvellePrix", [0, Donnees.PRIX_MAX, 50000, e.prix],
		func(_a: float, b: float): return "Sans limite" if int(b) >= Donnees.PRIX_MAX else "Libre" if int(b) == 0 else G.euros(int(b)),
		func(_a: float, b: float): app.management_ui.market.recherche_brouillon.prix = int(b))
	var Jauges: Script = load("res://ui/immersive08/jauges_reglement.gd")
	var vue: Dictionary = Jauges.donnees(app)
	if Jauges.a_masse(vue):
		B.texte(fond, zone.size.x - 340, 510, "Salaires %s / %s M€" % [("%.1f" % (float(vue.seasons[0].wageBill) / 1000000.0)).replace(".", ","), ("%.1f" % (float(vue.seasons[0].cap) / 1000000.0)).replace(".", ",")], 27, B.ORANGE, 800, 300)
	var budget: Dictionary = load("res://ui/transfer_budget.gd").data(app.model)
	if not budget.is_empty(): B.texte(fond, zone.size.x - 340, 608, "Transferts %s" % G.euros(budget.get("disponible", 0)), 27, Charte.IVOIRE_2, 800, 300)

	B.intertitre(fond, x, 660, "Type")
	var types: Array = []
	var fermes := {}
	for t: Array in TYPES:
		var id := str(t[0])
		var infos: Dictionary = {}
		for d: Variant in donnees(app).get("types", []):
			if d is Dictionary and str(d.get("id", "")) == id: infos = d
		if not bool(infos.get("ouvert", id in ["transfert", "libre"])): fermes["NouvelleType_" + id] = str(infos.get("raison", ""))
		types.append([t[1], "NouvelleType_" + id, id in e.types, func():
			var liste: Array = (app.management_ui.market.recherche_brouillon.types as Array).duplicate()
			if id in liste: liste.erase(id)
			else: liste.append(id)
			_regler(app, "types", liste, "NouvelleType_" + id)])
	B.rangee(fond, x, 674, large_droite, types, 25, 52)
	for nom: String in fermes:
		var bouton := fond.find_child(nom, true, false) as Button
		if bouton == null: continue
		# Type fermé par le moteur : la pastille garde son dessin, le mot est posé une fois à droite de la rangée.
		var raison := str(fermes[nom])
		var cle := "niveau" if raison.contains("réservés") else "aucun_blesse" if raison.contains("Aucun blessé") else "indisponible" if raison.is_empty() or raison.contains("indisponible") else "mercato"
		Ferme.si(bouton, true, cle, raison, Ferme.ECRAN)
		if fond.find_child("NouvelleTypeFerme_" + cle.validate_node_name(), false, false) == null:
			Ferme.etiquette(fond, Rect2(x + 520 + 190 * fond.find_children("NouvelleTypeFerme_*", "", false, false).size(), 674, 180, 52), cle, "NouvelleTypeFerme_" + cle.validate_node_name(), raison)

	B.intertitre(fond, x, 766, "Origine")
	var origines: Array = []
	for o: String in donnees(app).get("origines", ORIGINES.keys()):
		origines.append([ORIGINES.get(o, o), "NouvelleOrigine_" + o, str(e.origine) == o, _regler.bind(app, "origine", o, "NouvelleOrigine_" + o)])
	B.rangee(fond, x, 780, large_droite - 380, origines, 25, 52)
	var nations: Dictionary = Donnees.feuille(app).get("nations", {})
	if not nations.is_empty():
		var options: Array = nations.keys().map(func(c: Variant): return [str(c), str(nations[c])])
		options.sort_custom(func(a: Array, b: Array): return Donnees.plier(a[1]) < Donnees.plier(b[1]))
		options.push_front(["", "Pays : tous"])
		B.deroulante(fond, Rect2(zone.size.x - 380, 780, 340, 56), "NouvellePays", options, str(e.pays), func(v: String): _regler(app, "pays", v, "NouvellePays"))

	B.intertitre(fond, x, 872, "Priorité")
	var tiers := (large_droite - 24) / 3.0
	for i in PRIORITES.size():
		var prio: Array = PRIORITES[i]
		var pid := str(prio[0])
		var choisi := str(e.priorite) == pid
		var carte := B.zone_ligne(fond, Rect2(x + i * (tiers + 12), 886, tiers, 122), "NouvellePriorite_" + pid, str(prio[1]), _regler.bind(app, "priorite", pid, "NouvellePriorite_" + pid), Color("1f4a34") if choisi else Charte.PANNEAU, 16)
		if choisi: carte.add_theme_stylebox_override("normal", C.box(Color("1f4a34"), Charte.IVOIRE, 16, 0))
		carte.set_meta("choisi", choisi)
		B.texte(carte, 26, 48, prio[1], 34, prio[2], 900, tiers - 40)
		B.texte(carte, 26, 94, prio[3], 25, Charte.IVOIRE_2, 700, tiers - 40)

	var y := zone.size.y - 132
	D.rect(fond, Rect2(2, y - 14, zone.size.x - 4, 2), Charte.FILET)
	var gens := recruteurs(app)
	for i in mini(3, gens.size()):
		var m: Dictionary = gens[i]
		var mid := str(m.id)
		var choisi: bool = mid in e.recruteurs
		var carte := B.zone_ligne(fond, Rect2(40 + i * 392.0, y, 376, 116), "NouvelleRecruteur_%d" % i, str(m.nom), func():
			var liste: Array = (app.management_ui.market.recherche_brouillon.recruteurs as Array).duplicate()
			if mid in liste and liste.size() > 1: liste.erase(mid)
			elif not mid in liste: liste.append(mid)
			_regler(app, "recruteurs", liste, "NouvelleRecruteur_%d" % i), Color("1f4a34") if choisi else Charte.PANNEAU, 16)
		if choisi: carte.add_theme_stylebox_override("normal", C.box(Color("1f4a34"), Charte.IVOIRE, 16, 0))
		carte.set_meta("choisi", choisi)
		var membre: Dictionary = load("res://ui/immersive08/recherche_ciblee.gd")._membre(app, m)
		var photo: Control = G.portrait(0, C.px(84), membre)
		photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		carte.add_child(photo)
		D.place(photo, Rect2(16, 16, 84, 84))
		B.texte(carte, 116, 52, str(m.nom), 28, Charte.IVOIRE, 800, 250)
		B.texte(carte, 116, 92, "En mission" if _occupe(app, mid) else "Libre", 25, B.ORANGE if _occupe(app, mid) else B.VERT, 800, 250)
	var previsions: Dictionary = donnees(app).get("previsions", {})
	if previsions.has(str(e.priorite)):
		B.texte(fond, zone.size.x - 600, y + 44, "Réponse le", 26, Charte.IVOIRE_2, 800, 220, HORIZONTAL_ALIGNMENT_RIGHT)
		B.texte(fond, zone.size.x - 600, y + 92, date_courte(previsions[str(e.priorite)]), 40, Charte.IVOIRE, 900, 220, HORIZONTAL_ALIGNMENT_RIGHT).name = "RechercheReponseLe"
	var envoyer := B.pilule(fond, Rect2(zone.size.x - 560, y + 18, 520, 80), "Envoyer · " + G.euros(int(donnees(app).get("cout", 5000))), "NouvelleEnvoyer", func():
		_envoyer(app, app.management_ui.market.recherche_brouillon), true, 34)
	envoyer.disabled = not envoyable(app, e)

static func _paliers(app: Control, e: Dictionary, cle: String, valeurs: Array, prefixe: String) -> Array:
	var out: Array = []
	for v: int in valeurs:
		var libelle := "Tous" if v < 0 else _lettre(v)
		if cle == "pot" and v == 10: libelle = libelle.trim_suffix("-")
		out.append([libelle, prefixe + str(v), int(e[cle]) == v, _regler.bind(app, cle, v, prefixe + str(v))])
	return out

static func _curseur(fond: Control, app: Control, x: float, y: float, large: float, titre: String, id: String, reglage: Array, lire: Callable, poser: Callable) -> void:
	B.intertitre(fond, x, y + 24, titre)
	var h := C.reach(44.0)
	var curseur: Control = Curseur.new()
	curseur.name = id
	fond.add_child(curseur)
	D.place(curseur, Rect2(x, y + 36, large - 230, h))
	curseur.regler(reglage[0], reglage[1], reglage[2], reglage[3], reglage[4] if reglage.size() > 4 else NAN)
	var valeur := B.texte(fond, x + large - 210, y + 36 + h / 2.0 + 10, lire.call(curseur.bas, curseur.haut), 30, Charte.IVOIRE, 800, 210)
	valeur.name = id + "Valeur"
	curseur.glisse.connect(func(a: float, b: float): valeur.text = lire.call(a, b))
	curseur.change.connect(func(a: float, b: float):
		poser.call(a, b)
		app.management_ui.market.focus = id
		app._render(false))

## Échap ferme la fenêtre (sans quitter le Recrutement).
class _Echap extends Node:
	var fermer: Callable

	func _init(action: Callable) -> void:
		fermer = action

	func _input(event: InputEvent) -> void:
		if not event.is_action_pressed("ui_cancel"): return
		get_viewport().set_input_as_handled()
		fermer.call_deferred()
