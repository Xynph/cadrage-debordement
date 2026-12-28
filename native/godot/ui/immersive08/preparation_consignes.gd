extends RefCounted
## Préparation › onglet « Consignes » (option A de la revue visuelle du 21/11/2026, n° 5 ; listes à lignes depuis le
## 29/11/2026 : miniature du schéma de terrain, nom, pastilles d'effet ▲/▼) et sous-page « Le plan du staff »
## (maquette « preparation-conseils A » du 07/12/2026 : l'adjoint, les deux intentions sur leur terrain, les secteurs du
## rapport de force en lettres, ce que l'on attend d'eux). Aucune phrase à l'écran : les explications vont dans le rond
## « i » et les infobulles. Commande inchangée : `set_tactics`.
## `page` : le canevas de la Préparation (preparation_canvas.gd), dont on réutilise les aides (_titre, _zone, _marque…).
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const G = preload("res://ui/game_skin.gd")
const R = preload("res://ui/immersive08/reperes.gd")
const Charte = preload("res://ui/charte.gd")
const MatchContext = preload("res://ui/preparation_match_context.gd")
const Notation = preload("res://ui/notation_staff.gd")
const Link = preload("res://ui/entity_link.gd")
const ClubSheet = preload("res://ui/immersive08/club_sheet_canvas.gd")
const Match = preload("res://ui/immersive08/consignes_brassard.gd")
const Forces = preload("res://ui/immersive08/adversaire_forces.gd")

## Effets tirés de la description de chaque intention : [mot, sens (haut/bas/egal), couleur].
const EFFETS := {
	"attack": {
		"equilibre": [["Jeu varié", "egal", R.BLEU], ["Fatigue", "egal", R.ORANGE]],
		"large": [["Gains", "haut", R.VERT], ["Fatigue", "haut", R.ORANGE], ["Fautes de main", "haut", R.ROUGE]],
		"conquete": [["Conservation", "haut", R.VERT], ["Fautes de main", "bas", R.VERT], ["Gains", "bas", R.ROUGE]],
		"occupation": [["Terrain", "haut", R.VERT], ["Ballon rendu", "haut", R.ROUGE], ["Fatigue", "bas", R.TURQUOISE]],
	},
	"defense": {
		"equilibre": [["Pression", "egal", R.BLEU], ["Couverture", "egal", R.BLEU], ["Fatigue", "egal", R.ORANGE]],
		"pression": [["Erreurs adverses", "haut", R.VERT], ["Fatigue", "haut", R.ORANGE], ["Pénalités", "haut", R.ROUGE]],
		"prudente": [["Brèches", "bas", R.VERT], ["Mètres cédés", "haut", R.ROUGE], ["Fatigue", "bas", R.TURQUOISE]],
	},
}
## Secteurs du rapport de force qui fondent chaque conseil du staff.
const SECTEURS_CONSEIL := {
	"attack": {"conquete": ["power", "backs"], "large": ["backs"], "occupation": ["kick"], "equilibre": ["power", "backs"]},
	"defense": {"prudente": ["backs", "power"], "pression": ["discipline"], "equilibre": ["power", "backs"]},
}
const SECTEURS := {"scrum":"comp", "lineout":"comp", "power":"train", "backs":"plan", "kick":"plan", "discipline":"train"}
const DESTINATIONS := {"comp":"Composition", "plan":"Plan de jeu", "train":"Entraînement"}
const AIDE_ZONES := "Les consignes par zone gardent la priorité. Aucun changement automatique des 23."
## État du match en direct : pastille courte (mot + marque) ; la phrase complète reste dans l'infobulle.
const ETATS := {
	MatchContext.Phase.RUNNING: ["En direct", "cadenas", R.ORANGE],
	MatchContext.Phase.PAUSED: ["En pause", "egal", R.BLEU],
	MatchContext.Phase.HALFTIME: ["Mi-temps", "egal", R.BLEU],
	MatchContext.Phase.FINISHED: ["Match terminé", "cadenas", R.ROUGE],
	MatchContext.Phase.SEASON_ENDED: ["Saison terminée", "cadenas", R.ROUGE],
}

## Pastille d'état du match dans l'en-tête « Avec le ballon ». L'étiquette `status` (texte de match_context) reste
## cachée ; la pastille se refait après chaque changement du modèle (libérée avec la page : déconnexion automatique).
class Veille extends Control:
	var page
	var statut: Label

	func sur_modele(_modele: Dictionary) -> void:
		maj.call_deferred()

	func maj() -> void:
		if not is_inside_tree() or page == null or not is_instance_valid(page.match_context): return
		for enfant in get_children():
			remove_child(enfant)
			enfant.queue_free()
		var etat: Array = ETATS.get(page.match_context.current_phase, [])
		visible = not etat.is_empty()
		if etat.is_empty(): return
		var largeur: float = load("res://ui/immersive08/preparation_consignes.gd").pastille_effet(page, self, 0, 0, etat, 18, Callable(), "PreparationMatchStatePastille")
		var fond := get_child(get_child_count() - 1) as Control
		fond.mouse_filter = Control.MOUSE_FILTER_STOP
		fond.tooltip_text = statut.text
		fond.accessibility_name = statut.text
		size.x = largeur * C.density

## ---- Schéma de terrain dessiné -------------------------------------------------------------

class Schema extends Control:
	var cote := "attack"
	var id := "equilibre"
	var accent := Color("7fbf7a")
	var nous := Charte.IVOIRE
	var eux := Color(R.ORANGE, .9)
	## Terrain à bandes et ligne médiane en tirets (maquette des conseils) au lieu du tracé des miniatures.
	var bandes := false

	func _fleche(a: Vector2, b: Vector2, couleur: Color, epaisseur: float) -> void:
		draw_line(a, b, couleur, epaisseur, true)
		var dir := (b - a).normalized()
		var n := Vector2(-dir.y, dir.x)
		var t := epaisseur * 3.2
		draw_colored_polygon(PackedVector2Array([b + dir * t * .6, b - dir * t + n * t * .8, b - dir * t - n * t * .8]), couleur)

	func _courbe(points: PackedVector2Array, couleur: Color, epaisseur: float, pointilles: bool = false) -> void:
		for i in points.size() - 1:
			if pointilles and i % 2 == 1: continue
			draw_line(points[i], points[i + 1], couleur, epaisseur, true)

	func _joueur(p: Vector2, r: float, couleur: Color) -> void:
		draw_circle(p, r, couleur)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var terrain := Charte.VERT_FRANC
		var ligne := Color(Charte.IVOIRE, .35)
		var e := maxf(1.0, h * .012)
		if bandes:
			draw_rect(Rect2(Vector2.ZERO, size), Color("23663f"))
			for i in range(1, 8, 2): draw_rect(Rect2(Vector2(w * i / 8.0, 0), Vector2(w / 8.0, h)), Color("1e5a37"))
			for i in 12: draw_line(Vector2(w * .66, h * i / 12.0), Vector2(w * .66, h * (i + .55) / 12.0), Color(Charte.IVOIRE, .5), maxf(2.0, e))
		else:
			draw_rect(Rect2(Vector2.ZERO, size), terrain)
			draw_rect(Rect2(Vector2(w * .03, h * .06), Vector2(w * .94, h * .88)), ligne, false, e)
			draw_line(Vector2(w * .5, h * .06), Vector2(w * .5, h * .94), ligne, e)
			for x in [.27, .73]: draw_line(Vector2(w * x, h * .06), Vector2(w * x, h * .94), Color(ligne, .18), e)
		var r := maxf(3.2, h * .045)  # miniature des listes : joueurs encore lisibles
		var epais := maxf(2.0, h * .028)
		if cote == "attack":
			var porteur := Vector2(w * .38, h * .5)
			match id:
				"large":
					for y in [.2, .35, .65, .8]: _joueur(Vector2(w * (.34 - absf(y - .5) * .12), h * y), r, nous)
					var haut := PackedVector2Array()
					var bas := PackedVector2Array()
					for i in 13:
						var t := i / 12.0
						haut.append(Vector2(lerpf(porteur.x, w * .86, t), lerpf(porteur.y, h * .16, sqrt(t))))
						bas.append(Vector2(lerpf(porteur.x, w * .86, t), lerpf(porteur.y, h * .84, sqrt(t))))
					_courbe(haut, accent, epais)
					_courbe(bas, accent, epais)
					_fleche(haut[11], haut[12], accent, epais)
					_fleche(bas[11], bas[12], accent, epais)
				"conquete":
					for p in [Vector2(.33, .42), Vector2(.33, .58), Vector2(.29, .5), Vector2(.36, .5), Vector2(.3, .36), Vector2(.3, .64)]:
						_joueur(Vector2(w * p.x, h * p.y), r, nous)
					_fleche(Vector2(w * .4, h * .5), Vector2(w * .56, h * .5), accent, epais * 1.8)
					for y in [.38, .5, .62]: _joueur(Vector2(w * .62, h * y), r, eux)
				"occupation":
					_joueur(Vector2(w * .2, h * .55), r, nous)
					var vol := PackedVector2Array()
					for i in 17:
						var t := i / 16.0
						vol.append(Vector2(lerpf(w * .22, w * .84, t), lerpf(h * .55, h * .4, t) - sin(t * PI) * h * .3))
					_courbe(vol, accent, epais, true)
					_fleche(vol[15], vol[16], accent, epais)
					draw_arc(Vector2(w * .84, h * .4), r * 2.2, 0, TAU, 24, accent, epais * .6)
				_:
					for y in [.3, .5, .7]: _joueur(Vector2(w * .3, h * y), r, nous)
					_joueur(porteur, r * 1.15, nous)
					_fleche(porteur, Vector2(w * .62, h * .26), accent, epais)
					_fleche(porteur, Vector2(w * .64, h * .5), accent, epais)
					_fleche(porteur, Vector2(w * .62, h * .74), accent, epais)
			draw_circle(porteur + Vector2(r * 1.6, -r * 1.2), r * .7, Color("d9cfa7"))
		else:
			# Défense : notre ligne (crème) face à l'attaque adverse qui vient de la droite (orange).
			for y in [.24, .5, .76]: _joueur(Vector2(w * .78, h * y), r, eux)
			var ligne_x := w * .52
			match id:
				"pression":
					for y in [.16, .32, .5, .68, .84]:
						_joueur(Vector2(ligne_x, h * y), r, nous)
						_fleche(Vector2(ligne_x + r * 1.6, h * y), Vector2(w * .7, h * y), accent, epais)
				"prudente":
					for y in [.16, .32, .5, .68, .84]:
						_joueur(Vector2(w * .44, h * y), r, nous)
						_fleche(Vector2(w * .44 + r * 1.4, h * y + r * .6), Vector2(w * .54, h * y + h * .1), accent, epais)
					_joueur(Vector2(w * .18, h * .5), r, nous)
					draw_line(Vector2(w * .12, h * .3), Vector2(w * .12, h * .7), Color(accent, .7), epais * .7)
				_:
					for y in [.16, .32, .5, .68, .84]:
						_joueur(Vector2(ligne_x, h * y), r, nous)
						_fleche(Vector2(ligne_x + r * 1.6, h * y), Vector2(w * .61, h * y), accent, epais)
					_joueur(Vector2(w * .24, h * .5), r, nous)

## ---- Pièces communes -----------------------------------------------------------------------------------

## Pastille d'effet : voile de la couleur, flèche ▲/▼ dessinée (ou « = »), mot. Renvoie la largeur posée.
## Avec `action`, la pastille devient cliquable (bouton `id`, voile au survol, focus visible).
static func pastille_effet(page, parent: Control, x: float, haut: float, effet: Array, taille: int = 18, action: Callable = Callable(), id: String = "") -> float:
	var mot := str(effet[0])
	var couleur: Color = effet[2]
	var h := float(taille) + 16.0
	var w := 12.0 + 16.0 + 8.0 + R.largeur(mot, taille) + 14.0
	var fond := D.rect(parent, Rect2(x, haut, w, h), Color(couleur, .16), Charte.RAYON_PETIT)
	fond.name = id if not id.is_empty() else "Effet_" + mot.replace(" ", "")
	page._marque(fond, 12, h / 2.0, 16, str(effet[1]), couleur)
	var libelle := D.text(fond, 36, h / 2.0 + float(taille) * .36, mot, taille, couleur, 700, R.largeur(mot, taille) + 4)
	libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if action.is_valid(): page._cliquable(fond, action, id + "Zone", mot)
	return w

## Pastilles en ligne, retour à la ligne si la largeur manque. Renvoie le bas de la dernière ligne.
static func pastilles(page, parent: Control, x: float, haut: float, largeur: float, effets: Array, taille: int = 18, action: Callable = Callable(), prefixe: String = "") -> float:
	var cx := x
	var cy := haut
	var pas_y := float(taille) + 16.0 + 8.0
	for effet: Array in effets:
		var w := 12.0 + 16.0 + 8.0 + R.largeur(str(effet[0]), taille) + 14.0
		if cx > x and cx + w > x + largeur:
			cx = x
			cy += pas_y
		var id := (prefixe + str(effet[0]).replace(" ", "")) if not prefixe.is_empty() else ""
		cx += pastille_effet(page, parent, cx, cy, effet, taille, action, id) + 8.0
	return cy + pas_y - 8.0

static func _style_carte(fond: Color, bord: Color, epaisseur: int) -> StyleBoxFlat:
	var style := C.box(fond, bord, Charte.RAYON_CARTE, 0)
	style.set_border_width_all(epaisseur if bord.a > 0.0 else 0)
	return style

## Bouton couvrant une carte : choisit l'intention (même commande qu'avant). Posé AVANT le contenu.
static func bouton_carte(page, parent: Control, rectangle: Rect2, pair: Array, option: Dictionary, choisi: bool, fond: Color) -> Button:
	var bouton := Button.new()
	bouton.name = "Preparation" + str(pair[3]) + "_" + str(option.id)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	bouton.tooltip_text = str(option.get("label", "")) + "\n" + str(option.get("description", ""))
	bouton.accessibility_name = bouton.tooltip_text
	bouton.add_theme_stylebox_override("normal", _style_carte(fond, Charte.IVOIRE if choisi else Charte.FILET, 3 if choisi else 1))
	bouton.add_theme_stylebox_override("hover", _style_carte(fond.lightened(.06), Charte.IVOIRE if choisi else Charte.IVOIRE_3, 3 if choisi else 1))
	bouton.add_theme_stylebox_override("pressed", _style_carte(fond.lightened(.1), Charte.IVOIRE, 3))
	bouton.add_theme_stylebox_override("hover_pressed", _style_carte(fond.lightened(.1), Charte.IVOIRE, 3))
	bouton.add_theme_stylebox_override("disabled", _style_carte(fond, Charte.IVOIRE if choisi else Charte.FILET, 3 if choisi else 1))
	bouton.add_theme_stylebox_override("focus", _style_carte(Color.TRANSPARENT, Charte.IVOIRE, 2))
	bouton.pressed.connect(func():
		if not page.match_context.can_edit_tactics(): return
		var current: Dictionary = page.app.model.get("tactics", {})
		var payload := {"attack":current.get("attack", "equilibre"), "defense":current.get("defense", "equilibre")}
		payload[pair[0]] = option.id
		page.app._command("set_tactics", payload))
	bouton.set_meta("tactic_id", str(option.id))
	page.match_context.tactics.append(bouton)
	parent.add_child(bouton)
	D.place(bouton, rectangle)
	return bouton

## Coche « Choisie » (pilule crème) en haut à droite d'une carte.
static func coche(parent: Control, droite: float, haut: float) -> void:
	var w := 40.0 + R.largeur("CHOISIE", 16)
	var pilule := D.rect(parent, Rect2(droite - w, haut, w, 34), Charte.IVOIRE, Charte.RAYON_PILULE)
	pilule.name = "IntentionChoisie"
	var icone := C.icon("check", 18, Charte.PANNEAU)
	pilule.add_child(icone)
	D.place(icone, Rect2(10, 8, 18, 18))
	D.text(pilule, 32, 23, "CHOISIE", 16, Charte.PANNEAU, 700, w - 36).mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _ignorer(noeud: Node) -> void:
	for enfant in noeud.get_children():
		if enfant is Control and not enfant is Button: (enfant as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignorer(enfant)

## ---- Onglet « Consignes » --------------------------------------------------------------------------------

static func consignes(page) -> void:
	var section: Control = page._section("PreparationConsignes")
	page.match_context.consignes = section
	var tactics: Dictionary = page.app.model.get("tactics", {})
	# Barre « Qui mène le match ? » en bas : ce qui manque sous la page (720p) est repris sur le pied, puis les cartes.
	var manque: float = maxf(0.0, 83.0 - page.supplement) if page._qui_mene_visible() else 0.0
	var serre := minf(manque, 27.0)
	var rogne := manque - serre
	var consignes_match: bool = not Match.vue(page.app.model).is_empty()
	if consignes_match and bool(page.state.get("match", false)):
		Match.consignes(page, section, 966.0 - manque)
		return
	for i in 2:
		var pair: Array = [["attack", "attacks", "Avec le ballon", "Attack", "ball"], ["defense", "defenses", "Sans le ballon", "Defense", "shield"]][i]
		var card := D.panel(section, Rect2(i * 1132, 0, 1116, 853 - rogne), pair[2], pair[4], "", "Preparation" + str(pair[3]))
		var options: Array = tactics.get(pair[1], [])
		var choisie := str(tactics.get(pair[0], ""))
		var nom_choisi := ""
		for option: Dictionary in options:
			if str(option.id) == choisie: nom_choisi = str(option.label)
		var x_etat := 70.0 + R.largeur(str(pair[2]).to_upper(), 26, 800) + 18.0
		if not nom_choisi.is_empty():
			var pastille := R.pastille(card, x_etat, 40, nom_choisi, R.VERT, "check", "PreparationChoix" + str(pair[3]), 18)
			x_etat += pastille.size.x / C.density + 12.0
		R.rond(card, 1116 - 22 - 26, 34, MatchContext.PRE_MATCH_HINT, "i", "PreparationIntentInfo" + str(pair[3]))
		if i == 0:
			# Match en direct : pastille d'état (mot + marque) et « Mettre en pause » dans l'en-tête, jamais sur les tuiles.
			var statut := D.text(card, 0, 0, "", 12, C.IVORY, 500, 10)
			statut.name = "PreparationMatchState"
			statut.visible = false
			page.match_context.status = statut
			var veille := Veille.new()
			veille.name = "PreparationMatchStateRow"
			veille.page = page
			veille.statut = statut
			veille.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(veille)
			D.place(veille, Rect2(x_etat, 23, 220, 34))
			page.app.bridge.model_changed.connect(veille.sur_modele)
			veille.maj.call_deferred()
			page.match_context.pause_button = page._bouton(card, Rect2(1116 - 22 - 26 - 16 - 280, 18, 280, 44), "Mettre en pause", page.match_context.pause_match, "ivoire", "", "PreparationPauseMatch")
		var defilement := ScrollContainer.new()
		defilement.name = "Preparation" + str(pair[3]) + "Scroll"
		defilement.follow_focus = true
		defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		card.add_child(defilement)
		D.place(defilement, Rect2(17, 84, 1081, 751 - rogne))
		var cle: String = pair[0]
		defilement.get_v_scroll_bar().value_changed.connect(func(value: float):
			if page.focus_ready: page.state[cle] = int(value))
		var zone := Control.new()
		zone.name = "Preparation" + str(pair[3]) + "Tuiles"
		zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		defilement.add_child(zone)
		if options.is_empty():
			zone.custom_minimum_size = Vector2(C.px(1063), C.px(60))
			D.text(zone, 6, 40, "—", 26, C.MUTED, 600)
			continue
		_lignes_schema(page, zone, pair, options, choisie)
	var foot := D.panel(section, Rect2(0, 871 - rogne, 2248, 95 - serre), "", "", "", "PreparationPlaybookNote")
	D.text(foot, 23, 58 - serre / 2.0, "Consignes par zone", 30, C.IVORY, 700, 600)
	R.rond(foot, 23 + R.largeur("Consignes par zone", 30) + 18, 47 - serre / 2.0, "Les consignes locales et les phases arrêtées se règlent dans le carnet de jeu.", "i", "PreparationZonesInfo")
	if consignes_match: page._bouton(foot, Rect2(1132, 20 - serre / 2.0, 340, 55), "Consignes de match", func(): page.montrer_consignes_match(true), "ivoire", "arrow", "PreparationConsignesMatch")
	page._bouton(foot, Rect2(1702, 20 - serre / 2.0, 523, 55), "Consignes par zone et phases arrêtées", func(): page.app._navigate("Plan de jeu"), "lien", "arrow", "PreparationOpenZones")

## Liste à lignes (Léo, 29/11/2026 : « pas de tuiles », référence Effectif) : une ligne par intention — rond du côté
## (ballon bleu / bouclier violet), miniature du schéma (un clic l'agrandit en petite fenêtre), nom, pastilles d'effet,
## pastille « Choisie » ; la ligne entière choisit.
static func _lignes_schema(page, zone: Control, pair: Array, options: Array, choisie: String) -> void:
	var w := 1063.0
	var h := 104.0
	var ecart := 8.0
	var couleur: Color = R.BLEU if pair[0] == "attack" else R.VIOLET
	zone.custom_minimum_size = Vector2(C.px(w), C.px(options.size() * (h + ecart) - ecart))
	for n in options.size():
		var option: Dictionary = options[n]
		var choisi := str(option.id) == choisie
		var tuile := Control.new()
		tuile.name = "Tuile_" + str(option.id)
		tuile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		zone.add_child(tuile)
		D.place(tuile, Rect2(0, n * (h + ecart), w, h))
		var fond: Color = Charte.PANNEAU_2.lerp(couleur, .16) if choisi else (Charte.PANNEAU_2 if n % 2 == 0 else Charte.PANNEAU_2.lerp(Charte.IVOIRE, .03))
		var bouton := bouton_carte(page, tuile, Rect2(0, 0, w, h), pair, option, choisi, fond)
		if choisi:
			for etat in ["normal", "disabled", "hover"]:
				var style := _style_carte(fond, couleur, 2)
				style.border_width_left = 7
				bouton.add_theme_stylebox_override(etat, style)
		var rond := D.rect(tuile, Rect2(16, (h - 44) / 2.0, 44, 44), couleur if choisi else Color(couleur, .2), Charte.RAYON_PILULE)
		var icone := C.icon(str(pair[4]), 24, Charte.PANNEAU if choisi else couleur)
		rond.add_child(icone)
		D.place(icone, Rect2(10, 10, 24, 24))
		# Miniature du schéma dans la ligne (le grand schéma s'ouvre depuis Tactique › Consignes) : la liste garde une seule
		# commande par ligne, comme les tests de focus et de défilement de la Préparation l'exigent.
		var schema := Schema.new()
		schema.name = "Schema_" + str(option.id)
		schema.cote = pair[0]
		schema.id = str(option.id)
		schema.accent = couleur
		tuile.add_child(schema)
		D.place(schema, Rect2(78, 10, 150, h - 20))
		page._titre(tuile, 248, 44, str(option.label).to_upper(), 28, couleur if choisi else Charte.IVOIRE, 520)
		var effets: Array = EFFETS.get(pair[0], {}).get(str(option.id), [])
		pastilles(page, tuile, 248, 56, w - 248 - 24, effets, 16)
		if choisi: coche(tuile, w - 20, 14)
		_ignorer(tuile)

## ---- Sous-page « Le plan du staff » -----------------------------------------------------------------------

## Côté du plan : [clé des effets, titre, icône, couleur].
const COTES := [["attack", "Avec le ballon", "ball", "ff8a3d"], ["defense", "Sans le ballon", "shield", "3fd0e0"]]

static func conseils(page, section: Control) -> float:
	var conseil: Dictionary = page.reports.get("advice", {})
	var plus: float = page.supplement
	var gauche: Panel = page._carte(section, Rect2(0, 0, 1532, 1090 + plus), "PreparationAdvice")
	_entete_plan(page, gauche, conseil)
	var domaines := {}
	for domaine: Dictionary in page.reports.get("domains", []): domaines[str(domaine.get("key", ""))] = domaine
	for i in COTES.size():
		_cote(page, gauche, Rect2(28 + 754 * i, 134, 722, 836 + plus), COTES[i], conseil, domaines)
	var legende_y := 1034.0 + plus
	page._barre(gauche, Rect2(32, legende_y - 6, 34, 14), page.NOUS)
	page._etiquette(gauche, 76, legende_y + 7, "Nous", 80)
	page._barre(gauche, Rect2(170, legende_y - 18, 6, 36), page.EUX)
	page._etiquette(gauche, 188, legende_y + 7, "Eux", 80)
	var adopte: bool = page._plan_adopte(conseil)
	var adopter: Button = page._bouton_or(gauche, Rect2(1084, 992 + plus, 420, 78), "Plan adopté" if adopte else "Adopter ce plan", func():
		# Retour au dossier : le plan adopté s'y lit tout de suite.
		page.state.sub = ""
		page.app._command("set_tactics", {"attack":conseil.attack, "defense":conseil.defence}), "AdoptDossierPlan", adopte, 32)
	adopter.disabled = adopte or conseil.is_empty() or not page.app._live().is_empty()
	_observations(page, section)
	return 1090.0 + plus

## L'adjoint qui propose, le rond « i » (priorité des zones, remarque du moteur) et le plan en place.
static func _entete_plan(page, panneau: Panel, conseil: Dictionary) -> void:
	var adjoint: Dictionary = page._adjoint()
	var x := 28.0
	if not adjoint.is_empty():
		page._visage(panneau, Rect2(24, 22, 94, 94), adjoint, Color(Charte.IVOIRE, .18))
		x = 140.0
	D.text(panneau, x, 46, "LE PLAN DU STAFF", 21, Charte.DORE, 800, 300)
	var nom := str(adjoint.get("name", "")).to_upper()
	var large_nom := 0.0
	if not adjoint.is_empty():
		large_nom = minf(460.0, R.largeur(nom, 36, 800) + 12.0)
		var lien := Link.name_link(page.app, panneau, C.reach_rect(Rect2(x - 4, 54, large_nom, 40)), "staff", str(adjoint.get("id", "")), nom, 36, Charte.IVOIRE, "PreparationAdviceStaff")
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		D.text(panneau, x, 114, str(adjoint.get("roleLabel", "Entraîneur coordinateur")), 17, Charte.IVOIRE_2, 500, 460, HORIZONTAL_ALIGNMENT_LEFT, true)
	var aide := AIDE_ZONES
	if not str(page.reports.get("notice", "")).is_empty(): aide += "\n" + str(page.reports.get("notice", ""))
	R.rond(panneau, x + (large_nom + 14.0 if large_nom > 0.0 else R.largeur("LE PLAN DU STAFF", 21, 800) + 16.0), 74 if large_nom > 0.0 else 40, aide, "i", "PreparationAdviceInfo", 32)
	var tactiques: Dictionary = page.app.model.get("tactics", {})
	var droite := 1504.0
	for paire: Array in [["defenses", "defense", page.DEFENSE], ["attacks", "attack", page.ATTAQUE]]:
		var mot: String = page._tactic_label(tactiques.get(paire[0], []), tactiques.get(paire[1])).to_upper()
		droite -= page._largeur_pill(mot, "", 20)
		var pastille := R.pastille(panneau, droite, 70, mot, paire[2], "", "PreparationAdviceNow_" + str(paire[1]), 20)
		page._cliquable(pastille, Callable(page, "_choose").bind(1), "PreparationAdviceNow_" + str(paire[1]) + "Zone", "Ouvrir les consignes")
		droite -= 14.0
	D.text(panneau, droite - 4, 72, "PLAN ACTUEL", 17, Charte.IVOIRE_2, 800, 200, HORIZONTAL_ALIGNMENT_RIGHT)

## La raison du moteur sans ses nombres : les phrases chiffrées sortent (aucun chiffre d'effet avant d'agir).
static func _raison_sans_chiffres(raison: String) -> String:
	var chiffre := RegEx.create_from_string("[0-9]")
	var gardees := PackedStringArray()
	for phrase: String in raison.split(". ", false):
		if chiffre.search(phrase) == null: gardees.append(phrase.strip_edges().trim_suffix("."))
	return ". ".join(gardees) + "." if not gardees.is_empty() else ""

## Une carte par côté : intention conseillée et son terrain (clic : Consignes), les secteurs qui la fondent (clic : où
## agir), les effets en pastilles (clic : Consignes).
static func _cote(page, panneau: Panel, zone: Rect2, cote: Array, conseil: Dictionary, domaines: Dictionary) -> void:
	var cle := str(cote[0])
	var couleur := Color(str(cote[3]))
	var carte := D.rect(panneau, zone, Charte.PANNEAU.lerp(couleur, .06), 20, Color(couleur, .5))
	carte.name = "PreparationAdviceCard_" + cle
	page._icone(carte, 24, 36, 26, str(cote[2]), couleur)
	D.text(carte, 60, 45, str(cote[1]).to_upper(), 23, couleur, 800, 420)
	var choisi := str(conseil.get("attack" if cle == "attack" else "defence", ""))
	var tactiques: Dictionary = page.app.model.get("tactics", {})
	var nom: String = page._tactic_label(tactiques.get("attacks" if cle == "attack" else "defenses", []), choisi)
	var vers_consignes := Callable(page, "_choose").bind(1)
	var raison := _raison_sans_chiffres(str(conseil.get("attackReason" if cle == "attack" else "defenceReason", "")))
	var infobulle := str(cote[1]) + " · " + nom + ("\n" + raison if not raison.is_empty() else "")
	var porte: Button = page._zone(carte, Rect2(10, 56, zone.size.x - 20, 458 + page.supplement), vers_consignes, "PreparationAdviceIntent_" + cle, infobulle)
	porte.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .07), Color(couleur, .8), 14, 0))
	porte.add_theme_stylebox_override("pressed", C.box(Color(Charte.IVOIRE, .1), couleur, 14, 0))
	porte.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, 14, 0))
	var taille := 52
	while taille > 30 and R.largeur(nom.to_upper(), taille, 800) > zone.size.x - 48.0: taille -= 2
	var titre := D.text(carte, 24, 108, nom.to_upper(), taille, couleur, 800, zone.size.x - 48.0)
	titre.add_theme_font_override("font", Charte.TITRE_EXTRA)
	var schema := Schema.new()
	schema.name = "PreparationAdviceSchema_" + cle
	schema.cote = cle
	schema.id = choisi
	schema.accent = couleur
	schema.nous = page.NOUS
	schema.eux = Color(page.EUX, .6)
	schema.bandes = true
	schema.mouse_filter = Control.MOUSE_FILTER_IGNORE
	carte.add_child(schema)
	D.place(schema, Rect2(24, 128, zone.size.x - 48, 380 + page.supplement))
	var y: float = 524.0 + page.supplement
	for secteur: String in SECTEURS_CONSEIL.get(cle, {}).get(choisi, []):
		var domaine: Dictionary = domaines.get(secteur, {})
		if domaine.is_empty(): continue
		_ligne_secteur(page, carte, y, zone.size.x, domaine)
		y += 62.0
	if cle == "defense":
		var condition := _condition(str(conseil.get("defenceReason", "")))
		if condition >= 0:
			_ligne_condition(page, carte, y, zone.size.x, condition)
			y += 62.0
	pastilles(page, carte, 24, maxf(y + 18.0, 724.0 + page.supplement), zone.size.x - 48.0, EFFETS.get(cle, {}).get(choisi, []), 20, vers_consignes, "PreparationAdviceEffect_" + cle + "_")

## Un secteur : notre lettre, la jauge au cran de la lettre avec leur repère, leur lettre et l'écart en flèches.
static func _ligne_secteur(page, carte: Panel, y: float, large: float, domaine: Dictionary) -> void:
	var cle := str(domaine.get("key", ""))
	var code: String = SECTEURS.get(cle, "")
	var libelle := str(domaine.get("label", "Secteur"))
	D.line(carte, Vector2(24, y), Vector2(large - 24, y), Color(Charte.FILET, .9))
	if not code.is_empty(): page._survol_ligne(page._zone(carte, Rect2(12, y + 2, large - 24, 58), Callable(page, "_agir").bind(code), "PreparationAdviceSector_" + cle, "%s : agir dans « %s »" % [libelle, DESTINATIONS[code]]))
	var centre := y + 31.0
	page._icone(carte, 26, centre, 24, str(page.ICONES_SECTEUR.get(cle, "info")), Charte.IVOIRE_2)
	D.text(carte, 62, centre + 8, libelle, 22, Charte.IVOIRE, 700, 240)
	var ref := Notation.reference_effectif(page.app.model)
	var i_nous := Notation.indice(domaine.own, ref) if page._nombre(domaine.get("own")) else -1
	var i_eux := Notation.indice(domaine.opponent, ref) if page._nombre(domaine.get("opponent")) else -1
	var crans := float(Notation.LETTRES.size())
	var rail := Rect2(366, centre - 9, 190, 18)
	D.rect(carte, rail, Charte.PANNEAU_3, 999)
	if i_nous >= 0:
		Notation.pastille(carte, 312, centre, i_nous, 40, "PreparationAdviceOwn_" + cle)
		D.rect(carte, Rect2(rail.position.x, rail.position.y, rail.size.x * float(i_nous + 1) / crans, rail.size.y), page.NOUS, 999)
	if i_eux >= 0:
		D.rect(carte, Rect2(rail.position.x + rail.size.x * float(i_eux + 1) / crans - 3, centre - 18, 6, 36), page.EUX, 3)
		Notation.pastille(carte, 570, centre, i_eux, 40, "PreparationAdviceThem_" + cle)
	if i_nous < 0 or i_eux < 0: return
	var ecart := i_nous - i_eux
	if ecart == 0:
		page._marque(carte, 628, centre, 18, "egal", Charte.IVOIRE_2)
		return
	for k in (2 if absi(ecart) >= 3 else 1):
		page._marque(carte, 628 + 24 * k, centre, 18, "haut" if ecart > 0 else "bas", page.PRET if ecart > 0 else page.ALERTE)

static func _condition(raison: String) -> int:
	var motif := RegEx.create_from_string("Condition[^0-9]*(\\d+)\\s*%")
	var trouve := motif.search(raison)
	return int(trouve.get_string(1)) if trouve != null else -1

## Fraîcheur du XV : jauge et un mot (Bonne, Juste, Basse) ; clic : l'Effectif.
static func _ligne_condition(page, carte: Panel, y: float, large: float, valeur: int) -> void:
	var mot := "Bonne" if valeur >= 84 else "Juste" if valeur >= 70 else "Basse"
	var teinte: Color = page.PRET if valeur >= 84 else page.AVOIR if valeur >= 70 else page.ALERTE
	D.line(carte, Vector2(24, y), Vector2(large - 24, y), Color(Charte.FILET, .9))
	page._survol_ligne(page._zone(carte, Rect2(12, y + 2, large - 24, 58), func(): page.app._navigate("Effectif"), "PreparationAdviceCondition", "Condition du XV : " + mot))
	var centre := y + 31.0
	page._icone(carte, 26, centre, 24, "heart", Charte.IVOIRE_2)
	D.text(carte, 62, centre + 8, "Condition du XV", 22, Charte.IVOIRE, 700, 240)
	D.rect(carte, Rect2(366, centre - 9, 190, 18), Charte.PANNEAU_3, 999)
	D.rect(carte, Rect2(366, centre - 9, 190 * clampf(valeur / 100.0, 0, 1), 18), teinte, 999)
	page._pill(carte, 580, centre, mot.to_upper(), teinte, "", "PreparationAdviceConditionWord", 19)

## Le secteur où leur avantage est le plus net, d'après les mêmes lettres que le rapport de force.
static func _leur_arme(page, panneau: Panel, y: float, large: float) -> bool:
	var domaines: Array = page.reports.get("domains", [])
	var i: int = page._pire_secteur(domaines)
	if i < 0: return false
	var domaine: Dictionary = domaines[i]
	var cle := str(domaine.get("key", ""))
	var code: String = SECTEURS.get(cle, "")
	var cadre := D.rect(panneau, Rect2(32, y, large - 64, 80), Charte.PANNEAU.lerp(page.ALERTE, .14), 14)
	cadre.name = "PreparationAdviceWeapon"
	if not code.is_empty(): page._survol_ligne(page._zone(cadre, Rect2(0, 0, large - 64, 80), Callable(page, "_agir").bind(code), "PreparationAdviceWeaponLink", "%s : agir dans « %s »" % [str(domaine.get("label", "")), DESTINATIONS[code]]))
	page._icone(cadre, 18, 26, 24, "warning", page.ALERTE)
	D.text(cadre, 52, 33, "LEUR ARME", 20, page.ALERTE, 800, 200)
	var ref := Notation.reference_effectif(page.app.model)
	page._icone(cadre, 20, 58, 20, str(page.ICONES_SECTEUR.get(cle, "info")), Charte.IVOIRE_2)
	D.text(cadre, 52, 65, str(domaine.get("label", "")), 20, Charte.IVOIRE, 700, large - 270)
	Notation.pastille(cadre, large - 200, 40, Notation.indice(domaine.own, ref), 40)
	page._marque(cadre, large - 148, 40, 18, "droite", Charte.IVOIRE_2)
	Notation.pastille(cadre, large - 120, 40, Notation.indice(domaine.opponent, ref), 40)
	return true

## Le constat du moteur en chiffres courts (jamais la phrase, gardée en infobulle) : conquête ou pénalités.
static func _chiffres_signal(preuve: String) -> PackedStringArray:
	var conquete := RegEx.create_from_string("^(\\d+) / (\\d+) ballons conservés \\((\\d+) %\\) sur (\\d+) match").search(preuve)
	if conquete != null:
		return PackedStringArray(["%s/%s GARDÉS" % [conquete.get_string(1), conquete.get_string(2)], "%s %%" % conquete.get_string(3), "%s MATCHS" % conquete.get_string(4)])
	var fautes := RegEx.create_from_string("^(\\d+) pénalités concédées sur (\\d+) matchs \\(([\\d,]+) par match").search(preuve)
	if fautes != null:
		return PackedStringArray(["%s PÉNALITÉS" % fautes.get_string(1), "%s / MATCH" % fautes.get_string(3), "%s MATCHS" % fautes.get_string(2)])
	return PackedStringArray()

## Colonne de droite : signaux observés, leur plan attendu (entraîneur et style), leur arme, les joueurs pressentis.
static func _observations(page, section: Control) -> void:
	var large := 698.0
	var droite: Panel = page._carte(section, Rect2(1550, 0, large, 1090 + page.supplement), "PreparationObservations")
	page._intitule(droite, 32, 56, "Observations sur l’adversaire", 28)
	var adversaire: Dictionary = page._opponent()
	var club_id := int(adversaire.get("id", -1))
	var signaux: Array = page.reports.get("signals", [])
	var y := 84.0
	if signaux.is_empty():
		var cadre := D.rect(droite, Rect2(32, y, large - 64, 116), Charte.PANNEAU.lerp(R.BLEU, .12), 14)
		var rond := D.rect(cadre, Rect2(16, 28, 60, 60), Color(R.BLEU, .18), 999)
		page._icone(rond, 15, 30, 30, "target", R.BLEU)
		page._pill(cadre, 96, 42, "AUCUN SIGNAL NET", R.BLEU, "", "PreparationObservationsVide", 20)
		R.rond(cadre, 110 + page._largeur_pill("AUCUN SIGNAL NET", "", 20), 42, "Il faut au moins trois matchs et dix phases de conquête observés.", "i", "PreparationObservationsInfo", 30)
		var vus := mini(3, page.reports.get("recent", []).size())
		page._icone(cadre, 98, 84, 24, "search", Charte.IVOIRE_2)
		for k in 3: D.rect(cadre, Rect2(134 + 54 * k, 79, 44, 10), page.AVOIR if k < vus else Charte.PANNEAU_3, 999)
		if not adversaire.is_empty(): page._crest(cadre, adversaire, Rect2(large - 168, 20, 72, 76))
		y += 132.0
	for signal_row: Dictionary in signaux.slice(0, 2):
		var cadre := D.rect(droite, Rect2(32, y, large - 64, 92), Charte.PANNEAU.lerp(page.AVOIR, .1), 14)
		var preuve := str(signal_row.get("evidence", ""))
		cadre.tooltip_text = preuve + "\n" + str(signal_row.get("advice", ""))
		cadre.mouse_filter = Control.MOUSE_FILTER_PASS
		page._icone(cadre, 18, 30, 24, "target", page.AVOIR)
		D.text(cadre, 52, 38, str(signal_row.get("title", "")), 22, Charte.IVOIRE, 800, large - 130)
		var x := 52.0
		for i in _chiffres_signal(preuve).size():
			var mot: String = _chiffres_signal(preuve)[i]
			var l: float = page._largeur_pill(mot, "", 17)
			if x + l > large - 64.0 - 8.0: break
			var pastille := R.pastille(cadre, x, 71, mot, page.AVOIR if i == 0 else Charte.IVOIRE, "", "", 17)
			pastille.name = "PreparationSignalChiffre%d" % i
			x += l + 10.0
		y += 102.0
	# Leur plan attendu : l'entraîneur et son style d'après la fiche du club (lecture seule).
	var donnees: Dictionary = ClubSheet.cached(page.app, club_id) if club_id >= 0 else {}
	if donnees.is_empty() and club_id >= 0: ClubSheet.request(page.app, club_id)
	var coach := str(donnees.get("coach")) if donnees.get("coach") is String else ""
	if not coach.is_empty():
		page._etiquette(droite, 32, y + 24, "Leur plan attendu", 300)
		var coach_id := str(donnees.get("coachId", "")) if donnees.get("coachId") != null else ""
		page._visage(droite, Rect2(32, y + 40, 66, 66), {"id": coach_id, "name": coach}, Color(Charte.IVOIRE, .18))
		var lien := Link.name_link(page.app, droite, C.reach_rect(Rect2(110, y + 44, 300, 34)), "staff", coach_id, coach, 24, Charte.IVOIRE, "PreparationAdviceCoach")
		lien.add_theme_font_override("font", Charte.TITRE_EXTRA)
		D.text(droite, 114, y + 100, "Entraîneur", 17, Charte.IVOIRE_2, 500, 200, HORIZONTAL_ALIGNMENT_LEFT, true)
		var style := str(donnees.get("coachStyle", "")) if donnees.get("coachStyle") is String else ""
		if Forces.STYLES.has(style):
			var definition: Array = Forces.STYLES[style]
			var mot := str(definition[0]).to_upper()
			var pastille := R.pastille(droite, large - 32 - page._largeur_pill(mot, str(definition[2]), 19), y + 80, mot, definition[1], str(definition[2]), "PreparationAdviceStyle", 19)
			page._cliquable(pastille, func(): Forces._fenetre_style(page, coach, style), "PreparationAdviceStyleLien", mot)
		y += 124.0
	if _leur_arme(page, droite, y + 8.0, large): y += 98.0
	var menaces: Array = page.reports.get("threats", [])
	page._etiquette(droite, 32, y + 30, "Joueurs pressentis", 400)
	y += 44.0
	var nombre := mini(3, menaces.size())
	var pas: float = minf(140.0 + page.supplement / 3.0, (1010.0 + page.supplement - y) / maxf(1.0, float(nombre)))
	for i in nombre:
		var menace: Dictionary = menaces[i]
		var haut := y + pas * i
		D.line(droite, Vector2(32, haut), Vector2(large - 32, haut), Color(Charte.FILET, .9))
		var d := minf(100.0, pas - 20.0)
		var porte: Button = page._zone_joueur(droite, Rect2(32, haut + (pas - d) / 2.0, d, d), menace, club_id, "PreparationAdviceThreatZone%d" % i) if page._joueur_ouvrable(menace, club_id) else null
		page._visage(droite, Rect2(32, haut + (pas - d) / 2.0, d, d), menace, page.AVOIR)
		if porte != null: porte.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .12), Charte.IVOIRE, 999, 0))
		var texte_x := 48.0 + d
		page._lien_joueur(droite, Rect2(texte_x - 4, haut + pas / 2.0 - 48, minf(large - texte_x - 90, page._largeur_nom(str(menace.get("name", "")), 27)), 36), menace, 27, "PreparationAdviceThreat%d" % i, club_id)
		var age := " · %d ans" % int(menace.get("age", 0)) if page._nombre(menace.get("age")) else ""
		D.text(droite, texte_x, haut + pas / 2.0 + 8, str(menace.get("pos", "")) + age, 17, Charte.IVOIRE_2, 500, large - texte_x - 90, HORIZONTAL_ALIGNMENT_LEFT, true)
		var role: Array = page.ROLES.get(str(menace.get("role", "")), [str(menace.get("role", "")), "info"])
		page._pill(droite, texte_x, haut + pas / 2.0 + 36, str(role[0]).to_upper(), page.AVOIR, role[1], "PreparationAdviceThreatRole%d" % i, 17)
		var lettre: Dictionary = page._lettre_menace(menace)[0]
		Notation.pastille_note(droite, large - 54 - Notation.largeur_note(lettre, 44) / 2.0, haut + pas / 2.0, lettre, 44, "PreparationAdviceThreatLevel%d" % i)
	if club_id >= 0:
		page._lien_entete(droite, large - 18, 1048 + page.supplement, "Rapport adverse", "", func(): page._ouvrir_sous("adversaire"), "PreparationAdviceRapport", 21, true)
