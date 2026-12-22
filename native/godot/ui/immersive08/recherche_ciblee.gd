extends RefCounted
## Recherche ciblée (revue FM27, idée 26 ; fenêtre dessinée, maquette C choisie par Léo le 08/12/2026) : une seule page pour confier au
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
const Ferme = preload("res://ui/ferme.gd")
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

## Signature d'une recherche « comme FM » : deux sauvegardes peuvent donner le même identifiant « recherche-N ».
static func _signature(r: Dictionary) -> String:
	return "%s|%s|%d|%s" % [str(r.get("id", "")), str(r.get("envoi", "")), int(r.get("maillot", 0)), JSON.stringify(r.get("criteres", {}))]

## Recherches non terminées du moteur (rechercheCiblee.recherches).
static func _actives(donnees: Variant) -> Array:
	if not donnees is Dictionary: return []
	return (donnees as Dictionary).get("recherches", []).filter(func(r: Variant): return r is Dictionary and str(r.get("statut", "")) != "terminee")

## Tout ce qui est en cours ou en file, sous une même forme : anciennes missions et recherches « comme FM ».
static func _missions(donnees: Variant) -> Array:
	if not donnees is Dictionary: return []
	var out: Array = (donnees as Dictionary).get("missions", []).duplicate()
	for r: Dictionary in _actives(donnees):
		var semaine: Dictionary = r.get("semaine", {})
		out.append({"id": str(r.id), "rechercheId": _signature(r), "status": "active" if str(r.statut) == "en-cours" else "queued",
			"remaining": maxi(0, int(semaine.get("total", 0)) - int(semaine.get("faite", 0))), "maillot": int(r.get("maillot", 0)),
			"role": str(r.get("role", "")), "priorite": str(r.get("priorite", "")), "cycle": int(r.get("cycle", 1))})
	return out

## Missions portant leurs critères (`cible`), pour la garde d'envoi et les vignettes des recruteurs.
static func _ciblees(app: Control) -> Array:
	var out: Array = []
	var recrutement: Variant = app.model.get("decisions", {}).get("recruitment")
	if recrutement is Dictionary: out.append_array(recrutement.get("missions", []))
	for r: Dictionary in _actives(_donnees(app)):
		var c: Dictionary = r.get("criteres", {})
		out.append({"id": str(r.id), "status": "active", "maxAge": int(c.get("maxAge", 0)), "budget": int(c.get("budget", -1)),
			"cible": {"position": int(r.get("maillot", 0)), "role": str(r.get("role", "")), "priority": str(r.get("priorite", "")),
				"minAge": int(c.get("minAge", 0)), "minNote": int(c.get("minNote", 0)), "minPotential": int(c.get("minPotential", 0)), "scouts": c.get("scouts", [])}})
	return out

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
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, Charte.ENCRE)
	b.add_theme_color_override("font_disabled_color", Color(couleur, .6))
	b.icon = C.icon_texture(icone, Charte.ENCRE)
	b.add_theme_constant_override("icon_max_width", C.px(22))
	b.add_theme_constant_override("h_separation", C.px(10))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, .45))
	var fond := couleur
	for etat in ["normal", "hover", "pressed", "disabled", "focus"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(999)
		st.anti_aliasing = true
		st.content_margin_left = C.px(18)
		st.content_margin_right = C.px(18)
		st.bg_color = fond.lerp(Charte.IVOIRE, .12) if etat in ["hover", "pressed"] else Charte.PANNEAU_3.lerp(couleur, .16) if etat == "disabled" else fond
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
	for mission: Dictionary in _missions(_donnees(app)):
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
	app.set_meta(ENVOI_EN_COURS, {"brouillon_id": e.brouillon_id, "recherche_id": recherche_id,
		"avant": _actives(_donnees(app)).map(func(r: Dictionary): return _signature(r))})
	var accepte: bool = app._command("scout_mission", payload)
	if not accepte and not app.get_meta(ENVOI_EN_COURS, {}).get("interrompu", false): app.remove_meta(ENVOI_EN_COURS)
	return accepte

static func apres_reponse(app: Control, ok: bool, model: Dictionary = {}) -> void:
	if not app.has_meta(ENVOI_EN_COURS): return
	if ok:
		var envoi: Dictionary = app.get_meta(ENVOI_EN_COURS)
		var brouillons: Dictionary = app.get_meta(BROUILLONS)
		# Les associations périmées ne sont plus utiles, même si on revient à un ancien brouillon.
		var donnees: Variant = model.get("clubLife", {}).get("rechercheCiblee")
		var en_cours: Array = _missions(donnees)
		var recherches: Array = en_cours.map(func(mission: Dictionary): return mission.rechercheId)
		var suivies: Dictionary = brouillons.missions
		for cle: Variant in suivies.keys():
			if suivies[cle] not in recherches: suivies.erase(cle)
		if envoi.recherche_id in recherches: suivies[envoi.brouillon_id] = envoi.recherche_id
		else:
			# Le moteur numérote lui-même les recherches « comme FM » : la nouvelle est celle qui n'existait pas à l'envoi.
			for r: Dictionary in _actives(donnees):
				if _signature(r) in envoi.get("avant", []): continue
				suivies[envoi.brouillon_id] = _signature(r)
				break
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
	for mission: Variant in _ciblees(app):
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

# --- Fenêtre (maquette C choisie par Léo le 08/12/2026 : tout est dessiné) --------------------------------------------

const LARGEUR := 2080.0
const HAUTEUR := 1140.0
## Lettres des échelles, dans l'ordre de SEUILS : [lettre affichée, indice de couleur dans Notation].
const BARRES := [["E", 1], ["D", 4], ["C", 7], ["B", 10], ["A", 13], ["S", 16]]
## Ordre des crans du curseur d'âge (indices de AGES) : « Tous » au bout.
const CRANS_AGE := [1, 2, 3, 4, 0]

static func _rendre(app: Control, page: Control) -> void:
	var e := _etat(app)
	var fond := Fenetre.ouvrir(page, NOM, "RECHERCHE CIBLÉE", "search", LARGEUR, HAUTEUR, func():
		e.ouverte = false
		app.management_ui.erase(CLE_PLAN))
	_entete(app, page, fond, e)
	_terrain(app, page, fond, Rect2(36, 100, 590, 640), e)
	_roles(app, page, fond, e)
	_echelle(app, page, fond, e, "note_l", "NOTE AU POSTE · AU MOINS", 661)
	_echelle(app, page, fond, e, "pot_l", "POTENTIEL · AU MOINS", 1369)
	var ages: Array = CRANS_AGE.map(func(k: int): return str(AGES[k][2]))
	_curseur(app, page, fond, "age", "ÂGE", Rect2(661, 268, 671, 110), CRANS_AGE, ages, int(e.age), str(AGES[int(e.age)][2]), Charte.MORAL, false)
	var sommes: Array = INDEMNITES.map(func(a: Array): return str(a[1]))
	sommes[sommes.size() - 1] = "∞"
	_curseur(app, page, fond, "indemnite", "INDEMNITÉ MAX.", Rect2(1369, 268, 671, 110), range(INDEMNITES.size()), sommes, int(e.indemnite), str(INDEMNITES[int(e.indemnite)][1]), Charte.INTENSIF, true)
	_liste(app, fond, e)
	_pied(app, page, fond, e)

## Pastille du profil cherché (ou du besoin venu du Planificateur) après le titre ; liens à droite.
static func _entete(app: Control, page: Control, fond: Control, e: Dictionary) -> void:
	var titre := fond.get_node(NOM + "Titre") as Label
	var x := 70.0 + titre.get_theme_font("font").get_string_size(titre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, titre.get_theme_font_size("font_size")).x / C.density + 24.0
	if e.has("besoin"): _besoin(fond, e.besoin, x)
	elif int(e.poste) >= 0:
		var profil := str(Plan.POSTES[int(e.poste)].nom)
		for r: Array in Roles.roles_famille(_famille_role(e)):
			if str(r[0]) == str(e.role): profil += " · " + str(r[2])
		Pieces.pastille(fond, x, 26, profil.to_upper(), "", "RechercheProfil", "", Charte.ENCRE, Charte.IVOIRE)
	var rapports: int = (app.model.get("decisions", {}).get("recruitment", {}).get("reports", []) as Array).size()
	var droite := LARGEUR - 90.0
	var liens := [["Rapports %d →" % rapports, "RechercheRapports", _vers_rapports.bind(app, e)], ["Marché entre clubs →", "RechercheInterclub", _vers_interclub.bind(app, e)]]
	# Avec un besoin affiché, l'en-tête est déjà plein : les deux liens restent au Recrutement.
	if e.has("besoin"): return
	for lien: Array in liens:
		var w := Pieces.largeur_pastille(str(lien[0]))
		droite -= w
		_bouton(fond, Rect2(droite, 24, w, 38), str(lien[0]), str(lien[1]), false, Charte.IVOIRE, lien[2], 18, "", false)
		droite -= 12.0

static func _quitter(app: Control, e: Dictionary) -> void:
	e.ouverte = false
	app.management_ui.erase(CLE_PLAN)

static func _vers_rapports(app: Control, e: Dictionary) -> void:
	_quitter(app, e)
	var etat: Dictionary = app.management_ui.market
	etat.immersive_tab = 3
	etat.navigation_id = ""
	etat.source = ""
	etat.followed = false
	etat.page = 0
	app._render(false)

static func _vers_interclub(app: Control, e: Dictionary) -> void:
	_quitter(app, e)
	load("res://ui/immersive08/recruitment_pages.gd").ouvrir(app, "interclub")

## Pilule cliquable : pleine quand elle est retenue, à contour sinon (`bord` faux : lien sans contour).
static func _bouton(parent: Control, zone: Rect2, texte: String, nom: String, actif: bool, couleur: Color, action: Callable, taille: int = 18, icone: String = "", bord: bool = true) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = texte
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.font(700))
	b.add_theme_font_size_override("font_size", C.font_px(taille))
	var encre: Color = Charte.ENCRE if actif else couleur
	for etat in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(etat, encre)
	if not icone.is_empty():
		b.icon = C.icon_texture(icone, encre)
		b.add_theme_constant_override("icon_max_width", C.px(18))
		b.add_theme_constant_override("h_separation", C.px(6))
	for etat in ["normal", "hover", "pressed", "focus"]:
		var st := StyleBoxFlat.new()
		st.set_corner_radius_all(999)
		st.anti_aliasing = true
		st.content_margin_left = C.px(6)
		st.content_margin_right = C.px(6)
		st.bg_color = couleur if actif else Color(Charte.IVOIRE, .1) if etat in ["hover", "pressed"] else Color.TRANSPARENT
		if bord and not actif:
			st.border_color = Color(couleur, .35)
			st.set_border_width_all(maxi(1, C.px(1)))
		if etat == "focus":
			st.bg_color = Color.TRANSPARENT
			st.border_color = Charte.IVOIRE
			st.set_border_width_all(maxi(1, C.px(2)))
		b.add_theme_stylebox_override(etat, st)
	b.accessibility_name = texte
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, Rect2(zone.position.x, zone.position.y + (zone.size.y - C.reach(zone.size.y)) / 2.0, zone.size.x, C.reach(zone.size.y)))
	return b

## Le besoin décrit le poste provenant du Planificateur, même si le manager affine ensuite ses critères.
static func _besoin(fond: Control, besoin: Dictionary, x: float) -> void:
	var couverture := int(besoin.couverture)
	var cible := int(besoin.cible)
	var futur := int(besoin.decalage) > 0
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

## Cercle pointillé « poste à renforcer ».
static func _pointilles(parent: Control, centre: Vector2, rayon: float, nom: String) -> void:
	var cercle := Control.new()
	cercle.name = nom
	cercle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(cercle)
	D.place(cercle, Rect2(centre - Vector2(rayon, rayon), Vector2(rayon, rayon) * 2.0))
	cercle.draw.connect(func():
		var r := cercle.size.x / 2.0
		var traits := 22 if rayon > 20.0 else 8
		for k in traits:
			var a := TAU * k / traits
			cercle.draw_arc(Vector2(r, r), r - 1.5, a, a + TAU / traits * .55, 6, Charte.PERTE, maxf(1.5, C.px(3)), true))

## Terrain des 11 postes (paires regroupées) en ronds : anneau et lettre = notre meilleur ; pointillés = poste à renforcer
## (moins de deux joueurs naturels ou confirmés par maillot, comme le Planificateur).
static func _terrain(app: Control, page: Control, fond: Control, zone: Rect2, e: Dictionary) -> void:
	var pelouse := D.rect(fond, zone, Color("1f5236"), 12)
	pelouse.name = "RechercheTerrain"
	for k in 6:
		if k % 2 == 1: D.rect(pelouse, Rect2(0, zone.size.y * k / 6.0, zone.size.x, zone.size.y / 6.0), Color(Charte.IVOIRE, .04))
	D.line(pelouse, Vector2(0, zone.size.y * .5), Vector2(zone.size.x, zone.size.y * .5), Color(Charte.IVOIRE, .35), 2)
	var projection := Plan.projection(app.model, 0)
	var rangs := [104.0, 232.0, 372.0, 524.0]
	for i in Plan.POSTES.size():
		var poste: Dictionary = Plan.POSTES[i]
		var b: Vector2 = poste.b
		var choisi := i == int(e.poste)
		var d := 106.0 if choisi else 90.0
		var centre := Vector2(106.0 + b.x * (zone.size.x - 212.0), rangs[int(b.y)])
		var nous := _meilleur_chez_nous(app, int(poste.n[0]))
		var rang := Notation.rang_lettre(nous)
		var teinte: Color = Notation.couleur(int(round(rang))) if rang >= 0.0 else Charte.IVOIRE_3
		var rond := D.rect(pelouse, Rect2(centre - Vector2(d, d) / 2.0, Vector2(d, d)), Charte.IVOIRE if choisi else Color(Charte.NOIR_PANNEAU, .92), 999, teinte)
		rond.name = "RecherchePoste_%d" % i
		var style := rond.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		style.set_border_width_all(maxi(2, C.px(5)))
		rond.add_theme_stylebox_override("panel", style)
		var sigle := D.text(rond, d / 2.0, d * .52, str(poste.sigle), 28, Charte.ENCRE if choisi else Charte.IVOIRE, 800, d, HORIZONTAL_ALIGNMENT_CENTER)
		sigle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if rang >= 0.0:
			var lettre := D.text(rond, d / 2.0, d * .8, Notation.texte_lettre(int(round(rang))), 19, Charte.ENCRE if choisi else teinte, 800, d, HORIZONTAL_ALIGNMENT_CENTER)
			lettre.name = "RecherchePosteNous_%d" % i
			lettre.set_meta("lettre", lettre.text)
			lettre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ordre: Dictionary = Plan.ordre(projection, i)
		if Plan.profondeur(ordre) < int(ordre.titulaires) * 2: _pointilles(pelouse, centre, d / 2.0 + 11.0, "RecherchePosteRenforcer_%d" % i)
		var index := i
		Pieces.rendre_cliquable(rond, Vector2(d, d), func():
			if int(e.poste) != index or not str(e.role).is_empty(): _nouveau_brouillon(app, e)
			e.poste = index
			e.role = ""
			_rendre(app, page), "RecherchePosteChoisir_%d" % i, str(poste.nom), "", Charte.RAYON_PILULE)
	_pointilles(fond, Vector2(47, 838), 11.0, "RechercheLegendeRenforcer")
	var a_renforcer := D.text(fond, 66, 845, "POSTE À RENFORCER", 16, Charte.IVOIRE_3, 700, 230)
	a_renforcer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	D.text(fond, 320, 845, "LETTRE = NOTRE MEILLEUR", 16, Charte.IVOIRE_3, 700, 300)

## Rôles du poste en pilules sous le terrain (clic = choisi).
static func _roles(app: Control, page: Control, fond: Control, e: Dictionary) -> void:
	var roles: Array = [["", "", "Tous"]]
	if int(e.poste) >= 0: roles += Roles.roles_famille(_famille_role(e))
	var par_rang := mini(roles.size(), 4)
	var w := (590.0 - (par_rang - 1) * 10.0) / par_rang
	for k in roles.size():
		var r: Array = roles[k]
		var id := str(r[0])
		var b := _bouton(fond, Rect2(36 + (k % par_rang) * (w + 10.0), 756 + (k / par_rang) * _pas(44.0), w, 42), str(r[2]), "RechercheRoleChoisir_%d" % k,
			str(e.role) == id, Charte.IVOIRE, _changer.bind(app, page, "role", id), 18)
		if id.is_empty(): b.accessibility_name = "Tous les rôles"
		b.tooltip_text = b.accessibility_name if par_rang == 4 else ""

## Échelle de lettres : une marche par seuil ; les marches à partir du seuil sont en couleur (clic = « au moins »).
static func _echelle(app: Control, page: Control, fond: Control, e: Dictionary, cle: String, titre: String, x: float) -> void:
	D.text(fond, x, 122, titre, 16, Charte.IVOIRE_3, 700, 420)
	var retenu := int(e.get(cle, -1))
	for k in BARRES.size():
		var h := 42.0 + k * 13.0
		var couvert: bool = retenu < 0 or int(SEUILS[k]) >= retenu
		var teinte: Color = Notation.couleur(int(BARRES[k][1])) if couvert else Charte.PANNEAU_3
		var marche := D.rect(fond, Rect2(x + k * 90.0, 250.0 - h, 84, h), teinte, Charte.RAYON_PETIT)
		marche.name = "RechercheCritere_%s_%d" % [cle, k]
		marche.set_meta("couvert", couvert)
		var mot := D.text(marche, 42, 28, str(BARRES[k][0]), 22, Charte.ENCRE if couvert else Charte.IVOIRE_3, 800, 84, HORIZONTAL_ALIGNMENT_CENTER)
		mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var valeur: int = SEUILS[k]
		var libelle := "Tout niveau" if valeur < 0 else "Au moins " + Notation.texte_lettre(valeur)
		# Zone cliquable sur toute la hauteur de l'échelle : les petites marches restent faciles à viser.
		var zone := D.rect(fond, Rect2(x + k * 90.0, 140, 84, 110), Color.TRANSPARENT)
		Pieces.rendre_cliquable(zone, Vector2(84, 110), _changer.bind(app, page, cle, valeur), "RechercheCritere_%sChoisir_%d" % [cle, k], libelle, libelle, Charte.RAYON_PETIT)

## Curseur à crans : un clic sur une valeur la choisit, la poignée se tire aussi (appliquée au relâcher).
## `valeurs[i]` est le critère du cran i ; `plafond` : la piste se remplit depuis la gauche (indemnité maximale).
static func _curseur(app: Control, page: Control, fond: Control, cle: String, titre: String, zone: Rect2, valeurs: Array, mots: Array, retenu: int, texte: String, couleur: Color, plafond: bool) -> void:
	var x := zone.position.x
	var y := zone.position.y
	var w := zone.size.x
	D.text(fond, x, y + 20, titre, 16, Charte.IVOIRE_3, 700, 260)
	D.text(fond, x + w, y + 22, texte.to_upper(), 20, couleur, 800, 260, HORIZONTAL_ALIGNMENT_RIGHT).name = "RechercheValeur_" + cle
	var pas := (w - 60.0) / (valeurs.size() - 1)
	var rang := maxi(0, valeurs.find(retenu))
	D.rect(fond, Rect2(x, y + 54, w, 12), Charte.PANNEAU_3, 999)
	var debut := x
	var fin := x + 30.0 + rang * pas
	if not plafond:
		# Tranche d'âge : seule la tranche autour de la poignée est pleine ; « Tous » remplit la piste.
		if retenu == 0: fin = x + w
		else:
			debut = fin - pas / 2.0
			fin += pas / 2.0
	var plein := D.rect(fond, Rect2(debut, y + 54, maxf(12.0, fin - debut), 12), couleur, 999)
	plein.name = "RechercheRemplissage_" + cle
	var poignee := D.rect(fond, Rect2(x + 30.0 + rang * pas - 16, y + 44, 32, 32), Charte.IVOIRE, 999, couleur)
	poignee.name = "RecherchePoignee_" + cle
	var style := poignee.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.set_border_width_all(maxi(2, C.px(5)))
	poignee.add_theme_stylebox_override("panel", style)
	poignee.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var piste := Control.new()
	piste.name = "RechercheCurseur_" + cle
	piste.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	fond.add_child(piste)
	D.place(piste, Rect2(x, y + 40, w, 40))
	var tire := [false]
	piste.gui_input.connect(func(ev: InputEvent):
		var bouton := ev as InputEventMouseButton
		var bouge := ev as InputEventMouseMotion
		if bouton != null and bouton.button_index == MOUSE_BUTTON_LEFT: tire[0] = bouton.pressed
		elif bouge == null or not tire[0]: return
		var local: float = (ev as InputEventMouse).position.x / maxf(1.0, piste.size.x) * w
		var vise := clampi(roundi((local - 30.0) / pas), 0, valeurs.size() - 1)
		poignee.position.x = (x + 30.0 + vise * pas - 16) * C.density
		if bouton != null and not bouton.pressed: _changer.call_deferred(app, page, cle, valeurs[vise]))
	for k in valeurs.size():
		var large := minf(pas, 130.0)
		var gauche := clampf(x + 30.0 + k * pas - large / 2.0, x, x + w - large)
		var b := _bouton(fond, Rect2(gauche, y + 80, large, 30), str(mots[k]), "RechercheCritere_%sChoisir_%d" % [cle, int(valeurs[k])], false,
			couleur if k == rang else Charte.IVOIRE_3, _changer.bind(app, page, cle, valeurs[k]), 15, "", false)
		b.set_meta("retenu", k == rang)

## Liste des joueurs déjà observés qui passent : visage, nom, club (Libre en vert), âge, note au poste + familiarité,
## note du rôle choisi, potentiel, indemnité. Clic sur la ligne ou « Dossier » = sa fiche. Elle défile au-delà de 8.
static func _liste(app: Control, fond: Control, e: Dictionary) -> void:
	var trouves := pistes(app, e)
	D.text(fond, 661, 412, "DÉJÀ OBSERVÉS", 16, Charte.IVOIRE_3, 700, 300)
	D.text(fond, 2040, 412, str(trouves.size()), 22, Charte.IVOIRE, 800, 100, HORIZONTAL_ALIGNMENT_RIGHT).name = "RecherchePistesCompte"
	D.line(fond, Vector2(661, 424), Vector2(2040, 424), Color(Charte.IVOIRE, .1), 1)
	var cadre := ScrollContainer.new()
	cadre.name = "RecherchePistes"
	cadre.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	fond.add_child(cadre)
	D.place(cadre, Rect2(661, 428, 1379, 486))
	var h := 60.0
	var contenu := Control.new()
	contenu.custom_minimum_size = Vector2(0, C.px(h * trouves.size()))
	contenu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cadre.add_child(contenu)
	var role := str(e.role)
	for i in trouves.size():
		var t: Dictionary = trouves[i]
		var x: Dictionary = t.x
		var ligne := D.rect(contenu, Rect2(0, i * h, 1364, h - 2), Color.TRANSPARENT)
		ligne.name = "RecherchePiste_%d" % i
		D.line(ligne, Vector2(0, h - 2), Vector2(1364, h - 2), Color(Charte.IVOIRE, .08), 1)
		Visuel.portrait(ligne, Rect2(0, 7, 44, 44), {"id": x.get("id", ""), "name": x.get("nom", ""), "age": x.get("age", 0)}, Color.TRANSPARENT, true)
		var id := str(x.get("id", ""))
		var ouvrir := _ouvrir_joueur.bind(app, e, id)
		Pieces.rendre_cliquable(ligne, Vector2(1230, h - 2), ouvrir, "RecherchePisteOuvrir_%d" % i, str(x.get("nom", "")), "", Charte.RAYON_PETIT)
		D.text(ligne, 62, 37, str(x.get("nom", "")), 21, Charte.IVOIRE, 800, 490).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var club: Variant = x.get("club")
		if club is Dictionary: D.text(ligne, 560, 37, str(club.get("nom", "")), 19, Charte.IVOIRE_2, 600, 210).mouse_filter = Control.MOUSE_FILTER_IGNORE
		else: D.text(ligne, 560, 37, "Libre", 19, Charte.GAIN, 700, 210).name = "RecherchePisteLibre_%d" % i
		D.text(ligne, 780, 37, "%d ans" % int(x.get("age", 0)), 19, Charte.IVOIRE_2, 600, 80).mouse_filter = Control.MOUSE_FILTER_IGNORE
		Familiarite.poser_note(ligne, 862, 38, t.lettre, 24, 50, "RecherchePisteNote_%d" % i)
		Familiarite.poser(ligne, 924, 37, int(t.fam), 18, "RecherchePisteFam_%d" % i, false)
		if not role.is_empty() and Notation.rang_lettre(t.lettre_role) >= 0.0:
			Notation.pastille_note(ligne, 996, (h - 2) / 2.0, t.lettre_role, 34, "RecherchePisteRole_%d" % i)
		if Notation.rang_lettre(t.lettre_pot) >= 0.0: Notation.pastille_note(ligne, 1070, (h - 2) / 2.0, t.lettre_pot, 34, "RecherchePistePot_%d" % i)
		else: D.text(ligne, 1070, 37, "—", 20, Charte.IVOIRE_3, 800, 60)
		var gratuit := int(x.get("indemnite", 0)) <= 0
		D.text(ligne, 1232, 37, "Libre" if gratuit else _argent(int(x.get("indemnite", 0))), 20, Charte.GAIN if gratuit else Charte.INTENSIF, 700, 112, HORIZONTAL_ALIGNMENT_RIGHT).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bouton(ligne, Rect2(1250, 11, 112, 36), "Dossier →", "RechercheDossier_%d" % i, false, Charte.IVOIRE, ouvrir, 17)
	if trouves.is_empty():
		Pieces.pastille(fond, 700, 460, "0 joueur observé", "search", "RechercheAucune", "", Charte.IVOIRE_2)

## Notre joueur ou un dossier du marché : sa fiche ; sous contrat ailleurs : son dossier du marché entre clubs.
static func _ouvrir_joueur(app: Control, e: Dictionary, id: String) -> void:
	if not load("res://ui/immersive08/fiche_commune.gd").trouver(app, id).is_empty():
		app.selected_player = id
		app.navigation_controller.open_entity({"kind": "player", "id": id, "section": ""})
		return
	if not load("res://ui/prospect_profile.gd").target_available(app, "interclub", id): return
	_quitter(app, e)
	load("res://ui/immersive08/recruitment_pages.gd").ouvrir_dossier(app, "interclub", id)

## Mission ciblée qui occupe ce recruteur : [mission, poste, avancement] ou [] s'il est libre.
static func _mission_de(app: Control, id: String) -> Array:
	var cibles := {}
	for m: Variant in _ciblees(app):
		if m is Dictionary and m.get("cible") is Dictionary: cibles[str(m.get("id", ""))] = (m.cible as Dictionary).get("scouts", [])
	var attente: Array = []
	for mis: Dictionary in _missions(_donnees(app)):
		if id not in (cibles.get(str(mis.get("id", "")), []) as Array): continue
		var n := int(mis.get("maillot", 0))
		var poste := "?"
		for p: Dictionary in Plan.POSTES:
			if n in p.n: poste = str(p.sigle)
		var total := 0
		for prio: Dictionary in _donnees(app).get("priorites", []):
			if str(prio.get("id", "")) == str(mis.get("priorite", "")): total = int(prio.get("semaines", 0))
		if str(mis.get("status", "")) == "active": return [mis, poste, "%d/%d" % [maxi(0, total - int(mis.get("remaining", 0))), total]]
		if attente.is_empty(): attente = [mis, poste, "en file"]
	return attente

static func _couleur_priorite(id: String) -> Color:
	for p: Array in PRIORITES:
		if str(p[0]) == id: return p[2]
	return Charte.MORAL

## Fiche du recruteur dans le staff affiché (visage), sinon son nom seul.
static func _membre(app: Control, m: Dictionary) -> Dictionary:
	for equipe: Variant in app.model.get("staff", {}).get("teams", []):
		if not equipe is Dictionary: continue
		for membre: Variant in equipe.get("members", []):
			if membre is Dictionary and str(membre.get("id", "")) == str(m.id): return membre
	return {"id": str(m.id), "name": str(m.nom)}

## Recruteurs en vignettes : visage, nom, libre ou mission en cours ; bord clair = envoyé. Renvoie le bord droit.
static func _recruteurs(app: Control, page: Control, fond: Control, e: Dictionary, vues: Array) -> float:
	var gens := recruteurs(app)
	if gens.is_empty():
		return 661.0 + Pieces.pastille(fond, 661, 1040, "Aucun recruteur", "warning", "RechercheSansRecruteur", "", Charte.INTENSIF)
	var affectes := _affectes(app, e)
	# La priorité et « Envoyer » gardent leur place à droite : les vignettes se serrent dans le reste.
	var priorites := 0.0
	for p: Array in PRIORITES: priorites += Pieces.largeur_pastille(str(p[1]), str(p[3])) + 10.0
	var libre := 2040.0 - 661.0 - priorites - 14.0 - 14.0 - 300.0
	var w := clampf((libre - (gens.size() - 1) * 16.0) / gens.size(), 96.0, 200.0)
	var x := 661.0
	for k in gens.size():
		var m: Dictionary = gens[k]
		var id := str(m.id)
		var affecte: bool = id in affectes
		var carte := D.rect(fond, Rect2(x, 934, w, 176), Charte.PANNEAU_3.lerp(Charte.REPOS, .12) if affecte else Color(Charte.PANNEAU_3, .45), Charte.RAYON_CARTE, Charte.REPOS if affecte else Color(Charte.IVOIRE, .12))
		carte.name = "RechercheRecruteur_%d" % k
		var visage := D.rect(carte, Rect2(w / 2.0 - 38, 14, 76, 76), Charte.PANNEAU_2, 999)
		visage.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var personne := _membre(app, m).duplicate(true)
		personne.portraitRole = "staff"
		var image := G.portrait_lazy(0, maxi(1, C.px(76)), personne)
		image.name = "RechercheVisage_%d" % k
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.custom_minimum_size = Vector2.ZERO
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		visage.add_child(image)
		D.place(image, Rect2(0, 0, 76, 76))
		var mots := str(m.nom).split(" ", false)
		var court := str(m.nom)
		if mots.size() > 1: court = "%s. %s" % [mots[0].left(1), " ".join(mots.slice(1))]
		D.text(carte, w / 2.0, 118, court, 18, Charte.IVOIRE, 800, w - 12, HORIZONTAL_ALIGNMENT_CENTER).mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mission := _mission_de(app, id)
		var etat := "Libre" if mission.is_empty() else "%s · %s" % [mission[1], mission[2]]
		var teinte: Color = Charte.GAIN if mission.is_empty() else _couleur_priorite(str(mission[0].get("priorite", "")))
		var large := minf(w - 12.0, Pieces.largeur_pastille(etat, "", 15))
		var nom_etat := "RechercheEtat_%d" % k
		if not mission.is_empty():
			nom_etat = "RechercheEnCours_%d" % vues.size()
			vues.append(str(mission[0].get("id", "")))
		Pieces.pastille(carte, (w - large) / 2.0, 130, etat, "", nom_etat, "", teinte, Charte.PANNEAU_3, Callable(), 15)
		Pieces.rendre_cliquable(carte, Vector2(w, 176), func():
			var liste: Array = affectes.duplicate()
			if id in liste: liste.erase(id)
			else: liste.append(id)
			_changer(app, page, "recruteurs", liste), "RechercheRecruteurChoisir_%d" % k, str(m.nom), "", Charte.RAYON_CARTE)
		x += w + 16.0
	return x

## Pied : recruteurs en vignettes, priorité, gros « Envoyer » avec son coût.
static func _pied(app: Control, page: Control, fond: Control, e: Dictionary) -> void:
	var vues: Array = []
	var x := _recruteurs(app, page, fond, e, vues) + 14.0
	# Missions que personne ne porte à l'écran (file d'attente, club sans recruteur nommé) : en pilules.
	var xm := x
	for mis: Dictionary in _missions(_donnees(app)):
		if str(mis.get("id", "")) in vues or vues.size() >= 4: continue
		var n := int(mis.get("maillot", 0))
		var sigle := str(Roles.POSTE.get(str(Roles.FAMILLE[n - 1]), "")) if n >= 1 and n <= 15 else "?"
		var mot := "%s · %d sem." % [sigle, int(mis.get("remaining", 0))] if str(mis.get("status", "")) == "active" else "%s · en file" % sigle
		xm += Pieces.pastille(fond, xm, 950, mot, "search", "RechercheEnCours_%d" % vues.size(), "", _couleur_priorite(str(mis.get("priorite", ""))), Charte.PANNEAU_3, Callable(), 15) + 8.0
		vues.append(str(mis.get("id", "")))
	D.text(fond, x, 1050, "PRIORITÉ", 16, Charte.IVOIRE_3, 700, 160)
	for p: Array in PRIORITES:
		var id := str(p[0])
		var w := Pieces.largeur_pastille(str(p[1]), str(p[3]))
		_bouton(fond, Rect2(x, 1064, w, 46), str(p[1]), "RecherchePrioriteChoisir_" + id, str(e.priorite) == id, p[2], _changer.bind(app, page, "priorite", id), 18, str(p[3]))
		x += w + 10.0
	var gauche := maxf(x + 14.0, 1730.0)
	var b := _pilule_action(fond, Rect2(gauche, 1032, 2040.0 - gauche, 78), "Envoyer · 5 000 €", "search", Charte.REPOS, _envoyer.bind(app, e, fond), "RechercheLancer")
	b.tooltip_text = "5 000 € · le recruteur part chercher ce profil"
	# Service fermé (match en cours, saison finie, file de quatre missions, caisse sous 5 000 €) : cadenas et mot.
	var ferme: String = Ferme.periode(app)
	if ferme == "ferme": ferme = "complet" if int(_donnees(app).get("attente", 0)) >= 4 else "tresorerie"
	var en_cours: bool = app.has_meta(ENVOI_EN_COURS) or _mission_en_cours(app, e)
	Ferme.si(b, not bool(_donnees(app).get("disponible", false)) and not en_cours and not deja_envoyee(app, e), ferme)
	Ferme.occupe(b, int(e.poste) < 0 or en_cours)
	if deja_envoyee(app, e): _desarmer(b)
