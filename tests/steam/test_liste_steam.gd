## La liste que Raphaël suit avant la mise en vente (steam/A-FAIRE-PAR-RAPHAEL.md) annonce les vrais nombres du jeu.
## Elle est restée à 10 espèces et 43 définitions quand le jeu est passé à 40 : suivie telle quelle, elle faisait
## préparer un catalogue incomplet.
extends "res://tests/cas_de_test.gd"

const LISTE := "res://steam/A-FAIRE-PAR-RAPHAEL.md"
## Tailles demandées par Steam pour chaque rare : icon_url (200) et icon_url_large (2048).
const TAILLES_PAR_RARE := 2


func _json(chemin: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(chemin))


func test_les_nombres_de_la_liste_sont_ceux_du_jeu() -> void:
	# Les retours à la ligne du Markdown peuvent tomber au milieu d'une phrase.
	var liste := " ".join(FileAccess.get_file_as_string(LISTE).split("\n")).replace("\r", "")
	while liste.contains("  "):
		liste = liste.replace("  ", " ")
	var objets: Array = _json("res://steam/itemdefs.json").items
	var tirages: Array = objets.filter(func(o: Dictionary) -> bool: return o.type == "playtimegenerator")
	var rares: Array = objets.filter(func(o: Dictionary) -> bool: return o.has("variante"))
	var numeros: Array = tirages.map(func(o: Dictionary) -> int: return int(o.itemdefid))
	for phrase: String in [
		"**%d espèces**" % _json("res://donnees/especes.json").especes.size(),
		"ses %d cartes" % _json("res://donnees/aventure.json").niveaux.size(),
		"les %d PNG de" % (rares.size() * TAILLES_PAR_RARE),
		"les %d réponses HTTPS" % (rares.size() * TAILLES_PAR_RARE),
		"les %d définitions relues" % objets.size(),
		"seuls les %d shinies" % rares.size(),
		"Les générateurs %d–%d n’ont" % [numeros.min(), numeros.max()],
		"les %d générateurs. Ne mettre sur aucun des %d" % [tirages.size(), tirages.size()],
	]:
		verifier(liste.contains(phrase), "la liste Steam doit dire « %s »" % phrase)
