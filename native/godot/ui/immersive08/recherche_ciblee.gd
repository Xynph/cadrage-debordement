extends RefCounted
## Recherche ciblée (revue FM27, idée 26 ; option B choisie par Léo le 23/11/2026) : une seule page pour confier au
## recruteur une recherche sur un poste du XV. Terrain des postes + rôles du poste à gauche, critères en pastilles en
## haut, liste des joueurs DÉJÀ OBSERVÉS qui collent (filtrée en direct, estimations du recruteur en lettres E- à S+ : note
## au poste + familiarité, note du rôle, potentiel ; jamais de chiffre, décision de Léo du 24/11), priorité et recruteurs en bas. Chaque clic choisit et s'applique tout de suite
## (aucun bouton Confirmer) ; seule action payante : pilule claire « Envoyer le recruteur · 5 000 € » (commande `scout_mission` avec
## les critères : le moteur cherche ensuite chez les libres et dans les autres clubs, puis repropose les profils connus
## et de nouveaux joueurs, qui deviennent observés). Données : clubLife.rechercheCiblee (native/engine/recherche-ciblee.cjs).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Plan = preload("res://ui/immersive08/planificateur.gd")
const Roles = preload("res://ui/immersive08/fiche_roles.gd")
const Familiarite = preload("res://ui/familiarite_poste.gd")
const Liste = preload("res://ui/immersive08/liste_etoiles.gd")
const Salary = preload("res://ui/salary_display.gd")
const Visuel = preload("res://ui/immersive08/centre_visuel.gd")
const Notation = preload("res://ui/notation_staff.gd")

const NOM := "RechercheCibleeFenetre"
const CLE_PLAN := "recherche_ciblee_plan"
const ENVOI_EN_COURS := "recherche_ciblee_envoi"
const BROUILLONS := "recherche_ciblee_brouillons"
## Seuils de note au poste et de potentiel en lettres (indices de Notation.LETTRES ; -1 = tous) : D, C, B, A, S.
const SEUILS := [-1, 4, 7, 10, 13, 16]
const AGES := [[18, 40, "Tous"], [18, 23, "18-23"], [21, 26, "21-26"], [24, 29, "24-29"], [27, 33, "27-33"]]
const INDEMNITES := [[0, "Libre"], [100000, "100 k€"], [400000, "400 k€"], [1000000, "1 M€"], [10000000, "Sans limite"]]
const LIGNES := 13
## Priorité : [id, mot, couleur, icône].
const PRIORITES := [["prioritaire", "Prioritaire", Charte.PERTE, "warning"], ["standard", "Standard", Charte.MORAL, "search"], ["continue", "Continue", Charte.REPOS, "renew"]]

static func _etat_standard(app: Control) -> Dictionary:
	if not app.management_ui.get("recherche_ciblee") is Dictionary:
		app.management_ui.recherche_ciblee = {"poste": -1, "role": "", "note_l": 4, "pot_l": -1, "age": 0, "indemnite": 2, "priorite": "standard", "recruteurs": []}
	return app.management_ui.recherche_ciblee

static func _etat(app: Control) -> Dictionary:
	if app.management_ui.get(CLE_PLAN) is Dictionary: return app.management_ui[CLE_PLAN]
	return _etat_standard(app)

static func _donnees(app: Control) -> Dictionary:
	var d: Variant = app.model.get("clubLife", {}).get("rechercheCiblee")
	return d if d is Dictionary else {}

static func _nouveau_brouillon(app: Control, e: Dictionary) -> void:
	var brouillons: Dictionary = app.get_meta(BROUILLONS, {"dernier_id": 0, "missions": {}})
	brouillons.dernier_id = int(brouillons.dernier_id) + 1
	e["brouillon_id"] = brouillons.dernier_id
	app.set_meta(BROUILLONS, brouillons)

static func _ouvrir_standard(app: Control, besoin: String) -> void:
	app.management_ui.erase(CLE_PLAN)
	var e := _etat_standard(app)
	var poste_avant := _numero(e)
	if not besoin.is_empty():
		for i in Plan.POSTES.size():
			if besoin.to_lower().begins_with(str(Plan.POSTES[i].nom).to_lower().substr(0, 5)): e.poste = i
	# Fermer puis rouvrir les mêmes critères retrouve le brouillon et sa mission tant qu'elle est en cours.
	if not e.has("brouillon_id") or _numero(e) != poste_avant: _nouveau_brouillon(app, e)
	e.ouverte = true

## Ouvre la recherche sur `page` (toile du Recrutement), poste pré-choisi d'après un besoin (« Pilier », « Centre »…).
static func ouvrir(app: Control, page: Control, besoin: String = "") -> void:
	_ouvrir_standard(app, besoin)
	_rendre(app, page)

## Ouvre la recherche depuis un autre écran (relève, résumé du marché) : l'état « ouverte » est posé, puis le Recrutement se
## reconstruit (page éventuelle fermée) et `rouvrir` dessine la fenêtre. Remplace l'ancienne page « Besoins, missions et rapports ».
static func demander(app: Control, besoin: String = "") -> void:
	_ouvrir_standard(app, besoin)
	load("res://ui/immersive08/recruitment_pages.gd").fermer(app)

## Entrée du Planificateur : indice exact de Plan.POSTES, même pour les deux piliers.
static func demander_plan(app: Control, poste: int, besoin: Dictionary) -> void:
	var standard := _etat_standard(app)
	standard.ouverte = false
	var e := standard.duplicate(true)
	_nouveau_brouillon(app, e)
	e.poste = poste
	e.role = ""
	e.besoin = besoin.merged({"poste": Plan.POSTES[poste].nom})
	e.ouverte = true
	app.management_ui[CLE_PLAN] = e
	load("res://ui/immersive08/recruitment_pages.gd").fermer(app)

## Écran du Recrutement reconstruit (réponse du moteur, retour depuis une fiche) : la recherche restée ouverte revient.
static func rouvrir(app: Control, page: Control) -> void:
	var e: Variant = app.management_ui.get(CLE_PLAN, app.management_ui.get("recherche_ciblee"))
	if e is Dictionary and bool(e.get("ouverte", false)): _rendre(app, page)

## Zone cliquable (pixels) portée à 24 px affichés au moins sous la densité 0,75 (C.reach), autour de son centre.
static func _cible(zone: Control) -> Control:
	if zone == null or not C.dense(): return zone
	var h := float(C.px(C.reach(zone.size.y / C.density)))
	if h > zone.size.y:
		zone.position.y -= (h - zone.size.y) / 2.0
		zone.size.y = h
	return zone

## Pas vertical (unités) entre deux rangées de pastilles de 34 : `pas`, élargi à 720p pour que les cibles agrandies
## (C.reach) ne se chevauchent pas.
static func _pas(pas: float) -> float:
	return maxf(pas, C.reach(34.0))

## Action payante en pilule claire, non dorée (comme « Observer » du Recrutement : un seul aplat doré par écran, celui
## de « Continuer ») : coût dans le mot avant le clic, clic direct sans Confirmer.
static func _pilule_action(parent: Control, zone: Rect2, texte: String, icone: String, couleur: Color, action: Callable, nom: String) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_font_override("font", C.font(700))
	b.add_theme_font_size_override("font_size", C.font_px(21))
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, couleur)
	b.add_theme_color_override("font_disabled_color", Color(couleur, .45))
	b.icon = C.icon_texture(icone, couleur)
	b.add_theme_constant_override("icon_max_width", C.px(22))
	b.add_theme_constant_override("h_separation", C.px(10))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, .45))
	var fond := Charte.PANNEAU_3.lerp(couleur, .16)
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(999)
		st.anti_aliasing = true
		st.content_margin_left = C.px(18)
		st.content_margin_right = C.px(18)
		st.bg_color = fond.lerp(Charte.IVOIRE, .12) if etat in ["hover", "pressed"] else Color(fond, .5) if etat == "disabled" else fond
		if etat == "focus":
			st.bg_color = Color.TRANSPARENT
			st.border_color = Charte.IVOIRE
			st.set_border_width_all(maxi(1, C.px(2)))
			st.set_expand_margin_all(2)
		b.add_theme_stylebox_override(etat, st)
	b.accessibility_name = texte
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, Rect2(zone.position.x, zone.position.y + (zone.size.y - C.reach(zone.size.y)) / 2.0, zone.size.x, C.reach(zone.size.y)))
	return b

static func _changer(app: Control, page: Control, cle: String, valeur: Variant) -> void:
	var e := _etat(app)
	var avant: Variant = _affectes(app, e) if cle == "recruteurs" else e.get(cle)
	e[cle] = valeur
	var apres: Variant = _affectes(app, e) if cle == "recruteurs" else valeur
	if avant != apres: _nouveau_brouillon(app, e)
	_rendre(app, page)

# --- Données ---------------------------------------------------------------------------------------------------------

static func _numero(e: Dictionary) -> int:
	return int(Plan.POSTES[int(e.poste)].n[0]) if int(e.poste) >= 0 else 0

static func _famille_role(e: Dictionary) -> String:
	var n := _numero(e)
	return str(Roles.FAMILLE[n - 1]) if n > 0 else ""

## Recruteurs du club : ceux du moteur (staff de carrière), sinon ceux du staff affiché. [{id, nom}]
static func recruteurs(app: Control) -> Array:
	var moteur: Variant = _donnees(app).get("recruteurs")
	if moteur is Array: return (moteur as Array).map(func(m: Dictionary): return {"id": str(m.get("id", "")), "nom": str(m.get("nom", ""))})
	var club := str(app.model.get("club", {}).get("id", ""))
	var sortie: Array = []
	for equipe: Variant in app.model.get("staff", {}).get("teams", []):
		if not equipe is Dictionary or str(equipe.get("id", "")) != club: continue
		for membre: Variant in equipe.get("members", []):
			if membre is Dictionary and str(membre.get("role", "")).to_lower() in ["scout", "recruteur"]: sortie.append({"id": str(membre.get("id", "")), "nom": str(membre.get("name", ""))})
	return sortie

static func _affectes(app: Control, e: Dictionary) -> Array:
	var gens := recruteurs(app)
	var ids: Array = gens.map(func(m: Dictionary): return str(m.id))
	var choisis: Array = (e.recruteurs as Array).filter(func(id: String): return id in ids)
	if choisis.is_empty() and not ids.is_empty(): choisis = [ids[0]]
	return choisis

## Estimation du recruteur pour un joueur observé : [note au poste, familiarité, maillot] au maillot n (meilleur poste
## si n = 0).
static func _note(x: Dictionary, n: int) -> Array:
	var postes: Dictionary = x.get("estime", {}).get("postes", {})
	var fam: Array = x.get("familiarite", [])
	if n > 0: return [float(postes.get(str(n), -1)), int(fam[n - 1]) if fam.size() == 15 else -1, n]
	var meilleur := [-1.0, -1, 0]
	for k: String in postes:
		if float(postes[k]) > float(meilleur[0]): meilleur = [float(postes[k]), int(fam[int(k) - 1]) if fam.size() == 15 else -1, int(k)]
	return meilleur

## Valeur cachée minimale qui donne au moins la lettre `i` (moteur : minNote, minPotential) ; 0 = pas de seuil.
static func _seuil(app: Control, i: int) -> int:
	if i < 0: return 0
	return maxi(0, floori(Notation.reference_effectif(app.model) + (float(i - Notation.REFERENCE) - 0.5) * Notation.PAS))

## Joueurs déjà observés qui passent les critères, filtrés en direct (rôle choisi : classés par la note du rôle).
static func pistes(app: Control, e: Dictionary) -> Array:
	var n := _numero(e)
	var age: Array = AGES[int(e.age)]
	var plafond := int(INDEMNITES[int(e.indemnite)][0])
	var role := str(e.role)
	var sortie: Array = []
	for x: Variant in _donnees(app).get("connus", []):
		if not x is Dictionary: continue
		var na := _note(x, n)
		if float(na[0]) < 0.0: continue
		var a := int(x.get("age", 0))
		if a < int(age[0]) or a > int(age[1]): continue
		if float(x.get("indemnite", 0)) > plafond: continue
		# Lettres du staff (même échelle que le Niveau) : les seuils portent sur la lettre montrée, jamais sur un chiffre.
		var lettre := Notation.lettre_note(app.model, x, float(na[0]), false, Notation.cle_poste(int(na[2])), int(na[1]) if int(na[1]) >= 0 else Familiarite.NATUREL)
		if int(e.get("note_l", -1)) >= 0 and Notation.rang_lettre(lettre) < int(e.get("note_l", -1)): continue
		var pot := float(x.get("estime", {}).get("potentiel", -1))
		var lettre_pot: Dictionary = Notation.lettre_note(app.model, x, pot, false, "pot") if pot >= 0.0 else {"bas": -1, "haut": -1}
		# Potentiel jamais sous la note au poste montrée (même plancher que Notation.resume ; accord du directeur, 04/12/2026).
		if int(lettre_pot.bas) >= 0 and int(lettre.bas) >= 0: lettre_pot = {"bas": maxi(int(lettre_pot.bas), int(lettre.bas)), "haut": maxi(int(lettre_pot.haut), int(lettre.haut))}
		if int(e.get("pot_l", -1)) >= 0 and Notation.rang_lettre(lettre_pot) < int(e.get("pot_l", -1)): continue
		var nr := float(x.get("estime", {}).get("roles", {}).get(role, -1)) if not role.is_empty() else -1.0
		var lettre_role: Dictionary = Notation.lettre_note(app.model, x, nr, false, "role:" + role) if nr >= 0.0 else {"bas": -1, "haut": -1}
		# Classement sur les lettres MONTRÉES (rôle puis poste, mêmes pondérations), jamais sur les valeurs cachées.
		var r_poste := Notation.rang_lettre(lettre)
		var r_role := Notation.rang_lettre(lettre_role)
		sortie.append({"x": x, "note": float(na[0]), "lettre": lettre, "fam": int(na[1]), "pot": pot, "lettre_pot": lettre_pot, "role": nr, "lettre_role": lettre_role,
			"tri": r_role * .6 + r_poste * .4 if r_role >= 0.0 else r_poste})
	# À lettres égales : le nom (donnée affichée).
	sortie.sort_custom(func(p: Dictionary, q: Dictionary): return Notation.avant_lettre(float(p.tri), float(q.tri), p.x, q.x))
	return sortie

## Notre meilleur joueur au poste (valeur cachée pour le choisir seulement) : sa lettre au poste ; {} si aucun connu.
static func _meilleur_chez_nous(app: Control, numero: int) -> Dictionary:
	var m := -1.0
	var meilleur: Dictionary = {}
	for p: Variant in app.model.get("squad", []):
		if p is Dictionary and Liste.note_poste(p, numero) > m:
			m = Liste.note_poste(p, numero)
			meilleur = p
	return Notation.lettre_poste(app.model, meilleur, numero, true) if not meilleur.is_empty() else {}

static func _argent(montant: int) -> String:
	if montant >= 1000000: return ("%.1f M€" % (montant / 1000000.0)).replace(".", ",")
	if montant >= 10000: return "%d k€" % roundi(montant / 1000.0)
	return G.euros(montant)

static func _mission_en_cours(app: Control, e: Dictionary) -> bool:
	var suivies: Dictionary = app.get_meta(BROUILLONS, {}).get("missions", {})
	var recherche_id := str(suivies.get(e.get("brouillon_id", 0), ""))
	if recherche_id.is_empty(): return false
	# La projection ne contient que les missions actives ou en file.
	for mission: Dictionary in _donnees(app).get("missions", []):
		if mission.rechercheId == recherche_id: return true
	return false

## Deux gardes cumulées : le suivi du brouillon (envoi en vol, mission propre au brouillon) et la garde d'écran
## `deja_envoyee` (réponse attendue, ou mission aux mêmes critères encore en cours ou en file).
static func lancer(app: Control, e: Dictionary) -> bool:
	if _numero(e) <= 0 or app.has_meta(ENVOI_EN_COURS) or _mission_en_cours(app, e) or deja_envoyee(app, e): return false
	# L'historique copie l'identifiant du brouillon. La recherche de sa mission est commune à ces copies.
	if not e.has("brouillon_id"): _nouveau_brouillon(app, e)
	# Deux sauvegardes peuvent donner le même numéro de mission à des envois différents.
	var recherche_id := "recherche-" + Crypto.new().generate_random_bytes(16).hex_encode()
	var payload := _charge(app, e)
	payload["rechercheId"] = recherche_id
	app.set_meta(ENVOI_EN_COURS, {"brouillon_id": e.brouillon_id, "recherche_id": recherche_id})
	var accepte: bool = app._command("scout_mission", payload)
	if not accepte and not app.get_meta(ENVOI_EN_COURS, {}).get("interrompu", false): app.remove_meta(ENVOI_EN_COURS)
	return accepte

static func apres_reponse(app: Control, ok: bool, model: Dictionary = {}) -> void:
	if not app.has_meta(ENVOI_EN_COURS): return
	if ok:
		var envoi: Dictionary = app.get_meta(ENVOI_EN_COURS)
		var brouillons: Dictionary = app.get_meta(BROUILLONS)
		# Les associations périmées ne sont plus utiles, même si on revient à un ancien brouillon.
		var en_cours: Array = model.get("clubLife", {}).get("rechercheCiblee", {}).get("missions", [])
		var recherches: Array = en_cours.map(func(mission: Dictionary): return mission.rechercheId)
		var suivies: Dictionary = brouillons.missions
		for cle: Variant in suivies.keys():
			if suivies[cle] not in recherches: suivies.erase(cle)
		if envoi.recherche_id in recherches: suivies[envoi.brouillon_id] = envoi.recherche_id
	app.remove_meta(ENVOI_EN_COURS)

static func interrompre(app: Control) -> void:
	var envoi: Dictionary = app.get_meta(ENVOI_EN_COURS)
	envoi.interrompu = true

static func apres_relance(app: Control, model: Dictionary) -> void:
	var envoi: Dictionary = app.get_meta(ENVOI_EN_COURS)
	if envoi.get("interrompu", false): apres_reponse(app, true, model)

## Charge utile de `scout_mission` pour les critères choisis (poste obligatoire), sans identifiant de recherche.
static func _charge(app: Control, e: Dictionary) -> Dictionary:
	var n := _numero(e)
	var age: Array = AGES[int(e.age)]
	return {"family": int(Familiarite.FAMILLES[n - 1]), "maxAge": int(age[1]), "budget": int(INDEMNITES[int(e.indemnite)][0]),
		"maxWage": 100000, "confirmed": true, "position": n, "role": str(e.role), "minNote": _seuil(app, int(e.get("note_l", -1))), "minPotential": _seuil(app, int(e.get("pot_l", -1))),
		"minAge": int(age[0]), "priority": str(e.priorite), "scouts": _affectes(app, e)}

## Seuil d'une mission déjà partie : même valeur, ou valeur la plus proche du palier choisi (la référence de l'effectif
## bouge au fil des semaines sans que le critère affiché change).
static func _meme_seuil(app: Control, envoye: int, voulu: int, palier: int) -> bool:
	if envoye == voulu: return true
	if envoye <= 0 or palier < 0: return false
	var proche := -1
	var ecart := INF
	for s: int in SEUILS:
		if s < 0: continue
		var d := absf(float(_seuil(app, s) - envoye))
		if d < ecart:
			ecart = d
			proche = s
	return proche == palier

## Envoi à ne pas répéter : un recruteur vient de partir (réponse du moteur attendue), ou une mission aux mêmes critères
## (poste, rôle, seuils, âge, indemnité, priorité, recruteurs) est encore en cours ou en file. Garde d'écran seulement.
static func deja_envoyee(app: Control, e: Dictionary) -> bool:
	if app.waiting and str(app.last_command) == "scout_mission": return true
	if str(app.queued_action.get("command", "")) == "scout_mission": return true
	if _numero(e) <= 0: return false
	var voulue := _charge(app, e)
	var recrutement: Variant = app.model.get("decisions", {}).get("recruitment")
	if not recrutement is Dictionary: return false
	var recruteurs_voulus: Array = (voulue.scouts as Array).duplicate()
	recruteurs_voulus.sort()
	for mission: Variant in recrutement.get("missions", []):
		if not mission is Dictionary or str(mission.get("status", "")) == "done": continue
		var c: Variant = mission.get("cible")
		if not c is Dictionary: continue
		if int(c.get("position", 0)) != int(voulue.position) or str(c.get("role", "")) != str(voulue.role) or str(c.get("priority", "")) != str(voulue.priority): continue
		if int(c.get("minAge", 0)) != int(voulue.minAge) or int(mission.get("maxAge", 0)) != int(voulue.maxAge) or int(mission.get("budget", -1)) != int(voulue.budget): continue
		if not _meme_seuil(app, int(c.get("minNote", 0)), int(voulue.minNote), int(e.get("note_l", -1))): continue
		if not _meme_seuil(app, int(c.get("minPotential", 0)), int(voulue.minPotential), int(e.get("pot_l", -1))): continue
		var envoyes: Array = (c.get("scouts", []) as Array).duplicate()
		envoyes.sort()
		if envoyes == recruteurs_voulus: return true
	return false

## Désarmé dès le premier clic, avant la réponse du moteur ; l'écran redessiné relit ensuite les missions.
static func _envoyer(app: Control, e: Dictionary, fond: Control) -> void:
	if lancer(app, e): _desarmer(fond.get_node("RechercheLancer") as Button)

## Bouton d'envoi désarmé : libellé d'état, plus d'info-bulle.
static func _desarmer(b: Button) -> void:
	b.disabled = true
	b.text = "Mission en cours"
	b.accessibility_name = b.text
	b.tooltip_text = ""

# --- Page --------------------------------------------------------------------------------------------------------------

static func _rendre(app: Control, page: Control) -> void:
	var e := _etat(app)
	var fond := Fenetre.ouvrir(page, NOM, "RECHERCHE CIBLÉE", "search", 2120, 1110, func():
		e.ouverte = false
		app.management_ui.erase(CLE_PLAN))
	if e.has("besoin"): _besoin(fond, e.besoin)
	_terrain(app, page, fond, Rect2(30, 92, 560, 760), e)
	_roles(app, page, fond, e)
	_criteres(app, page, fond)
	_liste(app, fond, e)
	_pied(app, page, fond, e)

## Le besoin décrit le poste provenant du Planificateur, même si le manager affine ensuite ses critères.
static func _besoin(fond: Control, besoin: Dictionary) -> void:
	var couverture := int(besoin.couverture)
	var cible := int(besoin.cible)
	var futur := int(besoin.decalage) > 0
	var x := 620.0
	x += Pieces.pastille(fond, x, 26, "%s · %s" % [str(besoin.poste), G.season_label(int(besoin.saison))],
		"calendar", "RechercheBesoinSaison") + 12.0
	var libelle := "Couverture projetée" if futur else "Couverture de l’effectif"
	x += Pieces.pastille(fond, x, 26, "%s %d/%d" % [libelle, couverture, cible],
		"people", "RechercheBesoinCouverture", "Joueurs naturels ou confirmés · objectif : titulaire et doublure",
		Charte.INTENSIF if couverture < cible else Charte.IVOIRE_2) + 12.0
	var absents := int(besoin.get("absents", 0))
	if absents > 0:
		var texte := "1 indisponible" if absents == 1 else "%d indisponibles" % absents
		Pieces.pastille(fond, x, 26, texte, "warning", "RechercheBesoinAbsents",
			"Absences connues aujourd’hui · blessure, suspension ou sélection", Charte.PERTE)

## Terrain des 11 postes (paires regroupées) : carte cliquable = poste choisi ; note du meilleur de chez nous.
static func _terrain(app: Control, page: Control, fond: Control, zone: Rect2, e: Dictionary) -> void:
	var pelouse := D.rect(fond, zone, Color("1e3a2a"), 12)
	pelouse.name = "RechercheTerrain"
	var ligne := Color(Charte.IVOIRE, .2)
	for f: float in [.04, .5, .96]: D.line(pelouse, Vector2(12, zone.size.y * f), Vector2(zone.size.x - 12, zone.size.y * f), ligne, 2)
	var lc := (zone.size.x - 48) / 3.0
	var hc := (zone.size.y - 30 - 3 * 18) / 4.0
	for i in Plan.POSTES.size():
		var poste: Dictionary = Plan.POSTES[i]
		var b: Vector2 = poste.b
		var r := Rect2(12 + b.x * (zone.size.x - 24 - lc), 15 + b.y * (hc + 18), lc, hc)
		var choisi := i == int(e.poste)
		var carte := D.rect(pelouse, r, Charte.IVOIRE if choisi else Color(Charte.NOIR_PANNEAU, .9), Charte.RAYON_CARTE)
		carte.name = "RecherchePoste_%d" % i
		var encre: Color = Charte.ENCRE if choisi else Charte.IVOIRE
		var sigle := D.text(carte, 14, hc * .48, str(poste.sigle), 30, encre, 800, 70)
		sigle.add_theme_font_override("font", Charte.TITRE_FICHE)
		sigle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(carte, 14, hc - 12, str(poste.nom), 15, Charte.ENCRE_2 if choisi else Charte.IVOIRE_2, 600, lc - 20).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nous := _meilleur_chez_nous(app, int(poste.n[0]))
		if Notation.rang_lettre(nous) >= 0.0:
			Familiarite.poser_note(carte, lc - 66, hc * .48, nous, 26, 52, "RecherchePosteNous_%d" % i).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var index := i
		Pieces.rendre_cliquable(carte, r.size, func():
			if int(e.poste) != index or not str(e.role).is_empty(): _nouveau_brouillon(app, e)
			e.poste = index
			e.role = ""
			_rendre(app, page), "RecherchePosteChoisir_%d" % i, str(poste.nom), "", Charte.RAYON_CARTE)

## Rôles du poste en pastilles sous le terrain (clic = choisi).
static func _roles(app: Control, page: Control, fond: Control, e: Dictionary) -> void:
	var roles: Array = [["", "", "Tous les rôles"]]
	if int(e.poste) >= 0: roles += Roles.roles_famille(_famille_role(e))
	for k in roles.size():
		var r: Array = roles[k]
		var actif: bool = str(e.role) == str(r[0])
		var w := Pieces.pastille(fond, 30, 870.0 + k * _pas(46.0), str(r[2]), "tactic" if not str(r[0]).is_empty() else "", "RechercheRole_%d" % k, "", Charte.ENCRE if actif else Charte.IVOIRE, Charte.IVOIRE if actif else Charte.PANNEAU_3)
		var id := str(r[0])
		_cible(Pieces.rendre_cliquable(fond.get_node("RechercheRole_%d" % k), Vector2(w, 34), func(): _changer(app, page, "role", id), "RechercheRoleChoisir_%d" % k, str(r[2]), "", Charte.RAYON_PILULE))

## Rangée de pastilles d'un critère : la pastille pleine est la valeur retenue ; clic = appliquée.
static func _rangee(app: Control, page: Control, parent: Control, x: float, y: float, cle: String, valeurs: Array, mots: Array, couleur: Color, prefixe: String) -> float:
	var e := _etat(app)
	for k in valeurs.size():
		var actif: bool = e.get(cle, -1) == valeurs[k]
		var w := Pieces.pastille(parent, x, y, str(mots[k]), "", "%s_%d" % [prefixe, k], "", Charte.ENCRE if actif else couleur, couleur if actif else Charte.PANNEAU_3)
		var valeur: Variant = valeurs[k]
		_cible(Pieces.rendre_cliquable(parent.get_node("%s_%d" % [prefixe, k]), Vector2(w, 34), func(): _changer(app, page, cle, valeur), "%sChoisir_%d" % [prefixe, k], str(mots[k]), "", Charte.RAYON_PILULE))
		x += w + 10
	return x

static func _mots_notes(liste: Array, zero: String) -> Array:
	return liste.map(func(v: int): return zero if v < 0 else "≥ " + Notation.texte_lettre(v))

## Critères en pastilles, deux par rangée.
static func _criteres(app: Control, page: Control, fond: Control) -> void:
	var criteres := [
		["NOTE", "note_l", SEUILS, _mots_notes(SEUILS, "Toutes"), Charte.ATTRIBUT_65],
		["POTENTIEL", "pot_l", SEUILS, _mots_notes(SEUILS, "Tous"), Charte.CONFIANCE],
		["ÂGE", "age", range(AGES.size()), AGES.map(func(a: Array): return str(a[2])), Charte.MORAL],
		["INDEMNITÉ", "indemnite", range(INDEMNITES.size()), INDEMNITES.map(func(a: Array): return str(a[1])), Charte.INTENSIF],
	]
	for k in criteres.size():
		var c: Array = criteres[k]
		var x := 620.0 + (k % 2) * 750.0
		var y := 92.0 + (k / 2) * _pas(50.0)
		D.text(fond, x, y + 24, str(c[0]), 16, Charte.IVOIRE_3, 700, 120)
		_rangee(app, page, fond, x + 124, y, str(c[1]), c[2], c[3], c[4], "RechercheCritere_" + str(c[1]))

## Liste des joueurs déjà observés qui passent, façon Effectif : visage, nom, club (Libre en vert), âge, note au poste +
## familiarité, note du rôle choisi, potentiel, indemnité, salaire. Clic sur la ligne = sa fiche.
static func _liste(app: Control, fond: Control, e: Dictionary) -> void:
	var liste := D.rect(fond, Rect2(620, 200, 1470, 720), Color(Charte.PANNEAU_3, .35), Charte.RAYON_CARTE)
	liste.name = "RecherchePistes"
	D.rect(liste, Rect2(0, 0, 1470, 44), Charte.BANDEAU_ENTETE, Charte.RAYON_CARTE).mouse_filter = Control.MOUSE_FILTER_IGNORE
	var role := str(e.role)
	var cols := [["JOUEUR", 70.0], ["CLUB", 420.0], ["ÂGE", 640.0], ["NOTE AU POSTE", 720.0], ["RÔLE", 980.0], ["POT.", 1070.0], ["INDEMNITÉ", 1160.0], ["SAL. " + Salary.period_label(true).to_upper(), 1300.0]]
	for col: Array in cols:
		if str(col[0]) == "RÔLE" and role.is_empty(): continue
		D.text(liste, float(col[1]), 29, str(col[0]), 15, Charte.IVOIRE_3, 700, 200)
	var trouves := pistes(app, e)
	var h := 50.0
	for i in mini(trouves.size(), LIGNES):
		var t: Dictionary = trouves[i]
		var x: Dictionary = t.x
		var y := 50.0 + i * h
		var ligne := D.rect(liste, Rect2(6, y, 1458, h - 2), Color(Charte.IVOIRE, .035) if i % 2 == 1 else Color.TRANSPARENT, Charte.RAYON_PETIT)
		ligne.name = "RecherchePiste_%d" % i
		Visuel.portrait(ligne, Rect2(14, 7, 36, 36), {"id": x.get("id", ""), "name": x.get("nom", ""), "age": x.get("age", 0)})
		D.text(ligne, 64, 32, str(x.get("nom", "")), 20, Charte.IVOIRE, 700, 340)
		var club: Variant = x.get("club")
		if club is Dictionary: D.text(ligne, 414, 32, str(club.get("nom", "")), 18, Charte.IVOIRE_2, 600, 210)
		else: Pieces.pastille(ligne, 414, 7, "Libre", "", "RecherchePisteLibre_%d" % i, "", Charte.GAIN)
		D.text(ligne, 634, 32, str(int(x.get("age", 0))), 20, Charte.IVOIRE_2, 700, 60)
		Familiarite.poser_note(ligne, 714, 33, t.lettre, 24, 50, "RecherchePisteNote_%d" % i)
		Familiarite.poser(ligne, 780, 32, int(t.fam), 18, "RecherchePisteFam_%d" % i)
		if not role.is_empty() and Notation.rang_lettre(t.lettre_role) >= 0.0:
			Notation.pastille_note(ligne, 974, (h - 2) / 2.0, t.lettre_role, 32, "RecherchePisteRole_%d" % i)
		if Notation.rang_lettre(t.lettre_pot) >= 0.0: Notation.pastille_note(ligne, 1064, (h - 2) / 2.0, t.lettre_pot, 32, "RecherchePistePot_%d" % i)
		else: D.text(ligne, 1064, 32, "—", 20, Charte.IVOIRE_3, 800, 80)
		D.text(ligne, 1154, 32, _argent(int(x.get("indemnite", 0))), 20, Charte.INTENSIF, 700, 140)
		D.text(ligne, 1294, 32, Salary.amount(x.get("salaire", 0)), 20, Charte.IVOIRE_2, 700, 160)
		var id := str(x.get("id", ""))
		Pieces.rendre_cliquable(ligne, Vector2(1458, h), func():
			app.selected_player = id
			app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""}), "RecherchePisteOuvrir_%d" % i, str(x.get("nom", "")), "", Charte.RAYON_PETIT)
	if trouves.is_empty():
		Pieces.pastille(liste, 40, 80, "0 joueur observé", "search", "RechercheAucune", "", Charte.IVOIRE_2)

## Recruteurs du staff : un rond par personne (initiales), plein = affecté ; clic = affecter / retirer.
static func _recruteurs(app: Control, page: Control, parent: Control, x: float, y: float) -> void:
	var e := _etat(app)
	var gens := recruteurs(app)
	if gens.is_empty():
		Pieces.pastille(parent, x, y + 8, "Aucun recruteur", "warning", "RechercheSansRecruteur", "", Charte.INTENSIF)
		return
	var affectes := _affectes(app, e)
	var dx := 0.0
	for k in gens.size():
		var m: Dictionary = gens[k]
		var id := str(m.id)
		var affecte: bool = id in affectes
		# Petite fenêtre : le plancher de 12 px élargit le nom ; la colonne s'allonge pour qu'il tienne entier (jamais coupé).
		var large := 210.0
		if C.dense(): large = maxf(large, ceilf(C.font(700).get_string_size(str(m.nom), HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(12, C.px(19))).x / C.density) + 8.0)
		var rond := D.rect(parent, Rect2(x + dx, y, 50, 50), Charte.MORAL if affecte else Charte.PANNEAU_3, 999, Charte.IVOIRE if affecte else Color.TRANSPARENT)
		rond.name = "RechercheRecruteur_%d" % k
		var mots := Array(str(m.nom).split(" ", false))
		var ini := "".join(PackedStringArray(mots.map(func(w: String): return w.substr(0, 1)))).substr(0, 2).to_upper()
		D.text(rond, 25, 33, ini, 20, Charte.ENCRE if affecte else Charte.IVOIRE_2, 800, 50, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(parent, x + dx + 60, y + 22, str(m.nom), 19, Charte.IVOIRE if affecte else Charte.IVOIRE_2, 700, large).mouse_filter = Control.MOUSE_FILTER_IGNORE
		D.text(parent, x + dx + 60, y + 46, "Affecté" if affecte else "Libre", 15, Charte.MORAL if affecte else Charte.IVOIRE_3, 700, large).mouse_filter = Control.MOUSE_FILTER_IGNORE
		dx += maxf(280.0, 60.0 + large + 10.0)
		Pieces.rendre_cliquable(rond, Vector2(50, 50), func():
			var liste: Array = affectes.duplicate()
			if id in liste: liste.erase(id)
			else: liste.append(id)
			_changer(app, page, "recruteurs", liste), "RechercheRecruteurChoisir_%d" % k, str(m.nom), "", Charte.RAYON_PILULE)

## Pied : priorité, recruteurs, recherches en cours, nombre de joueurs observés qui collent, action en pilule claire.
static func _pied(app: Control, page: Control, fond: Control, e: Dictionary) -> void:
	var x := 620.0
	for p: Array in PRIORITES:
		var actif: bool = str(e.priorite) == str(p[0])
		var w := Pieces.pastille(fond, x, 944, str(p[1]), str(p[3]), "RecherchePriorite_" + str(p[0]), "", Charte.ENCRE if actif else p[2], p[2] if actif else Charte.PANNEAU_3)
		var id := str(p[0])
		_cible(Pieces.rendre_cliquable(fond.get_node("RecherchePriorite_" + id), Vector2(w, 34), func(): _changer(app, page, "priorite", id), "RecherchePrioriteChoisir_" + id, str(p[1]), "", Charte.RAYON_PILULE))
		x += w + 10
	_recruteurs(app, page, fond, x + 30, 936)
	# Recherches en cours : poste + semaines restantes, couleur de la priorité.
	var xm := 620.0
	var en_cours: Array = _donnees(app).get("missions", [])
	for k in mini(en_cours.size(), 4):
		var mis: Dictionary = en_cours[k]
		var n := int(mis.get("maillot", 0))
		var couleur: Color = Charte.MORAL
		for p: Array in PRIORITES:
			if str(p[0]) == str(mis.get("priorite", "")): couleur = p[2]
		var sigle := str(Roles.POSTE.get(str(Roles.FAMILLE[n - 1]), "")) if n >= 1 and n <= 15 else "?"
		var mot := "%s · %d sem." % [sigle, int(mis.get("remaining", 0))] if str(mis.get("status", "")) == "active" else "%s · en file" % sigle
		xm += Pieces.pastille(fond, xm, 1018, mot, "renew" if str(mis.get("priorite", "")) == "continue" else "search", "RechercheEnCours_%d" % k, "", couleur) + 10
	Pieces.pastille(fond, xm, 1018, "%d observés" % pistes(app, e).size(), "people", "RecherchePistesCompte", "", Charte.IVOIRE_2)
	var b := _pilule_action(fond, Rect2(1610, 1006, 480, 52), "Envoyer le recruteur · 5 000 €", "search", Charte.REPOS, _envoyer.bind(app, e, fond), "RechercheLancer")
	b.tooltip_text = "5 000 € · le recruteur part chercher ce profil"
	b.disabled = int(e.poste) < 0 or not bool(_donnees(app).get("disponible", false)) or app.has_meta(ENVOI_EN_COURS) or _mission_en_cours(app, e)
	if deja_envoyee(app, e): _desarmer(b)
