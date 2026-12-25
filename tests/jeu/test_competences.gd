extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Marche := preload("res://tests/steam/test_marche_en_jeu.gd")


func _neuve() -> Partie:
	var p := Partie.new()
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	return p


func _relire(p: Partie) -> Partie:
	var suite := Partie.new()
	suite.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict(), "", true, true)))
	return suite


func test_noms_distincts_aux_deux_stades_et_dans_les_arbres() -> void:
	var p := _neuve()
	for langue: String in ["en", "fr", "zh"]:
		var mons := {}
		var talents := {}
		for espece: String in p.especes:
			for champ: String in ["noms", "noms_stade2"]:
				var nom: String = p.especes[espece][champ][langue].strip_edges().to_lower()
				verifier(not nom.is_empty() and not mons.has(nom), "%s : %s / %s" % [nom, mons.get(nom, ""), espece])
				mons[nom] = espece
			for fiche: Dictionary in p.competences.arbre(espece):
				var titre: String = fiche.noms[langue].strip_edges().to_lower()
				verifier(not talents.has(titre), "%s : %s / %s" % [titre, talents.get(titre, ""), fiche.id])
				talents[titre] = fiche.id
		verifier_egal([mons.size(), talents.size()], [80, 200], "noms distincts en " + langue)


func test_fiches_et_placement_des_29_points() -> void:
	var p := _neuve()
	var c := p.competences
	var ids := {}
	verifier_egal(p.especes.size(), 40, "les quatre séries de dix espèces")
	for espece: String in p.especes:
		var arbre := c.arbre(espece)
		var metiers := 0
		verifier_egal(arbre.size(), 5, espece)
		for i: int in arbre.size():
			var f: Dictionary = arbre[i]
			var id: String = espece + "_" + ["a1", "a2", "p1", "p2", "p3"][i]
			verifier_egal(f.id, id, "identifiant stable")
			ids[id] = true
			var rangs := 10 if i < 2 else 3
			verifier_egal([int(f.rangs), f.valeurs.size()], [rangs, rangs], id)
			var precedent := 0
			for valeur: float in f.valeurs:
				verifier(valeur > precedent, "chaque rang améliore " + id)
				precedent = int(valeur)
			for langue: String in ["en", "fr", "zh"]:
				verifier(not f.noms[langue].strip_edges().is_empty() and f.descriptions[langue].contains("{valeur}"),
					id + " en " + langue)
			if i < 2:
				verifier(f.periode > 0 and f.effet in ["degats", "soin", "etourdissement", "gisement"], id)
			else:
				verifier(not f.has("periode") and f.effet in ["force", "recolte", "riposte", "xp", "metier"], id)
			if f.effet == "metier":
				metiers += 1
				verifier(f.valeurs.back() <= 20, "plafond au village")
		verifier(metiers <= 1, "au plus un métier renforcé")
		var mon := p.ajouter_creature(espece, 1, 0, "capture")
		for n: int in range(1, 31):
			if n > 1:
				p.gagner_xp(mon, p.xp_pour_niveau(n - 1))
			verifier_egal([mon.niveau, c.points(mon), c.disponibles(mon), mon.auto_competences],
				[n, n - 1, 0, true], "budget automatique " + espece)
			verifier_egal([c.rang(mon, espece + "_a1") > 0, c.rang(mon, espece + "_a2") > 0],
				[n >= 2, n >= 10], "attaques à leur niveau")
		for f: Dictionary in arbre:
			verifier_egal(c.rang(mon, f.id), int(f.rangs), f.id + " au maximum")
	verifier_egal(ids.size(), 200, "200 identifiants distincts")
	print("COMPÉTENCES ", ids.size(), " fiches en/fr/zh, ", p.especes.size(), " espèces × 30 niveaux")


## Lu dans la fiche à chaque rang, comme arbre_competences.gd le formate : jamais « 1 extra resources » ni
## « 1 ressources » (décision du chef, plan-413bdafb, lot 5).
func test_descriptions_justes_au_singulier_a_chaque_rang() -> void:
	var p := _neuve()
	var pluriel := RegEx.create_from_string("(^|[^0-9])1 (extra )?(resources|ressources)")
	var lues := 0
	for espece: String in p.especes:
		for f: Dictionary in p.competences.arbre(espece):
			for rang: int in range(1, int(f.rangs) + 1):
				for langue: String in ["en", "fr", "zh"]:
					var texte: String = f.descriptions[langue].format(
						{"valeur": int(f.valeurs[rang - 1]), "periode": int(f.get("periode", 0))})
					lues += 1
					verifier(pluriel.search(texte) == null and not texte.contains("{"), "%s rang %d en %s : %s" % [f.id, rang, langue, texte])
	verifier_egal(lues, 40 * (2 * 10 + 3 * 3) * 3, "toutes les descriptions lues")


func test_placement_manuel_controle_reset_gratuit_et_retour_auto() -> void:
	var p := _neuve()
	var c := p.competences
	var mon := p.trouver(1)
	verifier(not c.placer(mon, "bouloche_a1") and mon.auto_competences, "aucun point au départ")
	p.gagner_xp(mon, p.xp_pour_niveau(1))
	c.reinitialiser(mon)
	verifier(not c.placer(mon, "bouloche_a2") and not c.placer(mon, "patatou_a1"), "stade et espèce")
	verifier(c.placer(mon, "bouloche_a1") and not c.placer(mon, "bouloche_a1"), "le dernier point une seule fois")
	p.gagner_xp(mon, p.xp_pour_niveau(2))
	verifier_egal([mon.auto_competences, c.disponibles(mon)], [false, 1], "les points suivants restent libres")
	var grand := p.ajouter_creature("bouloche", 30, 0, "capture")
	var auto: Dictionary = grand.rangs.duplicate()
	var stock := p.ressources.duplicate()
	c.reinitialiser(grand)
	for i: int in 10:
		verifier(c.placer(grand, "bouloche_a2"), "seconde attaque au stade 2")
	for i: int in 3:
		verifier(c.placer(grand, "bouloche_p1"), "passif")
	verifier(not c.placer(grand, "bouloche_a2") and not c.placer(grand, "bouloche_p1"), "plafonds avec points libres")
	var relu := _relire(p).trouver(grand.uid)
	verifier_egal([relu.auto_competences, relu.rangs, c.disponibles(relu)], [false, grand.rangs, 16], "choix relus")
	c.reinitialiser(grand)
	verifier_egal([c.disponibles(grand), p.ressources], [29, stock], "tous les points rendus gratuitement")
	c.automatique(grand)
	verifier_egal([grand.auto_competences, grand.rangs], [true, auto], "ordre conseillé retrouvé")


func test_la_fiche_recoit_le_point_auto_des_le_changement_de_niveau() -> void:
	var p := _neuve()
	var mon := p.ajouter_creature("baobo", 9, 0, "capture")
	var c := p.competences
	var avis := []
	p.niveau_gagne.connect(func(m: Dictionary) -> void:
		avis.append([m.stade, c.rang(m, "baobo_a2"), c.disponibles(m)]))
	p.gagner_xp(mon, p.xp_pour_niveau(9))
	verifier_egal(avis, [[2, 1, 0]], "la fiche reçoit l’évolution et le point déjà placé")


func test_migration_du_pic_52c2b0a_sans_perdre_le_chronometre() -> void:
	var p := _neuve()
	# Sauvegarde d'époque au Pic, avant les compétences. Ne pas déduire la carte de l'ancien temps de jeu.
	for mon: Dictionary in p.creatures:
		for niveau: int in range(1, 7):
			p.gagner_xp(mon, p.xp_pour_niveau(niveau))
	p.aventure.depuis_dict({"niveau_debloque": 10, "niveau": 10})
	var ancien := p.vers_dict()
	for mon: Dictionary in ancien.creatures:
		mon.erase("auto_competences")
		mon.erase("rangs")
	# Position lue à 570 s dans la sauvegarde de 52c2b0a, cinq ripostes de 14.
	var a: Dictionary = ancien.aventure
	a.merge({"etape": 4, "restant": 21, "vie": 30, "secondes": 0, "temps_parcours": 66,
		"recolte_parcours": 100}, true)
	for cle: String in ["coups_combat", "charges", "bonus_gisement"]:
		a.erase(cle)
	p.depuis_dict(ancien)
	var migree := p.vers_dict()
	for mon: Dictionary in migree.creatures:
		verifier(mon.auto_competences and p.competences.disponibles(mon) == 0, "points placés selon le niveau")
		mon.erase("auto_competences")
		mon.erase("rangs")
	verifier_egal(migree.aventure.coups_combat, 5, "la cadence passée est relue avec la riposte de l’époque")
	for cle: String in ["coups_combat", "charges", "bonus_gisement"]:
		migree.aventure.erase(cle)
	verifier_egal(migree, ancien, "tous les champs d’origine sont conservés")
	p.avancer(3, true)
	verifier_egal(p.aventure.carnet.carte(10).record_secondes, 69, "le dernier coup termine le record")


func test_sauvages_captures_et_sauvegarde_au_plafond_des_29_points() -> void:
	var p := _neuve()
	var c := p.competences
	for mon: Dictionary in p.creatures:
		p.gagner_xp(mon, 1.0e9)
		verifier_egal(mon.niveau, 30, "équipe au plafond")
	# Rejouer chaque tirage pour prouver que les cinq écarts ont bien été exercés.
	var temoin := RandomNumberGenerator.new()
	temoin.state = p.hasard.state
	var tirages := {}
	for i: int in 64:
		var ecart := temoin.randi_range(-2, 2)
		tirages[ecart] = p._niveau_sauvage()
	verifier_egal(tirages, {-2: 28, -1: 29, 0: 30, 1: 30, 2: 30}, "niveaux avant capture")
	p.reglages.capture.chance_min = 1.0
	for niveau: int in tirages.values():
		verifier(p.tenter_capture({"espece": "bouloche", "niveau": niveau}), "capture garantie")
		var capture: Dictionary = p.creatures[-1]
		verifier_egal([capture.niveau, c.points(capture), c.disponibles(capture)],
			[niveau, mini(niveau - 1, 29), 0], "points de la capture de niveau %d" % niveau)
	var ajoute := p.ajouter_creature("bouloche", 32, 0, "capture")
	verifier_egal([ajoute.niveau, c.points(ajoute), c.disponibles(ajoute)], [30, 29, 0], "ajout direct")
	var d := p.vers_dict()
	d.creatures[0].merge({"niveau": 32, "auto_competences": false, "rangs": {"bouloche_a2": 10}}, true)
	d.creatures[1].merge({"niveau": 29, "xp": 12.5}, true)
	p.depuis_dict(JSON.parse_string(JSON.stringify(d)))
	var relu := p.trouver(1)
	verifier_egal([relu.niveau, relu.auto_competences, relu.rangs, c.points(relu), c.disponibles(relu)],
		[30, false, {"bouloche_a2": 10}, 29, 19], "rang manuel conservé sur une ancienne capture")
	verifier_egal([p.trouver(2).niveau, p.trouver(2).xp], [29, 12.5], "XP utile conservée")


func test_stade_et_seconde_attaque_relus_selon_le_niveau_meme_sous_une_apparence() -> void:
	var marche := Marche.new()
	marche._ouvrir()
	marche._vaincre()
	marche.faux.inventaire = [marche._item(101)]
	marche._lecture()
	var partie := marche.jeu.partie
	var uid: int = partie.aventure.boss_vaincus[marche.BOSS]
	verifier(partie.steam.porter(partie, marche._instance(101).uid, uid), "habillage")
	var sauvegarde := partie.vers_dict()
	var rare: Dictionary = sauvegarde.creatures.back()
	# Un stade 1 au-delà du niveau d'évolution ne regagnerait jamais de niveau pour évoluer au niveau 30.
	for niveau: int in [2, 9, 10, 12, 30]:
		for stade: int in [1, 2]:
			for fiche: Dictionary in [sauvegarde.creatures[0], rare]:
				fiche.merge({"niveau": niveau, "stade": stade, "auto_competences": false,
					"rangs": {fiche.espece + "_a2": 1}}, true)
			var p := Partie.new()
			p.depuis_dict(sauvegarde)
			p.steam.synchroniser(p, marche.service)
			verifier_egal(p.steam.portee(uid).variante, 2, "choix restauré")
			for mon: Dictionary in [p.trouver(1), p.trouver(rare.uid)]:
				var id: String = mon.espece + "_a2"
				var contexte := "%s niveau %d stade %d" % [id, niveau, stade]
				var evolue := niveau >= 10
				verifier_egal([mon.niveau, mon.stade, p.competences.rang(mon, id)],
					[niveau, 2 if evolue else 1, 1 if evolue else 0], contexte + " à la relecture")
				p.competences.reinitialiser(mon)
				verifier_egal(p.competences.peut_placer(mon, id), evolue, contexte + " avec points libres")
				verifier_egal(p.competences.placer(mon, id), evolue, contexte + " placement")
	marche._fermer()
	echecs.append_array(marche.echecs)


func test_points_exterieurs_ignores_y_compris_sur_un_rare() -> void:
	var p := _neuve()
	var d := p.vers_dict()
	d.creatures[0].merge({"niveau": 3, "points": 100, "auto_competences": false,
		"rangs": {"bouloche_a1": 2, "bouloche_p1": 1, "bouloche_a2": 1, "bricolin_a1": 1}}, true)
	p.depuis_dict(d)
	verifier_egal(p.trouver(1).rangs, {"bouloche_a1": 2}, "ni dépassement, ni autre espèce, ni stade 2")
	var marche := Marche.new()
	marche._ouvrir()
	marche._vaincre()
	var item := marche._item(101)
	item.merge({"niveau": 30, "points": 29, "rangs": {"tricopaga_a1": 10}})
	marche.faux.inventaire = [item]
	marche._lecture()
	var rare := marche._instance(101)
	p = marche.jeu.partie
	verifier(not rare.has("niveau") and not rare.has("rangs") and not rare.has("points"), "aucune progression achetée")
	var mon := p.trouver(p.aventure.boss_vaincus[marche.BOSS])
	verifier(p.steam.porter(p, rare.uid, mon.uid), "apparence sur le Mon gagné")
	verifier_egal([mon.niveau, mon.rangs, p.competences.points(mon)], [1, {}, 0], "aucun bonus au porteur")
	p.gagner_xp(mon, p.xp_pour_niveau(1))
	p.competences.reinitialiser(mon)
	verifier(p.competences.placer(mon, "tricopaga_p1"), "un seul point local")
	var relue := _relire(p)
	var suivi := relue.trouver(mon.uid)
	verifier_egal([suivi.auto_competences, suivi.rangs], [false, {"tricopaga_p1": 1}], "choix local conservé")
	verifier(not relue.vers_dict().steam.suivi[0].has("rangs"), "aucun point sur l'objet")
	marche._fermer()
	echecs.append_array(marche.echecs)


func test_coups_de_la_seconde_et_reprise_deterministe() -> void:
	var p := _neuve()
	var vues: Array[Dictionary] = []
	p.speciale_declenchee.connect(func(f: Dictionary) -> void: vues.append(f))
	for mon: Dictionary in p.creatures:
		p.gagner_xp(mon, p.xp_pour_niveau(1))
	# Le boss du Moulin laisse au trio de niveau 2 au moins quatre coups, dont une riposte après le soin.
	p.aventure.depuis_dict({"niveau_debloque": 8, "niveau": 8, "etape": 4,
		"carnet": {}, "temps_parcours": 60, "recolte_parcours": 65})
	var a := p.aventure
	var force := roundi(p.prevoir_aventure().forces.combat)
	verifier_egal(p.avancer(8, true).speciales, [], "deux coups puis deux secondes")
	var avant := [a.restant, a.vie]
	var suite := _relire(p)
	verifier_egal(suite.aventure.vers_dict().temps_parcours, 68, "chronomètre conservé avant les attaques")
	var speciales: Array = p.avancer(1, true).speciales
	verifier_egal(speciales, [{"uid": 1, "id": "bouloche_a1", "effet": "etourdissement", "valeur": 1, "periode": 3}],
		"troisième coup, même sans fin de rencontre")
	verifier_egal([a.restant, a.vie], [avant[0] - force - 1, avant[1]], "dégâts et riposte annulée")
	avant = [a.restant, a.vie]
	var simultanees: Array = p.avancer(3, true).speciales
	verifier_egal(simultanees.map(func(f: Dictionary) -> String: return f.id), ["patatou_a1", "bricolin_a1"],
		"les deux attaques du quatrième coup")
	verifier_egal([a.restant, a.vie], [avant[0] - force - 1, avant[1] + 2 - a.cible.riposte], "soin et dégâts réels")
	verifier_egal(suite.avancer(4, true).speciales, speciales + simultanees, "aucune attaque perdue dans un bloc")
	verifier_egal(vues, speciales + simultanees, "aucun doublon de l’aperçu ni perte sur la bande")
	verifier_egal(_relire(p).vers_dict(), suite.vers_dict(), "le soin et l’étourdissement n’invalident pas le chrono")


func test_le_soin_annonce_les_pv_vraiment_rendus() -> void:
	var p := _neuve()
	var baobo := p.ajouter_creature("baobo", 10, 0, "capture")
	verifier(p.choisir_aventuriers([baobo.uid, 2, 3]), "Baobo dans le trio")
	var soin: Dictionary = {}
	for f: Dictionary in p.competences.bonus(baobo).attaques:
		if f.effet == "soin":
			soin = f
	verifier(int(soin.get("valeur", 0)) > 1, "le rang de Baobo soigne plus d'un PV")
	var a := p.aventure
	a.depuis_dict({"niveau": 10, "niveau_debloque": 10, "vie": a.vie_max - 1,
		"charges": {"%d:%s" % [baobo.uid, soin.id]: soin.periode - 1}})
	var vues: Array[Dictionary] = []
	p.speciale_declenchee.connect(func(f: Dictionary) -> void: vues.append(f))
	var rendus := func(liste: Array) -> Array:
		return liste.filter(func(f: Dictionary) -> bool: return f.effet == "soin").map(
			func(f: Dictionary) -> int: return f.valeur)
	verifier_egal(rendus.call(p.avancer(a.secondes_par_coup, true).speciales), [1], "un seul PV manquait")
	verifier_egal(rendus.call(vues), [1], "le signal transmet le soin réel")


func test_passifs_de_combat_recolte_et_experience() -> void:
	var p := _neuve()
	var c := p.competences
	for mon: Dictionary in p.creatures:
		p.gagner_xp(mon, p.xp_pour_niveau(1) + p.xp_pour_niveau(2))
		c.reinitialiser(mon)
	var mineur := p.trouver(1)
	var fermier := p.trouver(2)
	var artisan := p.trouver(3)
	var mine: float = p.forces_aventure(mineur).mine
	var combat: float = p.forces_aventure(fermier).combat
	verifier(c.placer(mineur, "bouloche_p3") and c.placer(fermier, "patatou_p3"), "force et récolte")
	verifier(is_equal_approx(p.forces_aventure(mineur).mine, mine * 1.05), "récolte personnelle")
	verifier(is_equal_approx(p.forces_aventure(fermier).combat, combat * 1.04), "force personnelle")
	verifier(c.placer(mineur, "bouloche_p2") and c.placer(fermier, "patatou_p1"), "deux protections")
	verifier(c.placer(artisan, "bricolin_p2"), "XP personnelle")
	p.avancer(3, true)
	verifier_egal(p.aventure.vie, 93, "8 % de réduction sur une riposte de 8")
	p.avancer(3, true)
	verifier_egal([fermier.xp, artisan.xp], [0.2, 0.206], "les 3 % ne profitent qu’à leur porteur")


func test_gisement_suspendu_meme_charge_et_meme_gain_apres_relecture() -> void:
	var p := _neuve()
	var mon := p.ajouter_creature("escarwagon", 10, 0, "capture")
	verifier(p.choisir_aventuriers([mon.uid]), "un mineur seul")
	p.aventure.depuis_dict({"niveau_debloque": 10, "niveau": 10, "etape": 1})
	var speciales: Array = p.avancer(9, true).speciales
	var position := p.aventure.vers_dict()
	verifier_egal([speciales.size(), position.bonus_gisement, position.charges.size()], [1, 1, 1],
		"un bonus en attente de paiement et un nouveau coup compté")
	var suite := _relire(p)
	verifier(suite.aventure.choisir_carte(1), "détour")
	suite = _relire(suite)
	suite.aventure.reprendre_progression()
	var controle := suite.aventure.vers_dict()
	for cle: String in ["bonus_gisement", "charges", "restant", "plafond_gisement"]:
		verifier_egal(controle[cle], position[cle], cle)
	for i: int in 60:
		verifier_egal(suite.avancer(1, true), p.avancer(1, true), "mêmes déclenchements après suspension")
		if p.aventure.etape == 2:
			break
	verifier_egal(suite.aventure.etape, 2, "gisement terminé")
	verifier_egal(suite.ressources, p.ressources, "un seul paiement, incluant la prise avant le détour")


func test_bonus_sur_gisement_prevu_paye_et_accepte_au_carnet() -> void:
	var p := _neuve()
	for i: int in 3:
		p.ajouter_creature("escarwagon", 30, 0, "capture")
	verifier(p.choisir_aventuriers([4, 5, 6]), "trois mineurs de même espèce")
	for uid: int in p.aventuriers:
		verifier(p.choisir_priorite(uid, "recolte"), "priorité aux gisements")
	var avant := p.vers_dict()
	var prevu := p.prevoir_aventure()
	verifier_egal(p.prevoir_cartes().cartes[1].gains, prevu.gains, "les deux aperçus concordent")
	verifier_egal(p.vers_dict(), avant, "aucun point ou coup joué par l’aperçu")
	var a := p.aventure
	var base := a.butin(3, prevu.forces.ferme)
	var resultat := p.avancer(prevu.duree, true)
	var bonus := 0
	for attaque: Dictionary in resultat.speciales:
		if attaque.effet == "gisement":
			bonus += attaque.valeur
	verifier_egal([bonus, prevu.gains[3].obtenu], [30, base + 30], "un bonus par mineur")
	verifier_egal(a.dernier_gain.recolte_parcours, prevu.recolte_parcours, "prise totale prévue")
	# fix-ok: les résidents ajoutaient 0,335 unité de récolte pendant les 15 s du tour.
	var village := Partie._quantite(prevu.revenus.ferme * prevu.duree / 3600.0)
	verifier_egal(p.ressources.recolte, prevu.credite.recolte + village, "stock réellement crédité")
	verifier(prevu.recolte_parcours > 85, "record au-delà des deux gisements sans compétence")
	verifier_egal(_relire(p).aventure.carnet.carte(1).record_recolte, prevu.recolte_parcours, "record relu")
	var impossible := p.vers_dict()
	# Les gisements de 30 et 37 PV ne permettent pas 100 déclenchements à 10 unités.
	impossible.aventure.carnet.tricopaga.recolte = 1000
	p.depuis_dict(impossible)
	verifier_egal(p.aventure.carnet.carte(1).record_recolte, 0, "la cadence borne le record")


func test_metier_hors_ligne_et_rencontre_suspendue() -> void:
	var p := _neuve()
	p.gagner_xp(p.trouver(1), p.xp_pour_niveau(1) + p.xp_pour_niveau(2))
	p.avancer(3, true)
	var temoin := _relire(p)
	temoin.competences.reinitialiser(temoin.trouver(1))
	var avant := p.aventure.vers_dict()
	var normal := temoin.simuler_hors_ligne(60)
	var enrichi := p.simuler_hors_ligne(60)
	verifier(enrichi.gains.minerai > normal.gains.minerai, "le passif de métier produit pendant l’absence")
	verifier_egal(enrichi.gains.outils, normal.gains.outils, "aucun effet sur un autre poste")
	verifier_egal(p.aventure.vers_dict(), avant, "ni attaque, ni perte de charge hors ligne")


func test_dix_boss_sans_clic_et_revers_au_pic() -> void:
	var p := _neuve()
	var t := 0
	var attaques := 0
	var avant_pic := {}
	while t < 8 * 3600 and p.aventure.boss_vaincus.size() < 10:
		if avant_pic.is_empty() and p.aventure.niveau == 10:
			avant_pic = p.vers_dict().duplicate(true)
		attaques += p.avancer(1, true).speciales.size()
		t += 1
	verifier_egal(p.aventure.boss_vaincus.size(), 10, "dix boss sans clic")
	verifier(t > 3600 and attaques > 0, "campagne au-delà d'une heure avec attaques automatiques")
	# À la première arrivée, avant l'évolution de la fin de campagne.
	p.depuis_dict(avant_pic)
	for uid: int in p.aventuriers:
		p.choisir_priorite(uid, "recolte")
	var risque := p.prevoir_aventure()
	verifier(risque.defaite and risque.etape_echec >= 0, "le Pic reste risqué")
	p.avancer(p.aventure.repos + risque.gains[-1].seconde, true)
	verifier_egal([p.aventure.dernier_gain.defaite, p.aventure.dernier_gain.etape, p.aventure.niveau],
		[true, risque.etape_echec, 9], "repli réel à l'étape prévue")
	print("COMPÉTENCES 10 boss en ", t, " s sans clic, ", attaques, " attaques, repli au niveau ", p.aventure.niveau)
