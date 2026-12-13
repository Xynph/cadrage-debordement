extends SceneTree
const Journal = preload("res://ui/immersive08/finance_journal.gd")
func _initialize() -> void:
	var echecs := 0
	var ancien := "Aides LNR et région à la formation"
	var attendu := "Aides de la Ligue et de la région à la formation"
	var cas := {
		"Élite française · Journée 3 · " + ancien: "Élite française · Journée 3 · " + attendu,
		ancien: attendu,
		"Élite française · Journée 3 · Billetterie": "Élite française · Journée 3 · Billetterie",
		"Aides à la formation": "Aides à la formation",
		"": "",
	}
	for entree: String in cas:
		var obtenu: String = Journal.titre_affiche(entree)
		if obtenu != cas[entree]:
			echecs += 1
			printerr("FAIL: ", entree, " -> ", obtenu)
	print("TITRE AFFICHÉ : %d cas ; %d échec(s)" % [cas.size(), echecs])
	quit(1 if echecs > 0 else 0)
