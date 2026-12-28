extends RefCounted
## Commande fermée : le joueur voit pourquoi, sans bulle et sans phrase (choix C, 22/12/2026).
## Un cadenas maison et un mot court gris, sans cadre, à la place de la commande. Tout le rendu est ici : pour changer
## l'allure d'une commande fermée dans tout le jeu, ne toucher qu'à ce fichier.
##
##   Ferme.si(bouton, condition, "cle")               le bouton fermé devient « cadenas + mot » (MOT, par défaut)
##   Ferme.si(bouton, condition, "cle", "", ICONE)    petite commande à icône : cadenas seul, la raison est dite une
##                                                    fois par Ferme.entete sur le même écran
##   Ferme.si(bouton, condition, "cle", "", ECRAN)    la raison est écrite ailleurs sur le même écran (Ferme.entete quand
##                                                    tout l'écran ou le panneau est fermé, Ferme.etiquette voisine pour
##                                                    une carte ou un interrupteur) : la commande est seulement grisée
##   Ferme.etiquette(parent, zone, "cle")             cadenas + mot posés à la place d'une commande qui n'existe pas
##   Ferme.entete(parent, zone, "cle")                pastille de tête d'écran (une seule par écran et par raison)
##
## `cle` : une entrée de MOTS (vocabulaire commun), ou un mot libre de 12 caractères au plus (date : « Dès le 12/07 »).
## `detail` : la phrase du moteur, gardée pour le lecteur d'écran seulement (jamais affichée).
## tests/boutons-fermes.cjs refuse tout `disabled = …` qui ne passe pas par ici (hors exemptions listées).
const C = preload("res://ui/immersive08/components.gd")
const Charte = preload("res://ui/charte.gd")
const SeanceEte = preload("res://ui/seance_ete.gd")

enum { MOT, ICONE, ECRAN }

## Vocabulaire commun, par famille de raison. Majuscule initiale seule, 12 caractères au plus, pas d'abréviation à point.
const MOTS := {
	# Pas la bonne période
	"match": "En match",
	"saison_finie": "Saison finie",
	"hors_saison": "Hors saison",
	"phase_finale": "Phase finale",
	"hors_pause": "Hors pause",
	"mercato": "Hors mercato",
	"jour_match": "Jour J",
	"pas_jour": "Pas le jour",
	"apres_match": "Après match",
	"en_pause": "En pause",
	"trop_tot": "Trop tôt",
	"trop_tard": "Trop tard",
	"entretien": "En entretien",
	# Argent
	"tresorerie": "Trésorerie",
	"budget": "Budget",
	"masse": "Masse",
	# Règle du championnat
	"plafond": "Plafond",
	"non_jiff": "Non-JIFF",
	"reglement": "Règlement",
	"non_qualifie": "Non qualifié",
	# État du joueur
	"blesse": "Blessé",
	"suspendu": "Suspendu",
	"en_pret": "En prêt",
	# Préférences d’un très bon libre
	"attend_mieux": "Attend mieux",
	"veut_jouer": "Veut jouer",
	"selection": "En sélection",
	"trop_jeune": "Trop jeune",
	"trop_age": "Trop âgé",
	"part_libre": "Part libre",
	"refus_joueur": "Refus joueur",
	"refus_club": "Refus club",
	"contrat_long": "Contrat long",
	"sous_contrat": "Sous contrat",
	"absent": "Absent",
	"vendu": "Vendu",
	"retraite": "Retraite",
	"non_pretable": "Non prêtable",
	"autre_poste": "Autre poste",
	# Déjà fait
	"deja_fait": "Déjà fait",
	"neutre": "Déjà neutre",
	"sans_club": "Sans club",
	"seance_faite": "Séance faite",
	"nego_close": "Négo close",
	"en_cours": "En cours",
	"signe": "Signé",
	"engage": "Engagé",
	"nego_ouverte": "Négo ouverte",
	"caduque": "Caduque",
	# Quota
	"complet": "Complet",
	"liste_pleine": "Liste pleine",
	"quota": "Quota",
	"une_par_saison": "1 par saison",
	"une_par_semaine": "1 par sem",
	# Divers
	"a_activer": "À activer",
	"courrier": "Courrier",
	"feuille": "Feuille",
	"delegue": "Délégué",
	"ordre": "Étape avant",
	"niveau": "Niveau",
	"mode_calme": "Mode calme",
	"a_recuperer": "À récupérer",
	"recuperation": "Récupération",
	"club": "Club",
	"semaine_vide": "Semaine vide",
	"choix_requis": "Choix requis",
	"aucun_blesse": "Aucun blessé",
	"aucun_club": "Aucun club",
	"indisponible": "Indisponible",
	"ferme": "Fermé",
}

## Longueur maximale d'un mot affiché.
const LONGUEUR_MAX := 12

static func gris() -> Color:
	return Charte.IVOIRE_3

## Corps du mot : 13 px réels à 1280 × 720, 15 px à 1920 × 1080 (la police condensée paraît petite à corps égal).
## `grand` : à la place d’une grosse commande (coup d’envoi…), un palier au-dessus et un gris plus clair, lisible
## aussi sur une photo.
static func corps(grand: bool = false) -> int:
	return maxi(14, C.px(23)) if grand else maxi(13, C.px(20))

static func gris_grand() -> Color:
	return Charte.IVOIRE_2

static func mot(cle: String) -> String:
	return str(MOTS.get(cle, cle))

## Raison portée par un nœud fermé par ce composant (« » sinon).
static func raison(noeud: Node) -> String:
	return str(noeud.get_meta("ferme_mot", "")) if noeud != null else ""

## Clé de la période quand le moteur ne dit que « verrouillé » : match en cours, saison finie, sinon « Fermé ».
static func periode(app: Variant) -> String:
	if app == null: return "ferme"
	# Hôte réduit (fenêtre isolée, banc d’essai) : sans direct ni modèle, la période reste « Fermé ».
	if app.has_method("_live") and not app._live().is_empty(): return "match"
	var modele: Variant = app.get("model")
	var meta: Dictionary = modele.get("meta", {}) if modele is Dictionary and modele.get("meta") is Dictionary else {}
	if str(meta.get("phase", "")) == "ended" or bool(meta.get("canAdvanceSeason", false)): return "saison_finie"
	return "ferme"

## Période d'une commande que la séance d'entraînement ferme aussi (vestiaire, direction, médical) : « Séance faite »
## quand rien d'autre (match, saison finie) n'explique le verrou.
static func apres_seance(app: Variant) -> String:
	var cle := periode(app)
	if cle != "ferme" or app == null: return cle
	var modele: Variant = app.get("model")
	var meta: Dictionary = modele.get("meta", {}) if modele is Dictionary and modele.get("meta") is Dictionary else {}
	return "seance_faite" if bool(meta.get("trained", false)) else cle

## Période d'une commande d'entraînement : en plus du match et de la saison finie, l'été vécu (« Dès le 17/08 »).
static func entrainement(app: Variant) -> String:
	var cle := periode(app)
	if cle != "ferme" or app == null: return cle
	var modele: Variant = app.get("model")
	var court := SeanceEte.court(modele) if modele is Dictionary else ""
	return court if not court.is_empty() else cle

## Attente passagère (commande envoyée au moteur, chargement) : la commande se grise sans raison écrite, puis revient.
## S’écrit après Ferme.si : `Ferme.occupe(bouton, app.waiting)`.
static func occupe(bouton: BaseButton, condition: bool) -> void:
	if bouton != null and condition: bouton.disabled = true

## Ferme (ou rouvre) une commande. Rend `condition`, pour s'écrire à la place de `bouton.disabled = condition`.
static func si(bouton: BaseButton, condition: bool, cle: String, detail: String = "", mode: int = MOT) -> bool:
	if bouton == null: return condition
	if not condition:
		if bouton.has_meta("ferme_mot"): _rouvrir(bouton)
		bouton.disabled = false
		return false
	var texte := mot(cle)
	if bouton.has_meta("ferme_mot"): _rouvrir(bouton)
	bouton.disabled = true
	bouton.set_meta("ferme_cle", cle)
	bouton.set_meta("ferme_mot", texte)
	bouton.set_meta("ferme_mode", mode)
	bouton.tooltip_text = ""
	bouton.accessibility_description = "Fermé : %s" % (detail if not detail.is_empty() else texte)
	# Case, interrupteur, liste déroulante : leur dessin reste, la raison est dite en tête d'écran.
	if mode == ECRAN or not bouton is Button or bouton is CheckBox or bouton is CheckButton or bouton is OptionButton or bouton is MenuButton:
		return true
	_habiller(bouton as Button, texte, mode == ICONE)
	return true

static func _habiller(b: Button, texte: String, icone_seule: bool) -> void:
	var avant := {"text": b.text, "icon": b.icon, "alignment": b.alignment, "flat": b.flat, "clip_text": b.clip_text, "modulate": b.modulate, "overrides": {}, "caches": []}
	# Bouton dessiné par ses enfants (plaque, libellé) : ils s’effacent, le cadenas et le mot prennent la place.
	for enfant: Node in b.get_children():
		if enfant is CanvasItem and (enfant as CanvasItem).visible:
			(enfant as CanvasItem).visible = false
			avant.caches.append(enfant)
	for genre: String in ["stylebox:normal", "stylebox:disabled", "color:font_disabled_color", "color:icon_disabled_color", "font:font", "font_size:font_size", "constant:icon_max_width", "constant:h_separation"]:
		var nom := genre.get_slice(":", 1)
		match genre.get_slice(":", 0):
			"stylebox": if b.has_theme_stylebox_override(nom): avant.overrides[genre] = b.get_theme_stylebox(nom)
			"color": if b.has_theme_color_override(nom): avant.overrides[genre] = b.get_theme_color(nom)
			"font": if b.has_theme_font_override(nom): avant.overrides[genre] = b.get_theme_font(nom)
			"font_size": if b.has_theme_font_size_override(nom): avant.overrides[genre] = b.get_theme_font_size(nom)
			"constant": if b.has_theme_constant_override(nom): avant.overrides[genre] = b.get_theme_constant(nom)
	b.set_meta("ferme_avant", avant)
	# Grosse commande (au moins 46 px de haut à 1920 × 1080) : palier « grand ».
	var grand := not icone_seule and maxf(b.size.y, b.custom_minimum_size.y) >= C.px(61)
	var taille := corps(grand)
	var encre := gris_grand() if grand else gris()
	var vide := StyleBoxEmpty.new()
	vide.content_margin_left = 0 if icone_seule else C.px(4)
	b.add_theme_stylebox_override("disabled", vide)
	# Même marge au repos : la place du mot se mesure sur le style « normal » (tests/godot-plancher-12px.gd).
	b.add_theme_stylebox_override("normal", vide)
	b.add_theme_color_override("font_disabled_color", encre)
	b.add_theme_color_override("icon_disabled_color", Color.WHITE)
	b.add_theme_font_override("font", C.font(700))
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_constant_override("icon_max_width", taille + (4 if grand else 2))
	b.add_theme_constant_override("h_separation", C.px(6))
	b.icon = C.icon_texture("lock", encre)
	b.text = "" if icone_seule else texte
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER if icone_seule else HORIZONTAL_ALIGNMENT_LEFT
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER if icone_seule else HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = false
	b.modulate = Color.WHITE
	b.mouse_default_cursor_shape = Control.CURSOR_ARROW

static func _rouvrir(b: BaseButton) -> void:
	for cle: String in ["ferme_cle", "ferme_mot", "ferme_mode"]: b.remove_meta(cle)
	b.accessibility_description = ""
	if not b.has_meta("ferme_avant"): return
	var avant: Dictionary = b.get_meta("ferme_avant")
	b.remove_meta("ferme_avant")
	var bouton := b as Button
	for genre: String in ["stylebox:normal", "stylebox:disabled", "color:font_disabled_color", "color:icon_disabled_color", "font:font", "font_size:font_size", "constant:icon_max_width", "constant:h_separation"]:
		var nom := genre.get_slice(":", 1)
		var valeur: Variant = avant.overrides.get(genre)
		match genre.get_slice(":", 0):
			"stylebox":
				bouton.remove_theme_stylebox_override(nom)
				if valeur != null: bouton.add_theme_stylebox_override(nom, valeur)
			"color":
				bouton.remove_theme_color_override(nom)
				if valeur != null: bouton.add_theme_color_override(nom, valeur)
			"font":
				bouton.remove_theme_font_override(nom)
				if valeur != null: bouton.add_theme_font_override(nom, valeur)
			"font_size":
				bouton.remove_theme_font_size_override(nom)
				if valeur != null: bouton.add_theme_font_size_override(nom, valeur)
			"constant":
				bouton.remove_theme_constant_override(nom)
				if valeur != null: bouton.add_theme_constant_override(nom, valeur)
	for enfant: Variant in avant.get("caches", []):
		if is_instance_valid(enfant): (enfant as CanvasItem).visible = true
	bouton.text = avant.text
	bouton.icon = avant.icon
	bouton.alignment = avant.alignment
	bouton.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	bouton.flat = avant.flat
	bouton.clip_text = avant.clip_text
	bouton.modulate = avant.modulate
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

## Cadenas + mot, calés à gauche de `zone` (unités du gabarit) et centrés en hauteur : pour l'emplacement d'une commande
## qui n'est pas dessinée quand elle est fermée, ou à côté d'une commande qui garde son dessin (carte, interrupteur).
## `parent` conteneur (HBox, VBox…) : passer une zone vide, le conteneur place l'étiquette.
static func etiquette(parent: Node, zone: Rect2, cle: String, id: String = "", detail: String = "") -> Control:
	var rang := _rang(mot(cle), gris())
	rang.name = id if not id.is_empty() else "Ferme_" + cle.validate_node_name()
	_marquer(rang, cle, detail)
	parent.add_child(rang)
	if zone.size != Vector2.ZERO or zone.position != Vector2.ZERO:
		var mini := rang.get_combined_minimum_size()
		rang.position = Vector2(zone.position.x * C.density, zone.position.y * C.density + maxf(0.0, (zone.size.y * C.density - mini.y) / 2.0))
		rang.size = Vector2(maxf(mini.x, zone.size.x * C.density), mini.y)
	return rang

## Pastille de tête : dit une fois pourquoi tout un écran, un panneau ou une colonne d'icônes est fermé.
static func entete(parent: Node, zone: Rect2, cle: String, id: String = "", detail: String = "") -> Control:
	var couleur := Charte.INTENSIF
	var cadre := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Charte.PANNEAU_3.lerp(couleur, .16)
	style.set_corner_radius_all(Charte.RAYON_PILULE)
	style.content_margin_left = C.px(12)
	style.content_margin_right = C.px(12)
	style.content_margin_top = C.px(4)
	style.content_margin_bottom = C.px(4)
	cadre.add_theme_stylebox_override("panel", style)
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.name = id if not id.is_empty() else "FermeEntete_" + cle.validate_node_name()
	cadre.add_child(_rang(mot(cle), couleur))
	_marquer(cadre, cle, detail)
	cadre.set_meta("ferme_entete", true)
	parent.add_child(cadre)
	if zone.size != Vector2.ZERO or zone.position != Vector2.ZERO:
		var mini := cadre.get_combined_minimum_size()
		cadre.position = Vector2(zone.position.x * C.density, zone.position.y * C.density + maxf(0.0, (zone.size.y * C.density - mini.y) / 2.0))
		cadre.size = mini
	return cadre

static func _marquer(noeud: Control, cle: String, detail: String) -> void:
	noeud.set_meta("ferme_cle", cle)
	noeud.set_meta("ferme_mot", mot(cle))
	noeud.accessibility_name = "Fermé : %s" % (detail if not detail.is_empty() else mot(cle))

static func _rang(texte: String, couleur: Color) -> HBoxContainer:
	var rang := HBoxContainer.new()
	rang.add_theme_constant_override("separation", C.px(6))
	rang.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var taille := corps()
	var cadenas := TextureRect.new()
	cadenas.texture = C.icon_texture("lock", couleur)
	cadenas.custom_minimum_size = Vector2(taille + 2, taille + 2)
	cadenas.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cadenas.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	cadenas.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cadenas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(cadenas)
	var libelle := Label.new()
	libelle.text = texte
	libelle.add_theme_font_override("font", C.font(700))
	libelle.add_theme_font_size_override("font_size", taille)
	libelle.add_theme_color_override("font_color", couleur)
	libelle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rang.add_child(libelle)
	return rang
