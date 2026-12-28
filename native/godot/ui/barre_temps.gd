extends RefCounted
## Barre du haut « le temps qui défile » (lot L2, maquette de Léo du 04/12/2026) : bloc date (jour en capitales, adversaire
## et délai), pastille d'heure, bouton Continuer à trois états. Présentation seulement : l'heure vient de
## `model.meta.horloge` (moteur), l'adversaire et le délai du compte à rebours (ui/rebours_match.gd).
##  - repos      : CONTINUER doré, pastille grise ;
##  - traitement : TRAITEMENT (or plus sombre en dégradé, rond qui tourne), pastille dorée dont l'heure défile ;
##  - messages   : MESSAGES + pastille rouge du nombre de courriers non lus arrivés pendant l'avance ;
##  - rouge      : le bouton « ACTION À FAIRE » (ui/action_obligatoire.gd) garde la priorité sur tout.
## Mode calme (`reduced_motion`) : le rond ne tourne pas et l'heure saute à la fin, sans défilement.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Rebours = preload("res://ui/rebours_match.gd")
const G = preload("res://ui/game_skin.gd")
const RegleCourrier = preload("res://ui/regle_courrier.gd")

## Courriers déjà connus au départ de la dernière avance (identifiants de la Réception) ; absent hors avance récente.
const META_AVANCE := "barre_avance"
## Jour où la dernière avance de Continuer s'est arrêtée : MESSAGES ne vaut que pour ce jour-là.
const META_AVANCE_FIN := "barre_avance_fin"
const DEBORD_NOM := 20.0
## Défilement visuel de l'heure en cours (Tween) ; absent au repos et en mode calme.
const META_DEFILEMENT := "barre_defilement"
const META_MINUTES := "barre_minutes"
const META_DATE := "barre_date"
const DEBUT_JOURNEE := 9 * 60
const FIN_JOURNEE := 22 * 60
const JOURS := ["DIM.", "LUN.", "MAR.", "MER.", "JEU.", "VEN.", "SAM."]
const MOIS := ["JANV.", "FÉVR.", "MARS", "AVR.", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const OR_MESSAGES := Color("f2cf6e")
const ENCRE_OR := Color("20180a")
const ENCRE_MESSAGES := Color("1b1406")
const LARGEUR_ROND := 30.0
const LARGEUR_PASTILLE := 34.0

## Rond de TRAITEMENT : anneau avec un arc sombre ; tourne seulement si `anime` (jamais en mode calme).
class Rond extends Control:
	var anime := true
	var angle := 0.0
	func _init() -> void:
		name = "ContinueSpinner"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		if anime:
			angle = fmod(angle + delta * 5.2, TAU)
			queue_redraw()
	func _draw() -> void:
		var centre := size / 2.0
		var rayon := minf(size.x, size.y) / 2.0 - 2.0
		var epaisseur := maxf(2.0, rayon * .28)
		draw_arc(centre, rayon, 0.0, TAU, 32, Color(0.125, 0.094, 0.039, .28), epaisseur, true)
		draw_arc(centre, rayon, angle - PI / 2.0, angle + PI * .5, 20, Color(0.125, 0.094, 0.039), epaisseur, true)

## Aplat en pilule à dégradé horizontal (TRAITEMENT : or plus sombre vers un or moyen).
class Degrade extends Control:
	var gauche := Color("b98a24")
	var droite := Color("d9a83c")
	func _init() -> void:
		name = "ContinueDegrade"
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		show_behind_parent = true
	func _draw() -> void:
		var largeur := int(size.x)
		var hauteur := size.y
		var rayon := hauteur / 2.0
		for x in largeur:
			var dx := 0.0
			if x < rayon: dx = rayon - sqrt(maxf(0.0, rayon * rayon - (rayon - x - .5) * (rayon - x - .5)))
			elif x > largeur - rayon: dx = rayon - sqrt(maxf(0.0, rayon * rayon - (x + .5 - (largeur - rayon)) * (x + .5 - (largeur - rayon))))
			draw_rect(Rect2(x, dx, 1.0, hauteur - 2.0 * dx), gauche.lerp(droite, float(x) / maxf(1.0, largeur - 1.0)))

# ---------------------------------------------------------------- état

static func mode_calme(app: Node) -> bool:
	return load("res://ui/entree_page.gd").mouvement_reduit(app)

static func en_traitement(app: Control) -> bool:
	return bool(app.get("waiting")) and str(app.get("last_command")) == load("res://ui/career_progression.gd").CONTINUE_COMMAND

static func _messages_recus(app: Control) -> int:
	return messages_recus(app).size()

## Messages de la Réception non lus, arrivés depuis le départ de la dernière avance de Continuer.
static func messages_recus(app: Control) -> Array:
	var avant: Variant = app.get_meta(META_AVANCE) if app.has_meta(META_AVANCE) else null
	if not avant is Dictionary: return []
	var reception: Variant = load("res://ui/immersive08/reception_canvas.gd")
	var marques: Dictionary = reception._state(app).marks
	return reception._messages(app).filter(func(message: Dictionary):
		var id := str(message.id)
		return not (avant as Dictionary).has(id) and not bool(marques.get(id, {}).get("read", false)))

## Courriers non lus arrivés pendant la dernière avance de Continuer.
static func non_lus_avance(app: Control) -> int:
	if app.model.is_empty() or not app.has_method("_has_career") or not app._has_career(): return 0
	# Express : les courriers de l'avance n'arrêtent pas (ceux qui exigent une décision passent par RegleCourrier.compte).
	if RegleCourrier.rythme(app) == "express": return 0
	return _messages_recus(app)

## Départ d'une avance de Continuer : mémorise les courriers déjà là (les nouveaux seront ceux qui s'y ajoutent).
static func debut_avance(app: Control) -> void:
	var reception: Variant = load("res://ui/immersive08/reception_canvas.gd")
	var connus := {}
	for message: Dictionary in reception._messages(app): connus[str(message.id)] = true
	app.set_meta(META_AVANCE, connus)
	if app.has_meta(META_AVANCE_FIN): app.remove_meta(META_AVANCE_FIN)

## « repos », « traitement », « messages » ou « rouge » (priorité : rouge, traitement, messages).
static func etat(app: Control, rouge: bool) -> String:
	# Courrier non lu qui retient le temps (ui/regle_courrier.gd) : MESSAGES avant tout, l'appui ouvre le plus ancien.
	if not en_traitement(app) and RegleCourrier.compte(app) > 0: return "messages"
	if rouge: return "rouge"
	if en_traitement(app): return "traitement"
	if app.has_meta(META_AVANCE):
		# Seulement les courriers de la dernière avance de Continuer : un jour passé autrement (« Jour suivant », Ctrl+J,
		# match) efface le compte.
		var aujourd_hui := str(app.model.get("meta", {}).get("calendarToday", ""))
		if not app.has_meta(META_AVANCE_FIN): app.set_meta(META_AVANCE_FIN, aujourd_hui)
		elif str(app.get_meta(META_AVANCE_FIN)) != aujourd_hui:
			app.remove_meta(META_AVANCE)
			app.remove_meta(META_AVANCE_FIN)
			return "repos"
		# Un arrêt qui nomme un écran obligatoire garde sa flèche ; la Réception ouverte efface le compte.
		if str(app.get("route")) == "Réception":
			app.remove_meta(META_AVANCE)
			return "repos"
		if app.has_method("continue_name") and app.continue_name() != "": return "repos"
		if non_lus_avance(app) > 0: return "messages"
	return "repos"

## Appui sur MESSAGES (clic, Espace, Entrée : choix A du directeur, 04/12, « comme FM ») : ouvre la Réception ; le bouton
## redevient CONTINUER. Faux si le bouton n'est pas en MESSAGES (rouge et écrans à étape obligatoire passent avant).
static func clic_messages(app: Control) -> bool:
	if etat(app, app.has_method("actions_obligatoires") and not app.actions_obligatoires().is_empty()) != "messages": return false
	app.remove_meta(META_AVANCE)
	app._navigate("Réception")
	return true

# ---------------------------------------------------------------- date, adversaire, heure

static func _minutes(heure: String) -> int:
	var parts := heure.split(":")
	return int(parts[0]) * 60 + int(parts[1]) if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() else DEBUT_JOURNEE

static func _heure(minutes: int) -> String:
	var m := clampi(minutes, 0, 23 * 60 + 59)
	return "%02d:%02d" % [m / 60, m % 60]

## « SAM. 5 SEPT. 2026 » ; vide si la date est illisible.
static func jour_texte(model: Dictionary) -> String:
	var meta: Dictionary = model.get("meta", {})
	var planning: Dictionary = model.get("calendarPlanning", {}) if model.get("calendarPlanning") is Dictionary else {}
	var today: Variant = planning.get("today", meta.get("calendarToday", meta.get("date", "")))
	return jour_de_date(today if today is String else "")

static func jour_de_date(date: String) -> String:
	var parts := date.split("-")
	if parts.size() < 3 or not parts[1].is_valid_int() or int(parts[1]) not in range(1, 13) or not parts[2].substr(0, 2).is_valid_int(): return ""
	var stamp := Time.get_unix_time_from_datetime_string(date.substr(0, 10) + "T12:00:00")
	var weekday := int(Time.get_datetime_dict_from_unix_time(stamp).get("weekday", -1))
	return "%s %d %s %s" % [JOURS[weekday] if weekday >= 0 and weekday < 7 else "", int(parts[2].substr(0, 2)), MOIS[int(parts[1]) - 1], parts[0]]

## Prochain match du club : {adversaire, delai} ; {} sans match à venir. Même source que le compte à rebours.
## `aujourd_hui` : date atteinte par une tranche d'avance (le modèle, lui, reste au jour de départ jusqu'à l'arrêt).
static func prochain(model: Dictionary, aujourd_hui: String = "") -> Dictionary:
	# Dernier jour des transferts (maquette C, 08/12/2026) : la 2e ligne le dit ce jour-là.
	var calendrier: Variant = model.get("mutations")
	var dj: Variant = calendrier.get("dernierJour") if calendrier is Dictionary else null
	if dj is Dictionary and str(dj.get("etat", "")) == "dernier-jour" and typeof(dj.get("restants")) in [TYPE_INT, TYPE_FLOAT] and int(dj.restants) == 0 and (aujourd_hui.length() < 10 or aujourd_hui.left(10) == str(dj.get("today", ""))):
		return {"adversaire": "", "sigle": "", "delai": "Dernier jour des transferts"}
	var suite := Rebours.prochain(model)
	if suite.is_empty(): return {}
	var jours := int(suite.jours)
	if aujourd_hui.length() >= 10:
		jours = Rebours.jours(aujourd_hui, str(Rebours.rencontre(model).get("date", "")))
	var delai := "Dans %d j" % jours
	if jours <= 0:
		var coup := str(Rebours.rencontre(model).get("kickoffLocal", ""))
		delai = "Aujourd'hui" + (" " + coup if coup.length() == 5 else "")
	elif jours == 1: delai = "Demain"
	return {"adversaire": G.club_name(suite.adversaire), "sigle": G.club_abbr(suite.adversaire), "delai": delai}

## Nom de l'adversaire qui tient dans `largeur` (unités de référence) : complet, sinon sans ses derniers mots
## (« Meadowbridge »), sinon le sigle, sinon rien (le délai seul) ; jamais coupé au milieu d'un mot.
## Marge de 4 unités : l'arrondi du rendu à 1280×720 rognait la première lettre.
static func nom_qui_tient(nom: String, sigle: String, taille: float, largeur: float, outils: Variant, police: Font = C.BODY) -> String:
	var mots := nom.split(" ", false)
	var essais: Array[String] = []
	for n in range(mots.size(), 0, -1): essais.append(" ".join(mots.slice(0, n)))
	essais.append(sigle)
	for essai in essais:
		if not essai.is_empty() and outils._rw(police, essai + " · ", taille) <= largeur - 4.0: return essai
	return ""

## Heure à montrer au repos : celle du moteur ; un match du club joué ce jour-là laisse l'horloge à l'heure d'avant-match,
## on montre alors au moins le coup d'envoi + 2 h.
static func heure_du_modele(model: Dictionary) -> String:
	var meta: Dictionary = model.get("meta", {})
	var horloge: Variant = meta.get("horloge")
	var heure := str(horloge.get("heure", "")) if horloge is Dictionary else ""
	if heure.length() != 5: return ""
	var today := str(meta.get("calendarToday", ""))
	var club_id: Variant = model.get("club", {}).get("id") if model.get("club") is Dictionary else null
	var calendrier: Variant = model.get("calendar")
	if today.length() >= 10 and calendrier is Array:
		for fixture: Variant in calendrier:
			if not fixture is Dictionary or not bool(fixture.get("played", false)) or str(fixture.get("date", "")).left(10) != today: continue
			var h: Dictionary = fixture.get("home", {}) if fixture.get("home") is Dictionary else {}
			var a: Dictionary = fixture.get("away", {}) if fixture.get("away") is Dictionary else {}
			var coup := str(fixture.get("kickoffLocal", ""))
			if coup.length() == 5 and (h.get("id") == club_id or a.get("id") == club_id):
				return _heure(maxi(_minutes(heure), _minutes(coup) + 120))
	return heure

static func _arreter_defilement(app: Control) -> void:
	var courant: Variant = app.get_meta(META_DEFILEMENT) if app.has_meta(META_DEFILEMENT) else null
	if courant is Tween and courant.is_valid(): courant.kill()
	if app.has_meta(META_DEFILEMENT): app.remove_meta(META_DEFILEMENT)

static func _poser_heure(app: Control, minutes: float) -> void:
	app.set_meta(META_MINUTES, minutes)
	var etiquette := app.find_child("BarreHeure", true, false) as Label
	if etiquette != null: etiquette.text = _heure(int(minutes))
	# La fenêtre TRAITEMENT montre la même heure que la barre (ui/continue_progress.gd).
	var fenetre: Variant = app.get("continue_progress")
	if is_instance_valid(fenetre): fenetre.heure(_heure(int(minutes)))

## Tranche d'avance reçue : la date défile ; l'heure repart de 09:00 au changement de date et glisse vers 22:00.
static func sur_tranche(app: Control, progress: Dictionary) -> void:
	var jour := jour_de_date(str(progress.get("today", "")))
	var etiquette := app.find_child("BarreJour", true, false) as Label
	if etiquette != null and not jour.is_empty(): etiquette.text = jour
	# Le délai avant le match suit la date atteinte (sinon « Dans 12 j » en haut, « Dans 9 j » dans la fenêtre Traitement).
	var delai := app.find_child("BarreDelai", true, false) as Label
	var suite := prochain(app.model, str(progress.get("today", "")))
	if delai != null and not suite.is_empty():
		var police: Font = delai.get_theme_font("font")
		var texte := str(suite.delai)
		if police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, delai.get_theme_font_size("font_size")).x <= delai.size.x: delai.text = texte
	if mode_calme(app): return
	var date := str(progress.get("today", ""))
	var depart := float(app.get_meta(META_MINUTES, DEBUT_JOURNEE))
	if str(app.get_meta(META_DATE, "")) != date:
		app.set_meta(META_DATE, date)
		depart = DEBUT_JOURNEE
	_defiler(app, depart)

static func _defiler(app: Control, depart: float) -> void:
	_arreter_defilement(app)
	var tween := app.create_tween()
	tween.tween_method(func(minutes: float): _poser_heure(app, minutes), depart, float(FIN_JOURNEE), .7)
	app.set_meta(META_DEFILEMENT, tween)

## Met à jour la pastille d'heure et le texte du bloc date selon l'état (appelé par la barre à chaque synchronisation).
static func rafraichir(app: Control) -> void:
	var pastille := app.find_child("BarreHeurePastille", true, false) as Panel
	var etiquette := app.find_child("BarreHeure", true, false) as Label
	if pastille == null or etiquette == null: return
	var traitement: bool = en_traitement(app) and (not app.has_method("actions_obligatoires") or app.actions_obligatoires().is_empty())
	var style := pastille.get_theme_stylebox("panel") as StyleBoxFlat
	style.border_color = Charte.OR if traitement else Color("3a454c")
	etiquette.add_theme_color_override("font_color", Charte.OR if traitement else Charte.IVOIRE)
	pastille.queue_redraw()
	if traitement:
		app.set_meta(META_DATE, str(app.model.get("meta", {}).get("calendarToday", "")))
		if not app.has_meta(META_MINUTES): app.set_meta(META_MINUTES, float(_minutes(heure_du_modele(app.model))))
		if not mode_calme(app) and not app.has_meta(META_DEFILEMENT): _defiler(app, float(app.get_meta(META_MINUTES, DEBUT_JOURNEE)))
		elif mode_calme(app): _arreter_defilement(app)
		return
	_arreter_defilement(app)
	var heure := heure_du_modele(app.model)
	if not heure.is_empty():
		etiquette.text = heure
		app.set_meta(META_MINUTES, float(_minutes(heure)))
	var jour := app.find_child("BarreJour", true, false) as Label
	if jour != null:
		var texte := jour_texte(app.model)
		if not texte.is_empty(): jour.text = texte

## Construit le bloc date + pastille dans le bouton du calendrier ; renvoie sa largeur (unités de référence).
static func construire(calendrier: Button, app: Control, hauteur: float, outils: Variant, hauteur_barre: float = 0.0) -> float:
	var jour := jour_texte(app.model)
	var suite := prochain(app.model)
	var heure := heure_du_modele(app.model)
	var police_jour: Font = Charte.TITRE_GRAS
	var largeur_jour: float = maxf(outils._rw(police_jour, "MER. 28 SEPT. 2026", 19), outils._rw(police_jour, jour, 19))
	var nom: String = str(suite.get("adversaire", ""))
	var delai_max := "Aujourd'hui 21:05"
	var ligne_2 := 0.0
	var taille_2 := 14.0
	var bande := maxf(hauteur, hauteur_barre)
	# Barre trop basse pour deux lignes pleines (1280×720 : 32 px pour 33, 1366×768) : la 2e ligne passe en Barlow Condensed,
	# comme la date et les touches de la barre. Plus étroite, elle garde le nom de l'adversaire sans mordre vers la recherche.
	var serre: bool = not suite.is_empty() and (police_jour.get_height(outils._fpx(19)) + C.BODY.get_height(outils._fpx(taille_2))) / C.density > bande - 4.0
	var police_2: Font = C.DISPLAY if serre else C.BODY
	var debord := 0.0 if serre else DEBORD_NOM
	if not suite.is_empty():
		ligne_2 = outils._rw(police_2, nom + " · ", taille_2) + maxf(outils._rw(police_2, delai_max, taille_2), outils._rw(police_2, str(suite.delai), taille_2))
		# Nom long : la ligne se resserre jusqu'au plancher de 12 px réels.
		while taille_2 > 1.0 and outils._fpx(taille_2) > outils._coque_floor and ligne_2 > 300.0:
			taille_2 -= 1.0
			ligne_2 = outils._rw(police_2, nom + " · ", taille_2) + outils._rw(police_2, delai_max, taille_2)
	# La zone prend la ligne « adversaire · délai » entière (plafond 300) ; la barre réserve cette largeur avant la recherche.
	# Nom trop long malgré tout : raccourci par mots puis sigle (nom_qui_tient).
	var texte := maxf(largeur_jour, minf(ligne_2, 300.0))
	var pastille_largeur: float = maxf(70.0, outils._rw(Charte.TITRE_GRAS, "00:00", 24) + 22.0)
	var pastille_hauteur := hauteur * .78
	var total := texte + 12.0 + pastille_largeur + 8.0
	# Deux lignes à la hauteur réelle de leurs polices (plancher 12 px compris), centrées ensemble dans la barre :
	# en 1280×720 la 2e ligne, plus haute que sa demi-barre, sortait par le bas.
	var h1: float = police_jour.get_height(outils._fpx(19)) / C.density
	var h2: float = police_2.get_height(outils._fpx(taille_2)) / C.density if not suite.is_empty() else 0.0
	# Centrage sur toute la barre (`hauteur_barre`, le bouton calendrier y est centré et plus bas qu'elle).
	var y1 := (hauteur - h1 - h2) / 2.0
	var y2 := y1 + h1
	if serre:
		# Barre basse : ce sont les lettres qui sont centrées, pas leurs boîtes (vides au-dessus des capitales) ; 3 px entre
		# les deux lignes, la moitié des jambages (« j », « g ») comptée en bas. Capitale de Barlow Condensed : 0,7 du corps.
		var cap_1: float = outils._fpx(19) * .7
		var cap_2: float = outils._fpx(taille_2) * .7
		var haut := (bande * C.density - cap_1 - 3.0 - cap_2 - police_2.get_descent(outils._fpx(taille_2)) / 2.0) / 2.0
		var decalage := (bande - hauteur) / 2.0
		y1 = roundf(haut + cap_1 - police_jour.get_ascent(outils._fpx(19))) / C.density - decalage
		y2 = roundf(haut + cap_1 + 3.0 + cap_2 - police_2.get_ascent(outils._fpx(taille_2))) / C.density - decalage
	var l1: Label = outils._label(calendrier, Rect2(0, y1, texte, h1), jour, 19, C.IVORY, police_jour, HORIZONTAL_ALIGNMENT_RIGHT)
	l1.name = "BarreJour"
	if not suite.is_empty():
		var large_delai: float = outils._rw(police_2, str(suite.delai), taille_2)
		var delai: Label = outils._label(calendrier, Rect2(texte - large_delai - (4.0 if serre else 2.0), y2, large_delai + 4.0, h2), str(suite.delai), taille_2, Charte.CREME, police_2, HORIZONTAL_ALIGNMENT_RIGHT)
		delai.name = "BarreDelai"
		# Le nom peut mordre de DEBORD_NOM sur la gauche de la date (marge avant la recherche), jamais dans une barre basse.
		var place_nom := maxf(0.0, texte + debord - large_delai - (4.0 if serre else 2.0))
		var court := nom_qui_tient(nom, str(suite.get("sigle", "")), taille_2, place_nom, outils, police_2)
		var adversaire: Label = outils._label(calendrier, Rect2(-debord, y2, 1.0, h2), court + " · " if not court.is_empty() else "", taille_2, C.MUTED, police_2, HORIZONTAL_ALIGNMENT_RIGHT)
		adversaire.name = "BarreProchain"
		# Coupure avant placement : sinon la taille minimale du texte entier l'emporte et le nom passe sous le délai.
		adversaire.clip_text = true
		D.place(adversaire, Rect2(-debord, y2, place_nom, h2))
	var pastille := Panel.new()
	pastille.name = "BarreHeurePastille"
	pastille.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := StyleBoxFlat.new()
	fond.bg_color = Color("0b0f11")
	fond.border_color = Color("3a454c")
	fond.set_border_width_all(maxi(1, C.px(1.0)))
	fond.set_corner_radius_all(C.px(6.0))
	pastille.add_theme_stylebox_override("panel", fond)
	calendrier.add_child(pastille)
	D.place(pastille, Rect2(texte + 12.0, (hauteur - pastille_hauteur) / 2.0, pastille_largeur, pastille_hauteur))
	var chiffres: Label = outils._label(pastille, Rect2(0, 0, pastille_largeur, pastille_hauteur), heure, 24, Charte.IVOIRE, Charte.TITRE_GRAS, HORIZONTAL_ALIGNMENT_CENTER)
	chiffres.name = "BarreHeure"
	if not app.has_meta(META_MINUTES) and not heure.is_empty(): app.set_meta(META_MINUTES, float(_minutes(heure)))
	return total

# ---------------------------------------------------------------- bouton

## Habille le bouton Continuer pour TRAITEMENT et MESSAGES (le rouge est habillé par shell_barre._habiller_action).
static func habiller_bouton(button: Button, label: Label, etat: String, hauteur: float, app: Control, outils: Variant, taille_label: float) -> void:
	var plaque: Variant = button.get_node_or_null("ContinuePlate")
	var degrade := button.get_node_or_null("ContinueDegrade") as Control
	var rond := button.get_node_or_null("ContinueSpinner") as Control
	var compte := button.get_node_or_null("ContinueMessages") as Control
	var traitement := etat == "traitement"
	var messages := etat == "messages"
	if plaque != null:
		plaque.visible = not traitement
	if plaque != null and etat != "rouge":
		if messages:
			plaque.couleur = OR_MESSAGES
			plaque.couleur_survol = OR_MESSAGES.lightened(.08)
		else:
			plaque.couleur = Charte.OR
			plaque.couleur_survol = C.OR_VIF
		plaque.queue_redraw()
	if etat != "rouge":
		var encre := ENCRE_OR if traitement else (ENCRE_MESSAGES if messages else Charte.PANNEAU)
		label.add_theme_color_override("font_color", encre)
	# Dégradé du TRAITEMENT (le doré plein est caché).
	if traitement:
		if degrade == null:
			degrade = Degrade.new()
			button.add_child(degrade)
			button.move_child(degrade, 0)
		D.place(degrade, Rect2(0, 0, button.size.x / C.density, hauteur))
		degrade.queue_redraw()
	elif degrade != null:
		button.remove_child(degrade)
		degrade.queue_free()
	# Rond du TRAITEMENT : immobile en mode calme.
	if traitement:
		var taille := hauteur * .46
		if rond == null:
			rond = Rond.new()
			button.add_child(rond)
		rond.set("anime", not mode_calme(app))
		D.place(rond, Rect2(24.0, (hauteur - taille) / 2.0, taille, taille))
		rond.queue_redraw()
	elif rond != null:
		button.remove_child(rond)
		rond.queue_free()
	# Pastille rouge du nombre de courriers non lus (rouge réservé : même couleur « perte » que le bouton d'action).
	if messages:
		var retenus := RegleCourrier.compte(app)
		var nombre := retenus if retenus > 0 else non_lus_avance(app)
		var diametre := hauteur * .5
		var x: float = 24.0 + outils._rw(C.BOLD, label.text, taille_label) + 10.0
		if compte == null:
			compte = outils._aplat(button, Rect2(0, 0, 10, 10), Charte.PERTE, 99)
			compte.name = "ContinueMessages"
			var chiffre: Label = outils._label(compte, Rect2(0, 0, 10, 10), "", 17, Color.WHITE, C.BOLD, HORIZONTAL_ALIGNMENT_CENTER)
			chiffre.name = "ContinueMessagesText"
		var texte := str(nombre)
		var largeur: float = maxf(diametre, outils._rw(C.BOLD, texte, 17) + 14.0)
		D.place(compte, Rect2(x, (hauteur - diametre) / 2.0, largeur, diametre))
		compte.set("rayon", 99)
		var chiffre_node := compte.get_node_or_null("ContinueMessagesText") as Label
		if chiffre_node != null:
			chiffre_node.text = texte
			D.place(chiffre_node, Rect2(0, 0, largeur, diametre))
		compte.queue_redraw()
	elif compte != null:
		button.remove_child(compte)
		compte.queue_free()
