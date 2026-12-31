extends Control
## Tactique › Préparation › « Préparer la suite » (image choisie par Léo, 31/12/2026) : les trois prochaines rencontres en
## cartes, le XV et le banc de la rencontre choisie sur le terrain, le groupe et sa rotation à droite ; onglet « Objectif
## tactique » (preparer_suite_objectif.gd). Une place cliquée montre les joueurs du poste, un joueur cliqué la prend.
## Fluide : un clic retouche l'équipe ici, ne redessine que les places, cartes et lignes changées, et part au moteur en une
## seule commande (manager_plan_sheet, équipe entière) ; les clics donnés pendant sa réponse sont regroupés dans l'envoi
## suivant (`attente`, `pomper`). La réponse ne reconstruit pas l'écran (`recevoir`, appelé par main_moteur.gd).
## Terrain et banc : preparer_suite_feuille.gd ; tableau : preparer_suite_groupe.gd ; vraie feuille : preparer_suite_reprise.gd.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Kit = preload("res://ui/immersive08/tactics_kit.gd")
const Selection = preload("res://ui/immersive08/tactics_selection.gd")
const Feuille = preload("res://ui/immersive08/preparer_suite_feuille.gd")
const Groupe = preload("res://ui/immersive08/preparer_suite_groupe.gd")
const Objectif = preload("res://ui/immersive08/preparer_suite_objectif.gd")
const Reprise = preload("res://ui/immersive08/preparer_suite_reprise.gd")
const Ferme = preload("res://ui/ferme.gd")
const FocusLater = preload("res://ui/focus_later.gd")
const PetiteFenetre = preload("res://ui/petite_fenetre.gd")
const JOURS := ["Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam."]
const MOIS := ["janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août", "septembre", "octobre", "novembre", "décembre"]
const COURTS := ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
const LARGEUR := 2248.0
const HAUT := 212.0
const COMMANDE := "manager_plan_sheet"

var app: Control
var data: Dictionary = {}
var e: Dictionary = {}
var h := 0.0
var joueurs := {}
var hors := {}
var admis := {}
var absences: Array = []
var modifiable := false
var tuiles: Array = [null, null, null]
var feuille: Feuille
var groupe: Groupe

## Réglages de lecture et équipes pas encore reçues par le moteur, gardés d'un rendu à l'autre.
static func etat(application: Control) -> Dictionary:
	if not application.management_ui.get("preparer_suite") is Dictionary:
		application.management_ui.preparer_suite = {"tab":0, "match":0, "slot":-1, "filtre":"tous", "poste":true, "echange":false, "message":"", "defaire":{}, "attente":{}, "envoi":{}}
	return application.management_ui.preparer_suite

## Ouvre la sous-page depuis n'importe quel écran (retour et historique de la coque).
static func open(application: Control) -> void:
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(application, "planning")

## Construit l'écran dans `parent` ; rend sa hauteur (unités du gabarit). `retour` : flèche de tête et Échap.
static func embed(application: Control, parent: Control, retour: Callable) -> float:
	var ecran = load("res://ui/immersive08/preparer_suite.gd").new()
	ecran.name = "ManagerPlanning"
	ecran.app = application
	ecran.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(ecran)
	ecran.h = 1246.0 if C.dense() else 1298.0
	D.place(ecran, Rect2(0, 0, LARGEUR, ecran.h))
	ecran._construire(retour)
	return ecran.h

# --- Dates et mesures -------------------------------------------------------------------------------------------------

static func date(iso: String, court := false) -> String:
	if iso.length() < 10: return "Date à fixer"
	var d := Time.get_datetime_dict_from_datetime_string(iso.substr(0, 10) + "T12:00:00", true)
	if d.is_empty(): return "Date à fixer"
	if court: return "%d %s" % [d.day, COURTS[int(d.month) - 1]]
	return "%s %d %s" % [JOURS[int(d.weekday)], d.day, MOIS[int(d.month) - 1]]

static func jours_entre(a: String, b: String) -> int:
	if a.length() < 10 or b.length() < 10: return -1
	return roundi((Time.get_unix_time_from_datetime_string(b.substr(0, 10) + "T12:00:00") - Time.get_unix_time_from_datetime_string(a.substr(0, 10) + "T12:00:00")) / 86400.0)

static func large(texte: String, police: Font, taille: int) -> float:
	return police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(taille)).x / C.density

## Titre en capitales dont le corps descend jusqu'à tenir dans `largeur`.
static func titre(parent: Control, x: float, ligne: float, texte: String, largeur: float, taille: int) -> Label:
	var t := taille
	while t > 20 and large(texte.to_upper(), Charte.TITRE_GRAS, t) > largeur - 8: t -= 1
	return Kit.titre(parent, x, ligne, texte, t, largeur)

static func gras(label: Label) -> Label:
	label.add_theme_font_override("font", Kit.texte_gras())
	return label

# --- Absents ----------------------------------------------------------------------------------------------------------

## Un ou deux mots, sur la place et dans la ligne du joueur.
static func mot_absence(a: Dictionary) -> String:
	match str(a.get("motif", "")):
		"blesse": return "Blessé, %d sem." % ceili(float(a.get("reste", 1)))
		"suspendu": return "Suspendu"
		"selection": return "Sélection"
		"pret": return "En prêt"
	return "Parti"

## La raison entière, au pied du groupe quand la place est choisie.
static func phrase_absence(a: Dictionary) -> String:
	var reste := ceili(float(a.get("reste", 1)))
	match str(a.get("motif", "")):
		"blesse": return "blessé, encore %d semaine%s" % [reste, "s" if reste > 1 else ""] if a.get("sur", true) else "blessé, retour prévu avant ce match"
		"suspendu": return "suspendu, encore %d match%s" % [reste, "s" if reste > 1 else ""]
		"selection": return "en sélection" if a.get("retour") == null else "en sélection, retour le " + date(str(a.retour), true)
		"pret": return "en prêt" if a.get("club") == null else "en prêt à " + str(a.club)
	return "a quitté le club"

## Absence connue du joueur pour la rencontre `i` ({} s'il est là).
func absence(i: int, id: String) -> Dictionary:
	if hors.has(id): return hors[id].merged({"sur": true})
	if not joueurs.has(id): return {"motif": "parti", "sur": true}
	return absences[i].get(id, {}) if i < absences.size() else {}

func absent(i: int, id: String) -> bool:
	return bool(absence(i, id).get("sur", false))

# --- L'équipe préparée ------------------------------------------------------------------------------------------------

func matchs() -> Array:
	return data.get("fixtures", [])

## Équipe de la rencontre `i` telle que le manager vient de la laisser, moteur à jour ou non.
func slots(i: int) -> Array:
	var f: Dictionary = matchs()[i]
	if e.attente.has(f.id): return e.attente[f.id]
	if e.envoi.get("fixtureId", "") == f.id: return e.envoi.slots
	return f.slots

func remplis(i: int) -> int:
	return slots(i).filter(func(id: Variant): return id != null).size()

func peut_jouer(id: String, slot: int) -> bool:
	return admis.get(id, {}).has(slot)

## Joueur du modèle, ou ce qu'on sait d'un prêté ou d'un partant.
func fiche(id: String) -> Dictionary:
	return joueurs.get(id, hors.get(id, {"id": id, "name": "Joueur parti"}))

func nom(id: String) -> String:
	var valeur: Variant = fiche(id).get("name")
	return Kit.casse(str(valeur) if valeur != null else "Joueur parti", true)

func modifier(nouvelle: Array, avant: Array = []) -> void:
	if not modifiable: return
	var f: Dictionary = matchs()[e.match]
	e.defaire = {"id": f.id, "slots": avant} if not avant.is_empty() else {}
	e.attente[f.id] = nouvelle
	e.message = ""
	maj()
	pomper(app)

func placer(id: String) -> void:
	var s: Array = slots(e.match).duplicate()
	var cible: int = e.slot
	if not modifiable or cible < 0 or not peut_jouer(id, cible) or s[cible] == id: return
	var avant := s.find(id)
	# Déjà dans l'équipe : il change de place, celui qui sort prend la sienne s'il sait la tenir.
	if avant >= 0: s[avant] = s[cible] if s[cible] != null and peut_jouer(s[cible], avant) else null
	s[cible] = id
	e.echange = false
	modifier(s)

func retirer(slot: int) -> void:
	var s: Array = slots(e.match).duplicate()
	if s[slot] == null: return
	s[slot] = null
	e.echange = false
	modifier(s)

func echanger(a: int, b: int) -> void:
	var s: Array = slots(e.match).duplicate()
	for paire: Array in [[s[a], b], [s[b], a]]:
		if paire[0] != null and not peut_jouer(paire[0], paire[1]):
			e.message = "%s ne peut pas tenir le n° %d" % [nom(paire[0]), paire[1] + 1]
			maj()
			return
	var garde: Variant = s[a]
	s[a] = s[b]
	s[b] = garde
	e.echange = false
	e.slot = b
	modifier(s)

func reprendre_precedent() -> void:
	modifier(slots(e.match - 1).map(func(id: Variant): return id if id != null and joueurs.has(id) else null), slots(e.match).duplicate())

func vider() -> void:
	var vide: Array = []
	vide.resize(23)
	modifier(vide, slots(e.match).duplicate())

func annuler() -> void:
	if e.defaire.get("id", "") == matchs()[e.match].id: modifier(e.defaire.slots.duplicate())

# --- Choix à l'écran --------------------------------------------------------------------------------------------------

func choisir_match(i: int) -> void:
	e.match = i
	oublier_place()

func oublier_place() -> void:
	e.slot = -1
	e.echange = false
	e.message = ""
	maj()

func choisir_place(slot: int, au_clavier := false) -> void:
	if e.echange and e.slot >= 0 and e.slot != slot:
		echanger(e.slot, slot)
		return
	e.slot = -1 if e.slot == slot and not au_clavier else slot
	e.echange = false
	e.poste = true
	e.message = ""
	maj()
	if au_clavier: groupe.focus_premier()

## Sans place choisie, un joueur au repos prend la première place libre de son poste ; sinon sa place (ou celle de son
## poste) s'ouvre, et le clic suivant décide.
func choisir_joueur(id: String, au_clavier := false) -> void:
	if e.slot >= 0:
		var place: int = e.slot
		placer(id)
		if au_clavier: feuille.focus_place(place)
		return
	var s := slots(e.match)
	var deja := s.find(id)
	if deja >= 0:
		choisir_place(deja)
		return
	var principal: Variant = fiche(id).get("primaryPosition")
	if principal == null: return
	var poste := int(principal)
	var places: Array = range(15).filter(func(k: int): return Selection.ROLES[k] == Selection.ROLES[poste - 1] and peut_jouer(id, k))
	if places.is_empty(): return
	var libres: Array = places.filter(func(k: int): return s[k] == null)
	e.slot = libres[0] if not libres.is_empty() else places[0]
	e.poste = true
	e.message = ""
	if libres.is_empty():
		maj()
		return
	placer(id)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.is_pressed(): return
	if event.is_action_pressed("ui_cancel"):
		if PetiteFenetre.ouverte(get_tree()) != null: PetiteFenetre.fermer_derniere(get_tree())
		elif e.tab == 0 and (e.slot >= 0 or e.echange): oublier_place()
		else: return
		get_viewport().set_input_as_handled()

# --- Envoi et réponse -------------------------------------------------------------------------------------------------

## Envoie l'équipe suivante quand le moteur est libre. Appelé au clic et à la fin de chaque réponse (main_moteur.gd).
static func pomper(application: Control) -> void:
	var etat_: Variant = application.management_ui.get("preparer_suite")
	if not etat_ is Dictionary or etat_.attente.is_empty() or not etat_.envoi.is_empty() or application.waiting: return
	var plan: Dictionary = application.model.get("managerPlanning", {})
	var rencontres: Array = plan.get("fixtures", [])
	for id: String in etat_.attente.keys():
		var equipe: Array = etat_.attente[id]
		var connues := rencontres.filter(func(f: Dictionary): return f.id == id)
		etat_.attente.erase(id)
		if connues.is_empty() or not plan.get("editable", false) or connues[0].slots == equipe: continue
		etat_.envoi = {"fixtureId": id, "slots": equipe}
		if not _envoye(application._command(COMMANDE, {"context": plan.get("context", {}).duplicate(true), "fixtureId": id, "slots": equipe.duplicate()})): etat_.envoi = {}
		return

static func _envoye(reponse: Variant) -> bool:
	return reponse is bool and reponse

## Réponse du moteur : un refus rend l'équipe qu'il connaît.
static func solder(application: Control, commande: String, acceptee: bool) -> void:
	var etat_: Variant = application.management_ui.get("preparer_suite")
	if commande != COMMANDE or not etat_ is Dictionary: return
	etat_.envoi = {}
	if not acceptee: etat_.attente = {}

## Équipe acceptée et écran encore ouvert : il se met à jour sans être reconstruit. Faux : rendu complet.
static func recevoir(application: Control) -> bool:
	if not is_instance_valid(application.root_content): return false
	var ecran: Control = application.root_content.find_child("ManagerPlanning", true, false) as Control
	if ecran == null or not ecran.has_method("relire"): return false
	return ecran.relire()

func relire() -> bool:
	var connues := matchs().map(func(f: Dictionary): return f.id)
	var plan: Dictionary = app.model.get("managerPlanning", {})
	if e.tab != 0 or is_queued_for_deletion() or connues != plan.get("fixtures", []).map(func(f: Dictionary): return f.id) or bool(plan.get("editable", false)) != modifiable: return false
	_lire()
	maj()
	return true

# --- Dessin -----------------------------------------------------------------------------------------------------------

func _lire() -> void:
	data = app.model.get("managerPlanning", {})
	modifiable = bool(data.get("editable", false))
	joueurs = {}
	for p: Dictionary in app.model.get("squad", []): joueurs[p.id] = p
	hors = {}
	for p: Dictionary in data.get("horsEffectif", []): hors[p.id] = p
	admis = {}
	for p: Dictionary in data.get("players", []):
		var places := {}
		for v: Variant in p.get("eligible", []): places[int(v)] = true
		admis[p.id] = places
	absences = matchs().map(func(f: Dictionary) -> Dictionary:
		var par_joueur := {}
		for a: Dictionary in f.get("absences", []): par_joueur[a.id] = a
		return par_joueur)

func _construire(retour: Callable) -> void:
	e = etat(app)
	_lire()
	C.cibles_suivies(self)
	if not matchs().is_empty(): e.match = clampi(int(e.match), 0, matchs().size() - 1)
	_entete(retour)
	if e.tab == 1:
		Objectif.construire(self)
		return
	if matchs().is_empty():
		Kit.texte(self, LARGEUR / 2.0, 420, "Aucune rencontre annoncée", Charte.IVOIRE_2, 800, 24, HORIZONTAL_ALIGNMENT_CENTER).name = "SuiteVide"
		return
	feuille = Feuille.new()
	feuille.construire(self, h)
	groupe = Groupe.new()
	groupe.construire(self, Rect2(1098, HAUT, 1150, h - HAUT))
	maj()

func _entete(retour: Callable) -> void:
	var fleche := rond(self, Rect2(0, 4, 56, 48), "←", retour, "PreparationSubBack")
	fleche.accessibility_name = "Retour au dossier adverse"
	var l := large("PRÉPARER LA SUITE", Charte.TITRE_FICHE, 42) + 12
	app.heading = Kit.titre_page(self, 74, 46, "Préparer la suite", 42, l)
	var x := 74 + l + 26
	for i in 2:
		var libelle: String = ["Trois rencontres", "Objectif tactique"][i]
		var lp := large(libelle.to_upper(), C.DISPLAY, 20) + 48
		load("res://ui/immersive08/tactics_canvas.gd").pilule(self, Rect2(x, 5, lp, 46), libelle, "SuiteOnglet%d" % i, e.tab == i, func():
			e.tab = i
			app._render())
		x += lp + 8
	if not modifiable: Ferme.entete(self, Rect2(x + 16, 8, 260, 40), Ferme.periode(app), "PlannerClosed", "Consultation seule pendant le match ou à la clôture de saison.")
	Kit.lien(self, Rect2(LARGEUR, 8, 0, 40), "La feuille se valide dans Composition →", func(): app._navigate("Composition"), "SuiteVersComposition", 18, true)

## Met à jour ce qui a changé, et seulement cela.
func maj() -> void:
	Selection.lecture_debut(app.model)
	for i in matchs().size(): _tuile(i)
	feuille.maj()
	groupe.maj()
	Selection.lecture_fin()

func _tuile(i: int) -> void:
	var m: Dictionary = matchs()[i]
	var choisie: bool = i == e.match
	var faits := remplis(i)
	var manquants := slots(i).filter(func(id: Variant): return id != null and absent(i, id)).size()
	var cle := [choisie, faits, manquants]
	var ancienne: Button = tuiles[i]
	if ancienne != null and ancienne.get_meta("cle") == cle: return
	var focus := ancienne != null and ancienne.has_focus()
	if ancienne != null:
		remove_child(ancienne)
		ancienne.queue_free()
	var w := (LARGEUR - 32.0) / 3.0
	var b := carte_choix(self, i, choisie, "SuiteMatch%d" % i)
	tuiles[i] = b
	b.set_meta("cle", cle)
	b.pressed.connect(choisir_match.bind(i))
	var chez_nous: bool = int(m.home.id) == int(app.model.club.id)
	var eux: Dictionary = m.away if chez_nous else m.home
	b.accessibility_name = "%s, %s, %d joueurs sur 23" % [G.club_name(eux), date(str(m.get("date", ""))), faits]
	var blason := G.crest(eux, C.px(84))
	b.add_child(blason)
	D.place(blason, Rect2(20, 20, 84, 88))
	blason.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.texte(b, 124, 35, date(str(m.get("date", ""))), Charte.IVOIRE, 340, 19)
	titre(b, 124, 76, G.club_name(eux), 400, 32)
	var lieu := "Domicile" if chez_nous else "Extérieur"
	var ll := Kit.largeur(lieu, 17) + 26
	var puce := D.rect(b, Rect2(124, 87, ll, 30), Charte.PANNEAU if choisie else Charte.PANNEAU_3, Charte.RAYON_PILULE)
	D.text(puce, ll / 2.0, 21, lieu, 17, Charte.V if chez_nous else Charte.IVOIRE, 600, ll, HORIZONTAL_ALIGNMENT_CENTER, true)
	if i > 0:
		var ecart := jours_entre(str(matchs()[i - 1].get("date", "")), str(m.get("date", "")))
		if ecart >= 0: Kit.texte(b, 124 + ll + 14, 108, "%d jours après" % ecart if ecart > 1 else "Le lendemain", Charte.D if ecart < 6 else Charte.IVOIRE_2, 240, 17)
	D.text(b, w - 24, 52, "%d / 23" % faits, 34, Charte.IVOIRE, 800, 170, HORIZONTAL_ALIGNMENT_RIGHT).add_theme_font_override("font", Charte.TITRE_GRAS)
	D.rect(b, Rect2(w - 184, 64, 160, 8), Charte.PANNEAU if choisie else Charte.PANNEAU_3, Charte.RAYON_PILULE)
	if faits > 0: D.rect(b, Rect2(w - 184, 64, maxf(8, 160 * faits / 23.0), 8), Charte.CONDITION, Charte.RAYON_PILULE)
	var libres := 23 - faits
	var bas := "À préparer" if faits == 0 else "%d absent%s" % [manquants, "s" if manquants > 1 else ""] if manquants > 0 else "Complet" if libres == 0 else "%d place%s libre%s" % [libres, "s" if libres > 1 else "", "s" if libres > 1 else ""]
	Kit.texte(b, w - 24, 108, bas, Charte.PERTE if manquants > 0 else Charte.V if libres == 0 else Charte.D, 220, 17, HORIZONTAL_ALIGNMENT_RIGHT).name = "SuiteMatchEtat"
	if focus: b.grab_focus()

## Une des trois cartes du haut (rencontres, objectifs).
static func carte_choix(parent: Control, i: int, choisie: bool, id: String) -> Button:
	var w := (LARGEUR - 32.0) / 3.0
	var b := Button.new()
	b.name = id
	var fond := C.box(Charte.BANDEAU if choisie else Charte.PANNEAU, Charte.IVOIRE if choisie else Charte.FILET, Charte.RAYON_CARTE, 0)
	if choisie: fond.set_border_width_all(2)
	var survol := fond.duplicate() as StyleBoxFlat
	survol.bg_color = fond.bg_color.lightened(.06)
	for style in ["normal", "pressed", "hover_pressed"]: b.add_theme_stylebox_override(style, fond)
	b.add_theme_stylebox_override("hover", survol)
	b.add_theme_stylebox_override("focus", cadre_focus())
	Kit.focus_clavier(b)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	D.place(b, Rect2(i * (w + 16), 70, w, 128))
	return b

## Petit bouton d'un seul signe (retour, + et –) : sans les marges d'une pilule, qui rogneraient le signe.
static func rond(parent: Control, zone: Rect2, signe: String, action: Callable, id: String) -> Button:
	var b := Kit.bouton_ivoire(parent, zone, signe, action, id)
	for etat in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		var style := b.get_theme_stylebox(etat).duplicate() as StyleBox
		for bord in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]: style.set_content_margin(bord, 0)
		b.add_theme_stylebox_override(etat, style)
	b.clip_text = false
	return b

static func cadre_focus() -> StyleBoxFlat:
	var focus := C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_CARTE, 0)
	focus.set_border_width_all(3)
	return focus
