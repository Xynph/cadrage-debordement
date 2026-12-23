extends RefCounted
## Vue de colonnes des listes de joueurs (Effectif, Tactique), comme dans Football Manager (demande de Léo, 10/12/2026) :
## un en-tête se glisse sur un autre pour déplacer sa colonne ; la fenêtre « Colonnes » (bouton ou clic droit sur un
## en-tête) ajoute et retire ; « Vue par défaut » remet l'écran d'origine. Une vue par écran, gardée hors des carrières
## dans `<profil>/colonnes.json` : elle survit au changement d'écran, à la fermeture du jeu et au rechargement.
## Une vue est la liste ordonnée des clés montrées ; sans vue, l'écran garde sa mise en page réglée à la main.
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const Charte = preload("res://ui/charte.gd")
const Fenetre = preload("res://ui/immersive08/fenetre_visuelle.gd")
const Atomic = preload("res://atomic_file.gd")
const FICHIER := "colonnes.json"
const NOM_FENETRE := "ColonnesFenetre"

## Vues gardées en mémoire quand le profil ne peut pas être écrit (application d'essai, disque refusé) : chemin → vues.
static var _secours: Dictionary = {}

# --- Mémoire ---------------------------------------------------------------------------------------------------------

static func chemin(app: Object) -> String:
	return str(app.call("_profile_path")).path_join(FICHIER) if app != null and app.has_method("_profile_path") else ""

static func _vues(app: Object) -> Dictionary:
	var fichier := chemin(app)
	if _secours.has(fichier): return (_secours[fichier] as Dictionary).duplicate(true)
	if fichier.is_empty() or not FileAccess.file_exists(fichier): return {}
	var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(fichier))
	if not lu is Dictionary or not lu.get("vues") is Dictionary: return {}
	return lu.vues

static func _ecrire(app: Object, vues: Dictionary) -> void:
	var fichier := chemin(app)
	_secours[fichier] = vues.duplicate(true)
	if fichier.is_empty(): return
	var temporaire := fichier + ".tmp"
	var erreur := ""
	if DirAccess.make_dir_recursive_absolute(fichier.get_base_dir()) != OK: erreur = "Dossier du profil inaccessible."
	else:
		var flux := FileAccess.open(temporaire, FileAccess.WRITE)
		if flux == null: erreur = "Écriture refusée."
		else:
			flux.store_string(JSON.stringify({"version": 1, "vues": vues}))
			flux.close()
			erreur = Atomic.replace_staged(temporaire, fichier) if FileAccess.file_exists(fichier) else ("" if DirAccess.rename_absolute(temporaire, fichier) == OK else "Écriture refusée.")
	if FileAccess.file_exists(temporaire): DirAccess.remove_absolute(temporaire)
	if erreur.is_empty(): _secours.erase(fichier)
	elif app.has_method("notice"): app.call("notice", "Colonnes non enregistrées", erreur)

## Colonnes choisies pour `ecran`, dans l'ordre, réduites aux clés `connues` ; `fixe` (le nom) y est toujours.
## Liste vide : vue d'origine.
static func lire(app: Object, ecran: String, connues: Array, fixe: String) -> Array:
	var brut: Variant = _vues(app).get(ecran)
	var vue: Array = []
	if brut is Array:
		for cle: Variant in brut:
			if cle is String and cle in connues and not cle in vue: vue.append(cle)
	if vue.is_empty(): return vue
	if not fixe in vue: vue.push_front(fixe)
	return vue

static func enregistrer(app: Object, ecran: String, cles: Array) -> void:
	var vues := _vues(app)
	vues[ecran] = cles.duplicate()
	_ecrire(app, vues)

static func oublier(app: Object, ecran: String) -> void:
	var vues := _vues(app)
	if not vues.has(ecran): return
	vues.erase(ecran)
	_ecrire(app, vues)

# --- Ordre et mise en page -------------------------------------------------------------------------------------------

## `source` prend la place de `cible` (vers la droite : après elle ; vers la gauche : avant elle).
static func deplacer(ordre: Array, source: String, cible: String) -> Array:
	var resultat := ordre.duplicate()
	var de := resultat.find(source)
	var vers := resultat.find(cible)
	if de < 0 or vers < 0 or de == vers: return resultat
	resultat.remove_at(de)
	resultat.insert(vers, source)
	return resultat

## Largeur la plus étroite que prennent les colonnes `cles` (`tailles` : clé → [naturelle, minimale]).
static func largeur_mini(cles: Array, tailles: Dictionary, ecart: float) -> float:
	var total := ecart * maxi(0, cles.size() - 1)
	for cle: String in cles: total += float(tailles[cle][1])
	return total

## Colonnes de `cles` qui tiennent dans `largeur` : les dernières s'effacent d'abord (jamais `fixe`). La vue gardée ne
## change pas : elles reviennent dès qu'il y a la place.
static func qui_tiennent(cles: Array, tailles: Dictionary, largeur: float, ecart: float, fixe: String) -> Array:
	var resultat := cles.duplicate()
	var i := resultat.size() - 1
	while i >= 0 and largeur_mini(resultat, tailles, ecart) > largeur:
		if resultat[i] != fixe: resultat.remove_at(i)
		i -= 1
	return resultat

## Pose les colonnes l'une après l'autre entre `x0` et `x1` : largeur naturelle s'il y a la place (le reste aère les
## écarts), sinon resserrées vers leur minimum. Rend clé → [x, largeur].
static func disposer(cles: Array, tailles: Dictionary, x0: float, x1: float, ecart: float, ecart_max := 56.0) -> Dictionary:
	var resultat := {}
	if cles.is_empty(): return resultat
	var naturel := 0.0
	var mini := 0.0
	for cle: String in cles:
		naturel += float(tailles[cle][0])
		mini += float(tailles[cle][1])
	var libre := x1 - x0 - ecart * (cles.size() - 1)
	var t := 1.0 if naturel <= libre else clampf((libre - mini) / maxf(1.0, naturel - mini), 0.0, 1.0)
	var pas := ecart + clampf((libre - naturel) / maxf(1.0, cles.size() - 1), 0.0, maxf(0.0, ecart_max - ecart))
	var x := x0
	for cle: String in cles:
		var largeur := lerpf(float(tailles[cle][1]), float(tailles[cle][0]), t)
		resultat[cle] = [x, largeur]
		x += largeur + pas
	return resultat

# --- En-tête qui se glisse -------------------------------------------------------------------------------------------

## En-tête d'une colonne : clic = son action habituelle (tri), glisser sur un autre en-tête = déplacer la colonne,
## clic droit = fenêtre « Colonnes ». Un glisser commencé annule le clic (comportement de BaseButton).
class Entete extends Button:
	var ecran := ""
	var cle := ""
	var titre := ""
	var sur_depot: Callable
	var sur_menu: Callable

	func brancher(ecran_: String, cle_: String, titre_: String, depot: Callable, menu: Callable) -> void:
		ecran = ecran_
		cle = cle_
		titre = titre_
		sur_depot = depot
		sur_menu = menu

	func _get_drag_data(_position: Vector2) -> Variant:
		if cle.is_empty(): return null
		var apercu := Label.new()
		apercu.text = "  %s  " % titre
		apercu.add_theme_color_override("font_color", Charte.ENCRE)
		apercu.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
		apercu.add_theme_stylebox_override("normal", C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PETIT, 6))
		set_drag_preview(apercu)
		return {"colonne": cle, "ecran": ecran}

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		return not cle.is_empty() and data is Dictionary and data.get("ecran") == ecran and data.get("colonne") is String and data.colonne != cle

	func _drop_data(_position: Vector2, data: Variant) -> void:
		if sur_depot.is_valid(): sur_depot.call_deferred(str(data.colonne), cle)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and sur_menu.is_valid():
			accept_event()
			sur_menu.call_deferred()

## Poignée sans texte posée sur un en-tête qui ne trie pas (libellé simple).
static func poignee(parent: Control, zone: Rect2, nom: String, ecran: String, cle: String, titre: String, depot: Callable, menu: Callable) -> Entete:
	var bouton := Entete.new()
	bouton.name = nom
	bouton.focus_mode = Control.FOCUS_NONE
	bouton.mouse_default_cursor_shape = Control.CURSOR_MOVE
	for etat: String in ["normal", "pressed", "hover_pressed"]: bouton.add_theme_stylebox_override(etat, StyleBoxEmpty.new())
	bouton.add_theme_stylebox_override("hover", C.box(Color(Charte.IVOIRE, .08), Color.TRANSPARENT, Charte.RAYON_PETIT, 0))
	bouton.accessibility_name = "Colonne " + titre
	bouton.brancher(ecran, cle, titre, depot, menu)
	parent.add_child(bouton)
	D.place(bouton, zone)
	return bouton

# --- Bouton et fenêtre -----------------------------------------------------------------------------------------------

static func bouton(parent: Control, zone: Rect2, nom: String, action: Callable) -> Button:
	var b := Button.new()
	b.name = nom
	b.text = "▥ Colonnes"
	b.clip_text = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", C.BODY)
	b.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(18)))
	for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(etat, Charte.IVOIRE)
	var normal := C.box(Color.TRANSPARENT, Charte.FILET, Charte.RAYON_PILULE, 0)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("pressed", normal)
	b.add_theme_stylebox_override("hover", C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_PILULE, 0))
	b.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.IVOIRE, Charte.RAYON_PILULE, 0))
	b.accessibility_name = "Colonnes de la liste"
	b.pressed.connect(action)
	parent.add_child(b)
	D.place(b, zone)
	return b

## Fenêtre des colonnes : une tuile cochable par colonne, la jauge de place et « Vue par défaut ». Aucun texte
## d'explication, aucune confirmation. `entrees` : [{cle, titre, coche, bloque}] (`bloque` : colonne fixe, ou plus de
## place pour l'ajouter) ; `occupe` : part de la largeur déjà prise (0 à 1).
static func ouvrir(page: Control, entrees: Array, occupe: float, basculer: Callable, defaut: Callable) -> Panel:
	var par_rang := 3
	var rangs := ceili(entrees.size() / float(par_rang))
	var haut_tuile := float(C.reach(52))
	var largeur := 900.0
	var hauteur := 96.0 + rangs * (haut_tuile + 10) + 28 + haut_tuile + 24
	var fond := Fenetre.ouvrir(page, NOM_FENETRE, "Colonnes", "", largeur, hauteur)
	var large_tuile := (largeur - 56.0 - 10.0 * (par_rang - 1)) / par_rang
	for i in entrees.size():
		var e: Dictionary = entrees[i]
		var coche: bool = e.coche
		var tuile := Button.new()
		tuile.name = "ColonnesTuile_" + str(e.cle)
		tuile.text = ("✓  " if coche else "+  ") + str(e.titre)
		tuile.toggle_mode = true
		tuile.set_pressed_no_signal(coche)
		tuile.disabled = bool(e.bloque)
		tuile.clip_text = true
		tuile.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tuile.mouse_default_cursor_shape = Control.CURSOR_ARROW if tuile.disabled else Control.CURSOR_POINTING_HAND
		tuile.add_theme_font_override("font", C.BODY)
		tuile.add_theme_font_size_override("font_size", maxi(C.plancher, C.px(21)))
		var plein := C.box(Charte.IVOIRE, Color.TRANSPARENT, Charte.RAYON_PETIT, 8)
		var vide := C.box(Color.TRANSPARENT, Charte.FILET, Charte.RAYON_PETIT, 8)
		var fixe := C.box(Color(Charte.IVOIRE, .55), Color.TRANSPARENT, Charte.RAYON_PETIT, 8)
		tuile.add_theme_stylebox_override("normal", plein if coche else vide)
		tuile.add_theme_stylebox_override("hover", plein if coche else C.box(Charte.PANNEAU_3, Charte.FILET, Charte.RAYON_PETIT, 8))
		tuile.add_theme_stylebox_override("pressed", plein if coche else vide)
		tuile.add_theme_stylebox_override("hover_pressed", plein if coche else vide)
		tuile.add_theme_stylebox_override("disabled", fixe if coche else C.box(Color.TRANSPARENT, Color(Charte.FILET, .35), Charte.RAYON_PETIT, 8))
		tuile.add_theme_stylebox_override("focus", C.box(Color.TRANSPARENT, Charte.DORE, Charte.RAYON_PETIT, 8))
		for etat: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			tuile.add_theme_color_override(etat, Charte.ENCRE if coche else Charte.IVOIRE)
		tuile.add_theme_color_override("font_disabled_color", Charte.ENCRE if coche else Color(Charte.IVOIRE_3, .45))
		tuile.accessibility_name = "%s · %s" % [str(e.titre), "montrée" if coche else "masquée"]
		var cle := str(e.cle)
		tuile.pressed.connect(func(): basculer.call_deferred(cle))
		fond.add_child(tuile)
		D.place(tuile, Rect2(28 + (i % par_rang) * (large_tuile + 10), 82 + floori(i / float(par_rang)) * (haut_tuile + 10), large_tuile, haut_tuile))
	var y := 82.0 + rangs * (haut_tuile + 10) + 6
	D.rect(fond, Rect2(28, y, largeur - 56, 8), Charte.PANNEAU_3, Charte.RAYON_PILULE).name = "ColonnesJauge"
	D.rect(fond, Rect2(28, y, (largeur - 56) * clampf(occupe, 0.0, 1.0), 8), Charte.DORE, Charte.RAYON_PILULE).name = "ColonnesJaugeRemplie"
	var origine := bouton(fond, Rect2(28, y + 26, 300, haut_tuile), "ColonnesDefaut", func(): defaut.call_deferred())
	origine.text = "↺ Vue par défaut"
	origine.accessibility_name = "Vue par défaut"
	return fond
