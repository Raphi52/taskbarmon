## Accessoires décoratifs 5001 à 5003 : lus chez Steam, portés, vendus, essayés, montrés aux amis, sans aucun effet
## sur la partie. Vraie bande et vraie frontière ServiceEnLigne, seul Steam est simulé.
extends "res://tests/cas_de_test.gd"

const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")
const Faux := preload("res://tests/steam/faux_steam.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Fantome := preload("res://scripts/croisement/equipe_fantome.gd")
const Partie := Marche.Jeu.Partie
const Bande := Marche.Jeu.Bande
const CASQUE := "casque_chantier"
const ECHARPE := "echarpe_arc_en_ciel"
const DOREE := "couveuse_doree"

## Créé à l'ouverture : son service Steam est un nœud que seule _fermer() libère.
var cas: Marche


func _objet(id: int, definition: int, quantite := 1) -> Dictionary:
	return {"item_id": id, "item_definition": definition, "quantity": quantite, "flags": 0}


func _ouvrir(definitions: Array) -> Partie:
	cas = Marche.new()
	cas._ouvrir()
	for i: int in definitions.size():
		cas.faux.inventaire.append(_objet(9007199254740993 + i, definitions[i]))
	cas._lecture()
	return cas.jeu.partie


func _fermer() -> void:
	cas._fermer()
	echecs.append_array(cas.echecs)


func test_catalogue_images_et_ancrages_des_40_especes() -> void:
	var schema := Faux.schema_du_jeu()
	var vendus := {}
	for item: Dictionary in schema.items:
		if item.has("cosmetique"):
			vendus[item.cosmetique] = int(item.itemdefid)
	var connus := {}
	for nom: String in Cosmetiques.objets():
		connus[nom] = int(Cosmetiques.objets()[nom].definition)
		verifier(Cosmetiques.image(nom) != null and Cosmetiques.image(nom).get_image().has_mipmaps(), "image lissée " + nom)
	verifier_egal(connus, vendus, "les mêmes objets et numéros que le catalogue Steam")
	verifier_egal(Cosmetiques.NOMS.keys(), connus.keys(), "un nom par accessoire")
	var socle := Marche.Jeu.Style.illustration("socle")
	verifier_egal(Cosmetiques.image(DOREE).get_size(), socle.get_size(), "la couveuse dorée remplace le socle à la même taille")
	var especes: Array = Partie.lire_json("res://donnees/especes.json").especes
	verifier_egal(especes.size(), 40, "toutes les espèces")
	verifier_egal(Cosmetiques.donnees().ancrages.size(), 40, "un ancrage par espèce")
	for espece: Dictionary in especes:
		for stade: int in [1, 2]:
			var dessin := Creature.charger_image(espece, stade, 0).get_image()
			dessin.decompress()
			for place: String in Cosmetiques.PLACES:
				var a := Cosmetiques.ancrage(espece.id, place, stade)
				var contexte := "%s stade %d, %s" % [espece.id, stade, place]
				verifier(a.size() == 4 and a[2] >= 0.12 and a[2] <= 0.55 and absf(a[3]) <= 20, contexte + " : taille et angle")
				# Un accessoire qui flotte ne touche aucun pixel du Mon sous son ancrage.
				var touche := false
				# Le crabe porte le sien sur ses deux yeux : regarder toute la largeur du bord, pas son seul milieu.
				for i: int in 9:
					var p := Vector2i(roundi((a[0] + (i - 4) * 0.075 * a[2]) * 512), roundi(a[1] * 512) + 4)
					touche = touche or (Rect2i(0, 0, 512, 512).has_point(p) and dessin.get_pixelv(p).a > 0.5)
				verifier(touche, contexte + " : posé sur le corps")
				var image := Cosmetiques.image(CASQUE if place == Cosmetiques.TETE else ECHARPE)
				verifier(a[1] + Cosmetiques.cadre(image, place, a[2]).position.y > -0.08, contexte + " : ne dépasse pas du cadre")


func test_achat_porte_vendu_et_conserve_apres_rechargement() -> void:
	var p := _ouvrir([5001, 5002, 5003])
	var steam := p.steam
	var possessions := steam.cosmetiques
	verifier(possessions.possede(CASQUE) and possessions.possede(ECHARPE) and possessions.possede(DOREE), "les trois objets lus")
	verifier(steam.fiches().is_empty() and cas.service.rares_possedees.is_empty(), "aucun Mon ni apparence rare de plus")
	verifier(possessions.couveuse_posee() and cas.jeu.socle_couveuse() == DOREE, "la couveuse dorée se pose toute seule")
	verifier(steam.accessoiriser(p, CASQUE, 1) and steam.accessoiriser(p, ECHARPE, 1), "tête et cou du même Mon")
	verifier(not steam.accessoiriser(p, CASQUE, 1) and not steam.accessoiriser(p, CASQUE, 999), "déjà porté ou Mon absent")
	verifier(not steam.accessoiriser(p, DOREE, 1), "une couveuse ne se porte pas")
	var parure := {"tete": CASQUE, "cou": ECHARPE}
	verifier_egal(cas.jeu._visuels[1].accessoires, parure, "dessinés aussitôt sur la bande")
	verifier(steam.accessoiriser(p, CASQUE, 2), "un seul exemplaire passe à l'autre Mon")
	verifier_egal([possessions.parure(1), possessions.parure(2)], [{"cou": ECHARPE}, {"tete": CASQUE}], "jamais sur deux têtes")
	verifier(steam.accessoiriser(p, CASQUE, 1), "retour au premier")
	verifier(steam.dorer_couveuse(p, false) and cas.jeu.socle_couveuse() == "socle", "couveuse rangée")
	verifier(cas.jeu.enregistrer(), "sauvegarde")
	cas.bande.free()
	cas._ouvrir(false)
	p = cas.jeu.partie
	possessions = p.steam.cosmetiques
	verifier_egal(possessions.parure(1), parure, "portés après rechargement")
	verifier(possessions.possede(DOREE) and not possessions.couveuse_posee(), "le rangement choisi est gardé")
	verifier(p.steam.dorer_couveuse(p, true), "couveuse reposée")
	# Coupure : rien n'est confirmé, rien n'est montré, le choix attend.
	cas.faux.connecte = false
	cas.service._process(1.0)
	verifier(not possessions.possede(CASQUE) and possessions.parure(1).is_empty() and not possessions.couveuse_posee(),
		"sans confirmation, plus rien n'est porté")
	verifier_egal(cas.jeu._visuels[1].accessoires, {}, "ni dessiné")
	cas.faux.connecte = true
	cas.service._process(1.0)
	cas.faux.run_callbacks()
	verifier_egal(possessions.parure(1), parure, "le choix revient avec Steam")
	# Vente du casque, puis des deux derniers objets : la dernière copie vide se confirme.
	cas.faux.inventaire.remove_at(0)
	cas._lecture()
	verifier_egal([possessions.possede(CASQUE), possessions.parure(1), cas.jeu._visuels[1].accessoires],
		[false, {"cou": ECHARPE}, {"cou": ECHARPE}], "le casque vendu n'est plus porté")
	cas.faux.inventaire.clear()
	cas._lecture()
	verifier(not possessions.possede(ECHARPE), "vente à confirmer")
	cas.service._process(4.0)
	cas.faux.run_callbacks()
	verifier(cas.service.etat_inventaire().fiable and possessions.parure(1).is_empty() and not possessions.couveuse_posee(),
		"derniers objets vendus")
	verifier_egal(possessions.vers_dict(), [] as Array[Dictionary], "aucun souvenir d'un objet vendu")
	_fermer()


func test_autre_compte_sauvegarde_falsifiee_et_combinaison() -> void:
	var p := _ouvrir([5001])
	verifier(p.steam.accessoiriser(p, CASQUE, 1), "casque porté")
	var donnees: Dictionary = JSON.parse_string(JSON.stringify(p.vers_dict()))
	verifier_egal(donnees.steam.cosmetiques[0].objet, "9007199254740993", "identifiant Steam exact")
	var faux: Dictionary = donnees.steam.cosmetiques[0].duplicate()
	faux.objet = "77"
	donnees.steam.cosmetiques.append_array([faux, {"compte": "1", "objet": "2", "nom": "inconnu", "porteur": 1}, 12, null])
	donnees.steam.cosmetiques.append({"compte": faux.compte, "objet": "78", "nom": DOREE, "porteur": 1})
	var relue := Partie.new()
	relue.depuis_dict(donnees)
	verifier_egal(relue.steam.cosmetiques.vers_dict().size(), 3, "les lignes illisibles sont écartées")
	verifier(relue.steam.cosmetiques.parure(1).is_empty() and not relue.steam.cosmetiques.possede(CASQUE),
		"une sauvegarde ne donne jamais un accessoire")
	relue.steam.synchroniser(relue, cas.service)
	verifier_egal(relue.steam.cosmetiques.parure(1), {"tete": CASQUE}, "seul l'exemplaire confirmé revient")
	verifier_egal(relue.steam.cosmetiques.exemplaires(CASQUE).size(), 1, "l'exemplaire inventé disparaît")
	verifier(not relue.steam.cosmetiques.possede(DOREE), "la couveuse inventée aussi")
	relue.steam.oublier_porteur(1)
	verifier(relue.steam.cosmetiques.parure(1).is_empty() and relue.steam.cosmetiques.possede(CASQUE),
		"un Mon combiné rend son accessoire")
	relue.depuis_dict({"creatures": [], "steam": {"cosmetiques": "abc"}})
	verifier_egal(relue.steam.cosmetiques.vers_dict().size(), 0, "champ illisible sans erreur")
	_fermer()


## Tout ce que mesure le banc des apparences, plus dix minutes de jeu, l'absence, les stocks et l'XP.
func test_aucun_effet_sur_la_force_la_recolte_l_xp_la_vitesse_et_le_duel() -> void:
	var releves: Array[Dictionary] = []
	for definitions: Array in [[], [5001, 5002, 5003]]:
		var p := _ouvrir(definitions)
		p.hasard.seed = 2705
		p.hasard_butin.seed = 2705
		p.hasard_vigueur.seed = 2705
		p.atelier.hasard.seed = 2705
		if not definitions.is_empty():
			verifier(p.steam.accessoiriser(p, CASQUE, 1) and p.steam.accessoiriser(p, ECHARPE, 1), "Mon habillé")
			verifier(p.steam.cosmetiques.couveuse_posee(), "couveuse dorée")
		var releve := {"avant": cas._mesure()}
		p.avancer(600.0, true)
		releve.apres = cas._mesure()
		releve.couveuse = p.avancement_oeufs()
		releve.stocks = p.ressources.duplicate()
		releve.mons = p.creatures.duplicate(true)
		releve.parcours = p.duree_parcours()
		releve.absence = p.simuler_hors_ligne(3600.0)
		releve.retour = p.creatures.duplicate(true)
		releve.scores = p.creatures.map(func(c: Dictionary) -> int: return Marche.Service.score_equipe([c]))
		releves.append(releve)
		_fermer()
	for cle: String in releves[0]:
		verifier_egal(releves[1][cle], releves[0][cle], "accessoires sans effet : " + cle)
	verifier(releves[0].stocks != releves[0].avant.revenus and releves[0].retour[0].xp + releves[0].retour[0].niveau > 1.0,
		"la partie mesurée a bien avancé")


func test_essai_sans_steam_jamais_possede_ni_sauvegarde_ni_publie() -> void:
	var ecran := Souris.new()
	ecran._monter()
	var p := ecran.p
	var fiche := ecran.panneau.fiche_mon
	p.oeufs.assign([{"espece": "tricopaga", "avancement": 90.0, "duree": 100.0}])
	ecran.panneau.voir_au_village(1)
	var avant := JSON.stringify(p.vers_dict())
	var couveuse: Button = fiche.village.paysage.couveuse
	var oeuf := Souris.Langues.texte("RESSOURCES_OEUF", [90])
	verifier(couveuse.is_visible_in_tree() and not fiche.village.paysage.marche.visible, "couveuse au Village, sans marché hors Steam")
	# L'étiquette suit l'œuf : l'objet doré qu'on n'a pas ne s'y annonce pas, l'essai reste au clic.
	verifier_egal(couveuse.text, oeuf, "l'étiquette dit l'œuf, sans publicité")
	verifier(couveuse.tooltip_text.contains(Souris.Langues.texte("COSM_ESSAYER")), "l'essai proposé par l'infobulle")
	couveuse.pressed.emit()
	verifier(fiche.village.paysage._doree and couveuse.text.contains(Souris.Langues.texte("COSM_APERCU")), "couveuse essayée et marquée")
	verifier(couveuse.text.begins_with(oeuf), "l'œuf reste écrit pendant l'essai")
	fiche.montrer_propriete()
	for place: String in fiche.accessoires:
		var b: Button = fiche.accessoires[place]
		verifier(b.is_visible_in_tree() and b.text.contains(Souris.Langues.texte("COSM_ESSAYER")), "pas à toi, " + place)
		b.pressed.emit()
		verifier(b.button_pressed and b.text.contains(Souris.Langues.texte("COSM_APERCU")), "aperçu écrit sur le bouton, " + place)
	verifier_egal(fiche._apercu.accessoires, {"tete": CASQUE, "cou": ECHARPE}, "les deux sur le portrait")
	verifier(fiche._essai.visible and fiche._essai.text == Souris.Langues.texte("COSM_ESSAI"), "« aperçu seulement » en toutes lettres")
	verifier(not p.steam.cosmetiques.possede(CASQUE) and p.steam.cosmetiques.parure(1).is_empty(), "jamais possédé")
	verifier_egal(JSON.stringify(p.vers_dict()), avant, "rien dans la sauvegarde")
	verifier_egal(Fantome.resumer(p.steam.parees(p.creatures)), Fantome.resumer(p.creatures), "rien chez les amis")
	verifier_egal(fiche._boutons[1].get_node("Portrait").accessoires, {}, "la liste garde le vrai Mon")
	fiche.choisir(2)
	verifier(fiche.essais.is_empty() and fiche._apercu.accessoires.is_empty(), "l'essai s'arrête en changeant de Mon")
	ecran._demonter()
	echecs.append_array(ecran.echecs)


func test_fiche_et_village_avec_les_objets_possedes() -> void:
	var p := _ouvrir([5001, 5003, 5003])
	p.oeufs.assign([{"espece": "tricopaga", "avancement": 10.0, "duree": 100.0}, {}])
	var fiche := Souris.Panneau.FicheMon.new(p)
	(Engine.get_main_loop() as SceneTree).root.add_child(fiche)
	fiche.service = cas.service
	fiche.montrer()
	var paysage := fiche.village.paysage
	verifier(paysage._doree and paysage.couveuse.tooltip_text.contains(Souris.Langues.texte("COSM_PORTE")), "dorée au Village")
	verifier_egal(paysage.couveuse.text, "%s\n%s" % [Souris.Langues.texte("COUVEUSE_PLACE", [1, Souris.Langues.texte("RESSOURCES_OEUF", [10])]),
		Souris.Langues.texte("COUVEUSE_PLACE", [2, Souris.Langues.texte("RESSOURCES_COUVEUSE_VIDE")])], "une ligne par place, dans l'ordre des socles")
	verifier_egal(paysage._oeufs, [0.1, -1.0] as Array[float], "les deux places partagent le décor")
	verifier(not paysage.marche.visible, "pas de marché pour ce qu'on a déjà")
	paysage.couveuse.pressed.emit()
	verifier(not p.steam.cosmetiques.couveuse_posee() and not paysage._doree, "rangée d'un clic")
	fiche.choisir(1)
	fiche.montrer_propriete()
	var casque: Button = fiche.accessoires.tete
	casque.pressed.emit()
	verifier_egal(p.steam.cosmetiques.parure(1), {"tete": CASQUE}, "porté d'un clic")
	verifier(casque.text.contains(Souris.Langues.texte("COSM_PORTE")) and not fiche._essai.visible, "sans mention d'aperçu")
	verifier(fiche.marche.visible, "lien du marché déjà utilisé pour les rares")
	fiche.choisir(2)
	verifier(casque.text.contains("#1"), "l'autre fiche dit qui le porte")
	casque.pressed.emit()
	verifier_egal([p.steam.cosmetiques.parure(1), p.steam.cosmetiques.parure(2)], [{}, {"tete": CASQUE}], "déplacé d'un clic")
	casque.pressed.emit()
	verifier(p.steam.cosmetiques.parure(2).is_empty(), "retiré d'un clic")
	fiche.free()
	_fermer()


## Règle : une seule coiffe sur le corps. Celle d'équipement reste dans sa case avec son bonus, et l'insigne des pièces
## portées ne touche jamais le casque décoratif.
func test_une_seule_coiffe_et_l_equipement_garde_son_bonus() -> void:
	var p := _ouvrir([5001])
	p.atelier.pieces[1] = "casque"
	verifier(p.equiper(1, 1), "coiffe d'équipement")
	var stats := p.stats(p.trouver(1))
	verifier(p.steam.accessoiriser(p, CASQUE, 1), "casque décoratif")
	verifier_egal([p.equipements(1).tete, p.stats(p.trouver(1))], [1, stats], "la coiffe garde sa case et son bonus")
	_fermer()
	var peint := Creature.new()
	peint.configurer({"id": "sans_image", "metier": "mine"}, {"uid": 1, "stade": 2}, 0.0)
	verifier(peint.porte_coiffe_peinte(), "le stade 2 peint par le code garde son casque")
	peint.configurer({"id": "sans_image", "metier": "mine"}, {"uid": 1, "stade": 2, "accessoires": {"tete": CASQUE}}, 0.0)
	verifier(not peint.porte_coiffe_peinte() and peint._parures.size() == 1, "le décoratif le remplace, jamais deux casques")
	# Les grands chapeaux de paille s'enlèvent sous le casque ; l'écharpe seule les laisse.
	for cas: Array in [["patatou", 1], ["patatou", 2], ["ornisoc", 1], ["ornisoc", 2], ["ratelou", 2]]:
		for variante: int in 4:
			var chapeaute := Creature.new()
			var mon := {"uid": 1, "stade": cas[1], "variante": variante, "accessoires": {"cou": ECHARPE}}
			chapeaute.configurer(p.especes[cas[0]], mon, 0.0)
			var entier := chapeaute.texture.resource_path
			mon.accessoires = {"tete": CASQUE}
			chapeaute.configurer(p.especes[cas[0]], mon, 0.0)
			verifier_egal(chapeaute.texture.resource_path, entier.replace(".png", "-nu.png"), "%s sans son chapeau" % [cas])
			verifier_egal(chapeaute.texture.get_size(), Vector2(512, 512), "même cadre")
			chapeaute.free()
	# Saut, étirement et retournement passent par le même repère que le corps.
	peint._direction = -1.0
	peint._saut = 4.0
	peint._etirement = Vector2(1.1, 0.9)
	verifier_egal(peint.repere_du_corps() * Vector2(10, -20), Vector2(-11, -22), "l'accessoire suit le corps")
	peint.free()
	# Mon équipe : portrait posé à PIED_VEDETTE, 146 px de haut au plus ; insigne des pièces à partir de 177.
	for espece: String in Cosmetiques.donnees().ancrages:
		for stade: int in [1, 2]:
			var bas: float = 172.0 + (Cosmetiques.ancrage(espece, Cosmetiques.TETE, stade)[1] - 1.0) * 146.0
			verifier(bas < 175.0, "%s stade %d : le casque reste au-dessus de l'insigne" % [espece, stade])


func test_couveuse_doree_sur_toutes_les_bandes() -> void:
	var p := _ouvrir([5003])
	p.oeuf = {"espece": "tricopaga", "avancement": 50.0, "duree": 100.0}
	for format: Array in [["grand", Vector2i(1280, 64)], ["village", Vector2i(480, 48)], ["deux", Vector2i(480, 96)], ["aventure", Vector2i(365, 48)]]:
		cas.ui.reglages.vue = format[0]
		cas.bande.place_changee.emit(format[1])
		verifier_egal(cas.jeu.socle_couveuse(), DOREE, "dorée en vue " + format[0])
		verifier_egal(cas.jeu._illustration(cas.jeu.socle_couveuse()), Cosmetiques.image(DOREE), "la bonne image en vue " + format[0])
	_fermer()


func test_les_amis_voient_les_accessoires_et_les_anciens_fichiers_se_lisent() -> void:
	var ids := PackedStringArray(["bouloche", "patatou", "bricolin"])
	var ancien := "{\"equipe\":[{\"espece\":\"bouloche\",\"niveau\":12,\"variante\":0}],\"v\":1}"
	verifier_egal(Fantome.depuis_octets(ancien.to_utf8_buffer(), ids, 30), [{"espece": "bouloche", "variante": 0, "niveau": 12}],
		"ancien fichier d'ami")
	verifier_egal(Fantome.vers_octets([{"espece": "bouloche", "niveau": 12, "variante": 0}]).get_string_from_utf8(), ancien,
		"sans accessoire, les mêmes octets qu'avant")
	var parure := {"cou": ECHARPE, "tete": CASQUE}
	var equipe: Array = []
	for i: int in 5:
		equipe.append({"espece": "bouloche", "variante": 3, "niveau": 30, "accessoires": parure})
	var octets := Fantome.vers_octets(equipe)
	verifier(octets.size() <= Fantome.OCTETS_MAX / 2, "loin de la limite (%d octets)" % octets.size())
	verifier(octets.get_string_from_utf8().contains("\"acc\":[5002,5001]"), "numéros du catalogue")
	verifier_egal(Fantome.depuis_octets(octets, ids, 30), equipe, "aller-retour")
	for valeur: String in ["[9999,\"5001\",null,{}]", "\"casque\"", "5001", "[5003]", "[]", "{\"tete\":5001}"]:
		var texte := ancien.replace("\"espece\"", "\"acc\":%s,\"espece\"" % valeur)
		verifier_egal(Fantome.depuis_octets(texte.to_utf8_buffer(), ids, 30), [{"espece": "bouloche", "variante": 0, "niveau": 12}],
			"valeur inconnue ignorée " + valeur)
	var melange := ancien.replace("\"espece\"", "\"acc\":[4242,5001,5001],\"espece\"")
	verifier_egal(Fantome.depuis_octets(melange.to_utf8_buffer(), ids, 30)[0].accessoires, {"tete": CASQUE}, "le connu reste")
	var regles: Dictionary = Partie.lire_json("res://donnees/croisement.json").duel
	var nue: Array = equipe.map(func(m: Dictionary) -> Dictionary: return {"espece": m.espece, "variante": m.variante, "niveau": m.niveau})
	verifier_egal(Marche.Duel.jouer(equipe, equipe, regles, 10), Marche.Duel.jouer(nue, nue, regles, 10), "même duel")
	verifier_egal(Marche.Service.score_equipe(equipe), Marche.Service.score_equipe(nue), "même score")


func test_publication_et_visite_d_un_ami_habille() -> void:
	var p := _ouvrir([5001])
	cas.faux.classements[Marche.Service.CLASSEMENT_EQUIPE] = 77
	cas.service._chercher_classement()
	# La première équipe, partie sans accessoire, finit de se publier.
	for i: int in 3:
		cas.faux.run_callbacks()
	verifier(p.steam.accessoiriser(p, CASQUE, 1), "casque porté")
	cas.jeu.croisement._publier()
	var publie: String = cas.faux.cloud[Marche.Service.FICHIER_FANTOME].get_string_from_utf8()
	verifier_egal(publie.count("\"acc\":[5001]"), 1, "un seul Mon habillé dans le fichier publié")
	var croisement: Node2D = cas.jeu.croisement
	croisement.fantomes.assign([{"nom": "Ami", "score": 3, "equipe": [
		{"espece": "patatou", "variante": 0, "niveau": 12, "accessoires": {"cou": ECHARPE}}, {"espece": "bouloche", "variante": 0, "niveau": 2}]}])
	verifier(croisement.commencer_passage(), "l'ami entre")
	verifier_egal(croisement.visuels.map(func(v: Creature) -> Dictionary: return v.accessoires), [{"cou": ECHARPE}, {}],
		"son écharpe se voit sur la bande")
	_fermer()
