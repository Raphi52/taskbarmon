## Réglage « Tout seul » du Village : sans aucun clic, les bâtiments s'améliorent et l'œuf reste payable.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 13
	p.hasard_butin.seed = 13
	p.nouvelle()
	return p


func _niveaux(p: Partie) -> int:
	var total := 0
	for id: String in p.village.niveaux:
		total += int(p.village.niveaux[id])
	return total


func test_partie_sans_clic_ameliore_un_batiment_et_garde_le_prix_de_l_oeuf() -> void:
	var p := _neuve()
	var oeuf: Dictionary = p.reglages.couveuse.cout
	var depart := _niveaux(p)
	var oeufs := [0]
	p.oeuf_commence.connect(func(_o: Dictionary) -> void: oeufs[0] += 1)
	for seconde: int in 3600:
		var avant: Dictionary = p.village.niveaux.duplicate()
		var stocks: Dictionary = p.ressources.duplicate()
		p.avancer(1.0, true)
		for id: String in avant:
			if p.village.niveaux[id] == avant[id]:
				continue
			# Une amélioration ne touche que ses propres ressources : chacune garde le prix d'un œuf.
			var ressource := p.ressource_du_poste(id)
			verifier(p.ressources[ressource] >= float(oeuf.get(ressource, 0.0)),
				"%s niv %d à %d s : reste %s %s pour l'œuf (avant : %s)" % [id, p.village.niveaux[id], seconde,
					p.ressources[ressource], ressource, stocks[ressource]])
	verifier(_niveaux(p) > depart, "au moins un bâtiment amélioré sans clic en une heure")
	verifier(oeufs[0] > 0, "la couveuse a reçu son œuf")
	print("TOUT SEUL après 1 h sans clic : bâtiments %s, stocks %s" % [p.village.niveaux, p.ressources])


func test_le_prix_de_l_oeuf_est_garde_au_centieme_pres() -> void:
	var p := _neuve()
	var oeuf := float(p.reglages.couveuse.cout.minerai)
	var prix := float(p.village.amelioration("mine").cout.minerai)
	p.ressources.minerai = oeuf + prix - 0.01
	p.ameliorer_tout_seul()
	verifier_egal(p.village.niveaux.mine, 1, "il manque un centième : rien n'est acheté")
	p.ressources.minerai = oeuf + prix
	p.ameliorer_tout_seul()
	verifier_egal([p.village.niveaux.mine, p.ressources.minerai], [2, oeuf], "achat dès que possible, prix de l'œuf intact")
	# La seconde couveuse a besoin de son œuf aussi.
	p.carburant.couveuse_2 = true
	prix = float(p.village.amelioration("mine").cout.minerai)
	p.ressources.minerai = 2.0 * oeuf + prix - 1.0
	p.ameliorer_tout_seul()
	verifier_egal(p.village.niveaux.mine, 2, "deux couveuses : deux œufs gardés")
	p.ressources.minerai += 1.0
	p.ameliorer_tout_seul()
	verifier_egal([p.village.niveaux.mine, p.ressources.minerai], [3, 2.0 * oeuf], "achat, deux œufs intacts")


func test_ressource_secondaire_et_dix_niveaux_sans_blocage() -> void:
	var p := _neuve()
	var oeuf: Dictionary = p.reglages.couveuse.cout
	p.village.niveaux.mine = 5
	var cout: Dictionary = p.village.amelioration("mine").cout
	p.ressources.minerai = float(oeuf.minerai + cout.minerai)
	p.ressources.outils = float(oeuf.outils + cout.outils) - 1.0
	p.village.niveaux.atelier = p.village.niveau_max()
	p.ameliorer_tout_seul()
	verifier_egal(p.village.niveaux.mine, 5, "la ressource secondaire garde aussi le prix de l'œuf")
	p.ressources.outils += 1.0
	p.ameliorer_tout_seul()
	verifier_egal(p.village.niveaux.mine, 6, "les deux ressources suffisent")
	# Au seuil de 80 %, chaque palier reste payable : le trop-plein ne bloque jamais le village.
	p = _neuve()
	p.carburant.couveuse_2 = true
	for tour: int in 60:
		for poste: Dictionary in p.postes():
			p.crediter(poste.ressource, 40000.0)
		p.ameliorer_tout_seul()
	for id: String in p.village.niveaux:
		verifier_egal(p.village.niveaux[id], p.village.niveau_max(), id + " au maximum sans clic")
	verifier(p.carburant.verse > 0.0, "le trop-plein nourrit la Maîtrise")


func test_regle_eteint_rien_ne_change_seul_et_le_choix_se_relit() -> void:
	var p := _neuve()
	verifier(p.carburant.tout_seul and p.carburant.trop_plein(), "allumé dès le départ, trop-plein compris")
	p.activer_tout_seul(false)
	verifier(not p.carburant.trop_plein(), "éteint : le trop-plein reprend son propre interrupteur")
	var depart := _niveaux(p)
	for poste: Dictionary in p.postes():
		p.ressources[poste.ressource] = 9999.0
	p.avancer(600.0, true)
	p.simuler_hors_ligne(3600.0)
	verifier_egal([_niveaux(p), p.carburant.verse], [depart, 0.0], "aucune amélioration ni versement seul")
	verifier(p.ameliorer("mine"), "le bouton du village marche toujours")
	var relue := Partie.new()
	relue.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	verifier(not relue.carburant.tout_seul, "le choix éteint se relit")
	p.activer_maitrise_auto(true)
	verifier(p.carburant.trop_plein(), "le trop-plein seul reste possible")


func test_partie_deja_commencee_s_allume_et_avance_hors_ligne() -> void:
	var p := _neuve()
	var ancienne: Dictionary = p.vers_dict()
	# Sauvegarde d'avant ce réglage, avec le trop-plein éteint.
	ancienne.carburant.erase("tout_seul")
	ancienne.carburant.maitrise_auto = false
	ancienne.ressources.minerai = 237.0
	var relue := Partie.new()
	relue.depuis_dict(JSON.parse_string(JSON.stringify(ancienne)))
	verifier(relue.carburant.tout_seul and relue.carburant.trop_plein(), "allumé dans une partie déjà commencée")
	relue.simuler_hors_ligne(60.0)
	verifier(relue.village.niveaux.mine > 1, "la mine s'améliore pendant l'absence")
	verifier(relue.ressources.minerai >= float(p.reglages.couveuse.cout.minerai), "le prix de l'œuf reste après l'absence")
