## Vraie bande, vraie sauvegarde de test et vraie frontière ServiceEnLigne. Seul Steam est simulé.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Jeu := preload("res://scripts/jeu/jeu.gd")
const Service := preload("res://scripts/en_ligne/service_en_ligne.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")
const Interface := preload("res://scripts/interface/interface.gd")
const BOSS := "tricopaga"
const Duel := preload("res://scripts/croisement/duel.gd")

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
		if not is_instance_valid(service):
			faux = Faux.new()
			service = ServiceObserve.new(Faux.schema_du_jeu())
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
	DepartTrio.completer(bande.get_node("Jeu").partie)
	DepartTrio.suivre_les_comptes(bande.get_node("Jeu"))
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


func _eclore(espece := BOSS, ouvert := true) -> Dictionary:
	var p := jeu.partie
	var uid := p.prochain_uid
	p.oeuf = {"espece": espece, "duree": 1.0, "avancement": 0.0}
	p.avancer(1, ouvert)
	var bebe := p.trouver(uid)
	verifier_egal([bebe.get("espece"), bebe.get("variante"), bebe.get("boss")],
		[espece, 0, false], "la naissance locale est immédiate")
	return bebe


func test_une_victoire_une_demande_meme_apres_une_eclosion_sans_gain() -> void:
	_ouvrir()
	var p := jeu.partie
	var bebe := _eclore("capioche")
	faux.run_callbacks()
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "une seule évaluation à l'éclosion")
	verifier(p.steam.portee(bebe.uid).is_empty(), "réponse vide, commune")
	_vaincre()
	p.victoire_boss.emit(BOSS, p.aventure.dernier_gain.id_rencontre, {})
	verifier_egal(service.demandes, [BOSS], "une seule demande au service même si le signal est répété")
	verifier_egal(faux.appels.filter(func(a: Array) -> bool: return a[0] == "triggerItemDrop"),
		[["triggerItemDrop", 102], ["triggerItemDrop", 106]], "les générateurs de Capioche puis de Tricopaga")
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


func test_eclosion_confirmee_une_seule_decouverte_et_fiche_du_bebe() -> void:
	_ouvrir()
	var p := jeu.partie
	faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
	var bebe := _eclore()
	var appel := faux.derniere_poignee
	var reference := _mesure()
	var locaux := p.creatures.duplicate(true)
	verifier_egal([faux.nombre_appels("triggerItemDrop"), p.creatures.size(), p.prochain_uid],
		[1, 4, 5], "un appel et un seul Mon")
	verifier(ui._decouvertes.is_empty(), "pas de première éclosion commune prématurée")
	faux.run_callbacks()
	verifier(not jeu.affichage.revelation.visible and p.steam.portee(bebe.uid).is_empty()
		and ui._decouvertes.is_empty(), "la notification seule ne prouve rien")
	service._process(4.0)
	faux.run_callbacks()
	faux.inventory_result_ready.emit(1, appel)
	p.creature_ajoutee.emit(bebe, "eclosion")
	_lecture()
	verifier_egal([p.creatures, _mesure()], [locaux, reference], "aucun bonus, aucun rôle ni UID supplémentaire")
	verifier_egal([p.steam.fiches().size(), p.steam.portee(bebe.uid).get("objet_steam"),
		p.steam.portrait(bebe).variante, faux.nombre_appels("triggerItemDrop")],
		[1, "9000001", 2, 1], "l'instance exacte portée une fois")
	verifier(jeu.affichage.revelation.visible and jeu.affichage.revelation.espece_id == BOSS
		and jeu.affichage.revelation.variante == 2, "le bon portrait sur la bande")
	verifier_egal(ui._decouvertes.size(), 1, "une seule annonce")
	if not ui._decouvertes.is_empty():
		var avis: Interface.RevelationRare.Decouverte = ui._decouvertes.front()
		verifier_egal([avis.uid, avis.variante, avis.objet, avis.exemplaire(p)],
			[bebe.uid, 2, "9000001", bebe.uid], "Voir fiche mène au nouveau-né")
	_fermer()


func test_naissances_des_trois_series_sans_boss_ni_bonus() -> void:
	_ouvrir()
	var p := jeu.partie
	var rang := 0
	for espece: String in ["geobon", "poulio", "moussel"]:
		rang += 1
		faux.prochain_objet = service.rare_vers_objet(espece, rang)
		var bebe := _eclore(espece)
		var avant := p.creatures.duplicate(true)
		var mesure := _mesure()
		faux.run_callbacks()
		verifier(p.steam.portee(bebe.uid).is_empty(), "notification sans propriété " + espece)
		service._process(4.0)
		faux.run_callbacks()
		_lecture()
		verifier_egal([p.creatures, _mesure()], [avant, mesure], "aucune puissance " + espece)
		verifier_egal([p.steam.portrait(bebe).variante, bebe.variante, bebe.boss], [rang, 0, false], espece)
		verifier(ui.collection.a_la_rare(espece, rang), "variante découverte " + espece)
		verifier(p.aventure.boss_vaincus.is_empty(), "aucun boss requis")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 3, "un tirage par œuf")
	_fermer()


func test_eclosion_et_victoire_meme_espece_une_seule_demande_en_vol() -> void:
	for oeuf_avant: bool in [true, false]:
		_ouvrir()
		var p := jeu.partie
		faux.prochain_objet = service.rare_vers_objet(BOSS, 3)
		var bebe: Dictionary
		if oeuf_avant:
			bebe = _eclore()
		_vaincre()
		if not oeuf_avant:
			bebe = _eclore()
		faux.run_callbacks()
		service._process(4.0)
		faux.run_callbacks()
		var boss: int = p.aventure.boss_vaincus[BOSS]
		verifier_egal([p.creatures.size(), faux.nombre_appels("triggerItemDrop"), p.steam.fiches().size()],
			[5, 1, 1], "naissance et capture garanties, un seul tirage simultané")
		verifier_egal(p.steam.portrait(bebe).variante, 3 if oeuf_avant else 0, "le premier événement garde la réponse")
		verifier(p.steam.portee(boss).is_empty(), "aucun transfert au boss homonyme")
		verifier_egal(ui._decouvertes.size(), 1, "une seule découverte")
		_fermer()


func test_derniere_seconde_du_boss_et_de_la_couveuse_identique() -> void:
	_ouvrir()
	var p := jeu.partie
	var temoin := Jeu.Partie.new()
	temoin.depuis_dict(p.vers_dict())
	var secondes := 0
	while secondes < 180 and not temoin.aventure.boss_vaincus.has(BOSS):
		temoin.avancer(1, true)
		secondes += 1
	p.avancer(secondes - 1, true)
	verifier(p.aventure.boss_vaincus.is_empty(), "le dernier coup reste à donner")
	faux.prochain_objet = service.rare_vers_objet("capioche", 1)
	var bebe := _eclore("capioche")
	verifier(p.aventure.boss_vaincus.has(BOSS), "la même seconde donne aussi le boss")
	faux.run_callbacks()
	service._process(4.0)
	faux.run_callbacks()
	verifier_egal([service.demandes, faux.nombre_appels("triggerItemDrop"), p.creatures.size(),
		p.steam.portrait(bebe).variante, jeu.affichage.revelation.espece_id],
		[[BOSS], 1, 5, 1, "capioche"], "la victoire ne remplace ni la demande ni le portrait de l'œuf")
	_fermer()


func test_eclosion_repoussee_identite_quantite_et_propriete_obligatoires() -> void:
	for cause: String in ["vide", "refus", "erreur", "compte", "autre", "quantite", "vente", "lecture", "expiration"]:
		_ouvrir()
		var p := jeu.partie
		faux.automatique = false
		if cause == "refus":
			faux.prochaine_poignee_invalide = -1
		elif cause != "vide":
			faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
		var bebe := _eclore()
		var appel := faux.derniere_poignee
		match cause:
			"expiration":
				service._attentes[appel].expiration = 0
				service._process(2)
				faux.inventory_result_ready.emit(1, appel)
			"erreur":
				faux._livrer(appel, {"statut": 2})
			"compte":
				faux._livrer(appel, {"compte": faux.mon_id + 1})
			_:
				faux._livrer(appel)
		match cause:
			"autre", "quantite", "vente", "lecture":
				if cause == "autre":
					faux.inventaire = [_item(9000002)]
				elif cause == "quantite":
					faux.inventaire[0].quantity = 2
				elif cause == "vente":
					faux.inventaire.clear()
				service._process(4.0)
				faux._livrer(faux.derniere_poignee, {"statut": 2} if cause == "lecture" else {})
		verifier_egal([faux.nombre_appels("triggerItemDrop"), p.creatures.size(), p.steam.portrait(bebe).variante,
			jeu.affichage.revelation.visible, ui._decouvertes.size()], [1, 4, 0, false, 1], cause)
		if not ui._decouvertes.is_empty():
			verifier_egal([ui._decouvertes.front().uid, ui._decouvertes.front().variante], [bebe.uid, 0], cause)
		faux.inventaire = [_item(9000001)]
		faux.automatique = true
		_lecture()
		verifier(not jeu.eclosion_en_attente(bebe.uid) and p.steam.portee(bebe.uid).is_empty()
			and ui._decouvertes.size() == 1, "pas de rattrapage après " + cause)
		_fermer()


func test_reponse_expiree_deja_en_file_avant_le_controle_periodique() -> void:
	for etape: String in ["tirage", "confirmation"]:
		_ouvrir()
		faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
		var bebe := _eclore()
		if etape == "confirmation":
			service._process(4.0)
		var appel := faux.derniere_poignee
		service._attentes[appel].expiration = 0
		# La réponse est déjà prête quand Godot traite les rappels de cette image.
		service._process(4.0)
		faux.run_callbacks()
		_lecture()
		verifier_egal([faux.detruits.count(appel), faux.nombre_appels("triggerItemDrop"),
			jeu.partie.steam.portrait(bebe).variante, jeu.eclosion_en_attente(bebe.uid),
			jeu.affichage.revelation.visible, ui._decouvertes.size()],
			[1, 1, 0, false, false, 1], "réponse hors délai ignorée dès réception, " + etape)
		_fermer()


func test_eclosion_inventaire_avant_tirage_et_autre_bebe_de_meme_espece() -> void:
	_ouvrir()
	var p := jeu.partie
	faux.automatique = false
	faux.prochain_objet = service.rare_vers_objet(BOSS, 1)
	var premier := _eclore()
	var appel := faux.derniere_poignee
	var second := _eclore()
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee)
	verifier(ui._decouvertes.is_empty() and p.steam.portee(premier.uid).is_empty(), "la seule lecture ne suffit pas")
	faux._livrer(appel)
	verifier_egal([faux.nombre_appels("triggerItemDrop"), p.steam.portrait(premier).variante,
		p.steam.portrait(second).variante, ui._decouvertes.size()], [1, 1, 0, 1], "le premier né reste la cible")
	verifier(jeu.enregistrer(), "naissances et apparence sauvegardées")
	bande.free()
	_ouvrir(false)
	p = jeu.partie
	faux.automatique = true
	_lecture()
	verifier_egal([p.creatures.size(), p.steam.portee(premier.uid).get("objet_steam"),
		ui._decouvertes.size(), faux.nombre_appels("triggerItemDrop")], [5, "9000001", 0, 1], "aucun rejeu au retour")
	_fermer()


func test_couveuse_hors_ligne_et_480_sans_rattrapage() -> void:
	_ouvrir()
	var absent := _eclore(BOSS, false)
	faux.connecte = false
	service._process(2)
	var coupe := _eclore()
	faux.connecte = true
	service._process(2)
	faux.run_callbacks()
	var p := jeu.partie
	verifier_egal([p.steam.portrait(absent).variante, p.steam.portrait(coupe).variante,
		faux.nombre_appels("triggerItemDrop")], [0, 0, 0], "ni absence ni coupure rattrapée")
	_fermer()
	service = ServiceObserve.new()
	faux = Faux.new()
	_chemin_local = "user://tests/480-%d/partie.json" % Time.get_ticks_usec()
	verifier(service.brancher_steam(faux, 480), "client fictif 480")
	_ouvrir(false)
	faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
	_eclore()
	faux.run_callbacks()
	verifier_egal([faux.nombre_appels("triggerItemDrop"), faux.nombre_appels("getAllItems"),
		jeu.partie.creatures.size(), ui._decouvertes.size()], [0, 0, 4, 1], "480 reste local")
	_fermer()


func test_reponse_d_une_ancienne_session_meme_uid_sans_transfert() -> void:
	for bascule: bool in [true, false]:
		_ouvrir()
		faux.prochain_objet = service.rare_vers_objet(BOSS, 2)
		var ancien := jeu.partie
		var bebe := _eclore()
		var tardif := faux._differer_rappels()
		var appel := faux.derniere_poignee
		var sauvegarde := Jeu.Partie.lire_json(jeu.chemin_sauvegarde)
		verifier_egal(sauvegarde.creatures.back().uid, bebe.uid, "le Mon est déjà sur disque")
		if bascule:
			faux.mon_id += 1
			faux.inventaire.clear()
		else:
			faux.connecte = false
		service._process(2)
		if not bascule:
			faux.connecte = true
			service._process(2)
		faux.run_callbacks()
		if bascule:
			verifier(ancien != jeu.partie, "nouveau profil")
			ui = bande.get_node("Interface")
			var autre := _eclore(BOSS, false)
			verifier_egal(autre.uid, bebe.uid, "deux profils peuvent avoir le même UID")
		tardif.call()
		faux.inventory_result_ready.emit(1, appel)
		_lecture()
		verifier_egal([faux.detruits.count(appel), faux.nombre_appels("triggerItemDrop"), jeu.partie.creatures.size(),
			jeu.partie.steam.portee(bebe.uid), jeu.affichage.revelation.visible], [1, 1, 4, {}, false], "aucun transfert")
		verifier_egal(ui._decouvertes.size(), 1, "la naissance commune reste annoncée une seule fois")
		_fermer()


func test_sauvegarde_pendant_la_confirmation_sans_rejouer_la_naissance() -> void:
	_ouvrir()
	faux.prochain_objet = service.rare_vers_objet(BOSS, 3)
	var bebe := _eclore()
	faux.run_callbacks()
	verifier(jeu.eclosion_en_attente(bebe.uid), "inventaire attendu")
	_fermer()
	service = ServiceObserve.new(Faux.schema_du_jeu())
	verifier(service.brancher_steam(faux, Faux.APP_DU_JEU), "nouvelle session")
	_ouvrir(false)
	faux.run_callbacks()
	var p := jeu.partie
	verifier_egal([p.creatures.size(), p.steam.fiches().size(), p.steam.portee(bebe.uid),
		ui._decouvertes.size(), faux.nombre_appels("triggerItemDrop")], [4, 1, {}, 0, 1],
		"seule l'apparence possédée revient, sans recréer de tirage ni d'annonce")
	_fermer()


func _mesure() -> Dictionary:
	var p := jeu.partie
	var parents: Array[int] = []
	for mon: Dictionary in p.creatures:
		if p.refus_parent(mon.uid) == "":
			parents.append(mon.uid)
	var equipe := Service.EquipeFantome.resumer(p.creatures)
	return {"score": Service.score_equipe(p.creatures), "fantome": equipe,
		"duel": Duel.jouer(equipe, [{"niveau": 6}], Jeu.Partie.lire_json("res://donnees/croisement.json").duel, p._niveau_evolution()),
		"combat": p._forces_equipe(p.creatures), "capture": p.chance_capture(5),
		"caracteristiques": p.creatures.map(p.stats), "combinaison": p.plus_faibles(BOSS),
		"effectif": p.creatures.size(), "revenus": p.revenus(), "bonus": p.village.bonus("atelier"),
		"parents": parents, "force": p.force_equipe(), "equipe": p.aventuriers.duplicate(), "prochain": p.prochain_uid}


func test_zero_un_deux_achats_avant_et_apres_le_boss() -> void:
	for apres: bool in [false, true]:
		var reference := {}
		for nombre: int in 3:
			_ouvrir()
			var p := jeu.partie
			p.hasard.seed = 2705
			if apres:
				_vaincre()
				faux.run_callbacks()
			for i: int in nombre:
				faux.inventaire.append(_item(9007199254740992 + i))
			_lecture()
			var achat := _mesure()
			if not apres:
				_vaincre()
				faux.run_callbacks()
			verifier_egal(p.steam.fiches().size(), nombre, "instances distinctes")
			var boss := p.trouver(p.aventure.boss_vaincus[BOSS])
			if nombre > 0:
				verifier(p.steam.porter(p, p.steam.fiches().back().uid, boss.uid), "apparence portée")
			var immediat := _mesure()
			p.automatique()
			var victoire := _mesure()
			victoire.immediat = immediat
			victoire.ouvriers = p.village.repartir(p.creatures, p.aventuriers)
			victoire.mons = p.creatures.duplicate(true)
			victoire.absence = p.simuler_hors_ligne(3600)
			victoire.retour = p.creatures.duplicate(true)
			var contexte := "%d achat(s) %s le boss" % [nombre, "après" if apres else "avant"]
			if nombre == 0:
				reference = {"achat": achat, "victoire": victoire}
				verifier_egal([victoire.effectif, victoire.ouvriers.values().count("atelier"), p.village.places("atelier")],
					[4, 1, 3], "deux places libres")
			print(contexte, " : ", victoire.effectif, " Mons, delta outils/h = ",
				victoire.revenus.atelier - reference.victoire.revenus.atelier)
			verifier_egal(achat, reference.achat, contexte + " à la lecture")
			verifier_egal(victoire, reference.victoire, contexte + " après victoire")
			_fermer()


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
	verifier_egal([p.creatures.size(), p.steam.fiches().size(), p.ressources], [4, 1, avant], "aucun doublon de butin")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "aucune deuxième demande")
	verifier(ui.collection.a_la_rare(BOSS, 2), "variante découverte")
	var base := p.trouver(p.aventure.boss_vaincus[BOSS])
	verifier(not c.has("potentiel") and not c.has("niveau") and not c.has("rangs"), "aucun attribut sur la variante")
	p.gagner_xp(base, 27.0)
	p.atelier.pieces[1] = "brassard"
	verifier(p.equiper(base.uid, 1) and p.choisir_aventuriers([base.uid]), "équipement et aventure")
	verifier(p.steam.porter(p, c.uid, base.uid), "le Mon local porte le gain confirmé")
	var progression := base.duplicate(true)
	jeu.enregistrer()
	bande.free()
	service.free()
	service = ServiceObserve.new(Faux.schema_du_jeu())
	verifier(service.brancher_steam(faux, Faux.APP_DU_JEU), "nouvelle session")
	_ouvrir(false)
	p = jeu.partie
	verifier(p.steam.portee(base.uid).is_empty() and not p.deplacer(c.uid, "mine"), "cache non jouable")
	# Rejouer le temps réellement écoulé sur le témoin sans Steam, y compris les fractions de seconde.
	var temoin := Jeu.Partie.new()
	var sauvegarde := Jeu.Partie.lire_json(chemin)
	temoin.depuis_dict(sauvegarde)
	verifier_egal(temoin.trouver(base.uid), progression, "progression avant l'absence")
	temoin.simuler_hors_ligne(jeu.bilan_retour.get("secondes", 0.0))
	progression = temoin.trouver(base.uid)
	verifier_egal(p.trouver(base.uid), progression, "Mon complet et équipé avant Steam")
	faux.run_callbacks()
	verifier_egal(p.trouver(base.uid), progression, "progression locale restaurée")
	verifier_egal([p.steam.portee(base.uid).objet_steam, p.aventuriers], ["9000001", [base.uid]], "réassociation exacte")
	verifier_egal([faux.nombre_appels("triggerItemDrop"), jeu.affichage.revelation.visible], [1, false], "aucun rejeu")
	verifier(p.aventure.rejouer(1), "vrai nouveau parcours")
	_vaincre()
	verifier_egal([faux.nombre_appels("triggerItemDrop"), p.creatures.size()], [2, 4], "nouvelle victoire sans seconde commune")
	_fermer()


func test_achat_puis_vente_exacte_et_erreur_sans_perte() -> void:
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
	verifier(ui.collection.est_vue(BOSS) and not ui.collection.est_obtenue(BOSS), "apparence découverte, aucune capture")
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
	var base := p.trouver(p.aventure.boss_vaincus[BOSS])
	verifier_egal(p.creatures.size(), 4, "seule la capture en jeu")
	verifier(ui.collection.est_obtenue(BOSS), "la première capture reste reconnue")
	p.atelier.pieces = {1: "brassard", 2: "brassard"}
	verifier(p.equiper(base.uid, 1), "tenue locale")
	p.gagner_xp(base, 27)
	var avant := p.creatures.duplicate(true)
	for uid: int in [premier.uid, second.uid]:
		panneau.nurserie.basculer(uid)
		verifier(not p.choisir_aventuriers([uid]) and not p.equiper(uid, 2) and not p.reproduire(uid, 1), "aucune action")
		verifier(not p.deplacer(uid, "atelier") and p.coup_de_pouce(uid).is_empty(), "aucun travail")
		verifier(not p.steam.porter(p, uid, 1), "même espèce obligatoire")
	verifier_egal(panneau.nurserie.choix, [0, 0], "aucun parent supplémentaire")
	verifier(fiche._ligne_aspect.visible and fiche._choix.item_count == 1, "le seul porteur proposé est la capture")
	var taille: Vector2 = jeu._visuels[base.uid].scale
	fiche._porter.pressed.emit()
	verifier_egal(jeu._visuels[base.uid].scale, taille, "même taille et zone de clic")
	verifier_egal(jeu._visuels[base.uid].variante, 2, "apparence portée sur la bande")
	verifier_egal(p.creatures, avant, "aucun changement de caractéristiques ou de rôle")
	faux.automatique = false
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee, {"statut": 2})
	verifier(not p.steam.confirmee(second.uid) and not fiche.marche.visible, "lecture périmée sans droit")
	verifier_egal([p.steam.fiches().size(), jeu._visuels[base.uid].variante], [2, 0], "erreur sans suppression")
	verifier_egal(p.creatures, avant, "équipement et rôle maintenus sur erreur")
	faux.automatique = true
	_lecture()
	verifier_egal(p.steam.portee(base.uid).objet_steam, str(a), "retour exact")
	faux.inventaire.remove_at(0)
	_lecture()
	verifier(p.fiche(premier.uid).is_empty() and not fiche._boutons.has(premier.uid), "seul le premier a disparu")
	verifier(p.steam.confirmee(second.uid) and p.steam.portee(base.uid).is_empty(), "pas de substitution")
	verifier_egal(jeu._visuels[base.uid].variante, 0, "portrait d'origine retrouvé")
	verifier_egal(p.creatures, avant, "pièce et XP intactes")
	verifier(ui.collection.a_la_rare(BOSS, 2), "découverte gardée")
	_fermer()


func test_parent_local_et_derniere_vente_confirmee() -> void:
	faux.inventaire = [_item(-2)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var c := _instance(-2)
	var uid: int = p.aventure.boss_vaincus[BOSS]
	verifier(p.steam.porter(p, c.uid, uid), "grande instance portée")
	verifier(p.choisir_aventuriers([3]), "parents et travailleur disponibles")
	p.atelier.pieces = {1: "brassard", 2: "panier", 3: "toque"}
	for id: int in p.atelier.pieces:
		verifier(p.equiper(uid, id), "tenue du parent")
	p.ressources.plats = 3
	verifier(p.reproduire(uid, 1), "parent local habillé")
	var oeuf := p.reproduction.oeuf.duplicate(true)
	faux.inventaire.clear()
	_lecture()
	verifier(not p.steam.confirmee(c.uid) and p.steam.liee(c.uid), "dernière vente en attente")
	verifier_egal(p.pieces_libres(), [], "toujours portées")
	service._process(4.0)
	faux.run_callbacks()
	verifier(not p.steam.liee(c.uid) and p.fiche(c.uid).is_empty(), "dernière vente confirmée")
	verifier_egal(p.porteurs(), {1: uid, 2: uid, 3: uid}, "tenue inchangée")
	verifier_egal(p.reproduction.oeuf, oeuf, "œuf payé intact")
	p.simuler_hors_ligne(8 * 3600)
	var bebe: Dictionary = p.creatures.filter(func(m: Dictionary) -> bool: return m.has("ascendance")).front()
	verifier_egal([bebe.ascendance.a.uid, bebe.variante, p.porteur(1)], [uid, 0, uid], "filiation locale")
	verifier(not bebe.has("objet_steam") and bebe.uid > uid, "ni objet ni recyclage de l'UID")
	verifier_egal(faux.nombre_appels("triggerItemDrop"), 1, "aucun tirage hors ligne ou à la nurserie")
	verifier(ui.collection.a_la_rare(BOSS, 2) and p.steam.fiches().is_empty(), "historique seul après la vente")
	_fermer()


func test_changement_de_compte_et_reconnexion_sans_transfert() -> void:
	faux.inventaire = [_item(-2)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var c := _instance(-2)
	var uid: int = p.aventure.boss_vaincus[BOSS]
	verifier(p.steam.porter(p, c.uid, uid), "tenue initiale")
	p.gagner_xp(p.trouver(uid), p.xp_pour_niveau(1) + 1.0)
	var tenue := {}
	for recette: String in ["brassard", "panier", "toque"]:
		var id := p.atelier.ajouter_piece(recette, 0)
		verifier(p.equiper(uid, id), "tenue du premier compte")
		tenue[id] = uid
	var toque: int = p.equipements(uid).tete
	var pieces := p.atelier.pieces.duplicate()
	verifier(p.deplacer(uid, "reserve"), "réserve explicite")
	var avant := p.creatures.duplicate(true)
	faux.connecte = false
	service._process(2)
	verifier(p.steam.portee(uid).is_empty() and not p.steam.confirmee(c.uid), "déconnecté, apparence suspendue")
	verifier_egal(p.creatures, avant, "aucune perte déconnecté")
	verifier(p.retirer(uid, "tete") and p.equiper(1, toque), "la toque reste disponible")
	tenue[toque] = 1
	faux.connecte = true
	service._process(2)
	verifier(not p.steam.confirmee(c.uid), "la connexion seule ne suffit pas")
	faux.run_callbacks()
	verifier_egal(p.steam.portee(uid).objet_steam, "18446744073709551614", "identifiant non signé exact")
	verifier_egal(p.porteurs(), tenue, "le retour ne reprend pas la toque")
	faux.mon_id += 1
	service._process(2)
	faux.run_callbacks()
	verifier(p != jeu.partie, "une autre partie, même si les UID locaux se recoupent")
	p = jeu.partie
	var acheteur := _instance(-2)
	verifier(p.steam.fiches() == [acheteur] and p.atelier.pieces.is_empty(), "seul le nouvel acheteur, aucun équipement")
	verifier(acheteur.compte != c.compte and p.trouver(acheteur.uid).is_empty(), "même numéro, autre compte")
	verifier(p.aventure.boss_vaincus.is_empty(), "aucune victoire transférée")
	_vaincre()
	faux.run_callbacks()
	verifier(p.steam.portee(uid).is_empty() and p.creatures.size() == 4, "choix personnel")
	faux.mon_id -= 1
	service._process(2)
	faux.run_callbacks()
	p = jeu.partie
	verifier_egal([p.trouver(uid).niveau, p.trouver(uid).xp, p.trouver(uid).consigne, p.porteurs(), p.atelier.pieces],
		[2, 1.0, "reserve", tenue, pieces], "le premier compte retrouve son Mon, sa tenue et son butin")
	verifier_egal(p.steam.portee(uid).objet_steam, "18446744073709551614", "préférence du premier compte restaurée")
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
	verifier_egal([c.espece, c.porteur, c.variante], [BOSS, 0, 3], "achat sans attribution")
	verifier(not c.has("ascendance") and not c.has("vendable") and not c.has("niveau")
		and not c.has("potentiel") and c.uid < 0 and p.prochain_uid == 4, "ni progression ni droits injectés")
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
	verifier(p.trouver(_instance(90).uid).is_empty() and p.steam.porter(p, _instance(90).uid, p.aventure.boss_vaincus[BOSS]),
		"seule la capture peut porter l'apparence au retour")
	_fermer()


func test_inventaire_arrive_avant_la_reponse_du_boss() -> void:
	_ouvrir()
	faux.automatique = false
	faux.prochain_objet = service.rare_vers_objet(BOSS, 1)
	_vaincre()
	var poignee := faux.derniere_poignee
	service.actualiser_inventaire()
	faux._livrer(faux.derniere_poignee)
	verifier_egal(jeu.partie.creatures.size(), 4, "la lecture complète précède le rappel")
	verifier(not jeu.affichage.revelation.visible, "aucune révélation sur la seule lecture")
	faux._livrer(poignee)
	verifier(jeu.affichage.revelation.visible and jeu.affichage.revelation.variante == 1, "révélation tardive confirmée")
	verifier_egal(jeu.partie.creatures.size(), 4, "aucun deuxième ajout")
	_fermer()


func test_interruption_pendant_la_verification_ne_change_pas_le_trio() -> void:
	faux.inventaire = [_item(71), _item(72), _item(73)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var equipe := [p.aventure.boss_vaincus[BOSS], 2, 1]
	verifier(p.choisir_aventuriers(equipe), "trois aventuriers dans un ordre choisi")
	verifier(p.choisir_priorite(equipe[1], "recolte"), "priorité locale")
	verifier(p.steam.porter(p, _instance(73).uid, equipe[0]), "tenue locale")
	faux.overlay_toggled.emit(false, true, Faux.APP_DU_JEU)
	verifier(not p.steam.confirmee(_instance(73).uid), "retour du marché, inventaire en vérification")
	verifier(not p.choisir_priorite(_instance(72).uid, "combat") and not p.remplacer_aventurier(equipe[0], _instance(72).uid),
		"une apparence ne permet ni changement ni remplacement")
	verifier_egal(p.aventuriers, equipe, "trio inchangé")
	jeu.enregistrer()
	bande.free()
	_ouvrir(false)
	p = jeu.partie
	_lecture()
	verifier_egal(p.aventuriers, equipe, "l'ordre, la taille et la sélection survivent au redémarrage")
	verifier_egal(p.trouver(equipe[1]).priorite, "recolte", "priorité restaurée après confirmation")
	faux.inventaire.remove_at(1)
	_lecture()
	verifier_egal(p.aventuriers, equipe, "le milieu ne disparaît pas")
	verifier_egal(p.steam.portee(equipe[0]).objet_steam, "73", "vente du voisin")
	_fermer()


func test_retour_de_marche_et_aucun_equipement_libere_sur_erreur() -> void:
	faux.inventaire = [_item(76)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	var uid: int = p.aventure.boss_vaincus[BOSS]
	verifier(p.steam.porter(p, _instance(76).uid, uid), "apparence portée")
	p.atelier.pieces = {1: "brassard", 2: "panier", 3: "casque"}
	var tenue := {"main": 2, "corps": 1, "tete": 3, "cou": 0, "dos": 0, "pieds": 0}
	for id: int in p.atelier.pieces:
		verifier(p.equiper(uid, id), "porteur équipé")
	verifier(p.choisir_aventuriers([uid]), "porteur seul en aventure")
	var ouvrier := p.ajouter_creature(BOSS, 1, 0, "capture")
	verifier(p.deplacer(1, "mine") and p.deplacer(2, "ferme") and p.deplacer(3, "reserve")
		and p.deplacer(ouvrier.uid, "atelier"), "consignes explicites au village")
	faux.automatique = false
	service._retour_page = true
	service.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	verifier(not p.steam.confirmee(_instance(76).uid), "nouvelle vérification au retour du navigateur")
	service._process(4.0)
	faux._livrer(faux.derniere_poignee, {"statut": 2})
	verifier_egal(p.porteurs(), {1: uid, 2: uid, 3: uid}, "aucun déséquipement sur erreur de lecture")
	verifier_egal(p.equipements(uid), tenue, "la fiche en attente indique la tenue réservée")
	for id: int in p.atelier.pieces:
		verifier(not p.equiper(1, id, true), "aucune pièce dupliquée")
	verifier(p.retirer(uid, "tete") and p.equiper(uid, 3), "un Mon local reste libre pendant la panne")
	jeu.enregistrer()
	bande.free()
	_ouvrir(false)
	faux.automatique = true
	_lecture()
	verifier_egal([jeu.partie.aventuriers, jeu.partie.porteur(1)], [[uid], uid], "sélection initiale, sans le remplaçant")
	p = jeu.partie
	verifier_egal(p.equipements(uid), tenue, "tous les emplacements restaurés après vérification")
	verifier_egal([p.trouver(1).consigne, p.trouver(2).consigne, p.trouver(3).consigne,
		p.trouver(ouvrier.uid).consigne], ["mine", "ferme", "reserve", "atelier"],
		"le remplacement temporaire ne perd aucune consigne")
	_fermer()


func test_ancienne_tenue_liberee_sans_amplifier_la_capture() -> void:
	faux.inventaire = [_item(77), _item(78)]
	_ouvrir()
	_vaincre()
	faux.run_callbacks()
	var p := jeu.partie
	p.atelier.pieces = {1: "casque", 2: "gants", 3: "tablier"}
	verifier(p.equiper(1, 1), "casque local")
	var uid: int = p.aventure.boss_vaincus[BOSS]
	p.gagner_xp(p.trouver(uid), 27)
	var ancienne := p.vers_dict()
	var original: Dictionary = ancienne.creatures.back().duplicate(true)
	ancienne.steam.suivi[0].merge({"uid": 5, "equipements": {"main": 2, "tete": 1}, "niveau": 30, "rang": 0})
	ancienne.steam.suivi[1].merge({"uid": 6, "piece": 3, "niveau": 4, "xp": 3.5})
	ancienne.prochain_uid = 7
	ancienne.aventuriers = [5, 2, 6]
	p.depuis_dict(JSON.parse_string(JSON.stringify(ancienne)))
	verifier_egal([p.creatures.size(), p.aventuriers, p.porteurs(), p.pieces_libres()], [4, [2], {1: 1}, [2, 3]],
		"la tenue et l'ancienne pièce sont disponibles sans attendre Steam")
	verifier_egal(p.vers_dict().creatures.back(), original, "capture inchangée")
	verifier(p.equiper(uid, 2) and p.equiper(uid, 3), "pièces accessibles")
	verifier(p.steam.synchroniser(p, service), "confirmation")
	var etat := p.vers_dict()
	verifier_egal([etat.steam.anciens.size(), etat.steam.suivi.size()], [2, 2], "historique et apparences séparés")
	verifier(not etat.steam.suivi[0].has("equipements") and not etat.steam.suivi[1].has("piece"), "aucune réservation")
	p.depuis_dict(etat)
	verifier(p.steam.synchroniser(p, service), "nouvelle confirmation")
	verifier_egal([p.porteurs(), p.creatures.size(), p.prochain_uid], [{1: 1, 2: uid, 3: uid}, 4, 7], "migration stable")
	_fermer()


func test_une_apparence_ne_masque_pas_la_premiere_eclosion_locale() -> void:
	faux.inventaire = [_item(901)]
	_ouvrir()
	var p := jeu.partie
	verifier(ui.collection.a_la_rare(BOSS, 2) and not ui.collection.est_obtenue(BOSS), "aucun Mon reçu")
	var mon := p.ajouter_creature(BOSS, 1, 0, "eclosion")
	verifier_egal(ui._decouvertes.size(), 1, "première éclosion annoncée")
	verifier_egal(ui._decouvertes.front().uid, mon.uid, "révélation de la naissance locale")
	_fermer()


func test_quantite_echange_remplacement_et_combinaison() -> void:
	faux.inventaire = [_item(-2), _item(43, BOSS, 3)]
	_ouvrir()
	var p := jeu.partie
	var a := p.ajouter_creature(BOSS, 3, 0, "capture")
	var b := p.ajouter_creature(BOSS, 2, 0, "eclosion")
	var c := p.ajouter_creature(BOSS, 1, 0, "capture")
	var entree: Array[int] = [a.uid, b.uid, c.uid]
	var avant := p.creatures.duplicate(true)
	var plus_faibles := p.plus_faibles(BOSS)
	var aspect := _instance(-2)
	verifier(p.steam.porter(p, aspect.uid, a.uid), "capture gratuite avant le boss")
	for quantite: int in [5, 1, 65535, 2]:
		faux.inventaire[0].quantity = quantite
		_lecture()
		verifier_egal([p.steam.fiches().size(), p.steam.portee(a.uid).uid], [2, aspect.uid], "une instance par pile")
	verifier(p.steam.porter(p, aspect.uid, b.uid) and p.steam.portee(a.uid).is_empty(), "une seule cible")
	verifier(p.steam.porter(p, _instance(43).uid, b.uid) and aspect.porteur == 0, "remplacement sans cumul")
	var sauvegarde: Dictionary = JSON.parse_string(JSON.stringify(p.vers_dict()))
	var restauree := Jeu.Partie.new()
	restauree.depuis_dict(sauvegarde)
	verifier(restauree.steam.portee(b.uid).is_empty(), "sauvegarde sans preuve")
	verifier(restauree.steam.synchroniser(restauree, service), "lecture après restauration")
	verifier_egal(restauree.steam.portee(b.uid).objet_steam, "43", "seul le remplacement revient")
	verifier_egal(p.creatures, avant, "aucun remplacement d'individu")
	verifier_egal(p.plus_faibles(BOSS), plus_faibles, "mêmes candidats au combinateur")
	faux.inventaire[1].quantity = 0
	faux.inventaire.append(_item(44, BOSS, 3))
	_lecture()
	verifier(p.steam.portee(b.uid).is_empty() and _instance(43).is_empty(), "échange sans transfert par espèce")
	verifier(p.steam.porter(p, _instance(44).uid, b.uid), "nouvelle instance")
	var resultat := p.combiner(entree)
	verifier(not resultat.is_empty() and resultat.variante == 0 and resultat.niveau == 3, "combinaison locale normale")
	verifier_egal([p.creatures.size(), p.steam.fiches().size(), _instance(44).porteur], [4, 2, 0], "aucune apparence consommée")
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
