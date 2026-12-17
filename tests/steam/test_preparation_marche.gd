## La sonde réutilise le service du jeu. Jamais de compte réel dans ce banc.
extends "res://tests/cas_de_test.gd"

const Sonde := preload("res://tests/steam/sonde_steam.gd")
const Schema := preload("res://tests/steam/test_schema_steam.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")


class Client extends Faux:
	signal inventory_definition_update(definitions: Array)
	var definitions: Array[int] = []

	func loadItemDefinitions() -> bool:
		appels.append(["loadItemDefinitions"])
		_rappels.append(inventory_definition_update.emit.bind(definitions))
		return true


func _client(schema: Dictionary) -> Client:
	var client := Client.new()
	client.classements["team_score"] = 54
	for item: Dictionary in schema.items:
		client.definitions.push_front(int(item.itemdefid))
	return client


func _verifier_lectures(client: Client) -> void:
	verifier_egal(client.nombre_appels("steamInitEx"), 1, "une seule initialisation")
	verifier_egal(client.nombre_appels("steamShutdown"), 1, "une seule fermeture")
	for appel: Array in client.appels:
		verifier(appel[0] in ["steamInitEx", "steamShutdown", "findLeaderboard", "getAllItems",
				"getResultItems", "checkResultSteamID", "loadItemDefinitions", "downloadLeaderboardEntries"],
				"lecture autorisée " + str(appel[0]))
	var attendues := [client.derniere_poignee] if client.derniere_poignee > 0 else []
	verifier_egal(client.detruits, attendues, "seule la poignée réellement allouée est libérée")


func test_refus_du_faux_appid_du_480_et_des_doublons() -> void:
	var schema := Faux.schema_du_jeu()
	verifier(not Sonde.compatible(schema, Faux.APP_DU_JEU, false), "faux réservé au banc")
	schema.appid = 480
	verifier(not Sonde.compatible(schema, 480, false), "480 refusé comme jeu réel")
	verifier(Sonde.compatible(schema, 480, true), "diagnostic Spacewar distinct")
	schema.appid = 4321987
	verifier(not Sonde.compatible(schema, 4321986, false), "catalogue d'une autre application")
	verifier(Sonde.compatible(schema, 4321987, false), "identifiants concordants")
	schema.items[0].itemdefid = schema.items[1].itemdefid
	verifier(not Sonde.compatible(schema, 4321987, false), "doublon")


func test_lectures_de_la_sonde_et_identifiants_stables_de_lexport() -> void:
	var schema := Faux.schema_du_jeu()
	var client := _client(schema)
	var lecture := Sonde.Lecture.new(schema)
	lecture.commencer(client, schema.appid, schema)
	verifier(lecture.avancer() and lecture.erreur.is_empty(), "réponse complète")
	verifier_egal(client.nombre_appels("getAllItems"), 1, "une seule lecture")
	verifier(lecture.etat_inventaire().fiable, "lecture du même compte")
	for i: int in Schema.ESPECES.size():
		for rang: int in range(1, 4):
			verifier_egal(lecture.rare_vers_objet(Schema.ESPECES[i], rang), 1010 + i * 10 + rang, "variante stable")
	lecture.free()
	_verifier_lectures(client)


func test_la_sonde_ne_reconnecte_pas_un_compte_et_refuse_les_lectures_incompletes() -> void:
	for cas: String in ["session", "application", "catalogue", "inventaire", "classement"]:
		var schema := Faux.schema_du_jeu()
		var client := _client(schema)
		match cas:
			"application": client.app_effective = 480
			"catalogue": client.definitions[0] = 9999
			"inventaire": client.prochaine_poignee_invalide = -1
			"classement": client.classements.clear()
		var lecture := Sonde.Lecture.new(schema)
		lecture.commencer(client, schema.appid, schema)
		if cas == "session":
			client.mon_id += 1
		verifier(lecture.avancer() and not lecture.erreur.is_empty(), "refus " + cas)
		lecture.free()
		_verifier_lectures(client)


func test_480_ne_confere_ni_gain_ni_propriete() -> void:
	var schema := Faux.schema_du_jeu()
	schema.appid = 480
	var client := _client(schema)
	client.classements["Quickest Win"] = 33
	client.entrees_amis[33] = [{"score": 1}]
	var lecture := Sonde.Lecture.new(schema)
	lecture.commencer(client, 480, schema)
	for i: int in 3:
		lecture.avancer()
	verifier(lecture.avancer() and lecture.erreur.is_empty(), "lecture technique 480")
	verifier(not lecture.etat_inventaire().fiable and lecture.lien_steam(true).is_empty(), "aucun droit")
	lecture.free()
	_verifier_lectures(client)


func test_premiere_lecture_numerotee_zero_comme_sur_spacewar() -> void:
	var schema := Faux.schema_du_jeu()
	var client := _client(schema)
	client._prochaine_poignee = 0
	var lecture := Sonde.Lecture.new(schema)
	lecture.commencer(client, schema.appid, schema)
	verifier(lecture.avancer() and lecture.erreur.is_empty(), "résultat 0 confirmé par Steam")
	verifier(lecture.etat_inventaire().fiable, "lecture zéro attribuée au bon compte")
	verifier_egal(client.detruits, [0], "libéré une fois dans son propre rappel")
	lecture.free()


func test_zero_sans_resultat_ou_hors_rappel_ne_libere_pas_une_autre_lecture() -> void:
	var schema := Faux.schema_du_jeu()
	var client := _client(schema)
	client.prochaine_poignee_invalide = 0
	var lecture := Sonde.Lecture.new(schema)
	lecture.commencer(client, schema.appid, schema)
	verifier(not lecture.erreur.is_empty(), "zéro sans résultat écarté")
	lecture.free()
	verifier(client.detruits.is_empty(), "aucun résultat implicite")
	client = _client(schema)
	client.automatique = false
	client._prochaine_poignee = 0
	lecture = Sonde.Lecture.new(schema)
	lecture.commencer(client, schema.appid, schema)
	verifier(lecture.actualiser_inventaire(), "seconde demande")
	lecture.free()
	verifier_egal(client.detruits, [1], "pas de destruction implicite du dernier résultat")


func test_zero_expire_puis_rappel_tardif() -> void:
	var schema := Faux.schema_du_jeu()
	var client := _client(schema)
	client.automatique = false
	client._prochaine_poignee = 0
	var lecture := Sonde.Lecture.new(schema)
	lecture.commencer(client, schema.appid, schema)
	lecture._attentes[0].expiration = 0
	lecture._process(0.1)
	verifier(client.detruits.is_empty(), "pas de destruction implicite à expiration")
	client._livrer(0)
	client.inventory_result_ready.emit(1, 0)
	verifier_egal(client.detruits, [0], "seul le rappel tardif libère le résultat")
	verifier(not lecture.etat_inventaire().fiable, "aucun droit tardif")
	lecture.free()
