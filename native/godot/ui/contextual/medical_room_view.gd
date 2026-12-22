extends Control
## Infirmerie (scène plein écran) : la liste des joueurs façon Effectif à gauche, le dossier du joueur choisi à droite.
## Charte (30/11/2026, accord de Léo via le directeur) : clic direct sur le suivi (plus de « Confirmer »), l'enjeu en
## tendances ▲▼ avant le clic (jamais l'effet chiffré), la prise de connaissance se fait à la sortie (« CONTINUER »,
## seul aplat doré), aucune phrase explicative, petites fenêtres par-dessus la salle (Échap les ferme).

const S = preload("res://ui/contextual/skin.gd")
const Charte = preload("res://ui/charte.gd")
const Nom = preload("res://ui/person_name.gd")
const CarteSurvol = preload("res://ui/carte_joueur_survol.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const Ferme = preload("res://ui/ferme.gd")
const MiniFiche = preload("res://ui/immersive08/mini_fiche.gd")
## Couleurs de la condition et de la charge : exactement celles de l'Entraînement (même donnée, même couleur).
const Visuels = preload("res://ui/contextual/training_visuels.gd")
const JaugeTendance = preload("res://ui/jauge_tendance.gd")

## Poste abrégé dans la liste (le poste complet reste dans le dossier et la petite fenêtre).
const POSTES_COURTS := {"Pilier gauche": "Pilier G.", "Pilier droit": "Pilier D.", "Deuxième ligne": "2e ligne",
	"Troisième ligne aile": "3e ligne aile", "Troisième ligne centre": "3e ligne centre", "Troisième ligne": "3e ligne",
	"Demi d’ouverture": "Ouvreur", "Demi d'ouverture": "Ouvreur"}
## Enjeu de chaque suivi, en tendances : [symbole, mot, 1 favorable / 0 neutre / -1 défavorable]. Jamais l'effet exact.
const ENJEUX := {"prudent": [["▲", "DURÉE", -1], ["▼", "RECHUTE", 1]], "standard": [["=", "DURÉE", 0], ["=", "RECHUTE", 0]],
	"accelere": [["▼", "DURÉE", 1], ["▲", "RECHUTE", -1], ["▲", "FATIGUE", -1]]}
## Décision de reprise en duel : [choix moteur, titre, rond, tendances CONDITION / CHARGE / RECHUTE en [sens, favorable],
## séance qui suit]. Effets de returnToPlay (medical-decisions-v68) en tendances seulement, jamais l'ampleur.
const RETOURS := [
	["progressif", "PROGRESSIF", "▲", [[1, true], [-1, true], [0, true]], "RÉCUP."],
	["complet", "COMPLET", "!", [[-1, false], [1, false], [1, false]], "NORMALE"],
]
const RETOUR_DONNEES := ["CONDITION", "CHARGE", "RECHUTE"]
## Charge de la prochaine séance d'un joueur valide : [mode, libellé, enjeux].
const CHARGES := [["repos", "RÉCUPÉRATION", [["▼", "CHARGE", 1]]], ["collective", "AUTO", [["=", "CHARGE", 0]]]]
## Colonnes de la liste (largeurs en px de 720p ; -1 = le nom prend la place restante) : [titre, largeur, clé de tri].
const COLONNES := [["", 34, ""], ["JOUEUR", -1, "nom"], ["POSTE", 100, ""], ["COND.", 58, "cond"], ["CHARGE", 64, "charge"],
	["RETOUR", 74, "retour"], ["SUIVI", 124, ""]]

var director: Node
var app: Control
var model: Dictionary = {}
var selected_id := ""
var selected_protocol := ""
var ui: Control
var _entry_id := ""
var _fingerprint := ""
var meeting_data: Dictionary = {}
## Échelle : 1 en 1280 × 720, 1,5 en 1920 × 1080, 2 en 2560 × 1440.
var _k := 1.0
var _vp := Vector2.ZERO
var _tri := "retour"
var _tri_desc := true
var _page_fiche: Control
var _fiche_id := ""
## « CONTINUER » sur un suivi à prendre en compte : la salle se referme dès que la prise de connaissance est enregistrée.
var _sortie_apres_ack := false

func _ready() -> void:
	name = "ContextualMedical"
	app = director.app
	S.room(self, "medical", app.model.get("club", {}), "", true)
	get_viewport().size_changed.connect(_on_viewport_resized)

func _on_viewport_resized() -> void:
	if get_viewport_rect().size != _vp and not model.is_empty():
		_fingerprint = ""
		_draw()

func update_frame(value: Dictionary, data: Dictionary = {}) -> void:
	model = value
	var previous_meeting := str(meeting_data.get("meetingId", ""))
	meeting_data = data.duplicate(true)
	var entry := str(data.get("playerId", ""))
	if str(data.get("meetingId", "")) != previous_meeting: _sortie_apres_ack = false
	if entry != _entry_id or str(data.get("meetingId", "")) != previous_meeting:
		_entry_id = entry
		selected_id = entry
		selected_protocol = ""
	if selected_id.is_empty():
		var followed: Array = _medical().get("players", [])
		if not followed.is_empty(): selected_id = str(followed[0].get("id", ""))
		elif not model.get("squad", []).is_empty(): selected_id = str(model.squad[0].get("id", ""))
	if _sortie_apres_ack and bool(meeting_data.get("completed", false)):
		_sortie_apres_ack = false
		call_deferred("_sortie_differee")
	var fingerprint := JSON.stringify([data, selected_id, value.get("squad", []), value.get("staff", {}), value.get("clubLife", {}).get("clubSupport", {}), value.get("meta", {}), value.get("live")])
	if fingerprint == _fingerprint: return
	_fingerprint = fingerprint
	_draw()

func _support() -> Dictionary:
	return model.get("clubLife", {}).get("clubSupport", {})

func _medical() -> Dictionary:
	return _support().get("medical", {})

func _player() -> Dictionary:
	for player: Dictionary in model.get("squad", []):
		if str(player.get("id", "")) == selected_id: return player
	return {}

func _followup() -> Dictionary:
	return _followup_of(selected_id)

func _followup_of(id: String) -> Dictionary:
	for row: Dictionary in _medical().get("players", []):
		if str(row.get("id", "")) == id: return row
	return {}

func _editable() -> bool:
	var meta: Dictionary = model.get("meta", {})
	var live: Variant = model.get("live")
	return not bool(meeting_data.get("completed", false)) and not _player().is_empty() and not (live is Dictionary and not live.is_empty()) and not bool(meta.get("trained", true)) and str(meta.get("phase", "ended")) != "ended"

## Clé (ui/ferme.gd) de la raison qui ferme le suivi ou la charge du dossier ouvert.
func _motif_ferme() -> String:
	var meta: Dictionary = model.get("meta", {})
	var live: Variant = model.get("live")
	if bool(meeting_data.get("completed", false)): return "deja_fait"
	if live is Dictionary and not live.is_empty(): return "match"
	if str(meta.get("phase", "ended")) == "ended": return "saison_finie"
	if bool(meta.get("trained", true)): return "seance_faite"
	return "indisponible"

func _protocol_allowed() -> bool:
	return _editable() and bool(_medical().get("available", false)) and int(_player().get("injury", 0)) > 0 and int(_followup().get("injury", 0)) > 0 and not _support().get("context", {}).is_empty()

func _return_allowed() -> bool:
	# Le suivi médical projeté exclut les joueurs sous protocole commotion.
	return (
		_editable() and bool(_medical().get("available", false))
		and int(_player().get("injury", 0)) == 0 and _followup().get("stage") == "reprise"
		and not _support().get("context", {}).is_empty()
		and (_choix_libre() or selected_id == _entry_id)
	)

## Le joueur du rendez-vous est imposé : la liste ne permet de changer de dossier qu'en visite libre.
func _choix_libre() -> bool:
	return not bool(meeting_data.get("completed", false)) and str(meeting_data.get("meetingId", "")).is_empty()

func _ack_attendu() -> bool:
	return bool(meeting_data.get("ackAllowed", false)) and not bool(meeting_data.get("completed", false)) and not str(meeting_data.get("meetingId", "")).is_empty()

## Suivi déjà « En cours » du blessé du rendez-vous : « CONTINUER » le garde, sans obliger à le recliquer.
func _suivi_garde() -> String:
	if str(meeting_data.get("meetingId", "")).is_empty() or selected_id != _entry_id or not _protocol_allowed(): return ""
	var retenu := str(_followup().get("protocol", ""))
	for protocol: Dictionary in _medical().get("protocols", []):
		if not retenu.is_empty() and str(protocol.get("key", "")) == retenu: return retenu
	return ""

func _doctor() -> Dictionary:
	for team: Dictionary in model.get("staff", {}).get("teams", []):
		if str(team.get("id", "")) != str(model.get("club", {}).get("id", "")): continue
		for member: Dictionary in team.get("members", []):
			var role := str(member.get("role", "")).to_lower()
			for token in ["medical", "médical", "médec", "medec", "kiné", "kine", "physio", "doctor", "osteop", "infirm"]:
				if token in role: return member
	return {}

func px(value: float) -> int:
	return int(round(value * _k))

# --- Dessin ---

func _draw() -> void:
	if not is_node_ready(): return
	if is_instance_valid(ui): remove_child(ui); ui.queue_free()
	_vp = get_viewport_rect().size
	_k = clampf(minf(_vp.y / 720.0, _vp.x / 1280.0), 1.0, 2.0)
	ui = Control.new()
	S.full(ui)
	add_child(ui)
	var column := S.frame(ui, px(16))
	column.add_theme_constant_override("separation", px(10))
	_entete(column)
	var content := S.G.h(px(14))
	S.G.fill(content, true)
	column.add_child(content)
	_liste(content)
	_dossier(content)
	var bas := S.G.h(px(10))
	column.add_child(bas)
	var etat := _pastille_etat()
	if etat != null: bas.add_child(etat)
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(vide)
	bas.add_child(vide)
	var close := S.button("CONTINUER   →", _continue, bool(meeting_data.get("completed", false)) or _ack_attendu() or not _suivi_garde().is_empty(), true)
	close.name = "MedicalClose"
	close.custom_minimum_size = Vector2(px(220), px(44))
	close.add_theme_font_override("font", Charte.TITRE_GRAS)
	close.add_theme_font_size_override("font_size", px(16))
	Ferme.si(close, close.disabled, "choix_requis")
	bas.add_child(close)
	if not _fiche_id.is_empty(): open_full_sheet(_fiche_id)
	director._refresh_controls()

func _entete(column: VBoxContainer) -> void:
	var head := S.G.h(px(14))
	column.add_child(head)
	head.add_child(S.G.crest(model.get("club", {}), px(42)))
	var words := S.G.v(px(1))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(words)
	head.add_child(words)
	words.add_child(_text("INFIRMERIE", px(23), S.TEXT, Charte.TITRE_FICHE))
	words.add_child(_text(S.G.club_name(model.get("club", {})), px(13), S.MUTED))
	# Cellule médicale du club (portrait, nom, rôle) ; rien d'inventé quand le staff n'en compte pas.
	var doctor := _doctor()
	if doctor.is_empty(): return
	var staff_words := S.G.v(px(1))
	staff_words.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(staff_words)
	var staff_name := _text(str(doctor.get("name", "")), px(14), S.TEXT, Charte.TITRE_GRAS)
	staff_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	staff_words.add_child(staff_name)
	var role := _text(str(doctor.get("roleLabel", doctor.get("role", ""))), px(12), S.MUTED)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	staff_words.add_child(role)
	var staff_portrait := S.G.portrait(int(doctor.get("portraitIndex", 0)), px(40), doctor)
	staff_portrait.name = "MedicalStaffPortrait"
	staff_portrait.set_meta("person_id", str(doctor.get("id", "")))
	staff_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(staff_portrait)

## Pastille d'état de l'échange (icône + mot), à gauche de « CONTINUER ».
func _pastille_etat() -> Control:
	if bool(meeting_data.get("completed", false)): return _pastille("✓", "ENREGISTRÉ", Charte.GAIN, px(12))
	if _player().is_empty(): return null
	if not _editable(): return _pastille("●", "LECTURE SEULE", Charte.GRIS_VERT, px(12))
	if int(_player().get("injury", 0)) > 0 and not _protocol_allowed(): return _pastille("●", "SUIVI INDISPONIBLE", Charte.GRIS_VERT, px(12))
	return null

# --- Liste des joueurs (façon Effectif) ---

func _liste(parent: Control) -> void:
	var shell := PanelContainer.new()
	shell.name = "MedicalSquadPanel"
	shell.add_theme_stylebox_override("panel", Charte.style_panneau(S.PANEL, px(Charte.RAYON_PANNEAU), px(12)))
	S.G.fill(shell, true)
	parent.add_child(shell)
	var col := S.G.v(px(4))
	shell.add_child(col)
	var tete := S.G.h(px(6))
	tete.custom_minimum_size.y = px(24)
	col.add_child(tete)
	for colonne: Array in COLONNES:
		var cle: String = colonne[2]
		var titre: String = colonne[0]
		if not cle.is_empty() and cle == _tri: titre += "  ▼" if _tri_desc else "  ▲"
		var cellule: Control
		if cle.is_empty():
			cellule = _text(titre, px(11), Charte.IVOIRE_3, Charte.TITRE_GRAS)
			cellule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		else:
			var bouton := Button.new()
			bouton.name = "MedicalSort_" + cle
			bouton.text = titre
			bouton.flat = true
			bouton.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bouton.custom_minimum_size.y = px(24)
			bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			bouton.add_theme_font_override("font", Charte.TITRE_GRAS)
			bouton.add_theme_font_size_override("font_size", maxi(12, px(11)))
			bouton.add_theme_color_override("font_color", Charte.CREME if cle == _tri else Charte.IVOIRE_3)
			bouton.add_theme_color_override("font_hover_color", Charte.CREME)
			bouton.pressed.connect(_trier.bind(cle))
			cellule = bouton
		if int(colonne[1]) < 0: S.G.fill(cellule)
		else: cellule.custom_minimum_size.x = px(int(colonne[1]))
		tete.add_child(cellule)
	var scroll := ScrollContainer.new()
	scroll.name = "MedicalSquadScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.G.fill(scroll, true)
	col.add_child(scroll)
	var lignes := S.G.v(px(2))
	lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(lignes)
	var joueurs: Array = model.get("squad", []).duplicate()
	joueurs.sort_custom(_avant)
	var rang := 0
	for player: Dictionary in joueurs:
		lignes.add_child(_ligne(player, rang))
		rang += 1

func _trier(cle: String) -> void:
	if cle == _tri: _tri_desc = not _tri_desc
	else:
		_tri = cle
		_tri_desc = cle != "nom"
	_fingerprint = ""
	_draw()

func _charge(player: Dictionary) -> Variant:
	var fatigue: Variant = player.get("physicalLoad")
	if fatigue is Dictionary: fatigue = fatigue.get("fatigue")
	return fatigue if fatigue is int or fatigue is float else null

func _valeur(player: Dictionary, cle: String) -> float:
	match cle:
		"cond":
			var c: Variant = player.get("condition")
			return float(c) if c is int or c is float else -1.0
		"charge":
			var f: Variant = _charge(player)
			return float(f) if f != null else -1.0
		"retour":
			var poids := {"blesse": 3, "reprise": 2, "progressif": 1}
			return float(int(player.get("injury", 0))) * 10.0 + float(poids.get(str(_followup_of(str(player.get("id", ""))).get("stage", "")), 0))
	return 0.0

func _avant(a: Dictionary, b: Dictionary) -> bool:
	if _tri == "nom":
		var na := Nom.surname(str(a.get("name", ""))).to_lower()
		var nb := Nom.surname(str(b.get("name", ""))).to_lower()
		return na > nb if _tri_desc else na < nb
	var va := _valeur(a, _tri)
	var vb := _valeur(b, _tri)
	if va == vb: return str(a.get("name", "")) < str(b.get("name", ""))
	return va > vb if _tri_desc else va < vb

func _fond_ligne(fond: Color, contour: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = fond
	st.draw_center = fond.a > 0
	st.set_corner_radius_all(Charte.RAYON_PETIT)
	if contour.a > 0:
		st.border_color = contour
		st.set_border_width_all(1)
	return st

## Ligne d'un joueur : clic = son dossier à droite (visite libre) ; clic sur le nom = sa petite fenêtre ; (i) = mini-fiche.
func _ligne(player: Dictionary, rang: int) -> Button:
	var id := str(player.get("id", ""))
	var libre := _choix_libre()
	var actif := id == selected_id
	var ligne := Button.new()
	ligne.name = "MedicalPlayerRow_" + id.validate_node_name()
	ligne.set_meta("player_id", id)
	ligne.set_meta("contextual_enabled", libre)
	ligne.disabled = not libre
	ligne.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if libre else Control.CURSOR_ARROW
	ligne.pressed.connect(_choisir.bind(id))
	var fond := Charte.SELECTION if actif else Color.TRANSPARENT
	load("res://ui/survol_ligne.gd").rayer_ligne(ligne, rang)
	for etat in ["normal", "disabled"]: ligne.add_theme_stylebox_override(etat, _fond_ligne(fond))
	for etat in ["hover", "pressed"]: ligne.add_theme_stylebox_override(etat, _fond_ligne(fond.lerp(Charte.CREME, .10)))
	ligne.add_theme_stylebox_override("focus", _fond_ligne(Color.TRANSPARENT, Charte.CREME))
	if not libre and not actif: ligne.modulate = Color(1, 1, 1, .55)
	var row := S.G.h(px(6))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(row)
	row.offset_left = px(4)
	row.offset_right = -px(4)
	ligne.add_child(row)
	var cadre := CenterContainer.new()
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.custom_minimum_size.x = px(34)
	var visage := S.G.portrait(int(player.get("portraitIndex", 0)), px(22), player)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.add_child(visage)
	row.add_child(cadre)
	var cellule_nom := S.G.h(0)
	cellule_nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.G.fill(cellule_nom)
	row.add_child(cellule_nom)
	var nom := _bouton_nom(player, "MedicalPlayerName_" + id.validate_node_name(), px(14))
	cellule_nom.add_child(nom)
	var poste_long := str(player.get("pos", ""))
	var poste := _text(str(POSTES_COURTS.get(poste_long, poste_long)), px(12), S.MUTED)
	poste.custom_minimum_size.x = px(100)
	poste.clip_text = true
	poste.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(poste)
	var cond: Variant = player.get("condition")
	row.add_child(_chiffre("%d" % roundi(float(cond)) if cond is int or cond is float else "—", Visuels.couleur_condition(float(cond)) if cond is int or cond is float else Charte.IVOIRE_3, 58))
	var charge: Variant = _charge(player)
	row.add_child(_chiffre("%d" % roundi(float(charge)) if charge != null else "—", Visuels.couleur_charge(float(charge)) if charge != null else Charte.IVOIRE_3, 64))
	var semaines := int(player.get("injury", 0))
	row.add_child(_chiffre(preload("res://ui/club_mail.gd").duree_blessure(player, "%d SEM." % semaines).trim_prefix("retour ") if semaines > 0 else "—", Charte.PERTE if semaines > 0 else Charte.IVOIRE_3, 74))
	var suivi := HBoxContainer.new()
	suivi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	suivi.custom_minimum_size.x = px(124)
	var pastille := _pastille_suivi(player, px(11))
	if pastille != null: suivi.add_child(pastille)
	else: suivi.add_child(_text("—", px(13), Charte.IVOIRE_3))
	row.add_child(suivi)
	var hauteur := px(30)
	ligne.custom_minimum_size.y = hauteur
	row.minimum_size_changed.connect(func(): if is_instance_valid(ligne): ligne.custom_minimum_size.y = maxf(hauteur, row.get_combined_minimum_size().y))
	return ligne

## Nom cliquable (fiche complète posée sur la salle), avec le (i) de la mini-fiche juste après ; rien au survol du nom.
## Jamais coupé : le bouton prend la largeur de tout le nom (dans la liste, la colonne JOUEUR prend la place restante).
func _bouton_nom(player: Dictionary, nom_noeud: String, taille: int, a_la_ligne: bool = false) -> Button:
	var id := str(player.get("id", ""))
	var nom := Button.new()
	nom.name = nom_noeud
	nom.text = Nom.surname(str(player.get("name", ""))).to_upper()
	nom.flat = true
	nom.alignment = HORIZONTAL_ALIGNMENT_LEFT
	nom.custom_minimum_size.y = px(24)
	nom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	nom.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	nom.add_theme_font_override("font", Charte.TITRE_GRAS)
	nom.add_theme_font_size_override("font_size", taille)
	for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: nom.add_theme_color_override(cle, S.TEXT)
	nom.pressed.connect(open_full_sheet.bind(id))
	# Nom très long (dossier) : il passe à la ligne, jamais coupé, au lieu d'élargir le panneau hors de l'écran ;
	# le (i) se pose alors dans le coin du nom.
	var long := a_la_ligne and nom.text.length() > 18
	if long:
		nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# (i) posé juste après le nom (la cellule du nom garde la place restante de la ligne).
	CarteSurvol.lier_info(app, nom, id, "squad", Callable(), long)
	return nom

func _chiffre(texte: String, teinte: Color, largeur: int) -> Label:
	var l := _text(texte, px(14), teinte, Charte.TITRE_GRAS)
	l.custom_minimum_size.x = px(largeur)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

## Étape du suivi médical, sinon la charge prévue quand elle sort de l'ordinaire.
func _pastille_suivi(player: Dictionary, taille: int) -> Control:
	var etape := str(_followup_of(str(player.get("id", ""))).get("stage", ""))
	match etape:
		"blesse": return _pastille("✚", "BLESSÉ", Charte.PERTE, taille)
		"reprise": return _pastille("▲", "REPRISE", Charte.REPOS, taille)
		"progressif": return _pastille("●", "PROGRESSIF", Charte.INTENSIF, taille)
		"termine": return _pastille("✓", "APTE", Charte.GAIN, taille)
	if int(player.get("injury", 0)) > 0: return _pastille("✚", "BLESSÉ", Charte.PERTE, taille)
	match str(player.get("loadPlan", "collective")):
		"repos": return _pastille("●", "RÉCUP.", Charte.REPOS, taille)
		"intense": return _pastille("▲", "INTENSE", Charte.INTENSIF, taille)
	return null

func _choisir(id: String) -> void:
	if app.waiting or not _choix_libre() or id == selected_id: return
	selected_id = id
	selected_protocol = ""
	_fingerprint = ""
	_draw()

# --- Dossier du joueur choisi ---

func _dossier(parent: Control) -> void:
	var shell := PanelContainer.new()
	shell.name = "MedicalDossier"
	shell.add_theme_stylebox_override("panel", Charte.style_panneau(S.PANEL, px(Charte.RAYON_PANNEAU), px(16)))
	shell.custom_minimum_size.x = px(400)
	shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(shell)
	var list := S.G.scroll(shell)
	list.add_theme_constant_override("separation", px(10))
	var player := _player()
	if player.is_empty():
		list.add_child(_pastille("●", "JOUEUR PARTI", Charte.PERTE, px(13)))
		return
	if _return_allowed():
		_duel_reprise(list, player)
		return
	var person := S.G.h(px(12))
	list.add_child(person)
	var portrait := S.G.portrait(int(player.get("portraitIndex", 0)), px(68), player)
	portrait.name = "MedicalPlayerPortrait"
	portrait.set_meta("person_id", selected_id)
	person.add_child(portrait)
	var words := S.G.v(px(3))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(words)
	person.add_child(words)
	var ligne_nom := S.G.h(0)
	words.add_child(ligne_nom)
	ligne_nom.add_child(_bouton_nom(player, "MedicalDossierName", px(21), true))
	words.add_child(_text(str(player.get("pos", "")), px(13), S.MUTED))
	var injury := int(player.get("injury", 0))
	if injury > 0:
		# Pastille Blessé : clic = petite fenêtre « blessure » (silhouette, retour, jauges).
		var pastille := Button.new()
		pastille.name = "MedicalInjuryChip"
		var nature := str(preload("res://ui/club_mail.gd").injury_label(app.model, player))
		pastille.text = "✚  %s · %s" % [nature.to_upper() if not nature.is_empty() else "BLESSÉ", preload("res://ui/club_mail.gd").duree_blessure(player, "%d SEM." % injury).to_upper()]
		pastille.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pastille.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		pastille.custom_minimum_size.y = px(24)
		pastille.add_theme_font_override("font", Charte.TITRE_GRAS)
		pastille.add_theme_font_size_override("font_size", px(12))
		for cle in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: pastille.add_theme_color_override(cle, Charte.PERTE.lerp(Charte.CREME, .2))
		for etat: String in ["normal", "hover", "pressed", "focus"]:
			pastille.add_theme_stylebox_override(etat, Charte.style_pilule(Color(Charte.PERTE, .16 if etat != "hover" else .28), Color.TRANSPARENT, px(10), px(3)))
		var pid := selected_id
		pastille.pressed.connect(func(): preload("res://ui/immersive08/fenetre_blessure.gd").ouvrir_sur_salle(self, app, pid, pastille))
		pastille.add_to_group(&"ouvre_blessure")
		words.add_child(pastille)
	var tuiles := S.G.h(px(8))
	list.add_child(tuiles)
	var cond: Variant = player.get("condition")
	if cond is int or cond is float: _tuile(tuiles, "CONDITION", "%d" % roundi(float(cond)), Visuels.couleur_condition(float(cond)), float(cond))
	var charge: Variant = _charge(player)
	if charge != null: _tuile(tuiles, "CHARGE", "%d" % roundi(float(charge)), Visuels.couleur_charge(float(charge)), float(charge))
	_tuile(tuiles, "RETOUR", preload("res://ui/club_mail.gd").duree_blessure(player, "%d SEM." % injury).trim_prefix("retour ") if injury > 0 else "APTE", Charte.PERTE if injury > 0 else Charte.GAIN, -1.0)
	var etats := S.G.h(px(6))
	list.add_child(etats)
	# Étape médicale seulement : la charge prévue a sa propre pastille juste après.
	var suivi := _pastille_suivi(player, px(12)) if injury > 0 or not str(_followup().get("stage", "")).is_empty() else null
	if suivi != null: etats.add_child(suivi)
	var plan := str(player.get("loadPlan", "collective"))
	var plans := {"repos": ["●", "RÉCUP.", Charte.REPOS], "intense": ["▲", "INTENSE", Charte.INTENSIF], "normal": ["●", "NORMALE", Charte.NORMAL], "collective": ["●", "AUTO", Charte.GRIS_VERT]}
	if plans.has(plan): etats.add_child(_pastille(plans[plan][0], "CHARGE · " + plans[plan][1], plans[plan][2], px(12)))
	list.add_child(_text("SUIVI" if injury > 0 else "PROCHAINE SÉANCE", px(15), S.GOLD, Charte.TITRE_GRAS))
	# Choix fermés : la raison est écrite une fois sous le titre, les cartes gardent leur dessin (grisées).
	var choix_ferme := not (_protocol_allowed() if injury > 0 else _editable())
	if choix_ferme and not bool(meeting_data.get("completed", false)): Ferme.etiquette(list, Rect2(), _motif_ferme(), "MedicalFerme")
	if injury > 0:
		var retenu := str(_followup().get("protocol", ""))
		for protocol: Dictionary in _medical().get("protocols", []):
			var key := str(protocol.get("key", ""))
			var option := _option("MedicalProtocol_" + key, str(protocol.get("label", "")).to_upper(), ENJEUX.get(key, []), key == retenu, _protocol_allowed(), _choisir_protocole.bind(key))
			option.set_meta("protocol_key", key)
			list.add_child(option)
	else:
		for charge_option: Array in CHARGES:
			var mode: String = charge_option[0]
			var option := _option("MedicalLoad_" + mode, charge_option[1], charge_option[2], plan == mode, _editable(), _set_load.bind(mode))
			option.set_meta("load_mode", mode)
			list.add_child(option)

## Joueur en reprise : grand portrait, nom, pastille REPRISE, puis le duel PROGRESSIF / COMPLET. « Prochaine séance »
## attend la décision (le choix la fixe) ; un clic sur une colonne choisit et valide.
func _duel_reprise(list: VBoxContainer, player: Dictionary) -> void:
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", px(12))
	var person := HBoxContainer.new()
	person.add_theme_constant_override("separation", px(14))
	list.add_child(person)
	var portrait := S.G.portrait(int(player.get("portraitIndex", 0)), px(132), player)
	portrait.name = "MedicalPlayerPortrait"
	portrait.set_meta("person_id", selected_id)
	person.add_child(portrait)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", px(5))
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	S.G.fill(words)
	person.add_child(words)
	words.add_child(_bouton_nom(player, "MedicalDossierName", px(28), true))
	words.add_child(_text(str(player.get("pos", "")), px(14), S.MUTED))
	var suivi := _pastille_suivi(player, px(12))
	if suivi != null: words.add_child(suivi)
	var duel := HBoxContainer.new()
	duel.name = "MedicalReturnDuel"
	duel.add_theme_constant_override("separation", px(10))
	S.G.fill(duel, true)
	list.add_child(duel)
	var cond: Variant = player.get("condition")
	var charge: Variant = _charge(player)
	var valeurs := [
		[float(cond) if cond is int or cond is float else -1.0, Visuels.couleur_condition(float(cond)) if cond is int or cond is float else Charte.GRIS_VERT],
		[float(charge) if charge != null else -1.0, Visuels.couleur_charge(float(charge)) if charge != null else Charte.GRIS_VERT],
		[-1.0, Charte.GRIS_VERT],
	]
	for retour: Array in RETOURS:
		duel.add_child(_carte_reprise(retour, valeurs))

## Colonne du duel : rond et titre, une jauge à tendance par donnée (valeur actuelle + flèche, jamais l'ampleur),
## la séance qui suit en pastille. Toute la colonne est le bouton.
func _carte_reprise(retour: Array, valeurs: Array) -> Button:
	var choix: String = retour[0]
	var risque := choix == "complet"
	var teinte := Charte.PERTE if risque else Charte.REPOS
	var b := Button.new()
	b.name = "MedicalRoomReturn_" + choix
	b.set_meta("contextual_enabled", true)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(_choisir_reprise.bind(choix))
	S.G.fill(b, true)
	var rayon := px(Charte.RAYON_CARTE)
	var fond := Charte.PANNEAU.lerp(teinte, .16)
	for etat in ["normal", "disabled", "hover", "pressed", "focus"]:
		var st := Charte.style_pilule(fond.lerp(Charte.CREME, .06) if etat in ["hover", "pressed"] else fond, Color.TRANSPARENT, 0, 0)
		st.set_corner_radius_all(rayon)
		if risque:
			st.border_color = teinte
			st.set_border_width_all(maxi(2, px(2)))
		if etat == "focus":
			st.draw_center = false
			st.border_color = Charte.CREME
			st.set_border_width_all(maxi(2, px(2)))
		b.add_theme_stylebox_override(etat, st)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(marge)
	for cote in ["left", "right", "top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, px(14))
	b.add_child(marge)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", px(6))
	marge.add_child(col)
	var tete := HBoxContainer.new()
	tete.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tete.add_theme_constant_override("separation", px(8))
	col.add_child(tete)
	var rond := PanelContainer.new()
	rond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rond.custom_minimum_size = Vector2(px(28), px(28))
	rond.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rond.add_theme_stylebox_override("panel", Charte.style_pilule(teinte, Color.TRANSPARENT, 0, 0))
	var signe := _text(retour[2], px(15), Charte.CREME, Charte.TITRE_GRAS)
	signe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	signe.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rond.add_child(signe)
	tete.add_child(rond)
	var titre := _text(retour[1], px(24), teinte.lerp(Charte.CREME, .1), Charte.TITRE_FICHE)
	titre.clip_text = true
	S.G.fill(titre)
	tete.add_child(titre)
	var tendances: Array = retour[3]
	for i in RETOUR_DONNEES.size():
		col.add_child(_espace())
		col.add_child(_text(RETOUR_DONNEES[i], px(12), Charte.GRIS_VERT, Charte.TITRE_GRAS))
		var sens: int = tendances[i][0]
		var teinte_sens := Charte.GRIS_VERT if sens == 0 else (Charte.GAIN if tendances[i][1] else Charte.PERTE)
		var jauge := JaugeTendance.new(valeurs[i][0], valeurs[i][1], sens, teinte_sens, i == 2 and sens > 0)
		jauge.name = "MedicalReturnGauge_" + RETOUR_DONNEES[i]
		jauge.custom_minimum_size.y = px(16)
		col.add_child(jauge)
	col.add_child(_espace())
	col.add_child(_pastille("●", "CHARGE · " + str(retour[4]), Charte.REPOS if not risque else Charte.NORMAL, px(11)))
	b.custom_minimum_size.y = col.get_combined_minimum_size().y + px(28)
	marge.minimum_size_changed.connect(func(): if is_instance_valid(b): b.custom_minimum_size.y = marge.get_combined_minimum_size().y)
	return b

func _espace() -> Control:
	var vide := Control.new()
	vide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return vide

## Carte de choix : libellé, enjeu en pastilles ▲▼ ; un clic applique tout de suite. Le suivi en cours porte « ✓ EN COURS ».
func _option(nom_noeud: String, libelle: String, enjeux: Array, retenu: bool, actif: bool, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom_noeud
	b.set_meta("contextual_enabled", actif)
	Ferme.si(b, not actif, _motif_ferme(), "", Ferme.ECRAN)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	var fond := Charte.SELECTION if retenu else Charte.PANNEAU_2
	var rayon := px(Charte.RAYON_CARTE)
	for etat in ["normal", "disabled"]:
		var st := Charte.style_pilule(fond, Color.TRANSPARENT, 0, 0)
		st.set_corner_radius_all(rayon)
		b.add_theme_stylebox_override(etat, st)
	for etat in ["hover", "pressed"]:
		var st := Charte.style_pilule(fond.lerp(Charte.CREME, .10), Color.TRANSPARENT, 0, 0)
		st.set_corner_radius_all(rayon)
		b.add_theme_stylebox_override(etat, st)
	var focus := Charte.style_pilule(Color.TRANSPARENT, Charte.CREME, 0, 0)
	focus.draw_center = false
	focus.set_corner_radius_all(rayon)
	b.add_theme_stylebox_override("focus", focus)
	var marge := MarginContainer.new()
	marge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	S.full(marge)
	for cote in ["left", "right"]: marge.add_theme_constant_override("margin_" + cote, px(12))
	for cote in ["top", "bottom"]: marge.add_theme_constant_override("margin_" + cote, px(7))
	b.add_child(marge)
	var col := S.G.v(px(5))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not actif: col.modulate = Color(1, 1, 1, .6)
	marge.add_child(col)
	var haut := S.G.h(px(8))
	haut.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(haut)
	var titre := _text(libelle, px(14), S.TEXT, Charte.TITRE_GRAS)
	S.G.fill(titre)
	titre.clip_text = true
	haut.add_child(titre)
	if retenu: haut.add_child(_pastille("✓", "EN COURS", Charte.GAIN, px(11)))
	if not enjeux.is_empty():
		var bas := S.G.h(px(6))
		bas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(bas)
		for enjeu: Array in enjeux:
			var teinte: Color = Charte.GAIN if int(enjeu[2]) > 0 else (Charte.PERTE if int(enjeu[2]) < 0 else Charte.GRIS_VERT)
			bas.add_child(_pastille(str(enjeu[0]), str(enjeu[1]), teinte, px(11)))
	var hauteur := px(48)
	b.custom_minimum_size.y = hauteur
	marge.minimum_size_changed.connect(func(): if is_instance_valid(b): b.custom_minimum_size.y = maxf(hauteur, marge.get_combined_minimum_size().y))
	return b

## Tuile d'état : intitulé, valeur en couleur (le chiffre ou le mot est écrit), jauge quand la valeur est sur 100.
func _tuile(parent: Control, titre: String, valeur: String, teinte: Color, jauge: float) -> void:
	var tile := PanelContainer.new()
	tile.name = "MedicalState_" + titre.validate_node_name()
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", Charte.style_panneau(Charte.PANNEAU_2.lerp(teinte, .10), px(Charte.RAYON_CARTE), px(10)))
	S.G.fill(tile)
	parent.add_child(tile)
	var column := S.G.v(px(3))
	tile.add_child(column)
	column.add_child(_text(titre, px(11), S.MUTED, Charte.TITRE_GRAS))
	column.add_child(_text(valeur, px(24), teinte, Charte.TITRE_FICHE))
	if jauge >= 0.0:
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 100
		bar.value = clampf(jauge, 0.0, 100.0)
		bar.custom_minimum_size = Vector2(0, maxi(4, px(5)))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_theme_stylebox_override("background", Charte.style_pilule(Charte.PANNEAU_3, Color.TRANSPARENT, 0, 0))
		bar.add_theme_stylebox_override("fill", Charte.style_pilule(teinte, Color.TRANSPARENT, 0, 0))
		column.add_child(bar)

func _pastille(symbole: String, mot: String, teinte: Color, taille: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "MedicalPill_" + mot.validate_node_name()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	# Fond opaque (panneau teinté) : la pastille reste lisible posée sur la salle 3D comme sur un panneau.
	p.add_theme_stylebox_override("panel", Charte.style_pilule(Charte.PANNEAU.lerp(teinte, .18), Color.TRANSPARENT, px(8), px(2)))
	var l := _text((symbole + "  " if not symbole.is_empty() else "") + mot, taille, teinte.lerp(Charte.CREME, .25), Charte.TITRE_GRAS)
	l.name = "MedicalPillText"
	p.add_child(l)
	return p

func _text(value: Variant, size: int, color: Color = S.TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = str(value)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", maxi(12, size))
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", font if font != null else Charte.TEXTE)
	return l

# --- Petites fenêtres posées sur la salle (Échap les ferme avant le menu) ---

## Bouton secondaire qui reçoit le focus : texte crème et contour crème (lisible, jamais encre sur noir).
func _focus_lisible(button: Button) -> void:
	button.add_theme_color_override("font_focus_color", S.TEXT)
	var focus := Charte.style_pilule(Color.TRANSPARENT, Charte.CREME, 16, 6)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)

## Clic sur un nom = fiche complète posée sur l'infirmerie (comme l'entretien) ; « Retour » ou Échap la referme,
## on ne quitte jamais la salle. Elle reste ouverte quand la salle se redessine.
func open_full_sheet(id: String) -> void:
	close_full_sheet()
	if id.is_empty(): return
	MiniFiche.cacher(app)
	var trouve: Dictionary = load("res://ui/immersive08/fiche_commune.gd").trouver(app, id, "squad")
	if trouve.is_empty() or not is_instance_valid(ui): return
	var page := Control.new()
	page.name = "MedicalPlayerSheet"
	S.full(page)
	ui.add_child(page)
	_page_fiche = page
	PetiteFenetre.enregistrer(page, close_full_sheet)
	var fond := ColorRect.new()
	fond.color = Charte.FOND
	S.full(fond)
	page.add_child(fond)
	var column := S.frame(page, px(16))
	var back := S.button("←   RETOUR À L’INFIRMERIE", close_full_sheet)
	back.name = "MedicalPlayerSheetBack"
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.custom_minimum_size.y = px(40)
	back.add_theme_font_override("font", Charte.TITRE_GRAS)
	back.add_theme_font_size_override("font_size", px(15))
	_focus_lisible(back)
	column.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.G.fill(scroll, true)
	column.add_child(scroll)
	var fiche: Control = load("res://ui/immersive08/player_canvas.gd").build(app, trouve.joueur, "squad")
	fiche.name = "MedicalPlayerSheetCanvas"
	scroll.add_child(fiche)
	# Les actions de gestion de la fiche attendent la sortie de la salle.
	load("res://ui/contextual/live_view.gd").neutraliser(fiche)
	_fiche_id = id
	back.call_deferred("grab_focus")

func close_full_sheet() -> void:
	_fiche_id = ""
	if is_instance_valid(_page_fiche): _page_fiche.queue_free()
	_page_fiche = null

# --- Commandes (le moteur décide ; la vue n'invente rien) ---

## « CONTINUER » : sortie quand l'échange est terminé ; sinon prise de connaissance du suivi, puis sortie à l'enregistrement.
func _continue() -> void:
	if app.waiting: return
	if bool(meeting_data.get("completed", false)):
		director.close_room()
		return
	if _ack_attendu():
		_sortie_apres_ack = true
		_acknowledge()
	elif not _suivi_garde().is_empty():
		_sortie_apres_ack = true
		_choisir_protocole(_suivi_garde())

func _sortie_differee(essais: int = 0) -> void:
	if not is_inside_tree() or not bool(meeting_data.get("completed", false)): return
	if app.waiting:
		if essais < 600: get_tree().process_frame.connect(_sortie_differee.bind(essais + 1), CONNECT_ONE_SHOT)
		return
	director.close_room()

func _acknowledge() -> void:
	if app.waiting or bool(meeting_data.get("completed", false)) or not bool(meeting_data.get("ackAllowed", false)): return
	var meeting_id := str(meeting_data.get("meetingId", ""))
	if meeting_id.is_empty(): return
	director.command("club_meeting_ack", {"meetingId":meeting_id})

## Clic direct sur un suivi : il est appliqué tout de suite (à partir de la prochaine séance, côté moteur).
func _choisir_protocole(key: String) -> void:
	if app.waiting or not _protocol_allowed(): return
	selected_protocol = key
	_confirm_protocol()

func _confirm_protocol() -> void:
	if app.waiting or not _protocol_allowed(): return
	if not str(meeting_data.get("meetingId", "")).is_empty() and selected_id != _entry_id: return
	var offered := false
	for protocol: Dictionary in _medical().get("protocols", []):
		if str(protocol.get("key", "")) == selected_protocol: offered = true
	if not offered: return
	director.command("medical_protocol", {"context":_support().context, "id":selected_id, "protocol":selected_protocol})

func _choisir_reprise(choix: String) -> void:
	if app.waiting or not _return_allowed(): return
	director.command("medical_return", {"context":_support().context, "id":selected_id, "choice":choix})

func _set_load(mode: String) -> void:
	if app.waiting or not _editable() or int(_player().get("injury", 0)) > 0 or mode not in ["repos", "collective"]: return
	if not str(meeting_data.get("meetingId", "")).is_empty() and selected_id != _entry_id: return
	director.command("set_player_load", {"playerId":selected_id, "mode":mode})
