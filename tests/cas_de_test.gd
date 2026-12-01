## Base des tests du banc (tests/lanceur_tests.gd). Un fichier tests/**/test_*.gd étend ce script ; chacune de
## ses méthodes test_* est jouée sur une instance neuve. Un test raté note ses échecs avec verifier*.
extends RefCounted

var echecs: Array[String] = []


func verifier(condition: bool, message: String) -> void:
	if not condition:
		echecs.append(message)


func verifier_egal(obtenu: Variant, attendu: Variant, message: String) -> void:
	if obtenu != attendu:
		echecs.append("%s — obtenu %s, attendu %s" % [message, var_to_str(obtenu), var_to_str(attendu)])
