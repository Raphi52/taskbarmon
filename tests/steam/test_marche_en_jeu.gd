## Vraie bande, vraie sauvegarde de test et vraie frontière ServiceEnLigne. Seul Steam est simulé.
extends "res://tests/cas_de_test.gd"

const Jeu := preload("res://scripts/jeu/jeu.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const BOSS := "tricopaga"

class ServiceObserve extends Service:
	var demandes: Array[String] = []

	func demander_tirage_boss(espece: String, jeu_ouvert: bool) -> bool:
		demandes.append(espece)
		return super.demander_tirage_boss(espece, jeu_ouvert)


var faux := Faux.new()
var service := ServiceObserve.new(Faux.schema_du_jeu())
var bande: Node
var jeu: Jeu
var ui: Interface
var _chemin_local := ""
## Les tests du carnet, de la tenue et du parcours relisent la sauvegarde du jeu même après fermeture.
var chemin := "":
	get:
		return jeu.chemin_sauvegarde if is_instance_valid(jeu) else chemin


func _ouvrir(neuve: bool = true) -> void:
	if neuve:
		_chemin_local = "user://tests/marche-%d/partie.json" % Time.get_ticks_usec()
		verifier(service.brancher_steam(faux, Faux.APP_DU_JEU), "session de test")
		faux.run_callbacks()
	var ancien: String = ProjectSettings.get_setting(Jeu.REGLAGE_SAUVEGARDE)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, _chemin_local)
	bande = (load("res://scenes/bande.tscn") as PackedScene).instantiate()
	jeu = bande.get_node("Jeu")
	jeu._service = service
	ui = bande.get_node("Interface")
	(Engine.get_main_loop() as SceneTree).root.add_child(bande)
	ProjectSettings.set_setting(Jeu.REGLAGE_SAUVEGARDE, ancien)
	if not DisplayServer.has_feature(DisplayServer.FEATURE_SUBWINDOWS):
		bande.place_changee.emit(Vector2i(1280, 64))


func _fermer() -> void:
	chemin = jeu.chemin_sauvegarde
	bande.free()
	service.free()


func _vaincre() -> void:
	var p := jeu.partie
	var precedent: int = p.aventure.id_rencontre
	for i: int in 180:
		p.avancer(1.0, true)
		if p.aventure.repos > 0 and p.aventure.dernier_gain.id_rencontre >= precedent:
			break
	verifier(p.aventure.boss_vaincus.has(BOSS), "premier boss vaincu sur la bande")


func test_une_victoire_une_demande_pas_un_oeuf() -> void:
	_ouvrir()
	var p := jeu.partie
	p.oeuf = {"espece": BOSS, "duree": 1.0, "avancement": 0.0}
	p.avancer(1, true)
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun tirage à l'éclosion")
	_vaincre()
	p.victoire_boss.emit(BOSS, p.aventure.dernier_gain.id_rencontre, {})
	verifier_egal(service.demandes, [BOSS], "une seule demande au service même si le signal est répété")
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "triggerItemDrop"),
		[["triggerItemDrop", 106]], "seul le générateur de Tricopaga, steam/LISEZMOI.md")
	verifier(p.trouver(p.aventure.boss_vaincus[BOSS]).boss, "capture commune immédiate")
	_fermer()


func _item(id: int, espece: String = BOSS, variante: int = 2) -> Dictionary:
	return {"item_id": id, "item_definition": service.rare_vers_objet(espece, variante), "quantity": 1, "flags": 0}


func _lecture() -> void:
	verifier(service.actualiser_inventaire(), "lecture demandée")
	faux.run_callbacks()


func _instance(id: int) -> Dictionary:
	for c: Dictionary in jeu.partie.steam.fiches():
		if c.objet_steam == String.num_uint64(id):
			return c
	return {}


func test_revelation_tardive_un_seul_exemplaire_meme_apres_redemarrage() -> void:
	_ouvrir()
	var p := jeu.partie
	faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
	_vaincre()
	var appel := faux.derniere_poignee
	var gain := p.aventure.dernier_gain.duplicate()
	verifier_egal(p.creatures.size(), 4, "capture commune sans attendre le réseau")
	verifier_egal(p.trouver(p.aventure.boss_vaincus[BOSS]).poste, "atelier", "première capture utile")
	p.avancer(p.aventure.repos + 2, true)
	jeu.affichage.animer(0.1)
	verifier(jeu.affichage.adversaire.espece_id != BOSS, "une autre rencontre a commencé")
	var avant := p.ressources.duplicate()
	faux.run_callbacks()
	var portrait := jeu.affichage.revelation
	verifier(portrait.visible and portrait.variante == 2 and portrait.espece_id == BOSS, "le vrai boss shiny révélé")
	verifier_egal(p.creatures.size(), 4, "l'annonce ne donne pas l'objet")
	p.victoire_boss.emit(BOSS, gain.id_rencontre, {})
	faux.inventory_result_ready.emit(1, appel)
	service._process(4.0)
	faux.run_callbacks()
	_lecture()
	var c := _instance(9000001)
	verifier(not c.is_empty() and p.steam.confirmee(c.uid), "une instance confirmée")
	verifier_egal([p.creatures.size(), p.steam.fiches().size(), p.ressources], [5, 1, avant], "aucun doublon de butin")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "aucune deuxième demande")
	verifier(ui.collection.a_la_rare(BOSS, 2), "variante découverte")
	verifier_egal([c.potentiel.combat, c.potentiel.atelier], [95, 95], "garanties utiles")
	p.gagner_xp(c, 27.0)
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(c.uid, 1) and p.choisir_aventuriers([c.uid]), "équipement et aventure")
	jeu.enregistrer()
	bande.free()
	service.free()
	service = ServiceObserve.new(Faux.schema_du_jeu())
	verifier(service.brancher_steam(faux, Faux.APP_DU_JEU), "nouvelle session")
	_ouvrir(false)
	p = jeu.partie
	verifier(not p.steam.confirmee(c.uid) and p.trouver(c.uid).is_empty(), "sauvegarde en attente")
	verifier(not p.deplacer(c.uid, "mine"), "cache non jouable")
	faux.run_callbacks()
	var relue := p.trouver(c.uid)
	verifier_egal([relue.niveau, relue.xp, relue.equipements.corps, p.aventuriers], [2, 7.0, 1, [c.uid]], "progression locale restaurée")
	verifier_egal([faux.nombre_appels("triggerItemDrop"), jeu.affichage.revelation.visible], [1, false], "aucun rejeu")
	verifier(p.aventure.rejouer(1), "vrai nouveau parcours")
	_vaincre()
	verifier_egal([faux.nombre_appels("triggerItemDrop"), p.creatures.size()], [2, 5], "nouvelle victoire sans seconde commune")
	_fermer()


func test_achat_bloque_puis_vente_exacte_et_erreur_sans_perte() -> void:
	_ouvrir()
	var p := jeu.partie
	var a := 9007199254740992
	var b := a + 1
	var stock := p.ressources.duplicate()
	faux.inventaire = [_item(a), _item(b)]
	faux._resultat(faux.inventaire)
	faux.overlay_toggled.emit(false, true, Faux.APP_DU_JEU)
	service._process(4.0)
	faux.run_callbacks()
	var premier := _instance(a)
	var second := _instance(b)
	verifier_egal(p.steam.fiches().size(), 2, "le marché livre deux identifiants qui diffèrent d'un bit")
	verifier(premier.uid != second.uid and p.steam.confirmee(premier.uid), "un UID par instance")
	verifier_egal([p.creatures.size(), p.ressources, faux.nombre_appels("triggerItemDrop")], [3, stock, 0], "achat sans gain")
	verifier(not jeu.affichage.revelation.visible and ui.collection.a_la_rare(BOSS, 2), "achat visible sans révélation")
	verifier(not p.deplacer(premier.uid, "mine") and not p.choisir_aventuriers([premier.uid])
		and not p.reproduire(premier.uid, 1), "aucun rôle avant le boss")
	verifier(not p.remplacer_aventurier(1, premier.uid) and not p.choisir_priorite(premier.uid, "recolte")
		and p.prevoir_aventure([premier.uid]).refus != "", "aucun renfort verrouillé, même en prévision")
	verifier_egal(p.aventuriers, [1, 2, 3], "l'inventaire ne démobilise aucun héros")
	ui.ouvrir_panneau()
	var panneau := ui.panneau()
	panneau.ouvrir_fiche(premier.uid)
	var fiche := panneau.fiche_mon
	verifier(fiche._commerce.visible and not fiche.village.visible and fiche.statut.text.contains(str(a)), "fiche de l'achat verrouillé")
	verifier(fiche.marche.visible and fiche.inventaire.visible, "liens officiels disponibles pour le catalogue de test")
	_vaincre()
	faux.run_callbacks()
	verifier_egal(p.creatures.size(), 6, "les deux exemplaires deviennent jouables")
	for uid: int in [premier.uid, second.uid]:
		panneau.nurserie.basculer(uid)
	verifier_egal(panneau.nurserie.choix, [premier.uid, second.uid], "les deux peuvent devenir parents")
	verifier(p.choisir_aventuriers([premier.uid]), "le premier part seul")
	p.atelier.pieces[1] = "brassard"
	p.atelier.pieces[2] = "brassard"
	verifier(p.equiper(premier.uid, 1) and p.equiper(second.uid, 2), "deux porteurs")
	p.gagner_xp(second, 5)
	faux.automatique = false
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee, {"statut": 2})
	verifier(not p.steam.confirmee(second.uid) and not fiche.marche.visible, "lecture périmée sans droit")
	verifier_egal(p.steam.fiches().size(), 2, "erreur sans suppression")
	verifier_egal(panneau.nurserie.choix, [premier.uid, second.uid], "le doute de Steam n'oublie aucun parent")
	verifier_egal([panneau.nurserie.lancer.disabled, panneau.nurserie._portraits[1].visible], [true, true], "gardé mais pas utilisable")
	faux.automatique = true
	_lecture()
	verifier_egal([p.porteur(1), p.porteur(2), p.aventuriers], [premier.uid, second.uid, [premier.uid]], "rôles et pièces retrouvés")
	verifier_egal(panneau.nurserie.choix, [0, second.uid], "le doute levé, celui de l'équipe n'est plus libre")
	faux.inventaire.remove_at(0)
	_lecture()
	verifier(p.fiche(premier.uid).is_empty() and not fiche._boutons.has(premier.uid), "seul le premier a disparu")
	verifier_egal(panneau.nurserie.choix, [0, second.uid], "la vente du premier ne touche pas l'autre parent")
	verifier_egal([p.porteur(1), p.porteur(2), p.trouver(second.uid).xp], [0, second.uid, 5.0], "pièce rendue, voisin intact")
	verifier(not p.aventuriers.is_empty() and not p.aventuriers.has(premier.uid), "remplaçant immédiat")
	verifier(not jeu._visuels.has(premier.uid), "ancien visuel retiré")
	verifier(ui.collection.a_la_rare(BOSS, 2), "découverte gardée")
	_fermer()


func test_parent_vendu_et_derniere_vente_confirmee() -> void:
	faux.inventaire = [_item(-2)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var c := _instance(-2)
	verifier(p.deplacer(1, "auto"), "parent local disponible")
	p.atelier.pieces = {1: "brassard", 2: "panier", 3: "toque"}
	for id: int in p.atelier.pieces:
		verifier(p.equiper(c.uid, id), "tenue du parent")
	p.ressources.plats = 3
	verifier(p.reproduire(c.uid, 1), "parent shiny")
	var oeuf := p.reproduction.oeuf.duplicate(true)
	faux.inventaire.clear()
	_lecture()
	verifier(not p.steam.confirmee(c.uid) and p.steam.liee(c.uid), "dernière vente en attente")
	verifier_egal(p.pieces_libres(), [], "trois réservations tant que la vente reste incertaine")
	service._process(4.0)
	faux.run_callbacks()
	verifier(not p.steam.liee(c.uid) and p.fiche(c.uid).is_empty(), "dernière vente confirmée")
	verifier_egal(p.pieces_libres(), [1, 2, 3], "les trois pièces reviennent au stock")
	verifier_egal(p.reproduction.oeuf, oeuf, "œuf payé intact")
	p.simuler_hors_ligne(8 * 3600)
	var bebe: Dictionary = p.creatures.filter(func(m: Dictionary) -> bool: return m.has("ascendance")).front()
	verifier_egal([bebe.ascendance.a.uid, bebe.variante, p.porteur(1)], [c.uid, 0, 0], "filiation locale")
	verifier(not bebe.has("objet_steam") and bebe.uid > c.uid, "ni objet ni recyclage de l'UID")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "aucun tirage hors ligne ou à la naissance")
	verifier(ui.collection.a_la_rare(BOSS, 2) and p.steam.fiches().is_empty(), "historique seul après la vente")
	_fermer()


func test_changement_de_compte_et_reconnexion_sans_transfert() -> void:
	faux.inventaire = [_item(-2)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var c := _instance(-2)
	p.gagner_xp(c, 8)
	p.atelier.pieces = {1: "brassard", 2: "panier", 3: "toque"}
	for id: int in p.atelier.pieces:
		verifier(p.equiper(c.uid, id), "tenue du premier compte")
	verifier(p.deplacer(c.uid, "reserve"), "réserve explicite")
	faux.connecte = false
	service._process(2)
	verifier(p.trouver(c.uid).is_empty() and not p.steam.confirmee(c.uid), "déconnecté, plus de rôle")
	verifier_egal(p.pieces_libres(), [1, 2, 3], "la déconnexion libère le stock")
	verifier(p.equiper(1, 3), "un Mon local prend la toque")
	verifier_egal(p.vers_dict().steam.suivi[0].equipements.tete, 0, "une seule trace de la toque dans la sauvegarde")
	faux.connecte = true
	service._process(2)
	verifier(not p.steam.confirmee(c.uid), "la connexion seule ne suffit pas")
	faux.run_callbacks()
	verifier_egal([p.trouver(c.uid).xp, p.trouver(c.uid).consigne], [8.0, "reserve"], "réserve et XP retrouvées")
	verifier_egal(p.porteurs(), {1: c.uid, 2: c.uid, 3: 1}, "le retour ne reprend pas la toque au Mon local")
	faux.mon_id += 1
	service._process(2)
	faux.run_callbacks()
	verifier(p != jeu.partie, "une autre partie, même si les UID locaux se recoupent")
	p = jeu.partie
	var acheteur := _instance(-2)
	verifier(p.steam.fiches() == [acheteur] and p.atelier.pieces.is_empty(), "seul le nouvel acheteur, aucun équipement")
	verifier(acheteur.compte != c.compte and p.trouver(acheteur.uid).is_empty(), "même numéro, autre compte et boss requis")
	verifier_egal([acheteur.niveau, acheteur.xp, acheteur.equipements, acheteur.potentiel],
		[1, 0.0, Jeu.Partie.Atelier.TENUE_VIDE, c.potentiel],
		"seule la base est identique")
	verifier(p.aventure.boss_vaincus.is_empty(), "le nouveau propriétaire doit battre lui-même le boss")
	_vaincre()
	verifier(not p.trouver(acheteur.uid).is_empty(), "déblocage personnel")
	faux.mon_id -= 1
	service._process(2)
	faux.run_callbacks()
	p = jeu.partie
	verifier_egal([p.trouver(c.uid).xp, p.porteurs()], [8.0, {1: c.uid, 2: c.uid, 3: 1}],
		"le premier compte retrouve son Mon et ses trois pièces")
	_fermer()


func test_sauvegarde_falsifiee_et_trouvaille_locale_sans_droits() -> void:
	_ouvrir()
	var p := jeu.partie
	var d := p.vers_dict()
	var ancienne: Dictionary = d.creatures[0]
	ancienne.variante = 3
	ancienne.objet_steam = "42"
	ancienne.compte = str(faux.mon_id)
	ancienne.vendable = true
	ancienne.confirmee = true
	d.steam = {"fiable": true, "compte": str(faux.mon_id), "suivi": [
		{"compte": str(faux.mon_id), "uid": 84, "objet": "42", "espece": BOSS, "variante": 3, "niveau": 20,
		"confirmee": true, "vendable": true, "potentiel": {"combat": 0}, "ascendance": {"a": 1}},
		{"compte": str(faux.mon_id), "uid": 85, "objet": 42.0, "espece": BOSS, "variante": 3}]}
	p.depuis_dict(d)
	verifier(p.steam.fiches().is_empty() and not p.steam.confirmee(84), "aucune preuve dans la sauvegarde")
	verifier(p.trouver(1).variante == 3 and not p.trouver(1).has("objet_steam") and not p.steam.liee(1),
		"ancienne variante préservée comme locale")
	verifier(not p.steam.liee(85), "un identifiant arrondi n'est jamais accepté")
	_lecture()
	verifier(not p.steam.liee(84) and p.trouver(1).variante == 3, "inventaire vide, aucun retrait de la locale")
	faux.inventaire = [_item(42, BOSS, 3)]
	_lecture()
	var c := _instance(42)
	verifier_egal([c.espece, c.niveau, c.potentiel.combat, c.potentiel.atelier], [BOSS, 1, 90, 100],
		"un achat ne reprend pas une progression supprimée")
	verifier(not c.has("ascendance") and not c.has("vendable") and c.uid > 84, "pas de droits ni d'ascendance injectés")
	verifier(ui.collection.a_la_rare(BOSS, 3), "la collection suit le nouvel inventaire après rechargement")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "lecture seule")
	_fermer()


func test_nurserie_jeu_ouvert_pas_de_gain_et_panne_sans_simulation() -> void:
	faux.inventaire = [_item(90)]
	_ouvrir()
	var p := jeu.partie
	p.ajouter_creature("baobo", 1, 0, "capture")
	p.ressources.plats = 4
	p.aventure.secondes_par_coup = 180
	verifier(p.choisir_aventuriers([3]), "parents libérés")
	verifier(p.reproduire(1, 2), "œuf payé")
	p.avancer(120.0, true)
	verifier_egal([p.creatures.size(), p.creatures.back().variante, faux.nombre_appels("triggerItemDrop")],
		[5, 0, 0], "naissance commune jeu ouvert, zéro appel")
	faux.connecte = false
	service._process(2)
	p.aventure.secondes_par_coup = 3
	_vaincre()
	verifier(p.trouver(p.aventure.boss_vaincus[BOSS]).boss and not jeu.affichage.revelation.visible, "capture sans Steam")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun objet de secours")
	faux.connecte = true
	service._process(2)
	faux.run_callbacks()
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "la reconnexion ne rejoue pas le tirage")
	verifier_egal(service.demandes, [], "aucune demande pour une victoire sans connexion")
	verifier(not p.trouver(_instance(90).uid).is_empty(), "victoire locale du même compte, achat utilisable au retour")
	_fermer()


func test_inventaire_arrive_avant_la_reponse_du_boss() -> void:
	_ouvrir()
	faux.automatique = false
	faux.prochain_objet = service.rare_vers_objet(BOSS, 1)
	_vaincre()
	var poignee := faux.derniere_poignee
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee)
	verifier_egal(jeu.partie.creatures.size(), 5, "la lecture complète précède le rappel")
	verifier(not jeu.affichage.revelation.visible, "aucune révélation sur la seule lecture")
	faux._livrer(poignee)
	verifier(jeu.affichage.revelation.visible and jeu.affichage.revelation.variante == 1, "révélation tardive confirmée")
	verifier_egal(jeu.partie.creatures.size(), 5, "aucun deuxième ajout")
	_fermer()


func test_interruption_pendant_la_verification_ne_change_pas_le_trio() -> void:
	faux.inventaire = [_item(71), _item(72), _item(73)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var equipe := [_instance(73).uid, _instance(72).uid, _instance(71).uid]
	verifier(p.choisir_aventuriers(equipe), "trois aventuriers Steam dans un ordre choisi")
	verifier(p.choisir_priorite(equipe[1], "recolte"), "priorité propre à l'instance")
	faux.overlay_toggled.emit(false, true, Faux.APP_DU_JEU)
	verifier(not p.steam.confirmee(equipe[0]), "retour du marché, inventaire en vérification")
	verifier(not p.choisir_priorite(equipe[1], "combat") and not p.remplacer_aventurier(p.aventuriers[0], equipe[1]),
		"un droit suspendu ne permet ni changement ni remplacement")
	verifier(not p.aventuriers.is_empty(), "la partie continue avec un remplaçant")
	bande.free()
	_ouvrir(false)
	p = jeu.partie
	_lecture()
	verifier_egal(p.aventuriers, equipe, "l'ordre, la taille et la sélection survivent au redémarrage")
	verifier_egal(p.trouver(equipe[1]).priorite, "recolte", "priorité restaurée après confirmation")
	faux.inventaire.remove_at(1)
	_lecture()
	verifier_egal(p.aventuriers, [equipe[0], equipe[2]], "le milieu seul a été vendu")
	_fermer()


func test_retour_de_marche_et_aucun_equipement_libere_sur_erreur() -> void:
	faux.inventaire = [_item(76)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var uid: int = _instance(76).uid
	p.atelier.pieces = {1: "brassard", 2: "panier", 3: "casque"}
	var tenue := {"main": 2, "corps": 1, "tete": 3, "cou": 0, "dos": 0, "pieds": 0}
	for id: int in p.atelier.pieces:
		verifier(p.equiper(uid, id), "porteur équipé")
	verifier(p.choisir_aventuriers([uid]), "porteur seul en aventure")
	verifier(p.deplacer(1, "mine") and p.deplacer(2, "ferme") and p.deplacer(3, "reserve")
		and p.deplacer(p.aventure.boss_vaincus[BOSS], "atelier"), "consignes explicites au village")
	faux.automatique = false
	service._retour_page = true
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	verifier(not p.steam.confirmee(uid), "nouvelle vérification au retour du navigateur")
	service._process(4.0)
	faux._livrer(faux.derniere_poignee, {"statut": 2})
	verifier_egal(p.porteurs(), {1: uid, 2: uid, 3: uid}, "aucun déséquipement sur erreur de lecture")
	verifier_egal(p.equipements(uid), tenue, "la fiche en attente indique la tenue réservée")
	for id: int in p.atelier.pieces:
		verifier(not p.equiper(1, id, true), "aucune pièce dupliquée")
	verifier(not p.retirer(uid, "tete"), "pas de modification du Mon suspendu")
	jeu.enregistrer()
	bande.free()
	_ouvrir(false)
	faux.automatique = true
	_lecture()
	verifier_egal([jeu.partie.aventuriers, jeu.partie.porteur(1)], [[uid], uid], "sélection initiale, sans le remplaçant")
	p = jeu.partie
	verifier_egal(p.equipements(uid), tenue, "tous les emplacements restaurés après vérification")
	verifier_egal([p.trouver(1).consigne, p.trouver(2).consigne, p.trouver(3).consigne,
		p.trouver(p.aventure.boss_vaincus[BOSS]).consigne], ["mine", "ferme", "reserve", "atelier"],
		"le remplacement temporaire ne perd aucune consigne")
	_fermer()


func test_reservation_steam_historique_et_conflit_avec_une_piece_locale() -> void:
	faux.inventaire = [_item(77)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var uid: int = _instance(77).uid
	p.atelier.pieces = {1: "casque", 2: "gants", 3: "tablier"}
	var ancienne := p.vers_dict()
	ancienne.steam.suivi[0].erase("equipements")
	ancienne.steam.suivi[0].piece = 1
	p.depuis_dict(ancienne)
	verifier(p.steam.synchroniser(p, service), "confirmation du propriétaire historique")
	verifier_egal(p.equipements(uid), {"main": 0, "corps": 0, "tete": 1, "cou": 0, "dos": 0, "pieds": 0}, "ancienne pièce Steam à la bonne place")
	verifier(p.equiper(uid, 2) and p.equiper(uid, 3), "tenue complétée")
	var etat := p.vers_dict()
	verifier(not etat.steam.suivi[0].has("piece"), "aucun ancien champ résiduel")
	etat.creatures[0].equipements.tete = 1
	p.depuis_dict(etat)
	verifier_egal(p.vers_dict().steam.suivi[0].equipements.tete, 0, "conflit résolu dès la relecture")
	verifier(p.steam.synchroniser(p, service), "nouvelle confirmation")
	verifier_egal(p.equipements(uid), {"main": 2, "corps": 3, "tete": 0, "cou": 0, "dos": 0, "pieds": 0}, "les deux pièces libres reviennent")
	verifier_egal(p.porteur(1), 1, "le casque local ne change pas de porteur")
	_fermer()


func test_un_rappel_perime_ne_revele_pas_un_autre_exemplaire() -> void:
	_ouvrir()
	faux.automatique = false
	faux.prochain_objet = service.rare_vers_objet(BOSS, 1)
	_vaincre()
	var poignee := faux.derniere_poignee
	faux.inventaire = [_item(8001, BOSS, 1)]
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee)
	faux._livrer(poignee)
	verifier(not jeu.affichage.revelation.visible, "l'inventaire récent ne contient pas l'instance du tirage")
	verifier(_instance(9000001).is_empty() and not _instance(8001).is_empty(), "seul l'achat subsiste")
	_fermer()


func test_une_lecture_lancee_avant_le_marche_ne_rend_pas_le_mon_vendu_jouable() -> void:
	faux.inventaire = [_item(81), _item(82)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var uid: int = _instance(81).uid
	var voisin: int = _instance(82).uid
	faux.automatique = false
	verifier(service.actualiser_inventaire(), "lecture ouverte avant la vente")
	var ancienne := faux.derniere_poignee
	faux.inventaire.remove_at(0)
	faux.overlay_toggled.emit(false, true, Faux.APP_DU_JEU)
	faux._livrer(ancienne)
	verifier(not p.steam.confirmee(uid) and p.trouver(uid).is_empty(), "ancien instantané sans droit de jeu")
	verifier(p.steam.liee(uid) and service.lien_steam(true).is_empty(), "vérification en cours, aucun retrait")
	service._process(4.0)
	faux._livrer(faux.derniere_poignee)
	verifier(not p.steam.liee(uid) and p.steam.confirmee(voisin), "seule la lecture du retour confirme la vente")
	_fermer()


func test_connexion_du_client_apres_une_partie_commencee_hors_connexion() -> void:
	faux.connecte = false
	faux.inventaire = [_item(83)]
	_chemin_local = "user://tests/connexion-%d/partie.json" % Time.get_ticks_usec()
	verifier(not service.brancher_steam(faux, Faux.APP_DU_JEU), "client présent, compte hors connexion")
	_ouvrir(false)
	_vaincre()
	verifier(jeu.partie.creatures.size() == 4 and service.demandes.is_empty(), "première capture en local")
	faux.connecte = true
	verifier(service.is_processing(), "attente du compte sur le client initialisé")
	service._process(2.0)
	faux.run_callbacks()
	verifier(jeu.partie.steam.fiable and jeu.partie.steam.confirmee(_instance(83).uid), "inventaire synchronisé")
	verifier(jeu.partie.creatures.size() == 3 and jeu.partie.aventure.boss_vaincus.is_empty(),
		"le compte ne reprend ni le boss local ni sa victoire")
	verifier(Jeu.Partie.lire_json(_chemin_local).aventure.boss_vaincus.has(BOSS), "la victoire reste dans la partie locale")
	verifier_egal(faux.nombre_appels("steamInitEx"), 1, "une seule initialisation du client")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 0, "aucun rattrapage de tirage")
	_fermer()
