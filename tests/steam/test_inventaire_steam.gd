## Cas de réception du lot Steam. Aucun appel au vrai client, même pour l'AppID de test.
extends "res://tests/cas_de_test.gd"

const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const FauxSteam := preload("res://tests/steam/faux_steam.gd")

var faux := FauxSteam.new()
var lectures: Array[Array] = []
var erreurs: int = 0
var tirages: Array[Array] = []


func _ouvrir() -> Service:
	faux.app_effective = FauxSteam.APP_DU_JEU
	faux.automatique = false
	var service := Service.new(FauxSteam.schema_du_jeu())
	service.inventaire_lu.connect(func(rares: Array[Dictionary]) -> void: lectures.append(rares))
	service.inventaire_indisponible.connect(func() -> void: erreurs += 1)
	service.tirage_boss_termine.connect(func(e: String, ok: bool, objet: Dictionary) -> void: tirages.append([e, ok, objet]))
	verifier(service.brancher_steam(faux, 0), "AppID donné par Steam conforme au catalogue")
	return service


func _item(id: int, definition: int = 1011, quantite: int = 1, drapeaux: int = 0) -> Dictionary:
	return {"item_id": id, "item_definition": definition, "quantity": quantite, "flags": drapeaux}


func _ids(service: Service) -> Array:
	return service.rares_possedees.map(func(rare: Dictionary) -> String: return rare.objet)


func test_espece_sans_niveau_de_boss_et_plafond_partage() -> void:
	var schema := FauxSteam.schema_du_jeu()
	schema.items.append({"type": "playtimegenerator", "itemdefid": 747, "espece": "temoin", "bundle": "8001"})
	schema.items.append({"type": "item", "itemdefid": 8001, "espece": "temoin", "variante": 3})
	var service := Service.new(schema)
	service.tirage_confirme.connect(func(e: String, ok: bool, objet: Dictionary) -> void: tirages.append([e, ok, objet]))
	verifier(service.brancher_steam(faux, FauxSteam.APP_DU_JEU), "catalogue simulé")
	verifier(not service.demander_tirage_espece("temoin", true), "inventaire initial inconnu")
	faux.run_callbacks()
	verifier(not service.demander_tirage_espece("temoin", false), "jeu fermé")
	verifier(not service.demander_tirage_espece("absente", true), "espèce non inscrite")
	faux.prochain_objet = 8001
	verifier(service.demander_tirage_espece("temoin", true), "générateur inscrit sans boss")
	verifier_egal(faux.appels.back(), ["triggerItemDrop", 747], "aucune déduction depuis un niveau")
	faux.run_callbacks()
	verifier(tirages.is_empty() and not service.demander_tirage_boss("bouloche", true),
		"aucune annonce ou seconde demande pendant la confirmation")
	service._process(4.0)
	faux.run_callbacks()
	verifier_egal(tirages, [["temoin", true, {"espece": "temoin", "variante": 3, "definition": 8001,
		"quantite": 1, "objet": "9000001"}]], "un gain confirmé, indépendant de l'aventure")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "un seul appel")
	service.free()


func test_eclosion_rejette_gain_incoherent_deja_possede_ou_rejoue() -> void:
	faux.inventaire = [_item(50)]
	var service := _ouvrir()
	service.tirage_confirme.connect(func(e: String, ok: bool, objet: Dictionary) -> void: tirages.append([e, ok, objet]))
	faux._livrer(1)
	var cas := [[_item(50)], [_item(51, 1022)], [_item(51, 1011, 2)], [_item(51, 1011, 0)],
		[_item(51, 1011, 1, 256)], [_item(51), _item(51)], [_item(51), _item(52)], [_item(-1)]]
	for objets: Array in cas:
		verifier(service.demander_tirage_espece("bouloche", true), "demande recevable")
		var appel := faux.derniere_poignee
		faux._livrer(appel, {"objets": objets})
		faux.inventory_result_ready.emit(1, appel)
		verifier_egal(tirages.back(), ["bouloche", false, {}], "réponse incohérente refusée")
	verifier_egal(tirages.size(), cas.size(), "un résultat par demande, aucun signal de boss ni doublon")
	verifier(service.demander_tirage_espece("bouloche", true), "nouveau tirage")
	faux._livrer(faux.derniere_poignee, {"objets": [_item(51)]})
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee)
	verifier_egal(tirages.back(), ["bouloche", false, {}], "gain absent de l'inventaire")
	verifier(service.demander_tirage_espece("bouloche", true), "autre œuf")
	faux._livrer(faux.derniere_poignee, {"objets": [_item(51)]})
	verifier_egal(tirages.size(), cas.size() + 2, "le même objet ne peut pas être annoncé une deuxième fois")
	verifier_egal(_ids(service), ["50"], "l'objet déjà présent ne change pas")
	service.free()


func test_instances_uint64_quantites_et_abonnement_tardif() -> void:
	faux.inventaire = [_item(9007199254740992), _item(9007199254740993), _item(9007199254740992),
		_item(-2, 1012, 3, 1), _item(55, 1012, 0), _item(56, 1012, 1, 256), _item(57, 1012, 1, 512),
		_item(58, 5001), _item(59, 123456), _item(60, 100)]
	var service := _ouvrir()
	verifier(not service.etat_inventaire().charge, "avant la première réponse, état inconnu")
	faux._livrer(1)
	var etat: Dictionary = service.etat_inventaire()
	verifier(etat.fiable and etat.charge and etat.etat == "jeu", "inventaire connu")
	verifier_egal(etat.compte, str(faux.mon_id), "compte exact en texte")
	verifier_egal(_ids(service), ["9007199254740992", "9007199254740993", "18446744073709551614"],
		"deux exemplaires identiques distincts, un doublon ignoré, bit 63 conservé")
	verifier_egal(etat.rares[2].quantite, 3, "la pile conserve sa quantité sans inventer des identifiants")
	verifier_egal(JSON.parse_string(JSON.stringify(etat)).rares[1].objet, "9007199254740993", "aller-retour JSON")
	etat.rares[0].objet = "altéré"
	lectures[0].clear()
	verifier_egal(service.etat_inventaire().rares[0].objet, "9007199254740992", "deux copies isolées du service")
	verifier(faux.appels.has(["checkResultSteamID", faux.mon_id, 1]), "compte puis résultat")
	service.free()


func test_achat_suivi_de_vente_et_dernier_exemplaire() -> void:
	faux.inventaire = [_item(10)]
	var service := _ouvrir()
	faux._livrer(1)
	faux.inventaire.append(_item(11))
	faux._livrer(faux._resultat([_item(11)]))
	verifier_egal(_ids(service), ["10"], "l'achat seul n'est pas l'inventaire")
	verifier_egal(faux.nombre_appels("getResultItems"), 1, "aucune lecture des objets de la réponse partielle")
	faux.overlay_toggled.emit(false, true, FauxSteam.APP_DU_JEU)
	service._process(1.0)
	verifier_egal(faux.nombre_appels("getAllItems"), 1, "pas de rafale")
	service._process(3.0)
	verifier_egal(faux.nombre_appels("getAllItems"), 2, "une seule relecture après achat et fermeture de l'overlay")
	faux._livrer(3)
	verifier_egal(_ids(service), ["10", "11"], "achat confirmé")
	faux.inventaire.remove_at(0)
	service._process(Service.PERIODE_INVENTAIRE)
	faux._livrer(4)
	verifier_egal(_ids(service), ["11"], "vente externe détectée même sans notification")
	faux.inventaire.clear()
	faux.overlay_toggled.emit(false, true, FauxSteam.APP_DU_JEU)
	service._process(4.0)
	faux._livrer(5)
	verifier_egal(_ids(service), ["11"], "la première copie vide reste à confirmer")
	# Une fermeture de la surcouche ne prouve aucun nouveau changement.
	faux.overlay_toggled.emit(false, true, FauxSteam.APP_DU_JEU)
	service._process(4.0)
	faux._livrer(6, {"mise_a_jour": false})
	verifier_egal(lectures.size(), 4, "une notification par lecture validée")
	verifier(service.etat_inventaire().fiable and service.rares_possedees.is_empty(), "vente du dernier objet confirmée")
	verifier(tirages.is_empty(), "aucun achat interprété comme un tirage")
	verifier_egal(faux.detruits, [1, 2, 3, 4, 5, 6], "chaque résultat libéré")
	service.free()


func test_vente_fermeture_de_la_surcouche_avant_le_seul_avis_steam() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	faux.inventaire.clear()
	service._process(301.0)
	faux.overlay_toggled.emit(false, true, FauxSteam.APP_DU_JEU)
	faux._livrer(2)
	verifier_egal(_ids(service), ["42"], "rien ne disparaît avant confirmation")
	verifier(not service.etat_inventaire().fiable, "vente à confirmer malgré la fermeture")
	service._process(4.0)
	faux._livrer(3, {"mise_a_jour": false})
	service._process(4.0)
	verifier(service.etat_inventaire().fiable and _ids(service).is_empty(), "vente confirmée dès la relecture")
	verifier_egal(lectures.map(func(liste: Array) -> int: return liste.size()), [1, 0], "une seule vente publiée")
	verifier_egal(erreurs, 0, "la fermeture n'est pas une panne")
	verifier_egal(faux.nombre_appels("getAllItems"), 3, "la confirmation suffit aussi pour la surcouche")
	verifier_egal(faux.detruits, [1, 2, 3], "chaque réponse libérée une seule fois")
	service.free()


func test_vente_lectures_simultanees_seule_la_premiere_signale_le_changement() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	faux.inventaire.clear()
	service.actualiser_inventaire()
	service.actualiser_inventaire()
	faux._livrer(2, {"date": 1700000003})
	verifier_egal(lectures.size(), 1, "la première lecture ne publie jamais à la place de la suivante")
	verifier_egal(_ids(service), ["42"], "dernier objet conservé en attendant la seconde réponse")
	faux._livrer(3, {"mise_a_jour": false})
	verifier(service.etat_inventaire().fiable and _ids(service).is_empty(), "la seconde lecture confirme à date égale")
	verifier_egal(lectures.size(), 2, "vente publiée une fois")
	service._process(4.0)
	verifier_egal(faux.nombre_appels("getAllItems"), 3, "pas de troisième lecture de confirmation")
	verifier(faux._resultats.is_empty(), "les deux lectures sont libérées")
	service.free()


func test_avis_de_vente_perime_ou_invalide_ne_confirme_pas_un_vide() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	service.actualiser_inventaire()
	service.actualiser_inventaire()
	faux._livrer(3, {"objets": [_item(43)]})
	service.actualiser_inventaire()
	faux._livrer(2, {"objets": [], "date": 1700000003})
	faux._livrer(4, {"objets": [], "mise_a_jour": false})
	verifier_egal(_ids(service), ["43"], "un avis dépassé à date égale ne prépare aucune vente")
	for anomalie: Dictionary in [{"compte": faux.mon_id + 1}, {"date": 1}, {"statut": 2}, {"objets": [{}]}]:
		service.actualiser_inventaire()
		var premiere: int = faux.derniere_poignee
		service.actualiser_inventaire()
		faux._livrer(premiere, {"objets": []}.merged(anomalie, true))
		faux._livrer(faux.derniere_poignee, {"objets": [], "mise_a_jour": false})
		verifier_egal(_ids(service), ["43"], "aucun avis invalide ne permet une vente")
	verifier_egal(lectures.size(), 2, "seules les deux lectures fiables ont été publiées")
	verifier(not service.etat_inventaire().fiable, "vide sans preuve refusé")
	verifier(faux._resultats.is_empty(), "aucune fuite après les rejets")
	service.free()


func test_vente_du_dernier_objet_panne_puis_confirmation_sans_nouveau_changement() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	faux.inventaire.clear()
	service.actualiser_inventaire()
	faux._livrer(2)
	service._process(4.0)
	faux._livrer(3, {"statut": 2})
	verifier_egal(_ids(service), ["42"], "l'erreur de confirmation ne retire rien")
	verifier_egal(lectures.size(), 1, "aucun vide annoncé sur panne")
	service._process(60.0)
	# Valve ne répète pas inventory_full_update si rien n'a changé depuis le résultat 2.
	faux._livrer(4, {"mise_a_jour": false})
	verifier(service.etat_inventaire().fiable and _ids(service).is_empty(), "vente confirmée après reprise")
	verifier_egal(lectures.size(), 2, "une seule confirmation de vente")
	service.free()


func test_nouvelle_session_sans_objets_du_compte_precedent() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	service._exit_tree()
	var suivant := FauxSteam.new()
	suivant.mon_id += 1
	verifier(service.brancher_steam(suivant, FauxSteam.APP_DU_JEU), "nouvelle session")
	var etat := service.etat_inventaire()
	verifier_egal(etat.compte, str(suivant.mon_id), "le nouveau compte est identifié")
	verifier(not etat.charge and not etat.fiable and etat.rares.is_empty(), "aucun ancien inventaire associé au compte")
	suivant.run_callbacks()
	verifier(service.etat_inventaire().fiable and _ids(service).is_empty(), "première lecture du nouveau compte")
	service.free()


func test_vides_sans_changement_signale_ne_simulent_pas_une_vente() -> void:
	faux.inventaire = [_item(42)]
	var service := _ouvrir()
	faux._livrer(1)
	for i: int in 2:
		service.actualiser_inventaire()
		faux._livrer(faux.derniere_poignee, {"objets": [], "mise_a_jour": false})
	verifier_egal(_ids(service), ["42"], "copies vides sans mise à jour Steam, aucune vente déduite")
	verifier(not service.etat_inventaire().fiable, "lecture incertaine signalée")
	verifier_egal(lectures.size(), 1, "aucun inventaire vide publié")
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee, {"mise_a_jour": false})
	verifier(service.etat_inventaire().fiable, "la lecture inchangée est de nouveau exploitable")
	service.free()


func test_erreurs_de_lecture_puis_reprise() -> void:
	var service := _ouvrir()
	faux._livrer(1, {"statut": 2})
	verifier(not service.etat_inventaire().charge and lectures.is_empty(), "échec initial distinct du vide")
	faux.inventaire = [_item(42)]
	service._process(60.0)
	faux._livrer(2)
	verifier_egal(_ids(service), ["42"], "récupération automatique")
	for anomalie: Dictionary in [{"statut": 27}, {"statut": 22}, {"statut": 2}, {"compte": faux.mon_id + 1},
			{"date": 0}, {"date": 1}, {"objets": [_item(5), {}]}, {"objets": [_item(0)]}, {"objets": [_item(-1)]},
			{"objets": [_item(6, 1011, -1)]}, {"objets": [_item(6, 1011, 65536)]},
			{"objets": [_item(7), _item(7, 1012)]}, {"objets": [_item(8).merged({"item_id": 8.0}, true)]}]:
		verifier(service.actualiser_inventaire(), "demande acceptée")
		faux._livrer(faux.derniere_poignee, anomalie, 1)
		verifier(not service.etat_inventaire().fiable and service.etat_inventaire().charge, "lecture incertaine")
		verifier_egal(_ids(service), ["42"], "dernier inventaire intact")
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee, {}, 2)
	verifier_egal(lectures.size(), 1, "aucune erreur ne simule de vente")
	verifier_egal(erreurs, faux.detruits.size() - 1, "une erreur signalée par résultat refusé")
	faux.inventaire = [_item(43)]
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee, {"mise_a_jour": false})  # inventory_full_update facultatif
	verifier(service.etat_inventaire().fiable, "succès après panne")
	verifier_egal(_ids(service), ["43"], "remplacement complet après reprise")
	verifier(faux._resultats.is_empty(), "erreurs comprises, plus de résultat en attente")
	service.free()


func test_ordre_inverse_dates_egales_et_tirage_pendant_lecture() -> void:
	faux.inventaire = [_item(1)]
	var service := _ouvrir()
	faux.inventaire = [_item(2)]
	service.actualiser_inventaire()
	faux._livrer(2)
	faux._livrer(1, {"date": 1700000002})
	verifier_egal(_ids(service), ["2"], "la réponse à la première demande arrive trop tard")
	verifier_egal(lectures.size(), 1, "pas de republication périmée")
	verifier(service.actualiser_inventaire(), "lecture avant tirage")
	faux.prochain_objet = 1011
	verifier(service.demander_tirage_boss("bouloche", true), "tirage pendant lecture")
	faux._livrer(4)
	faux._livrer(3, {"date": 1700000004})
	verifier_egal(lectures.size(), 1, "réponse lancée avant le gain écartée même à date égale")
	service._process(4.0)
	faux._livrer(5)
	verifier_egal(_ids(service), ["2", "9000001"], "lecture après le gain")
	verifier_egal(tirages.size(), 1, "pas de double gain")
	verifier_egal(faux.detruits, [2, 1, 4, 3, 5], "résultats périmés libérés aussi")
	service.free()


func test_session_changee_et_retour_du_compte_initial() -> void:
	faux.inventaire = [_item(9)]
	var service := _ouvrir()
	faux._livrer(1)
	service.actualiser_inventaire()
	service.demander_tirage_boss("bouloche", true)
	faux.mon_id += 1
	faux._livrer(3)
	verifier_egal(tirages, [["bouloche", false, {}]], "annulation du tirage pour une autre session")
	verifier_egal(faux.detruits, [1, 2, 3], "lecture et tirage annulés ensemble")
	verifier(not service.etat_inventaire().charge and service.rares_possedees.is_empty(), "pas de données intercomptes")
	verifier(not service.demander_tirage_boss("bouloche", true), "pas de tirage intercomptes")
	verifier_egal(lectures.size(), 1, "la perte de session ne notifie pas une vente")
	faux.mon_id -= 1
	faux.connecte = false
	service._process(2.0)
	verifier_egal(service.etat_inventaire().etat, "indisponible", "hors connexion")
	faux.connecte = true
	service._process(2.0)
	faux._livrer(4)
	verifier_egal(_ids(service), ["9"], "relecture au retour du bon compte")
	faux.app_effective = 480
	verifier_egal(service.etat_inventaire().etat, "app_inattendue", "l'app change après le démarrage")
	verifier(not service.actualiser_inventaire(), "aucune lecture sur cette autre app")
	service.free()


func test_tirage_refuse_resultats_incoherents_et_rejeu() -> void:
	var service := _ouvrir()
	faux._livrer(1)
	for reponse: Dictionary in [{"statut": 2}, {"compte": faux.mon_id + 1}, {"objets": [_item(1, 1022)]},
			{"objets": [_item(1, 5001)]}, {"objets": [_item(1, 1011, 2)]}, {"objets": [_item(1), _item(2)]},
			{"objets": [_item(1, 1011, 1, 256)]}, {"objets": [_item(1, 99999)]}]:
		verifier(service.demander_tirage_boss("bouloche", true), "demande transmise")
		faux._livrer(faux.derniere_poignee, reponse)
		verifier_egal(tirages.back(), ["bouloche", false, {}], "cette réponse ne vaut pas un gain")
	for i: int in 2:
		verifier(service.demander_tirage_boss("bouloche", true), "nouvelle demande")
		faux._livrer(faux.derniere_poignee, {"objets": [_item(20)]})
	verifier_egal(tirages.filter(func(t: Array) -> bool: return t[1]).size(), 1, "même instance réannoncée une seule fois")
	verifier_egal(tirages.size(), 10, "tous les tirages ont répondu")
	service.free()


func test_une_requete_refusee_invalide_les_lectures_anterieures() -> void:
	faux.inventaire = [_item(1)]
	var service := _ouvrir()
	faux._livrer(1)
	faux.inventaire = [_item(2)]
	service.actualiser_inventaire()
	faux.prochaine_poignee_invalide = -1
	verifier(not service.actualiser_inventaire(), "nouvelle demande refusée")
	faux._livrer(2)
	verifier_egal(_ids(service), ["1"], "l'ancienne lecture ne masque pas la panne")
	verifier(not service.etat_inventaire().fiable, "la panne reste signalée")
	service.free()


func test_un_objet_deja_possede_ne_peut_pas_etre_un_nouveau_gain() -> void:
	faux.inventaire = [_item(123)]
	var service := _ouvrir()
	faux._livrer(1)
	service.demander_tirage_boss("bouloche", true)
	faux._livrer(2, {"objets": [_item(123)]})
	verifier_egal(tirages, [["bouloche", false, {}]], "pas de nouveau gain pour une instance déjà possédée")
	verifier_egal(_ids(service), ["123"], "l'instance reste dans la collection")
	service.free()


func test_pas_de_session_sans_compte_connecte() -> void:
	for id: int in [0, -1, 44]:
		var service := Service.new(FauxSteam.schema_du_jeu())
		faux.mon_id = id
		faux.connecte = id != 44
		verifier(not service.brancher_steam(faux, FauxSteam.APP_DU_JEU), "compte invalide ou non connecté")
		verifier_egal(service.etat_inventaire().etat, "indisponible", "aucun accès à la collection")
		verifier_egal(faux.nombre_appels("getAllItems"), 0, "pas de requête sans compte")
		service.free()


func test_poignees_invalides_et_fermeture() -> void:
	var service := _ouvrir()
	faux._livrer(1)
	for poignee: int in [0, -1]:
		faux.prochaine_poignee_invalide = poignee
		verifier(not service.actualiser_inventaire(), "lecture refusée")
		faux.prochaine_poignee_invalide = poignee
		verifier(not service.demander_tirage_boss("bouloche", true), "tirage refusé")
		faux.inventory_result_ready.emit(1, poignee)
	verifier_egal(faux.detruits, [1], "aucune libération du résultat implicite ou invalide")
	service.actualiser_inventaire()
	service.demander_tirage_boss("bouloche", true)
	service.free()
	faux.inventory_result_ready.emit(1, 2)
	verifier_egal(faux.detruits, [1, 2, 3], "à la fermeture, les deux résultats restants sont libérés")
	verifier_egal(faux.nombre_appels("steamShutdown"), 1, "fermeture unique de la session")
