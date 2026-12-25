extends RefCounted
## Finances : barre des « onglets chiffrés » (structure B choisie par Léo le 07/12), commune aux six onglets.
## Chaque onglet porte son chiffre (verdict, trésorerie, salaires, transferts, résultat prévu, rang financier) :
## plus de colonne répétée à gauche du contenu.
const LF = preload("res://ui/libelles_finance.gd")
const C = preload("res://ui/immersive08/components.gd")
const D = preload("res://ui/immersive08/primitives.gd")
const P = preload("res://ui/immersive08/projection.gd")
const U = preload("res://ui/immersive08/club_ui.gd")
const G = preload("res://ui/game_skin.gd")
const Charte = preload("res://ui/charte.gd")
const Budget = preload("res://ui/transfer_budget.gd")
const Brique = preload("res://ui/immersive08/finance_briques.gd")
const Esp = preload("res://ui/espacements.gd")
const Pieces = preload("res://ui/immersive08/petites_pieces.gd")

const Y := 76.0
const HAUTEUR := 112.0
const LARGEUR := 2248.0
const ECART := 16.0

## Chiffre porté par chaque onglet : clé -> [valeur, couleur].
static func chiffres(app: Control, accounts: Dictionary, finance: Dictionary, v: Dictionary) -> Dictionary:
	var palier: int = v.palier
	var tresorerie: Variant = v.cash
	var transfert := Budget.data(app.model)
	var transferts: Array
	if transfert.is_empty():
		var accessibles := (app.model.get("market", []) as Array).filter(func(joueur: Dictionary): return joueur.get("available", false)).size()
		transferts = [P.plural(accessibles, "accessible", "accessibles"), Charte.REPOS]
	else:
		transferts = [G.euros(transfert.get("disponible", 0)), Charte.REPOS if int(transfert.get("disponible", 0)) > 0 else Charte.PERTE]
	var saison: Variant = finance.get("budget")
	var resultat: Variant = saison.get("resultatPrevu") if saison is Dictionary else v.margin
	var budget := ["—", Charte.IVOIRE]
	if resultat != null:
		budget = [("+" if float(resultat) > 0.0 else "") + U.amount(resultat) + (" " + LF.unite("budget") if saison is Dictionary else " " + LF.unite("marge")), Charte.PERTE if float(resultat) < 0.0 else Charte.GAIN]
	return {
		"summary": [str(v.mot).to_upper(), [Pieces.VERT, Pieces.ORANGE, Pieces.ROUGE][palier] if palier >= 0 else Charte.IVOIRE],
		"cash": [U.amount(tresorerie), Charte.PERTE if tresorerie != null and float(tresorerie) < 0.0 else Charte.MORAL],
		"wages": [LF.montant_paie_de(P.payroll(app.model), "paid") + " " + LF.unite("salaires_joueurs"), Charte.CONFIANCE],
		"transfers": transferts,
		"budget": budget,
		"clubs": [rang_financier(accounts.get("clubs", [])), Charte.ATTRIBUT_55],
	}

## Place du club joué au classement de santé financière (liste du moteur, du plus solide au plus fragile).
static func rang_financier(clubs: Array) -> String:
	for i in clubs.size():
		if clubs[i] is Dictionary and bool(clubs[i].get("own", false)):
			return "%d%s / %d" % [i + 1, "er" if i == 0 else "e", clubs.size()]
	return "—"

## `onglets` : [[clé, libellé], …] ; `ouvrir` reçoit la clé.
static func barre(app: Control, canvas: Control, onglets: Array, courant: String, valeurs: Dictionary, palier: int, ouvrir: Callable) -> void:
	var largeur := (LARGEUR - ECART * (onglets.size() - 1)) / onglets.size()
	for i in onglets.size():
		var cle: String = onglets[i][0]
		var valeur: Array = valeurs.get(cle, ["—", Charte.IVOIRE])
		var choisi := cle == courant
		var carte := Button.new()
		carte.name = "FinanceTab_" + cle
		carte.focus_mode = Control.FOCUS_ALL
		carte.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		carte.accessibility_name = "%s · %s" % [onglets[i][1], valeur[0]]
		var normal := _fond(Charte.IVOIRE if choisi else Charte.PANNEAU, Color.TRANSPARENT if choisi else Charte.FILET, 1)
		var survol := _fond(Charte.IVOIRE if choisi else Charte.PANNEAU_3, Charte.IVOIRE_3, 2)
		carte.add_theme_stylebox_override("normal", normal)
		carte.add_theme_stylebox_override("hover", survol)
		carte.add_theme_stylebox_override("pressed", survol)
		carte.add_theme_stylebox_override("hover_pressed", survol)
		carte.add_theme_stylebox_override("focus", _fond(Color.TRANSPARENT, Charte.IVOIRE, 2))
		carte.pressed.connect(ouvrir.bind(cle))
		canvas.add_child(carte)
		D.place(carte, Rect2(i * (largeur + ECART), Y, largeur, HAUTEUR))
		var libelle := D.text(carte, Esp.BORD, 38, str(onglets[i][1]).to_upper(), 22, Charte.PANNEAU if choisi else Charte.IVOIRE_2, 700, largeur - 40)
		libelle.name = "FinanceTabTitre_" + cle
		libelle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if cle == "summary":
			# Verdict de la semaine : pastille teintée, forme et mot (la couleur jamais seule).
			var texte := str(valeur[0])
			var l := minf(largeur - 40.0, Charte.TITRE_GRAS.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, C.font_px(28)).x / C.density + 74.0)
			var pilule := D.rect(carte, Rect2(Esp.BORD, 52, l, 46), Charte.PANNEAU.lerp(valeur[1], .22 if choisi else .18), Charte.RAYON_PILULE)
			pilule.mouse_filter = Control.MOUSE_FILTER_IGNORE
			Brique._symbole(pilule, Rect2(16, 11, 24, 24), Brique._forme_palier(palier) if palier >= 0 else "exclam", valeur[1])
			var mot := D.text(pilule, 50, 33, texte, 28, valeur[1], 800, l - 62)
			mot.name = "FinanceTabVerdict"
			mot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			var chiffre := D.text(carte, Esp.BORD, 92, str(valeur[0]), 42, Charte.PANNEAU if choisi else valeur[1], 800, largeur - 36)
			chiffre.add_theme_font_override("font", Charte.TITRE_EXTRA)
			chiffre.name = "FinanceTabValeur_" + cle
			chiffre.mouse_filter = Control.MOUSE_FILTER_IGNORE

static func _fond(fond: Color, bord: Color, epaisseur: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.set_corner_radius_all(maxi(2, C.px(Charte.RAYON_PANNEAU)))
	if bord.a > 0.0:
		style.border_color = bord
		style.set_border_width_all(maxi(1, C.px(epaisseur)))
	# Tuile : ombre de la charte sur les fonds pleins (le contour de focus, transparent, n'en prend pas).
	return Charte.ombrer(style, Charte.RAYON_PANNEAU)
