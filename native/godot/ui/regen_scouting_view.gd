extends RefCounted
## Relève : la fenêtre « Détecter la relève » (listes déroulantes, cases, cartes empilées, pagination) est remplacée par la
## source « Relève » du tableau du Recrutement (décision D7, accord de Léo via le directeur, 30/11 ; recruitment_releve.gd).
## Restent les points d'entrée statiques encore appelés (ancien Recrutement compact, anciens appels), qui y mènent.
const G = preload("res://ui/carnet_skin.gd")

static func entry(owner_app: Control, parent: Container) -> Button:
	var button := G.button("RELÈVE →", func(): open(owner_app))
	button.name = "OpenRegenScouting"
	parent.add_child(button)
	return button

static func open(owner_app: Control) -> void:
	owner_app._clear_dialogs()
	load("res://ui/immersive08/recruitment_releve.gd").ouvrir(owner_app)

static func _interval(low: Variant, high: Variant) -> String:
	return "non observé" if low == null or high == null else "%s–%s" % [G.n(low), G.n(high)]
