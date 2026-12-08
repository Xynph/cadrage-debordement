extends RefCounted
## Ouvre « La reprise » (reprise_ecran.gd), sous-page pleine page de la Préparation (jamais une fenêtre).

static func open(application: Control) -> void:
	load("res://ui/immersive08/preparation_canvas.gd").ouvrir_sous_page(application, "reprise")
