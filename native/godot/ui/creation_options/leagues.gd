extends RefCounted
## Écran « Options de carrière » · « Championnats suivis » (lignes dans creation_lignes.gd) : pays du Monde dans
## l'ordre du jeu (drapeaux, nom, championnats) et logo de chaque championnat (identité du pack, sinon trophée de la
## compétition, sinon blason généré).
const G = preload("res://ui/carnet_skin.gd")
const GameSkin = preload("res://ui/game_skin.gd")
const Kit = preload("res://ui/creation_options/kit.gd")

## Pays (ou ensemble de pays) : identifiant, nom, drapeaux (art/flags), championnats dans l'ordre du jeu.
const GROUPS := [
	["FR", "France", ["fr"], ["elite", "accession", "nationale"]],
	["GB", "Angleterre", ["gb-eng"], ["prem", "champ"]],
	["URC", "Irlande · Galles · Écosse · Italie · Afrique du Sud", ["ie", "gb-wls", "gb-sct", "it", "za"], ["urc"]],
	["SRP", "Nouvelle-Zélande · Australie · Pacifique", ["nz", "au", "fj"], ["srp"]],
	["JP", "Japon", ["jp"], ["jlo-d1", "jlo-d2"]],
]

## Logo du championnat : identité du pack, sinon trophée de la compétition, sinon blason généré.
static func logo(app: Control, id: String, name: String, width: int) -> Control:
	var identity: Dictionary = app.pack_manager.competition(id, "creation") if app.pack_manager.has_method("competition") else {}
	var texture: Texture2D = GameSkin._pack_texture(str(identity.get("logoPath", "")))
	if texture == null: texture = Kit.entry().call("_trophy_texture", id)
	if texture == null:
		var badge := G.crest({"name":name}, width)
		badge.name = "CreationLeagueLogo_" + id
		return badge
	var image := TextureRect.new()
	image.name = "CreationLeagueLogo_" + id
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(width, width)
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return image

