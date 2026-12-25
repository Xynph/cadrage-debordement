extends Control
## Écran principal de l'entraînement (présentation B, 08/12/2026) : deux semaines, une ligne AVANTS et une ligne
## TROIS-QUARTS par jour, séances collectives sur toute la hauteur, palette en bas. Moteur : model.calendarPlanning.camps ;
## commandes calendar_session_add / _remove / _move, calendar_week_copy et calendar_follow_assistant. Aucun état de jeu ici : l'écran
## montre, le moteur décide. Coordonnées en unités du gabarit (toile 2248 × 1230).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const P = preload("res://ui/immersive08/projection.gd")
const Charte = preload("res://ui/charte.gd")
const Mois = preload("res://ui/immersive08/training_mois.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Ferme = preload("res://ui/ferme.gd")
const BarreQuiMene = preload("res://ui/immersive08/barre_qui_mene.gd")
const Effets = preload("res://ui/immersive08/training_effets_semaine.gd")

const LIGNES := ["avants", "arrieres"]
const NOMS_LIGNE := {"avants": "AVANTS", "arrieres": "TROIS-\nQUARTS", "collectif": "COLLECTIF"}
const TROIS_QUARTS := Color("f0d264")
const TEINTE_LIGNE := {"avants": Charte.CONFIANCE, "arrieres": TROIS_QUARTS, "collectif": Charte.CREME}
const JOURS := ["LUN", "MAR", "MER", "JEU", "VEN", "SAM", "DIM"]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const GLISSE := "seance_calendrier"
const HAUT_SEMAINE := 86.0
const H_SEMAINE := 446.0
const Y_PALETTE := 996.0
const H_PALETTE := 224.0
const X_JOURS := 188.0
const L_JOUR := 286.4
const PAS_JOUR := 294.4
const Y_CASES := 40.0
## Hauteur des cases : la ligne d'effets de la semaine (Effets.HAUTEUR) tient dessous, dans le bloc de la semaine.
const H_CASES := 350.0

## Hachures d'une case interdite et pointillé d'une case permise, pendant le glisser.
class Marque extends Control:
	var permis := false
	var vise := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if permis:
			draw_rect(r, Color(Charte.GAIN, .22 if vise else .10))
			var coins := [Vector2(2, 2), Vector2(size.x - 2, 2), Vector2(size.x - 2, size.y - 2), Vector2(2, size.y - 2)]
			for i in 4: draw_dashed_line(coins[i], coins[(i + 1) % 4], Charte.GAIN, 3.0, 10.0)
			return
		draw_rect(r, Color(0, 0, 0, .55))
		var pas := maxf(10.0, size.x / 11.0)
		var x := -size.y
		while x < size.x:
			draw_line(Vector2(x, size.y), Vector2(x + size.y, 0), Color(Charte.PERTE, .75 if vise else .45), pas * .28)
			x += pas
		draw_rect(r.grow(-1), Charte.PERTE, false, 3.0)
		if vise:
			var c := size / 2.0
			var rayon := minf(size.x, size.y) * .22
			draw_circle(c, rayon * 1.25, Charte.PERTE)
			draw_arc(c, rayon * .75, 0, TAU, 48, Color.WHITE, rayon * .22, true)
			var d := Vector2(1, 1).normalized() * rayon * .75
			draw_line(c - d, c + d, Color.WHITE, rayon * .22, true)

var page: Control
## Hauteurs de la grille, resserrées quand la barre « Qui mène le match ? » manque de place.
var h_semaine := H_SEMAINE
var h_cases := H_CASES
var y_palette := Y_PALETTE
var app: Control
var camps: Dictionary
var etat: Dictionary
var semaines: Array = []
var depart := 0
var verrou := false
## date -> {jour, semaine, rects:{ligne: Rect2 dans ce calque}}
var jours: Dictionary = {}
var _marques: Array = []
var _glisse: Dictionary = {}

static func disponible(application: Control) -> bool:
	var c: Variant = application.model.get("calendarPlanning", {}).get("camps")
	return c is Dictionary and not c.get("semaines", []).is_empty()

static func construire(toile: Control) -> void:
	var vue := new()
	vue.name = "TrainingCalendar"
	vue.page = toile
	vue.app = toile.app
	vue.etat = toile.state
	vue.verrou = toile.locked
	vue.camps = toile.app.model.calendarPlanning.camps
	vue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toile.add_child(vue)
	D.place(vue, Rect2(0, 0, 2248, 1230))
	vue._monter()
	# Séance visée (lien « Préparer un atelier touche » de l'après-match) : sa fiche s'ouvre, comme sur l'ancien mois.
	if toile.state.get("seance_cible") is Dictionary: load("res://ui/immersive08/seance_effets.gd").rendre(toile)

func _monter() -> void:
	semaines = camps.get("semaines", [])
	var date := str(etat.get("cal_date", ""))
	if not date.is_empty():
		for i in semaines.size():
			if semaines[i].jours.any(func(j: Dictionary): return j.date == date): etat.cal_semaine = i
		etat.erase("cal_date")
	depart = clampi(int(etat.get("cal_semaine", 0)), 0, maxi(0, semaines.size() - 2))
	etat.cal_semaine = depart
	_entete()
	_qui_mene()
	for rang in mini(2, semaines.size() - depart):
		_semaine(semaines[depart + rang], depart + rang, HAUT_SEMAINE + rang * (h_semaine + 10))
	_palette()

## La barre « Qui mène le match ? » en bas : elle prend la place libre sous la page ; ce qui manque (720p) est repris
## sur la hauteur des deux semaines, sans rien retirer.
func _qui_mene() -> void:
	h_semaine = H_SEMAINE
	h_cases = H_CASES
	y_palette = Y_PALETTE
	var next: Variant = app.model.get("next")
	if not next is Dictionary or next.is_empty() or not app._live().is_empty(): return
	var libre := BarreQuiMene.place_en_plus(app)
	# La palette finit à 1220 ; la barre et son écart demandent 80 unités de plus que la place libre.
	var manque := maxf(0.0, 80.0 - libre)
	h_semaine -= manque / 2.0
	h_cases -= manque / 2.0
	y_palette -= manque
	var barre := BarreQuiMene.creer(app, next, Callable(), BarreQuiMene.lien_reglages(app))
	add_child(barre)
	D.place(barre, Rect2(0, 1230.0 + libre - BarreQuiMene.HAUTEUR, 2248, BarreQuiMene.HAUTEUR))
	var conteneur := page.get_parent() as Control
	if conteneur != null: conteneur.custom_minimum_size.y = maxf(conteneur.custom_minimum_size.y, C.px(1230.0 + libre))

# --- En-tête -------------------------------------------------------------------------------------------------------

func _entete() -> void:
	app.heading = D.text(self, 2, 62, "ENTRAÎNEMENT", 60, Charte.IVOIRE, 800, 430)
	app.heading.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	_fleche(Rect2(346, 12, 60, 60), "‹", "TrainingCalendarPrev", depart > 0, -1)
	var fin := mini(depart + 1, semaines.size() - 1)
	var plage := "%s – %s" % [_court(str(semaines[depart].jours[0].date)), _court(str(semaines[fin].jours[6].date))]
	var texte := D.text(self, 566, 55, plage, 38, Charte.IVOIRE, 800, 300, HORIZONTAL_ALIGNMENT_CENTER)
	texte.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	texte.name = "TrainingCalendarRange"
	_fleche(Rect2(726, 12, 60, 60), "›", "TrainingCalendarNext", depart < semaines.size() - 2, 1)

	var voir := _bouton(self, Rect2(1924, 12, 324, 60), "Voir l’entraînement", "ContextualObserveTraining", Charte.REPOS, false, "eye",
		func(): app.contextual_director.open_training())
	# Écran verrouillé (match, saison finie) : ce bouton le dit une fois, les autres commandes restent seulement grisées.
	Ferme.si(voir, not app._live().is_empty() or app.model.get("meta", {}).get("phase") == "ended", "match" if not app._live().is_empty() else "saison_finie")
	_bouton(self, Rect2(1734, 12, 180, 60), "Groupes", "TrainingOpenGroups", Charte.GAIN, false, "people", func(): page._open_tab(1))
	var collectif: Dictionary = app.model.get("decisions", {}).get("training", {}).get("collective", {})
	if not collectif.get("options", []).is_empty():
		var nom := "Priorité"
		for o: Dictionary in collectif.options:
			if o.get("id") == collectif.get("selected"): nom = str(o.label)
		var b := _bouton(self, Rect2(1398, 4, 326, 68), _deux_lignes(nom) + "  ▾", "TrainingPriority", Charte.INTENSIF, false, "flag", func(): _priorites(collectif))
		Ferme.si(b, not collectif.get("available", false), _motif_ferme(), "", Ferme.ECRAN if verrou else Ferme.MOT)
		b.accessibility_name = "Priorité de la semaine : " + nom
	_adjoint(Rect2(798, 12, 320, 60))
	_recopier(Rect2(1128, 4, 260, 68))

## Pourquoi une commande de la semaine est fermée : match en cours, saison finie, séance déjà faite, sinon hors championnat.
func _motif_ferme() -> String:
	var cle: String = Ferme.entrainement(app)
	if cle != "ferme": return cle
	return "seance_faite" if bool(app.model.get("meta", {}).get("trained", false)) else "hors_saison"

## Libellé long coupé en deux lignes à l'espace le plus proche du milieu : jamais tronqué.
static func _deux_lignes(texte: String) -> String:
	if texte.length() <= 14: return texte
	var coupe := -1
	for i in texte.length():
		if texte[i] == " " and (coupe < 0 or absi(2 * i - texte.length()) < absi(2 * coupe - texte.length())): coupe = i
	return texte if coupe < 0 else texte.substr(0, coupe) + "\n" + texte.substr(coupe + 1)

func _fleche(r: Rect2, signe: String, id: String, actif: bool, sens: int) -> void:
	var b := _bouton(self, r, signe, id, Charte.IVOIRE_2, false, "", func():
		etat.cal_semaine = depart + sens
		etat.erase("cal_jour")
		etat.erase("seance_cible")
		app._render())
	b.disabled = not actif
	b.accessibility_name = "Semaine suivante" if sens > 0 else "Semaine précédente"

## Première semaine affichée que l'on peut encore composer : celle de « Suivre l'adjoint » et de la recopie.
func _semaine_adjoint() -> Dictionary:
	for i in range(depart, mini(depart + 2, semaines.size())):
		if bool(semaines[i].get("modifiable", false)): return semaines[i]
	return {}

func _adjoint(r: Rect2) -> void:
	var fiche: Dictionary = camps.get("adjoint", {})
	var semaine := _semaine_adjoint()
	var suivi := bool(semaine.get("adjointSuivi", false))
	var b := _bouton(self, r, "", "TrainingFollowAssistant", Charte.GAIN if suivi else Charte.DORE, suivi, "", func():
		var s := _semaine_adjoint()
		if not s.is_empty() and not bool(s.get("adjointSuivi", false)): app._command("calendar_follow_assistant", {"weekStart": s.weekStart}))
	Ferme.si(b, verrou or semaine.is_empty(), _motif_ferme(), "", Ferme.ECRAN)
	var nom := str(fiche.get("nom")) if fiche.get("nom") != null else str(fiche.get("role", ""))
	b.accessibility_name = ("Avis de l’adjoint suivi · " if suivi else "Suivre l’adjoint · ") + nom
	var id := str(fiche.get("id")) if fiche.get("id") != null else ""
	var personne := {"id": id, "name": nom}
	for team: Dictionary in app.model.get("staff", {}).get("teams", []):
		for membre: Dictionary in team.get("members", []):
			if str(membre.get("id", "")) == id: personne = membre
	var visage := G.portrait(int(personne.get("portraitIndex", posmod(id.hash(), 32))), C.px(56), personne)
	visage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visage.name = "TrainingAssistantFace"
	b.add_child(visage)
	D.place(visage, Rect2(8, 2, 56, 56))
	var encre: Color = Charte.ENCRE if suivi else Charte.IVOIRE
	var haut := D.text(b, 76, 28, "✓ ADJOINT SUIVI" if suivi else "SUIVRE L’ADJOINT", 26, encre, 800, r.size.x - 86)
	haut.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	haut.name = "TrainingAssistantState"
	var bas := D.text(b, 76, 52, nom, 20, encre if suivi else Charte.IVOIRE_2, 600, r.size.x - 86)
	bas.name = "TrainingAssistantName"
	for l: Label in [haut, bas]: l.mouse_filter = Control.MOUSE_FILTER_IGNORE

## Un clic : la semaine visée reprend les séances de la semaine d'avant (jours de match et jours passés inchangés).
func _recopier(r: Rect2) -> void:
	var semaine := _semaine_adjoint()
	var b := _bouton(self, r, "Recopier la semaine", "TrainingCopyWeek", Charte.IVOIRE_2, false, "", func():
		var s := _semaine_adjoint()
		if not s.is_empty(): app._command("calendar_week_copy", {"weekStart": s.weekStart}))
	# Une seule ligne : « Recopier la semaine » à la taille des petits boutons tient dans la place et reste lisible (≥ 11 px).
	b.add_theme_font_size_override("font_size", C.font_px(21))
	# Match et saison finie : « Voir l’entraînement » le dit déjà. Été et séance faite : la raison s’écrit ici, pour toute la barre.
	var dit_ailleurs: bool = not app._live().is_empty() or app.model.get("meta", {}).get("phase") == "ended"
	Ferme.si(b, verrou or not bool(semaine.get("recopiable", false)), _motif_ferme() if verrou or semaine.is_empty() else "semaine_vide", "", Ferme.ECRAN if dit_ailleurs else Ferme.MOT)
	b.accessibility_name = "Recopier la semaine d’avant"

func _priorites(collectif: Dictionary) -> void:
	var options: Array = collectif.get("options", [])
	var fond := Fenetre.ouvrir(page, "TrainingPriorityWindow", "PRIORITÉ DE LA SEMAINE", "flag", 640, 100.0 + options.size() * 72.0)
	for i in options.size():
		var o: Dictionary = options[i]
		var choisi: bool = o.get("id") == collectif.get("selected")
		_bouton(fond, Rect2(30, 84 + i * 72, 580, 62), str(o.label), "CollectiveFocus_" + str(o.id), Charte.INTENSIF, choisi, "", func():
			Fenetre.fermer(page, "TrainingPriorityWindow")
			if not choisi: app._command("set_collective_focus", {"focus": o.id}))

# --- Semaines ------------------------------------------------------------------------------------------------------

func _semaine(s: Dictionary, indice: int, y: float) -> void:
	var bloc := D.rect(self, Rect2(0, y, 2248, h_semaine), Color(Charte.PANNEAU, .92), 14)
	bloc.name = "TrainingWeek_%d" % (indice - depart)
	bloc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Pré-saison (moteur : programme-presaison.cjs) : phase du programme, « ✓ » quand l'adjoint a composé la semaine.
	if s.get("phase") is Dictionary:
		var mot := ("✓ " if bool(s.get("adjointSuivi", false)) else "") + str(s.phase.get("court", ""))
		var phase := D.text(self, 94, y + 29, mot, 22, Charte.GAIN if bool(s.get("adjointSuivi", false)) else Charte.DORE, 800, 176, HORIZONTAL_ALIGNMENT_CENTER)
		phase.name = "TrainingWeekPhase_%d" % (indice - depart)
		phase.tooltip_text = str(s.phase.get("nom", ""))
	elif bool(s.get("adjointSuivi", false)):
		var suivi := D.text(self, 94, y + 29, "✓ ADJOINT", 22, Charte.GAIN, 800, 160, HORIZONTAL_ALIGNMENT_CENTER)
		suivi.name = "TrainingWeekFollowed_%d" % (indice - depart)
	for l in 2:
		var h := (h_cases - 8) / 2.0
		var etiquette := D.rect(self, Rect2(12, y + Y_CASES + l * (h + 8), 164, h), TEINTE_LIGNE[LIGNES[l]], 10)
		etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lignes: PackedStringArray = str(NOMS_LIGNE[LIGNES[l]]).split("\n")
		for k in lignes.size():
			var t := D.text(etiquette, 82, h / 2.0 + 10 + (k - (lignes.size() - 1) / 2.0) * 32, lignes[k], 28, Charte.ENCRE, 800, 156, HORIZONTAL_ALIGNMENT_CENTER)
			t.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	for i in s.jours.size():
		_jour(s, s.jours[i], i, X_JOURS + i * PAS_JOUR, y)
	Effets.poser(self, app, str(s.weekStart), indice - depart, Rect2(12, y + Y_CASES + h_cases + 6, 2224, Effets.HAUTEUR), X_JOURS, TEINTE_LIGNE)

func _jour(s: Dictionary, j: Dictionary, i: int, x: float, y: float) -> void:
	var date := str(j.date)
	var passe := bool(j.get("passe", false))
	var aujourdhui := bool(j.get("aujourdhui", false))
	var titre := D.text(self, x + 6, y + 29, "%s %d" % [JOURS[i], int(date.substr(8, 2))], 26, Charte.DORE if aujourdhui else Charte.IVOIRE_2, 800, L_JOUR - 12)
	titre.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	var colonne := Control.new()
	colonne.name = "TrainingDayColumn_" + date
	add_child(colonne)
	D.place(colonne, Rect2(x, y + Y_CASES, L_JOUR, h_cases))
	colonne.set_drag_forwarding(Callable(), _peut.bind(date, "", colonne), _lacher.bind(date, "", colonne))
	if passe: colonne.modulate = Color(1, 1, 1, .45)
	var conge := bool(j.get("conge", false))
	var ouvert := not passe and not conge and bool(s.get("modifiable", false)) and not verrou

	var communes: Array = []
	var propres := {"avants": [], "arrieres": []}
	var vues := {}
	for ligne: String in LIGNES:
		for seance: Dictionary in j.get(ligne, []):
			if str(seance.camp) == "collectif":
				if not vues.has(seance.id): communes.append(seance)
				vues[seance.id] = true
			else: propres[ligne].append(seance)
	var match_jour: Variant = j.get("match")
	var moitie := (h_cases - 8) / 2.0
	var haut := 0.0
	var rects := {"avants": Rect2(x, y + Y_CASES, L_JOUR, moitie), "arrieres": Rect2(x, y + Y_CASES + moitie + 8, L_JOUR, moitie)}

	if conge:
		var vacances := D.text(colonne, L_JOUR / 2.0, h_cases / 2.0 + 10, "CONGÉS", 28, Charte.IVOIRE_3, 700, L_JOUR, HORIZONTAL_ALIGNMENT_CENTER)
		vacances.name = "TrainingDayOff_" + date
	elif match_jour is Dictionary:
		for seance: Dictionary in communes:
			_seance(colonne, Rect2(0, haut, L_JOUR, 56), seance, date, "", ouvert)
			haut += 62
		if communes.is_empty() and ouvert:
			_creneau(colonne, Rect2(0, 0, L_JOUR, 56), date, "", "TrainingSlot_%s_match" % date)
			haut = 62
		_match(colonne, Rect2(0, haut, L_JOUR, h_cases - haut), match_jour, date)
	elif propres.avants.is_empty() and propres.arrieres.is_empty() and not communes.is_empty():
		var h := (h_cases - 8 * (communes.size() - 1)) / communes.size()
		for k in communes.size():
			_seance(colonne, Rect2(0, k * (h + 8), L_JOUR, h), communes[k], date, "", ouvert)
	else:
		for seance: Dictionary in communes:
			_seance(colonne, Rect2(0, haut, L_JOUR, 52), seance, date, "", ouvert)
			haut += 58
		var reste := (h_cases - haut - 8) / 2.0
		for l in 2:
			var ligne: String = LIGNES[l]
			var haut_ligne := haut + l * (reste + 8)
			rects[ligne] = Rect2(x, y + Y_CASES + haut_ligne, L_JOUR, reste)
			var liste: Array = propres[ligne]
			if liste.is_empty():
				if ouvert and communes.size() < int(camps.get("maxParCase", 2)):
					_creneau(colonne, Rect2(0, haut_ligne, L_JOUR, reste), date, ligne, "TrainingSlot_%s_%s" % [date, ligne])
				continue
			var h := (reste - 6 * (liste.size() - 1)) / liste.size()
			for k in liste.size():
				_seance(colonne, Rect2(0, haut_ligne + k * (h + 6), L_JOUR, h), liste[k], date, ligne, ouvert)
	jours[date] = {"jour": j, "semaine": s, "rects": rects}
	var cible: Dictionary = etat.get("seance_cible", {})
	if str(cible.get("date", etat.get("cal_jour", ""))) == date:
		var cadre := Panel.new()
		cadre.name = "TrainingDayTarget"
		cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cadre.add_theme_stylebox_override("panel", C.box(Color.TRANSPARENT, Charte.DORE, 10, 4))
		add_child(cadre)
		D.place(cadre, Rect2(x - 4, y + Y_CASES - 4, L_JOUR + 8, h_cases + 8))

static func couleur(kind: String) -> Color:
	return Mois.FAMILLES[Mois.FAMILLE_DE.get(kind, "technique")][1]

func _plat(fond: Color, bord: Color = Color.TRANSPARENT, epais: int = 0) -> StyleBoxFlat:
	var boite := StyleBoxFlat.new()
	boite.bg_color = fond
	boite.set_corner_radius_all(maxi(3, C.px(10)))
	boite.border_color = bord
	boite.set_border_width_all(epais)
	return boite

func _case(parent: Control, r: Rect2, id: String, fond: Color, bord: Color = Color.TRANSPARENT, epais: int = 0) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", _plat(fond, bord, epais))
	for e in ["hover", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(e, _plat(fond.lightened(.14), bord, epais))
	b.add_theme_stylebox_override("disabled", _plat(fond, bord, epais))
	b.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.IVOIRE, 2))
	parent.add_child(b)
	D.place(b, r)
	return b

func _mot(parent: Control, x: float, base: float, texte: String, taille: int, encre: Color, largeur: float, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := D.text(parent, x + (largeur / 2.0 if align == HORIZONTAL_ALIGNMENT_CENTER else 0.0), base, texte, taille, encre, 800, largeur, align)
	l.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _picto(parent: Control, kind: String, r: Rect2, encre: Color) -> void:
	var icone := Mois.icone_seance(kind, r.size.x)
	icone.self_modulate = encre
	parent.add_child(icone)
	D.place(icone, r)

## Une séance posée : bloc plein de la couleur de sa famille ; se glisse, se retire (×), un clic ouvre le créneau.
func _seance(parent: Control, r: Rect2, seance: Dictionary, date: String, ligne: String, ouvert: bool) -> void:
	var cle := str(seance.id).replace(":", "_")
	var actif := ouvert and bool(seance.get("modifiable", false))
	# Séance répétée (carrière à vrais choix) : « ½ » sur la 2e de sa famille dans la semaine, éteinte ensuite.
	var reduits := Effets.reduites(app, seance)
	var eteinte := Effets.eteinte(reduits)
	var encre: Color = Charte.IVOIRE_2 if eteinte else Charte.ENCRE
	var b := _case(parent, r, "TrainingSession_" + cle, couleur(str(seance.kind)).lerp(Charte.PANNEAU, .66) if eteinte else couleur(str(seance.kind)))
	b.set_meta("seance", seance)
	b.set_meta("eteinte", eteinte)
	b.accessibility_name = str(seance.label)
	var nom := str(seance.label).to_upper()
	var grand := r.size.y >= 150
	var signe := 0.0
	if not reduits.is_empty():
		signe = Effets.signes(b, r.size.x - 54, 10.0 if grand else r.size.y / 2 - 16, reduits, TEINTE_LIGNE, "TrainingRepeat_" + cle, str(seance.kind), Mois.icone_seance)
	if grand:
		_picto(b, str(seance.kind), Rect2(r.size.x / 2 - 24, r.size.y / 2 - 54, 48, 48), encre)
		_mot(b, 8, r.size.y / 2 + 36, nom, 29, encre, r.size.x - 16)
	else:
		_mot(b, 40, r.size.y / 2 + 10, nom, 27, encre, r.size.x - 92 - signe)
		_picto(b, str(seance.kind), Rect2(10, r.size.y / 2 - 13, 26, 26), encre)
	b.set_drag_forwarding(_tirer.bind(_charge(seance, date)) if actif else Callable(), _peut.bind(date, ligne, b), _lacher.bind(date, ligne, b))
	if not actif: return
	b.pressed.connect(func(): _liste(date, ligne, seance))
	var x := Button.new()
	x.name = "TrainingRemove_" + cle
	x.text = "×"
	x.focus_mode = Control.FOCUS_ALL
	x.accessibility_name = "Retirer " + str(seance.label)
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.add_theme_font_size_override("font_size", C.font_px(30))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: x.add_theme_color_override(k, encre)
	var vide := StyleBoxEmpty.new()
	for e in ["normal", "pressed", "hover_pressed"]: x.add_theme_stylebox_override(e, vide)
	x.add_theme_stylebox_override("hover", _plat(Color(1, 1, 1, .45)))
	x.add_theme_stylebox_override("focus", _plat(Color.TRANSPARENT, Charte.ENCRE, 2))
	b.add_child(x)
	# 50 unités : au moins 24 px en 720p.
	D.place(x, Rect2(r.size.x - 51, 1, 50, 50))
	x.pressed.connect(func(): app._command("calendar_session_remove", {"sessionId": seance.id}))

func _creneau(parent: Control, r: Rect2, date: String, ligne: String, id: String) -> void:
	var b := _case(parent, r, id, Color(Charte.GAIN, .07), Color(Charte.IVOIRE_2, .35), 2)
	b.accessibility_name = "Ajouter une séance"
	_mot(b, 0, r.size.y / 2 + 14, "+", 40, Charte.IVOIRE_2, r.size.x)
	b.pressed.connect(func(): _liste(date, ligne, {}))
	b.set_drag_forwarding(Callable(), _peut.bind(date, ligne, b), _lacher.bind(date, ligne, b))

func _match(parent: Control, r: Rect2, rencontre: Dictionary, date: String) -> void:
	var club := _adversaire(rencontre)
	var b := _case(parent, r, "TrainingMatch_" + date, Charte.IVOIRE)
	var amical := bool(rencontre.get("amical", false))
	if amical:
		b.pressed.connect(func(): app._open_reprise_decision())
		b.set_drag_forwarding(Callable(), _peut.bind(date, "", b), _lacher.bind(date, "", b))
	if amical and rencontre.get("adversaireId") == null:
		# Adversaire pas encore arrêté : le jour est pris, sans affiche.
		_mot(b, 8, r.size.y / 2 + 10, "AMICAL", 34, Charte.ENCRE, r.size.x - 16)
		b.accessibility_name = "Match amical"
		return
	var ecusson := G.crest(club, C.px(110))
	ecusson.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(ecusson)
	D.place(ecusson, Rect2(r.size.x / 2 - 55, r.size.y / 2 - 125, 110, 110))
	var nom := G.club_name(club)
	var taille := 34
	while taille > 20 and Charte.TITRE_FICHE.get_string_size(nom.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x > C.px(r.size.x - 16): taille -= 1
	var adversaire := _mot(b, 8, r.size.y / 2 + 36, nom.to_upper(), taille, Charte.ENCRE, r.size.x - 16)
	adversaire.name = "TrainingMatchAdversaire"
	# Nom encore trop large à la plus petite taille : deux lignes plutôt qu'une coupe.
	if Charte.TITRE_FICHE.get_string_size(adversaire.text, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x > C.px(r.size.x - 16):
		D.fit_title(adversaire, r.size.x - 16, 60)
	_mot(b, 8, r.size.y / 2 + 76, ("AMICAL · " if amical else "") + ("DOMICILE" if rencontre.get("domicile", false) else "EXTÉRIEUR"), 24, Charte.ENCRE, r.size.x - 16)
	b.accessibility_name = ("Match amical · " if amical else "Match · ") + nom
	if amical: return
	b.pressed.connect(func(): app.Immersive.open_preparation(app, 0))
	b.set_drag_forwarding(Callable(), _peut.bind(date, "", b), _lacher.bind(date, "", b))

func _adversaire(rencontre: Dictionary) -> Dictionary:
	var sources: Array = [app.model.get("calendarPlanning", {}).get("fixtures", []), app.model.get("calendar", []), app.model.get("amicaux", [])]
	for liste: Variant in sources:
		if not liste is Array: continue
		for f: Dictionary in liste:
			if str(f.get("id", "")) != str(rencontre.get("fixtureId", "")): continue
			var cote: Variant = f.get("away" if rencontre.get("domicile", false) else "home")
			if cote is Dictionary: return cote
	return {"id": rencontre.get("adversaireId")}

# --- Palette -------------------------------------------------------------------------------------------------------

func _palette() -> void:
	var fond := D.rect(self, Rect2(0, y_palette, 2248, H_PALETTE), Color(Charte.PANNEAU, .92), 14)
	fond.name = "TrainingPalette"
	fond.set_drag_forwarding(Callable(), _peut_retirer, _retirer)
	var rangees := {"collectif": [], "avants": [], "arrieres": []}
	for s: Dictionary in camps.get("seances", []):
		rangees[str(s.camp) if rangees.has(str(s.camp)) else "collectif"].append(s)
	var colonnes: int = maxi(8, ceili(rangees.collectif.size() / 2.0))
	var largeur := (2248.0 - 200.0 - 12.0 - (colonnes - 1) * 8.0) / colonnes
	var rang := 0
	for camp: String in ["collectif", "avants", "arrieres"]:
		var liste: Array = rangees[camp]
		var hauteur := 104.0 if camp == "collectif" else 50.0 # 50 : au moins 24 px en 720p
		var y: float = 8 + rang * 54
		var etiquette := D.rect(fond, Rect2(12, y, 176, hauteur), TEINTE_LIGNE[camp], 10)
		etiquette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_mot(etiquette, 2, hauteur / 2 + 9, str(NOMS_LIGNE[camp]).replace("\n", ""), 24, Charte.ENCRE, 172)
		for i in liste.size():
			_vignette(fond, Rect2(200 + (i % colonnes) * (largeur + 8), y + floori(i / float(colonnes)) * 54, largeur, 50), liste[i])
		rang += 2 if camp == "collectif" else 1
	# Sélections (joueurs retenus, retour prévu) : au bout de la dernière rangée, libre de vignettes ; une séance lâchée
	# dessus est retirée comme sur le reste de la palette.
	if Mois.pastille_selections(fond, app, 2236.0, 178.0, "TrainingCalendarSelections", true) > 0.0:
		(fond.find_child("InternationalAvailabilityOpen", true, false) as Control).set_drag_forwarding(Callable(), _peut_retirer, _retirer)

func _vignette(parent: Control, r: Rect2, s: Dictionary) -> void:
	var b := _case(parent, r, "TrainingPalette_" + str(s.label).validate_node_name().replace(" ", "_"), Charte.PANNEAU_2)
	b.accessibility_name = str(s.label)
	var barre := D.rect(b, Rect2(0, 0, 8, r.size.y), couleur(str(s.kind)), 3)
	barre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Icône de la famille du moteur : la même que sur les séances posées et dans le signe d'une séance répétée.
	_picto(b, str(s.kind), Rect2(14, r.size.y / 2 - 10, 20, 20), Charte.IVOIRE_2)
	var x := 40.0
	# Un atelier par camp : le carré aux deux couleurs.
	if str(s.label) == "Ateliers par poste":
		for l in 2: D.rect(b, Rect2(40, 13 + l * 11, 22, 11), TEINTE_LIGNE[LIGNES[l]], 2).mouse_filter = Control.MOUSE_FILTER_IGNORE
		x = 68.0
	var nom := D.text(b, x, 32, str(s.label), 22 if str(s.label).length() <= 18 else 19, Charte.IVOIRE, 700, r.size.x - x - 6)
	nom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var charge := {"type": GLISSE, "id": "", "kind": s.kind, "label": s.label, "camp": s.camp, "cibles": s.cibles, "date": "", "jourDeMatch": s.get("jourDeMatch", false)}
	b.set_drag_forwarding(Callable() if verrou else _tirer.bind(charge), _peut_retirer, _retirer)

# --- Glisser-déposer -----------------------------------------------------------------------------------------------

func _charge(seance: Dictionary, date: String) -> Dictionary:
	return {"type": GLISSE, "id": seance.id, "kind": seance.kind, "label": seance.label, "camp": seance.camp, "cibles": seance.cibles,
		"date": date, "jourDeMatch": str(seance.label) == "Activation"}

## Mêmes règles que le moteur : jour ouvert, ligne permise, match réservé à l'activation, pas de doublon, deux par case.
func permis(charge: Dictionary, date: String, ligne: String) -> bool:
	if verrou or not jours.has(date): return false
	var info: Dictionary = jours[date]
	var j: Dictionary = info.jour
	if bool(j.get("passe", false)) or not bool(info.semaine.get("modifiable", false)): return false
	if date == str(charge.date): return false
	if not ligne.is_empty() and ligne not in charge.cibles: return false
	if j.get("match") is Dictionary and not bool(charge.jourDeMatch): return false
	for l: String in LIGNES:
		for autre: Dictionary in j.get(l, []):
			if autre.kind == charge.kind and autre.label == charge.label: return false
		if l in charge.cibles and j.get(l, []).size() >= int(camps.get("maxParCase", 2)): return false
	return true

func _tirer(_position: Vector2, charge: Dictionary) -> Variant:
	var apercu := Control.new()
	var carte := Panel.new()
	carte.add_theme_stylebox_override("panel", _plat(couleur(str(charge.kind))))
	carte.size = Vector2(C.px(270), C.px(66))
	carte.position = -carte.size / 2.0
	carte.rotation = -.05
	apercu.add_child(carte)
	var l := C.label(str(charge.label).to_upper(), 26, Charte.ENCRE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = carte.size
	carte.add_child(l)
	set_drag_preview(apercu)
	return charge

func _ligne_visee(position: Vector2, date: String, ligne: String, cible: Control) -> String:
	if not ligne.is_empty(): return ligne
	var global := cible.get_global_transform() * position
	var local := get_global_transform().affine_inverse() * global
	var r: Rect2 = jours[date].rects.arrieres
	return "arrieres" if local.y >= r.position.y * C.density else "avants"

func _peut(position: Vector2, charge: Variant, date: String, ligne: String, cible: Control) -> bool:
	if not charge is Dictionary or charge.get("type") != GLISSE or not jours.has(date): return false
	var visee := _ligne_visee(position, date, ligne, cible)
	var ok := permis(charge, date, visee)
	for m: Array in _marques:
		var vise: bool = m[1] == date and m[2] == visee
		if m[0].vise != vise:
			m[0].vise = vise
			m[0].queue_redraw()
	return ok

func _lacher(position: Vector2, charge: Variant, date: String, ligne: String, cible: Control) -> void:
	var visee := _ligne_visee(position, date, ligne, cible)
	if not permis(charge, date, visee): return
	var demande := {"date": date}
	if str(charge.camp) != "collectif": demande.camp = visee
	if str(charge.id).is_empty():
		demande.kind = charge.kind
		demande.label = charge.label
		app._command("calendar_session_add", demande)
	else:
		demande.sessionId = charge.id
		app._command("calendar_session_move", demande)

## Poser sur la palette retire la séance.
func _peut_retirer(_position: Vector2, charge: Variant) -> bool:
	return charge is Dictionary and charge.get("type") == GLISSE and not str(charge.id).is_empty()

func _retirer(_position: Vector2, charge: Variant) -> void:
	app._command("calendar_session_remove", {"sessionId": charge.id})

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var charge: Variant = get_viewport().gui_get_drag_data()
		if charge is Dictionary and charge.get("type") == GLISSE: _marquer(charge)
	elif what == NOTIFICATION_DRAG_END:
		for m: Array in _marques: m[0].queue_free()
		_marques.clear()

func _marquer(charge: Dictionary) -> void:
	for date: String in jours:
		var info: Dictionary = jours[date]
		if bool(info.jour.get("passe", false)) or date == str(charge.date): continue
		for ligne: String in LIGNES:
			var m := Marque.new()
			m.permis = permis(charge, date, ligne)
			m.name = "TrainingDrop%s_%s_%s" % ["Ok" if m.permis else "No", date, ligne]
			add_child(m)
			D.place(m, info.rects[ligne])
			_marques.append([m, date, ligne])

# --- Liste d'un créneau --------------------------------------------------------------------------------------------

## Clic sur un créneau : les seules séances permises ; sur une séance posée, « Retirer » en plus.
func _liste(date: String, ligne: String, posee: Dictionary) -> void:
	var choix: Array = camps.get("seances", []).filter(func(s: Dictionary):
		var charge := {"id": "", "date": "", "kind": s.kind, "label": s.label, "cibles": s.cibles, "jourDeMatch": s.get("jourDeMatch", false)}
		return permis(charge, date, ligne))
	var rangs := ceili(choix.size() / 3.0)
	var hauteur := 100.0 + rangs * 66.0 + (74.0 if not posee.is_empty() else 0.0)
	var jour := Mois.jour_semaine(date)
	var titre := "%s %d" % [JOURS[jour], int(date.substr(8, 2))]
	if not ligne.is_empty(): titre += " · " + str(NOMS_LIGNE[ligne]).replace("\n", "")
	var fond := Fenetre.ouvrir(page, "TrainingSlotWindow", titre, "calendar", 1080, maxf(hauteur, 180))
	var haut := 84.0
	if not posee.is_empty():
		_bouton(fond, Rect2(30, haut, 1020, 60), "×  Retirer " + str(posee.label), "TrainingSlotRemove", Charte.PERTE, false, "", func():
			Fenetre.fermer(page, "TrainingSlotWindow")
			app._command("calendar_session_remove", {"sessionId": posee.id}))
		haut += 74
	for i in choix.size():
		var s: Dictionary = choix[i]
		var b := _case(fond, Rect2(30 + (i % 3) * 343, haut + floori(i / 3.0) * 66, 334, 58), "TrainingChoice_" + str(s.label).validate_node_name().replace(" ", "_"), couleur(str(s.kind)))
		b.accessibility_name = str(s.label)
		# Avant de choisir : la part que garderait cette séance si sa famille est déjà au programme de la semaine.
		var reduits := Effets.prochaine(app, str(jours[date].semaine.weekStart), str(s.kind), [ligne] if not ligne.is_empty() and str(s.camp) != "collectif" else s.cibles)
		var signe := 0.0
		if not reduits.is_empty(): signe = Effets.signes(b, 328, 13, reduits, TEINTE_LIGNE, "TrainingChoiceRepeat_" + str(s.label).validate_node_name().replace(" ", "_"), str(s.kind), Mois.icone_seance)
		_picto(b, str(s.kind), Rect2(10, 16, 26, 26), Charte.ENCRE)
		_mot(b, 40, 39, str(s.label).to_upper(), 24 if str(s.label).length() <= 18 and signe == 0.0 else 21, Charte.ENCRE, 288 - signe)
		b.pressed.connect(func():
			Fenetre.fermer(page, "TrainingSlotWindow")
			var demande := {"date": date, "kind": s.kind, "label": s.label}
			if str(s.camp) != "collectif": demande.camp = s.camp
			app._command("calendar_session_add", demande))

# --- Pièces --------------------------------------------------------------------------------------------------------

func _bouton(parent: Control, r: Rect2, texte: String, id: String, teinte: Color, plein: bool, icone: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = id
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rayon := maxi(6, C.px(r.size.y / 2.0))
	var fond: Color = teinte if plein else Charte.PANNEAU
	for e: Array in [["normal", fond], ["hover", fond.lerp(teinte, .18)], ["pressed", fond.lerp(teinte, .3)], ["hover_pressed", fond.lerp(teinte, .3)], ["disabled", fond]]:
		var boite := _plat(e[1], teinte, 2)
		boite.set_corner_radius_all(rayon)
		boite.content_margin_left = C.px(22)
		boite.content_margin_right = C.px(16)
		b.add_theme_stylebox_override(e[0], boite)
	var focus := _plat(Color.TRANSPARENT, Charte.IVOIRE, 2)
	focus.set_corner_radius_all(rayon)
	b.add_theme_stylebox_override("focus", focus)
	b.text = texte
	b.clip_text = true
	b.add_theme_constant_override("line_spacing", -C.px(8))
	b.add_theme_font_override("font", C.Charte.TITRE_FICHE)
	b.add_theme_font_size_override("font_size", C.font_px(40 if texte.length() == 1 else 26 if texte.length() <= 20 else 20))
	var encre: Color = Charte.ENCRE if plein else teinte
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]: b.add_theme_color_override(k, encre)
	b.add_theme_color_override("font_disabled_color", Color(encre, .45))
	if not icone.is_empty():
		b.icon = C.icon_texture(icone, encre)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", C.px(28))
	parent.add_child(b)
	D.place(b, r)
	b.pressed.connect(action)
	return b

static func _court(date: String) -> String:
	return "%d %s" % [int(date.substr(8, 2)), MOIS[clampi(int(date.substr(5, 2)) - 1, 0, 11)]]
