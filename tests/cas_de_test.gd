## Base des tests du banc (tests/lanceur_tests.gd). Un fichier tests/**/test_*.gd étend ce script ; chacune de
## ses méthodes test_* est jouée sur une instance neuve. Un test raté note ses échecs avec verifier*.
extends RefCounted

var echecs: Array[String] = []


## Un test qui demande une partie neuve doit aussi écarter le secours du test précédent.
func effacer_partie_de_test() -> void:
	for fichier: String in ["user://tests/sauvegarde.json", "user://tests/sauvegarde.json.bak"]:
		if FileAccess.file_exists(fichier):
			verifier_egal(DirAccess.remove_absolute(ProjectSettings.globalize_path(fichier)), OK, "nettoyage " + fichier)


func verifier(condition: bool, message: String) -> void:
	if not condition:
		echecs.append(message)


func verifier_egal(obtenu: Variant, attendu: Variant, message: String) -> void:
	if obtenu != attendu:
		echecs.append("%s — obtenu %s, attendu %s" % [message, var_to_str(obtenu), var_to_str(attendu)])


## Avance jusqu'à la prise demandée, replis compris. Arrêt au coup décisif, avant le repos.
func jusqu_au_boss(p: RefCounted, numero: int, avancer: Callable = Callable()) -> int:
	var duree := 0
	var a = p.aventure
	while a.boss_vaincus.size() < numero and duree < 8 * 3600:
		var pas: int = a.repos + a.secondes_par_coup - a.secondes
		if avancer.is_valid():
			avancer.call(pas)
		else:
			p.avancer(pas, true)
		duree += pas
	verifier_egal(a.boss_vaincus.size(), numero, "prise automatique du boss %d" % numero)
	return duree


## Toutes les fabrications sortent communes. Pour un test qui mesure l'effet exact d'une recette.
static func sans_chance(p: RefCounted) -> void:
	for qualite: Dictionary in p.atelier.qualites:
		qualite.chances = [100 if qualite.id == "commun" else 0]
