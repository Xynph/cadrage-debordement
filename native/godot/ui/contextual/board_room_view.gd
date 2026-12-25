extends Control
## Le point avec la direction (rendez-vous obligatoire) : une discussion avec les cinq dirigeants, maquette validée par Léo
## le 07/12/2026 (captures\conseil-discussion-20261207, « avec le bouton Continuer à la fin en plus grand »). Remplace la
## salle 3D. Celui qui parle grandit (halo doré, bulle), les autres restent visibles, assombris, avec leur humeur en
## pastille et leur réaction au-dessus de la tête ; la dernière réponse du manager reste écrite sous la bulle ; la feuille
## de la saison se remplit à droite puis devient la conclusion, avec un grand « Continuer ».
## Un clic choisit et valide : chaque réponse qui décide passe par une commande déjà enregistrée du moteur
## (club_board_priority, club_board_objective, club_board_project, puis club_meeting_ack ou club_meeting_continue) ; les
## répliques, réactions et humeurs (board_discussion.gd) ne sont que de l'affichage. Toile à la mesure de la maquette
## (1920 × 1080) mise à l'échelle de l'écran : rien ne défile à 1280 × 720, 1920 × 1080 ni 2560 × 1440.
const SemaineDate = preload("res://ui/semaine_date.gd")
const LF = preload("res://ui/libelles_finance.gd")
const Charte = preload("res://ui/charte.gd")
const SeasonLabel = preload("res://ui/season_label.gd")
const V = preload("res://ui/contextual/board_room_visuels.gd")
const D = preload("res://ui/contextual/board_discussion.gd")
const Outils = preload("res://ui/contextual/recap_saison_outils.gd")
const C = preload("res://ui/immersive08/components.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/pastilles_club.gd")
const TV = preload("res://ui/contextual/training_visuels.gd")
const Ferme = preload("res://ui/ferme.gd")
const PRIORITIES = {"performance":"Résultats","stabilite":"Stabilité","finances":"Finances","effectif":"Effectif"}
const TYPES = {"wins":"Victoires","points":"Points","rank":"Place au classement","cash":"Trésorerie"}
const PHOTO := "res://art/immersive08/analysis-room.png"
const LARGEUR := 1920.0
const HAUTEUR := 1080.0
const BARLOW = Charte.TITRE_EXTRA
const BARLOW_GRAS = Charte.TITRE_GRAS
const DM = Charte.TEXTE

var director: Node
var app: Control
var model: Dictionary = {}
var meeting_data: Dictionary = {}
var ui: Control
var toile: Control
var o: Outils
var _compacte := false
var _fingerprint := ""
var _local_notice := ""
# État de la discussion (affichage seul), propre au rendez-vous ouvert.
var _rdv := ""
var _etapes: Array = []
var _noeud := "cap"
var _ctx: Dictionary = {}
var _humeurs: Dictionary = {}
var _echos: Dictionary = {}
var _toi := ""
var _choix: Dictionary = {}
var _envoi: Dictionary = {}
var _continuer_apres_ack := false

func _ready() -> void:
	name = "ContextualBoardRoom"
	app = director.app
	get_viewport().size_changed.connect(_taille_changee)

func _taille_changee() -> void:
	_fingerprint = ""
	if not model.is_empty(): update_frame(model, meeting_data)

func update_frame(value: Dictionary, data: Dictionary = {}) -> void:
	model = value
	meeting_data = data.duplicate(true)
	if app == null: app = director.app
	var id := str(meeting_data.get("meetingId", ""))
	if _ctx.is_empty() or id != _rdv: _ouvrir(id)
	if not app.waiting: _reponse_du_moteur()
	var fingerprint := JSON.stringify([model.get("club", {}), model.get("meta", {}).get("trust"), model.get("live"), _strategie(), meeting_data, app.waiting,
		app.last_error, _local_notice, _noeud, _humeurs, _echos, _toi, _choix, _envoi.get("id", ""), get_viewport_rect().size])
	if fingerprint == _fingerprint: return
	_fingerprint = fingerprint
	_draw_page()

## Nouveau rendez-vous : étapes, dirigeants et humeurs fixés à l'ouverture. Un rendez-vous dont la priorité est déjà
## enregistrée (reprise après un redémarrage) revient à la première décision qui manque, sinon à sa feuille.
func _ouvrir(id: String) -> void:
	_rdv = id
	_etapes = D.etapes(model)
	_ctx = D.contexte(model, meeting_data)
	_humeurs = D.humeurs_initiales(model, _ctx.gens)
	_echos = {}
	_toi = ""
	_choix = {}
	_envoi = {}
	_continuer_apres_ack = false
	_local_notice = ""
	_noeud = _etape_de_reprise() if bool(meeting_data.get("completed", false)) else "cap"

## Trésorerie et Victoires sans jalon, puis Organisation si aucun projet n'est encore payé ; sinon la feuille.
func _etape_de_reprise() -> String:
	for cle: String in _etapes:
		if cle in ["cash", "wins"] or (cle == "proj" and _projets_payes().is_empty()): return cle
	return "fin"

func _projets_payes() -> Array:
	var out: Array = []
	for p: Variant in _board().get("projectOptions", []):
		if p is Dictionary and bool(p.get("used", false)) and D.PROJETS.has(str(p.get("id", ""))): out.append(p)
	return out

func _strategie() -> Dictionary:
	return D.strategie(model)

## Stratégie actuelle du moteur, si une décision est possible dans ce contexte ; {} sinon.
func _current_strategy() -> Dictionary:
	if app == null or app.waiting: return {}
	var current: Dictionary = D.strategie(app.model)
	if current.get("context", {}) != _strategie().get("context", {}) or app.model.get("club", {}).get("id") != model.get("club", {}).get("id"): return {}
	if app.model.get("live") is Dictionary or app.model.get("meta", {}).get("phase") == "ended" or not current.get("available", false): return {}
	return current

func _scene() -> Dictionary:
	var active: Variant = app.model.get("clubLife", {}).get("clubMeetings", {}).get("scene") if app != null else null
	return active if active is Dictionary and str(active.get("id", "")) == _rdv and active.get("kind") == "board" else {}

func _ack_available() -> bool:
	if app == null or app.waiting or meeting_data.get("completed", false) or not meeting_data.get("ackAllowed", false): return false
	var scene := _scene()
	return not scene.is_empty() and not scene.get("completed", false) and scene.get("ackAllowed", false)

func _termine() -> bool:
	return bool(meeting_data.get("completed", false))

# --- Réponses ------------------------------------------------------------------------------------------------------

func _noeud_courant() -> Dictionary:
	return D.noeud(_noeud, _ctx)

## Un clic choisit et valide. Une réponse qui décide part au moteur ; la suite (réactions, étape suivante) attend sa
## réponse. Une réponse d'affichage seul avance tout de suite.
func choisir(i: int) -> void:
	if app == null or app.waiting or not _envoi.is_empty(): return
	var n := _noeud_courant()
	var reps: Array = n.get("reponses", [])
	if i < 0 or i >= reps.size(): return
	var r: Dictionary = reps[i]
	if not bool(r.get("actif", true)): return
	_local_notice = ""
	var action := str(r.get("action", ""))
	if action in ["", "noeud"]:
		_appliquer(r)
		update_frame(model, meeting_data)
		return
	var current := _current_strategy()
	if current.is_empty():
		# Plus de décision possible ici (contexte changé) : la discussion suit, « Continuer » confirmera les priorités.
		if action == "priority": _appliquer(r)
		else: _local_notice = "Décision indisponible pour le moment."
		_fingerprint = ""
		update_frame(model, meeting_data)
		return
	var context: Dictionary = current.context.duplicate(true)
	_envoi = r.duplicate(true)
	match action:
		"priority": director.command("club_board_priority", {"context": context, "key": str(r.key)})
		"objective": director.command("club_board_objective", {"context": context, "type": str(r.type), "target": float(r.target), "deadline": int(r.deadline)})
		"project": director.command("club_board_project", {"context": context, "kind": str(r.kind), "confirmed": true})
	if not app.waiting and app.last_error != "": _envoi = {}
	_fingerprint = ""
	update_frame(app.model, meeting_data)

## Réponse du moteur à la décision envoyée : acceptée (son effet est dans la projection) → réactions et suite ; refusée →
## la question reste posée, le refus s'affiche.
func _reponse_du_moteur() -> void:
	if _continuer_apres_ack and _termine():
		_continuer_apres_ack = false
		director.close_room.call_deferred()
	if _envoi.is_empty(): return
	if _accepte(_envoi):
		var r := _envoi
		_envoi = {}
		_appliquer(r)
	elif str(app.last_error) != "":
		_envoi = {}

func _accepte(r: Dictionary) -> bool:
	match str(r.get("action", "")):
		"priority": return str(_strategie().get("board", {}).get("priority", "")) == str(r.key) and (_termine() or not _scene().is_empty() and bool(_scene().get("completed", false)))
		"objective":
			var o2 := D.objectif(model, str(r.type))
			return not o2.is_empty() and is_equal_approx(float(o2.get("target", -1)), float(r.target)) and int(o2.get("deadline", -1)) == int(r.deadline)
		"project":
			for p: Variant in _strategie().get("board", {}).get("projectOptions", []):
				if p is Dictionary and str(p.get("id", "")) == str(r.kind): return bool(p.get("used", false))
	return false

func _appliquer(r: Dictionary) -> void:
	_echos = {}
	for reac: Array in r.get("reactions", []):
		_echos[str(reac[0])] = str(reac[1])
		_humeurs[str(reac[0])] = str(reac[2])
	for k: String in r.get("humeurs", {}): _humeurs[k] = str(r.humeurs[k])
	_toi = str(r.get("texte", ""))
	match _noeud:
		"prio": _choix["prio"] = str(r.get("key", r.get("id", "")))
		"proj": _choix["proj"] = str(r.get("kind", "aucun")) if str(r.get("action", "")) == "project" else "aucun"
		"cap": _choix["cap"] = str(r.get("id", ""))
	_noeud = str(r.aller) if str(r.get("action", "")) == "noeud" else D.suivante(_etapes, _noeud)
	_fingerprint = ""

## Le grand « Continuer » de la feuille : rendez-vous décidé → on le clôt ; sinon (aucune décision envoyée) il confirme
## d'abord les priorités actuelles, puis le clôt dès que le moteur a répondu.
func _continuer() -> void:
	if app == null or app.waiting: return
	if _termine():
		director.close_room()
	elif _ack_available():
		_continuer_apres_ack = true
		director.command("club_meeting_ack", {"meetingId": _rdv})

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo: return
	if V.PetiteFenetre.ouverte(get_tree()) != null: return
	var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if _noeud == "fin" and code in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_continuer()
	elif _noeud != "fin" and code >= KEY_1 and code <= KEY_9:
		get_viewport().set_input_as_handled()
		choisir(code - KEY_1)

# --- Petites fenêtres ----------------------------------------------------------------------------------------------

func _board() -> Dictionary: return _strategie().get("board", {})
func _finance() -> Dictionary: return preload("res://ui/immersive08/projection.gd").finance_affichee(model, _strategie().get("finance", {}))

func _fenetre_confiance() -> void:
	V.fenetre(ui, "Confiance de la direction", "rating", Charte.CONFIANCE, V.contenu_confiance(model.get("meta", {}).get("trust"), _board(), PRIORITIES))
func _fenetre_organisation() -> void:
	V.fenetre(ui, "Organisation du club", "settings", Charte.REPOS, V.contenu_organisation(_board(), func(season: Variant): return SeasonLabel.label(season)))
func _fenetre_moyens() -> void:
	V.fenetre(ui, "Les moyens", "money", Charte.GAIN, V.contenu_moyens(_finance()), 660.0)

## Fiche courte d'un dirigeant : visage, nom, fonction, tempérament (aucun chiffre).
func _fenetre_dirigeant(cle: String) -> void:
	var p: Dictionary = _ctx.gens.get(cle, {})
	var ligne := V.rangee(18)
	var cadre := Control.new()
	cadre.custom_minimum_size = Vector2(150, 150)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var visage := G.portrait(0, 150, _ctx.visages.get(cle, D.visage(p)))
	visage.size = Vector2(150, 150)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Outils.arrondir(visage)
	cadre.add_child(visage)
	ligne.add_child(cadre)
	var col := V.colonne(10)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nom := TV.texte(D.nom(p), 30, Charte.IVOIRE, BARLOW)
	nom.name = "BoardMemberName"
	col.add_child(nom)
	col.add_child(TV.texte(str(D.ROLES.get(cle, "")).to_upper(), 17, Charte.DORE, BARLOW_GRAS))
	var humeur := str(_humeurs.get(cle, "content"))
	var caractere := P.pastille(str(D.TEMPERAMENTS.get(str(p.get("temper", "")), "")), Charte.CONFIANCE, "people", "", 17, "BoardMemberTemper")
	col.add_child(caractere)
	col.add_child(P.pastille({"content": "Satisfait", "neutre": "Réservé", "mecontent": "Mécontent"}.get(humeur, ""), D.HUMEURS.get(humeur, Charte.GAIN), "rating", "", 17, "BoardMemberMood"))
	ligne.add_child(col)
	V.fenetre(ui, str(D.ROLES.get(cle, "")), "people", Charte.DORE, ligne, 560.0)

# --- Dessin --------------------------------------------------------------------------------------------------------

## Taille de police : celle de la maquette, relevée à 1280 × 720 pour les petits textes (adaptation notée sur la planche).
func _t(normal: float, compacte: float) -> float:
	return compacte if _compacte else normal

func _draw_page() -> void:
	if not is_node_ready(): return
	if is_instance_valid(ui):
		V.fermer(ui)
		remove_child(ui)
		ui.queue_free()
	var vp := get_viewport_rect().size
	var k := minf(vp.x / LARGEUR, vp.y / HAUTEUR)
	_compacte = vp.x < 1500.0
	o = Outils.new(k)
	ui = Control.new()
	ui.name = "BoardRoomUi"
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var nuit := ColorRect.new()
	nuit.color = Color("0b1214")
	nuit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nuit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(nuit)
	toile = Control.new()
	toile.name = "BoardRoomToile"
	toile.size = Vector2(LARGEUR, HAUTEUR) * k
	toile.position = ((vp - toile.size) * 0.5).floor()
	toile.clip_contents = true
	toile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(toile)
	var fond := o.photo(toile, 0, 0, LARGEUR, HAUTEUR, PHOTO, "aucun", 0.8, 0.3, "BoardRoomPhoto")
	o._degrade(fond, [[0.0, 0.0], [0.30, 0.25], [0.44, 0.93], [1.0, 0.97]], true)
	_haut()
	_anneaux()
	_table()
	if _noeud == "fin": _bas_final()
	else: _bas()
	if is_instance_valid(director) and director.has_method("_refresh_controls"): director._refresh_controls()

func _bouton(zone: Button, actif: bool) -> Button:
	zone.set_meta("contextual_enabled", actif)
	zone.disabled = not actif or (app != null and app.waiting)
	return zone

## Pictogramme : tracé de la toise (recap) s'il existe, sinon ceux de la coque.
func _picto(parent: Node, id: String, x: float, y: float, taille: float, couleur: Color) -> void:
	if Outils.ICONES.has(id):
		o.icone(parent, id, x, y, taille, couleur, 2.2)
		return
	var r := TextureRect.new()
	r.texture = C.icon_texture(id, couleur)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.position = Vector2(o.pf(x), o.pf(y))
	r.size = Vector2(o.pf(taille), o.pf(taille))
	parent.add_child(r)

## Case pictogramme teintée (fond de la couleur à 16 %).
func _case(parent: Node, id: String, couleur: Color, x: float, y: float, cote: float, vide: bool = false) -> void:
	if vide: o.aplat(parent, x, y, cote, cote, Color.TRANSPARENT, cote * 0.26, false, Color(Charte.CREME, 0.25), 2)
	else: o.aplat(parent, x, y, cote, cote, Color(couleur, 0.16), cote * 0.26)
	_picto(parent, id, x + cote * 0.22, y + cote * 0.22, cote * 0.56, Charte.IVOIRE_3 if vide else couleur)

## Pilule texte (étiquettes de la feuille) ; renvoie sa largeur. `droite` : finit en x.
func _pp(parent: Node, x: float, y: float, txt: String, couleur: Color, icone: String = "", droite: bool = false, taille: float = 14.0, nom: String = "") -> float:
	var h := taille + 12.0
	var ico := taille if not icone.is_empty() else 0.0
	# En capitales, l'unité « k€ » garde sa minuscule.
	var capitales := txt.to_upper().replace("K€", "k€")
	var w := 20.0 + o.largeur(capitales, BARLOW_GRAS, taille) + (ico + 5.0 if ico > 0.0 else 0.0)
	var x0 := x - w if droite else x
	var fond := o.aplat(parent, x0, y, w, h, Color(couleur, 0.16), 999)
	if not nom.is_empty(): fond.name = nom
	var tx := x0 + 10.0
	if ico > 0.0:
		_picto(parent, icone, tx, y + (h - ico) * 0.5, ico, couleur)
		tx += ico + 5.0
	o.texte(parent, capitales, BARLOW_GRAS, taille, couleur, tx, y + (h - o.hauteur(BARLOW_GRAS, taille)) * 0.5)
	return w

# Haut : écusson, titre, étapes, semaine.
func _haut() -> void:
	o.ecusson(toile, 30, 21, 48, model.get("club", {}))
	var titre := o.texte(toile, "LE POINT AVEC LA DIRECTION", Outils.ANTON, 40, Charte.IVOIRE, 90, 24)
	titre.name = "BoardRoomTitle"
	var x := 90.0 + titre.size.x / o.k + 18.0
	var sujet := int(D.SUJET_ETAPE.get(_noeud, 0))
	var taille := _t(19, 22)
	for i in D.SUJETS.size():
		var fait := i < sujet
		var cur := i == sujet
		var libelle := str(D.SUJETS[i]).to_upper()
		var w := 32.0 + o.largeur(libelle, BARLOW_GRAS, taille) + (24.0 if fait else 0.0)
		var h := 36.0
		var p := o.aplat(toile, x, 29, w, h, Charte.CREME if cur else Color(Charte.GAIN, 0.13) if fait else Color.TRANSPARENT, 999, false, Color.TRANSPARENT if (cur or fait) else Charte.FILET, 1)
		p.name = "BoardStep_%d" % i
		var tx := x + 16.0
		if fait:
			_picto(toile, "check", tx, 29 + 10, 16, Charte.GAIN)
			tx += 24.0
		o.texte(toile, libelle, BARLOW_GRAS, taille, Charte.ENCRE if cur else Charte.GAIN if fait else Charte.IVOIRE_3, tx, 29 + (h - o.hauteur(BARLOW_GRAS, taille)) * 0.5)
		x += w + 6.0
	var s := D.semaine(model)
	var sem := "S%d / S%d" % [s + 1, D.fin_saison(model)] if s > 0 else "Présaison"  # même numéro de semaine que partout : semaine du moteur + 1
	var ts := _t(18, 22)
	var ws := 46.0 + o.largeur(sem, BARLOW_GRAS, ts)
	o.aplat(toile, 1890 - ws, 30, ws, 34, Color(Charte.CREME, 0.08), 999)
	_picto(toile, "calendar", 1890 - ws + 12, 39, 16, Charte.IVOIRE_2)
	o.texte(toile, sem, BARLOW_GRAS, ts, Charte.IVOIRE_2, 1890 - ws + 34, 30 + (34 - o.hauteur(BARLOW_GRAS, ts)) * 0.5).name = "BoardRoomWeek"

class Anneau extends Control:
	var valeur := 0.0
	var couleur := Color.WHITE
	var epaisseur := 13.0
	func _draw() -> void:
		var centre := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - epaisseur / 2.0
		draw_circle(centre, r + epaisseur / 2.0, Color(0.043, 0.082, 0.09, 0.8))
		draw_arc(centre, r, 0.0, TAU, 96, Color(0.949, 0.925, 0.863, 0.1), epaisseur, true)
		if valeur > 0.0: draw_arc(centre, r, -PI / 2.0, -PI / 2.0 + TAU * clampf(valeur / 100.0, 0.0, 1.0), 96, couleur, epaisseur, true)

func _anneau(x: float, valeur: Variant, couleur: Color, libelle: String, icone: String, id: String, action: Callable) -> void:
	var zone := _bouton(o.zone(toile, x - 20, 92, 174, 196, action, id, 18), true)
	var connu := D.nombre(valeur)
	zone.tooltip_text = "%s : %s / 100" % [libelle, str(int(valeur)) if connu else "—"]
	var a := Anneau.new()
	a.valeur = float(valeur) if connu else 0.0
	a.couleur = couleur
	a.epaisseur = o.pf(12)
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.position = Vector2(o.pf(20), o.pf(6))
	a.size = Vector2(o.pf(134), o.pf(134))
	zone.add_child(a)
	var v := str(int(valeur)) if connu else "—"
	o.texte(zone, v, BARLOW, 42, couleur, 20, 6 + 67 - 30, 134, HORIZONTAL_ALIGNMENT_CENTER)
	o.texte(zone, "/ 100", BARLOW_GRAS, 15, Charte.IVOIRE_2, 20, 6 + 67 + 12, 134, HORIZONTAL_ALIGNMENT_CENTER)
	var tl := _t(20, 25)
	var wl := o.largeur(libelle.to_upper(), BARLOW, tl) + 26.0
	_picto(zone, icone, 87 - wl * 0.5, 150 + (o.hauteur(BARLOW, tl) - 20) * 0.5, 20, couleur)
	o.texte(zone, libelle.to_upper(), BARLOW, tl, couleur, 87 - wl * 0.5 + 26, 150)

func _anneaux() -> void:
	_anneau(60, model.get("meta", {}).get("trust"), Charte.CONFIANCE, "Conseil", "shield", "BoardRoomTrust", _fenetre_confiance)
	_anneau(1726, _board().get("organizationScore"), Charte.REPOS, "Organisation", "target", "BoardRoomOrganization", _fenetre_organisation)

class Humeur extends Control:
	var couleur := Color.WHITE
	var kind := "content"
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(c, r, Color("0b1214"))
		draw_circle(c, r * 0.86, couleur)
		var encre := Color("0b1214")
		var u := r / 20.0
		draw_arc(c, r * 0.5, 0.0, TAU, 32, encre, 2.2 * u, true)
		draw_circle(c + Vector2(-3.4, -2.6) * u, 1.3 * u, encre)
		draw_circle(c + Vector2(3.4, -2.6) * u, 1.3 * u, encre)
		match kind:
			"content": draw_arc(c + Vector2(0, -0.5) * u, 4.6 * u, 0.35, PI - 0.35, 16, encre, 2.0 * u, true)
			"mecontent": draw_arc(c + Vector2(0, 6.5) * u, 4.6 * u, PI + 0.35, TAU - 0.35, 16, encre, 2.0 * u, true)
			_: draw_line(c + Vector2(-4.2, 3.6) * u, c + Vector2(4.2, 3.6) * u, encre, 2.0 * u, true)

func _orateur() -> String:
	return str(_noeud_courant().get("qui", "pres"))

## Les cinq dirigeants, centrés, alignés sur le bas de la table (y = 468).
func _table() -> void:
	var orateur := _orateur()
	var x := (LARGEUR - (4 * 210.0 + 280.0 + 4 * 24.0)) * 0.5
	for cle: String in D.SIEGES:
		var parle := cle == orateur
		var w := 280.0 if parle else 210.0
		var face := 236.0 if parle else 160.0
		var nom_t := _t(27, 31) if parle else _t(21, 25)
		var role_t := _t(16, 20) if parle else _t(15, 19)
		var bas := 468.0
		var y_nom := bas - o.hauteur(BARLOW, nom_t)
		var y_role := y_nom - 2.0 - o.hauteur(BARLOW_GRAS, role_t)
		var y_face := y_role - 8.0 - face
		var cx := x + w * 0.5
		var humeur := str(_humeurs.get(cle, "content"))
		var teinte: Color = D.HUMEURS.get(humeur, Charte.GAIN)
		var p: Dictionary = _ctx.gens.get(cle, {})
		var zone := _bouton(o.zone(toile, x, y_face - 6, w, bas - y_face + 6, _fenetre_dirigeant.bind(cle), "BoardMember_" + cle, 18), true)
		zone.tooltip_text = "%s · %s" % [D.ROLES[cle], D.nom(p)]
		if parle:
			o.rond(toile, cx, y_face + face * 0.5, face + 86, Color(Charte.DORE, 0.08))
			o.rond(toile, cx, y_face + face * 0.5, face + 26, Color(Charte.DORE, 0.30))
		var portrait := o.portrait(toile, cx - face * 0.5, y_face, face, _ctx.visages.get(cle, D.visage(p)), teinte, 5.0 if parle else 4.0)
		portrait.name = "BoardFace_" + cle
		if not parle: portrait.modulate = Color(0.68, 0.70, 0.70)
		var h := Humeur.new()
		h.name = "BoardMood_" + cle
		h.kind = humeur
		h.couleur = teinte
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.position = Vector2(o.pf(x + w - (34.0 if parle else 20.0) - 40.0), o.pf(y_face + (4.0 if parle else 0.0)))
		h.size = Vector2(o.pf(40), o.pf(40))
		toile.add_child(h)
		var role := o.texte(toile, str(D.ROLES[cle]).to_upper(), BARLOW_GRAS, role_t, Charte.DORE, x - 10, y_role, w + 20, HORIZONTAL_ALIGNMENT_CENTER)
		var nom := o.texte(toile, D.nom(p).to_upper(), BARLOW, nom_t, Charte.DORE if parle else Charte.IVOIRE, x - 10, y_nom, w + 20, HORIZONTAL_ALIGNMENT_CENTER)
		nom.name = "BoardMemberName_" + cle
		if not parle:
			role.modulate.a = 0.6
			nom.modulate.a = 0.6
		if not parle and _echos.has(cle): _echo(cx, y_face - 12.0, str(_echos[cle]), teinte, cle)
		x += w + 24.0

## Réaction courte au-dessus de la tête, bordée de la couleur de l'humeur, pointe vers le visage.
func _echo(cx: float, bas: float, texte: String, couleur: Color, cle: String) -> void:
	var w := _t(222, 228)
	var taille := _t(18, 21)
	var mesure := o.paragraphe(toile, texte, DM, taille, Charte.CREME, 0, 0, w - 28, 3)
	var h := mesure.size.y / o.k + 20.0
	toile.remove_child(mesure)
	mesure.queue_free()
	var y := bas - h
	var boite := o.aplat(toile, cx - w * 0.5, y, w, h, Color(0.082, 0.114, 0.125, 0.96), 16, true, couleur, 2)
	boite.name = "BoardEcho_" + cle
	var pointe := Polygon2D.new()
	pointe.color = couleur
	pointe.polygon = PackedVector2Array([Vector2(o.pf(cx - 9), o.pf(bas - 1)), Vector2(o.pf(cx + 9), o.pf(bas - 1)), Vector2(o.pf(cx), o.pf(bas + 9))])
	toile.add_child(pointe)
	var l := o.paragraphe(toile, texte, DM, taille, Charte.CREME, cx - w * 0.5 + 14, y + 10, w - 28, 3)
	l.name = "BoardEchoText_" + cle

## Panneau sombre de la charte.
func _panneau(x: float, y: float, w: float, h: float, nom: String) -> Panel:
	var p := o.aplat(toile, x, y, w, h, Color(Charte.PANNEAU, 0.94), 18, true)
	p.name = nom
	return p

func _titre_panneau(x: float, y: float, txt: String, icone: String) -> void:
	_picto(toile, icone, x, y + 1, 20, Charte.DORE)
	o.texte(toile, txt.to_upper(), BARLOW, _t(20, 22), Charte.IVOIRE, x + 28, y - 2)

## Les moyens : les tuiles du moteur ; chacune ouvre la petite fenêtre des moyens. Guichet et soutien attendus ont la leur :
## sans eux, des charges au-dessus des recettes et une fin de saison en hausse ne s'expliquaient pas.
func _moyens(y0: float, h: float) -> void:
	_panneau(30, y0, 330, h, "BoardRoomMoyens")
	_titre_panneau(50, y0 + 18, "Les moyens", "money")
	var f := _finance()
	var autres: Variant = f.projection.get("otherInflows") if f.get("projection") is Dictionary else null
	var lignes := [["cash", "money", Charte.GAIN, LF.libelle("tresorerie"), D.keur(f.get("cash")), Charte.PERTE if D.nombre(f.get("cash")) and float(f.cash) < 0 else Charte.GAIN],
		["weeklyWages", "people", Charte.INTENSIF, LF.intitule_hebdo("masse_totale" if f.has("budget") else "salaires_joueurs"), D.keur(f.get("weeklyWages")), Charte.INTENSIF],
		["weeklyIncome", "arrow", Charte.REPOS, LF.intitule_hebdo("recettes"), "▲ " + D.keur(f.get("weeklyIncome")), Charte.REPOS],
		["weeklyCosts", "warning", Charte.PERTE, LF.intitule_hebdo("charges"), "▼ " + D.keur(f.get("weeklyCosts")), Charte.PERTE],
		["otherInflows", "home", Charte.GAIN, LF.intitule("guichet"), D.keur(autres), Charte.GAIN if D.nombre(autres) and float(autres) >= 0.0 else Charte.PERTE],
		["baseForecast", "flag", Charte.MORAL, LF.libelle("fin_de_saison"), D.keur(f.get("finPrevue", f.get("baseForecast"))), Charte.MORAL]]
	if not f.has("budget") or not D.nombre(autres): lignes.remove_at(4)
	var pas := (h - 60.0) / lignes.size()
	var y := y0 + 56.0
	for l: Array in lignes:
		o.filet(toile, 50, y, 290, Charte.FILET)
		var z := _bouton(o.zone(toile, 40, y + 2, 310, pas - 4, _fenetre_moyens, "BoardFinance_" + str(l[0]), 12), true)
		z.tooltip_text = str(l[3])
		_case(z, str(l[1]), l[2], 10, (pas - 4 - 46) * 0.5, 46)
		var tl := _t(16, 19)
		var etiquette := o.texte(z, str(l[3]).to_upper(), BARLOW_GRAS, tl, Charte.IVOIRE_2, 68, 0)
		# Libellé long (« Fin de saison prévue ») : deux lignes plutôt qu'une police réduite ou coupée.
		if o.largeur(str(l[3]).to_upper(), BARLOW_GRAS, tl) > 112.0:
			var mots: PackedStringArray = etiquette.text.split(" ")
			var coupe := mots.size() / 2 if mots.size() > 2 else 1
			etiquette.text = " ".join(mots.slice(0, coupe)) + "\n" + " ".join(mots.slice(coupe))
			etiquette.size = Vector2(o.pf(112), etiquette.size.y * 2.0)
			etiquette.position.y = (o.pf(pas - 4) - etiquette.size.y) * 0.5
		else:
			etiquette.position.y = (o.pf(pas - 4) - etiquette.size.y) * 0.5
		o.texte(z, str(l[4]), BARLOW, 32, l[5], 168, (pas - 4 - o.hauteur(BARLOW, 32)) * 0.5, 132, HORIZONTAL_ALIGNMENT_RIGHT)
		y += pas

## Bulle crème de celui qui parle ; pointe vers son visage. Renvoie le bas de la bulle.
func _bulle(x: float, y: float, w: float, n: Dictionary) -> float:
	var qui := str(n.get("qui", "pres"))
	var p: Dictionary = _ctx.gens.get(qui, {})
	var tq := _t(17, 20)
	var texte := str(n.get("texte", ""))
	var mesure := o.paragraphe(toile, texte, DM, 40, Charte.ENCRE, 0, 0, w - 56, 2)
	var th := mesure.size.y / o.k
	toile.remove_child(mesure)
	mesure.queue_free()
	var h := 20.0 + o.hauteur(BARLOW, tq) + 4.0 + th + 20.0
	var b := o.aplat(toile, x, y, w, h, Charte.CREME, 22, true)
	b.name = "BoardBubble"
	var cx := clampf(_centre_orateur(qui), x + 40.0, x + w - 40.0)
	var pointe := Polygon2D.new()
	pointe.color = Charte.CREME
	pointe.polygon = PackedVector2Array([Vector2(o.pf(cx - 16), o.pf(y + 1)), Vector2(o.pf(cx + 16), o.pf(y + 1)), Vector2(o.pf(cx), o.pf(y - 21))])
	toile.add_child(pointe)
	o.texte(toile, ("%s · %s" % [D.ROLES.get(qui, ""), D.nom(p)]).to_upper(), BARLOW, tq, Color("7a5a22"), x + 28, y + 20, w - 56).name = "BoardBubbleWho"
	o.paragraphe(toile, texte, DM, 40, Charte.ENCRE, x + 28, y + 20 + o.hauteur(BARLOW, tq) + 4.0, w - 56, 2).name = "BoardBubbleText"
	return y + h

func _centre_orateur(qui: String) -> float:
	var x := (LARGEUR - (4 * 210.0 + 280.0 + 4 * 24.0)) * 0.5
	for cle: String in D.SIEGES:
		var w := 280.0 if cle == qui else 210.0
		if cle == qui: return x + w * 0.5
		x += w + 24.0
	return LARGEUR * 0.5

## « Toi » : la dernière réponse du manager, sous la bulle, à droite.
func _toi_pilule(droite: float, y: float) -> void:
	if _toi.is_empty(): return
	var t := _t(20, 24)
	var txt := "« " + _toi + " »"
	var w := 8.0 + 34.0 + 10.0 + o.largeur("TOI", BARLOW, 15) + 10.0 + o.largeur(txt, DM, t) + 18.0
	var x := droite - w
	var p := o.aplat(toile, x, y, w, 44, Color(Charte.DORE, 0.12), 999)
	p.name = "BoardToi"
	o.ecusson(toile, x + 8, y + 5, 34, model.get("club", {}))
	o.texte(toile, "TOI", BARLOW, 15, Charte.DORE, x + 52, y + (44 - o.hauteur(BARLOW, 15)) * 0.5)
	o.texte(toile, txt, DM, t, Charte.CREME, x + 62 + o.largeur("TOI", BARLOW, 15), y + (44 - o.hauteur(DM, t)) * 0.5).name = "BoardToiText"

## Bas de l'écran pendant la discussion : moyens | bulle, « Toi » et réponses | feuille de la saison.
func _bas() -> void:
	var y0 := 480.0
	var h := 576.0
	_moyens(y0, h)
	var n := _noeud_courant()
	var cx := 378.0
	var cw := 1110.0
	var bas_bulle := _bulle(cx, y0 + 14.0, cw, n)
	_toi_pilule(cx + cw, bas_bulle + 14.0)
	_reponses(n, cx, cw, y0 + h)
	_avis(cx, cw, bas_bulle + 66.0)
	_feuille(1506, y0, 384, h)

## Refus du moteur ou avis local, sous la bulle (le bandeau d'erreur de la scène le montre aussi).
func _avis(x: float, w: float, y: float) -> void:
	var texte := str(app.last_error) if app != null and str(app.last_error) != "" else _local_notice
	var l := o.texte(toile, texte, DM, 18, Charte.PERTE, x, y, w)
	l.name = "BoardRoomServerError"
	l.visible = not texte.is_empty()

func _reponses(n: Dictionary, x: float, w: float, bas: float) -> void:
	var reps: Array = n.get("reponses", [])
	if reps.is_empty(): return
	var col := int(n.get("colonnes", 1))
	var gap := 12.0
	var hr := 150.0 if col == 4 else 110.0 if col == 3 else 88.0
	var lignes := int(ceil(reps.size() / float(col)))
	var y0 := bas - lignes * hr - (lignes - 1) * gap
	var wc := (w - (col - 1) * gap) / col
	for i in reps.size():
		var r: Dictionary = reps[i]
		var rx := x + (i % col) * (wc + gap)
		var ry := y0 + (i / col) * (hr + gap)
		var actif := bool(r.get("actif", true)) and _envoi.is_empty()
		var fond := o.aplat(toile, rx, ry, wc, hr, Color(Charte.CREME, 0.06), 18, false, Charte.FILET, 1)
		if _envoi.get("id", "") == r.get("id") and _envoi.get("texte", "") == r.get("texte"): fond.add_theme_stylebox_override("panel", _style_choisi())
		var z := _bouton(o.zone(toile, rx, ry, wc, hr, choisir.bind(i), "BoardReply_" + str(r.id), 18, Color(Charte.DORE, 0.16)), actif)
		z.tooltip_text = ""
		var couleur: Color = r.get("couleur", Charte.GAIN)
		if col == 4:
			_case(z, str(r.icone), couleur, (wc - 60) * 0.5, 22, 60)
			o.texte(z, str(r.texte).to_upper(), BARLOW_GRAS, 24, Charte.CREME, 8, 96, wc - 16, HORIZONTAL_ALIGNMENT_CENTER)
		elif col == 3:
			_case(z, str(r.icone), couleur, 20, (hr - 52) * 0.5, 52)
			o.texte(z, str(r.texte), BARLOW_GRAS, 30, Charte.CREME, 84, (hr - o.hauteur(BARLOW_GRAS, 30)) * 0.5, wc - 100)
		else:
			_case(z, str(r.icone), couleur, 14, (hr - 52) * 0.5, 52)
			var cout := str(r.get("cout", ""))
			var wcout := o.largeur(cout, BARLOW, 26) + 22.0 if not cout.is_empty() else 0.0
			o.texte(z, str(r.texte), BARLOW_GRAS, 30, Charte.CREME, 82, (hr - o.hauteur(BARLOW_GRAS, 30)) * 0.5, wc - 100 - wcout)
			if not cout.is_empty(): o.texte(z, cout, BARLOW, 26, Charte.DORE, wc - wcout, (hr - o.hauteur(BARLOW, 26)) * 0.5, wcout - 18, HORIZONTAL_ALIGNMENT_RIGHT)
		# Réponse que le moteur ferme : cadenas et mot à la place de la carte (l'attente d'un envoi reste un simple grisé).
		if not bool(r.get("actif", true)): Ferme.si(z, true, "indisponible")

func _style_choisi() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(Charte.DORE, 0.16)
	st.set_corner_radius_all(o.px(18))
	st.border_color = Charte.DORE
	st.set_border_width_all(maxi(1, o.px(2)))
	return st

# --- Feuille de la saison ------------------------------------------------------------------------------------------

## Lignes de la feuille : ce que le moteur a enregistré (cap du président, priorité choisie ici, jalons, projet), la
## proposition en cours marquée « En discussion ». [{id, icone, couleur, libelle, valeur, couleur_valeur, tags, courant}]
func _lignes() -> Array:
	var fini := _noeud == "fin"
	var sujet := int(D.SUJET_ETAPE.get(_noeud, 0))
	var c := D.cap(model)
	var out: Array = []
	var cap_tags: Array = []
	if not c.is_empty():
		cap_tags = [[SemaineDate.echeance(model, int(c.get("deadline", 0))), Charte.IVOIRE_2, ""]]
		if str(c.get("id", "")).begins_with("pres:"): cap_tags.append(["Président", Charte.DORE, "lock"])
	out.append({"id": "cap", "icone": "flag", "couleur": Charte.DORE, "libelle": "Classement",
		"valeur": ("%s ou mieux" % D.rang_mot(int(c.target)) if int(c.target) > 1 else "1er") if not c.is_empty() else "", "tags": cap_tags, "courant": _noeud == "cap"})
	var prio := str(_board().get("priority", "")) if (sujet > 1 or fini) else ""
	var pr: Array = D.PRIORITES.get(prio, [])
	out.append({"id": "prio", "icone": str(pr[1]) if not pr.is_empty() else "shield", "couleur": pr[2] if not pr.is_empty() else Charte.CONFIANCE, "libelle": "Priorité",
		"valeur": str(pr[0]) if not pr.is_empty() else "", "couleur_valeur": pr[2] if not pr.is_empty() else Charte.IVOIRE, "tags": [], "courant": _noeud == "prio"})
	var cash := D.objectif(model, "cash")
	var n := _noeud_courant()
	var ligne_cash := {"id": "cash", "icone": "money", "couleur": Charte.MORAL, "libelle": "Trésorerie", "valeur": "", "couleur_valeur": Charte.MORAL, "tags": [], "courant": _noeud in ["cash", "cashNeg"]}
	if not cash.is_empty():
		ligne_cash.valeur = D.keur(cash.target)
		ligne_cash.tags = [[SemaineDate.echeance(model, int(cash.deadline)), Charte.IVOIRE_2, ""]]
	elif n.has("offre"):
		ligne_cash.valeur = D.keur(n.offre[0])
		ligne_cash.couleur_valeur = Charte.DORE
		ligne_cash.tags = [[SemaineDate.echeance(model, int(n.offre[1])), Charte.IVOIRE_2, ""], ["En discussion", Charte.INTENSIF, ""]]
	out.append(ligne_cash)
	var wins := D.objectif(model, "wins")
	out.append({"id": "wins", "icone": "trophy", "couleur": Charte.GAIN, "libelle": "Victoires", "valeur": str(int(wins.target)) if not wins.is_empty() else "",
		"couleur_valeur": Charte.GAIN, "tags": [[SemaineDate.echeance(model, int(wins.deadline)), Charte.IVOIRE_2, ""]] if not wins.is_empty() else [], "courant": _noeud == "wins"})
	var pj := str(_choix.get("proj", ""))
	# Projet payé avant une reprise (ou à un rendez-vous précédent) : la case reste écrite.
	var payes := _projets_payes()
	if pj in ["", "aucun"] and not payes.is_empty(): pj = str(payes[-1].id)
	var dp: Array = D.PROJETS.get(pj, [])
	var cout := ""
	for p: Variant in _board().get("projectOptions", []):
		if p is Dictionary and str(p.get("id", "")) == pj: cout = D.keur(p.get("cost"))
	out.append({"id": "proj", "icone": str(dp[1]) if not dp.is_empty() else "settings", "couleur": dp[2] if not dp.is_empty() else Charte.REPOS, "libelle": "Organisation",
		"valeur": str(dp[0]) if not dp.is_empty() else "Aucun projet" if pj == "aucun" else "", "couleur_valeur": Charte.IVOIRE,
		"tags": [[cout, Charte.DORE, ""]] if not cout.is_empty() else [], "courant": _noeud == "proj"})
	return out

func _feuille(x: float, y0: float, w: float, h: float) -> void:
	_panneau(x, y0, w, h, "BoardSheet")
	_titre_panneau(x + 20, y0 + 18, "Feuille de la saison", "contrat")
	var pas := (h - 60.0) / 5.0
	var y := y0 + 56.0
	for l: Dictionary in _lignes():
		var vide := str(l.valeur).is_empty()
		var boite := o.boite(toile, x + 14, y, w - 28, pas, "BoardSheet_" + str(l.id))
		o.filet(toile, x + 20, y, w - 40, Charte.FILET)
		if bool(l.courant):
			o.aplat(boite, 0, 2, w - 28, pas - 4, Color(Charte.DORE, 0.08), 12)
			o.aplat(boite, 0, 2, 3, pas - 4, Charte.DORE, 0)
		if vide and not bool(l.courant): boite.modulate.a = 0.38
		_case(boite, str(l.icone), l.couleur, 12, (pas - 46) * 0.5, 46, vide)
		var tl := _t(15, 19)
		var ty := (pas - o.hauteur(BARLOW_GRAS, tl) - 4.0 - o.hauteur(BARLOW, 28)) * 0.5
		o.texte(boite, str(l.libelle).to_upper(), BARLOW_GRAS, tl, Charte.IVOIRE_2, 70, ty, 150)
		var couleur: Color = Charte.DORE if bool(l.courant) and not vide else l.get("couleur_valeur", Charte.IVOIRE)
		o.texte(boite, "—" if vide else str(l.valeur), BARLOW, 28, couleur, 70, ty + o.hauteur(BARLOW_GRAS, tl) + 4.0, 170).name = "BoardSheetValue_" + str(l.id)
		var tags: Array = l.tags
		var tyt := (pas - tags.size() * (_t(13, 20) + 12.0) - (tags.size() - 1) * 6.0) * 0.5
		for t: Array in tags:
			_pp(boite, w - 28 - 10, tyt, str(t[0]), t[1], str(t[2]), true, _t(13, 20))
			tyt += _t(13, 20) + 18.0
		y += pas

## Conclusion : moyens | bulle du président et feuille validée en cartes, avec le grand « Continuer ».
func _bas_final() -> void:
	var y0 := 480.0
	var h := 576.0
	_moyens(y0, h)
	var cx := 378.0
	var cw := 1512.0
	var bas_bulle := _bulle(cx, y0 + 14.0, cw, _noeud_courant())
	var py := bas_bulle + 14.0
	var ph := y0 + h - py
	_panneau(cx, py, cw, ph, "BoardSheetFinal")
	_titre_panneau(cx + 24, py + 22, "Feuille de la saison", "contrat")
	if _termine(): _pp(toile, cx + cw - 24, py + 18, "Validée", Charte.GAIN, "check", true, _t(14, 20), "BoardSheetValidated")
	_avis(cx + 24 + 300, cw - 600, py + 22)
	var gx := cx + 24.0
	var gy := py + 64.0
	var gap := 14.0
	var cw3 := (cw - 48.0 - 2 * gap) / 3.0
	var ch := (py + ph - 20.0 - gy - gap) / 2.0
	var lignes := _lignes()
	for i in lignes.size():
		var l: Dictionary = lignes[i]
		var bx := gx + (i % 3) * (cw3 + gap)
		var by := gy + (i / 3) * (ch + gap)
		var carte := o.aplat(toile, bx, by, cw3, ch, Color(Charte.CREME, 0.05), 18)
		carte.name = "BoardCard_" + str(l.id)
		var vide := str(l.valeur).is_empty()
		_case(carte, str(l.icone), l.couleur, 20, 18, 52, vide)
		var tl := _t(16, 19)
		o.texte(carte, str(l.libelle).to_upper(), BARLOW_GRAS, tl, Charte.IVOIRE_2, 20, ch - 20 - o.hauteur(BARLOW, 36) - 6 - o.hauteur(BARLOW_GRAS, tl), cw3 - 40)
		o.texte(carte, "—" if vide else str(l.valeur), BARLOW, 36, Charte.IVOIRE_3 if vide else l.get("couleur_valeur", Charte.IVOIRE), 20, ch - 20 - o.hauteur(BARLOW, 36), cw3 - 40).name = "BoardCardValue_" + str(l.id)
		var tx := cw3 - 16.0
		for t: Array in l.tags:
			tx -= _pp(carte, tx, 16, str(t[0]), t[1], str(t[2]), true, _t(13, 20)) + 6.0
	# Sixième case : le grand « Continuer » (demande de Léo : « en plus grand »).
	var bx6 := gx + 2 * (cw3 + gap)
	var by6 := gy + ch + gap
	var pret: bool = (_termine() or _ack_available()) and app != null and not app.waiting
	var bouton := Button.new()
	bouton.name = "BoardRoomClose"
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for etat in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var st := StyleBoxFlat.new()
		st.bg_color = Charte.OR_VIF if etat in ["hover", "pressed", "hover_pressed"] else Charte.DORE
		if etat == "disabled": st.bg_color = Color(Charte.DORE, 0.4)
		st.set_corner_radius_all(o.px(22))
		st.anti_aliasing = true
		bouton.add_theme_stylebox_override(etat, st)
	bouton.position = Vector2(o.pf(bx6), o.pf(by6))
	bouton.size = Vector2(o.pf(cw3), o.pf(ch))
	bouton.pressed.connect(_continuer)
	toile.add_child(bouton)
	_bouton(bouton, pret)
	var libelle := "Continuer"
	var tc := 48.0
	var wl := o.largeur(libelle, BARLOW, tc)
	var x0 := (cw3 - wl - 18.0 - 40.0) * 0.5
	o.texte(bouton, libelle, BARLOW, tc, Color("2a1f08"), x0, (ch - o.hauteur(BARLOW, tc)) * 0.5)
	o.icone(bouton, "droite", x0 + wl + 18.0, (ch - 40.0) * 0.5, 40, Color("2a1f08"), 2.6)
