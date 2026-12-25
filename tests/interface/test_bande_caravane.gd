## Même scène et réglages isolés que les tests de gestes de la bande.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Creature := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")


func test_le_trio_evolue_reste_sous_les_legendes_et_dans_le_verger() -> void:
	var essai := Essai.new()
	essai._monter()
	var jeu := essai.jeu
	var p := jeu.partie
	var equipe: Array[int] = []
	for duo: Array in [["patatou", 0], ["tricopaga", 2], ["ornisoc", 1]]:
		equipe.append(p.ajouter_creature(duo[0], 15, duo[1], "capture").uid)
	verifier(p.choisir_aventuriers(equipe), "les trois exemplaires distincts")
	var vue := jeu.affichage
	for largeur: int in [320, 349, 365, 480, 818]:
		for mode: String in ["aventure", "deux"]:
			essai._vue(mode, largeur)
			for message: bool in [true, false]:
				vue.bandeau = message
				vue.animer(0.1)
				var droite := vue.adversaire.global_position.x
				for uid: int in equipe:
					var v: Creature = vue.heros[uid]
					var haut := v.position.y - vue.position.y - Creature.HAUTEUR_IMAGE * v.scale.y
					verifier(haut >= (18 if message else 15), "%s %d corps sous la légende" % [mode, largeur])
					verifier(droite - v.position.x >= 24 and v.intervalle_clic().x >= vue.position.x,
						"%s %d places distinctes, sans empiéter sur la poignée" % [mode, largeur])
					droite = v.position.x
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_impact_mesure_dernier_gain_et_rejeu_sans_chiffre_fantome() -> void:
	var essai := Essai.new()
	essai._monter()
	var jeu := essai.jeu
	var vue := jeu.affichage
	var a := jeu.partie.aventure
	jeu._process(a.repos)
	verifier(a.rejouer(2), "reprise après le premier boss")
	vue.animer(0)
	verifier(a.dernier_gain.is_empty() and vue._degats == 0, "pas de reçu ou de coup au départ")
	var types := {}
	var langue := TranslationServer.get_locale()
	for seconde: int in 300:
		var avant := a.restant
		var rencontre := a.id_rencontre
		var type: String = a.cible.type
		jeu._process(1)
		if a.id_rencontre == rencontre:
			verifier_egal(vue._degats, avant - a.restant, "seule la baisse réelle de résistance s'affiche")
			continue
		var gain := a.dernier_gain
		types[type] = true
		verifier_egal(vue._degats, avant - int(gain.restant), "coup final limité au reste de la cible")
		verifier_egal(gain.id_rencontre, rencontre, "reçu de l'étape achevée")
		for code: String in Langues.CODES:
			Langues.choisir(code)
			var xp := Langues.texte("AVENTURE_XP", [gain.xp])
			var credit := Langues.gain(jeu.partie.ressource_du_poste(gain.poste), gain.credite)
			for place: int in [106, 170]:
				var ligne := vue._texte_gain(gain, place)
				var seconde_ligne := vue._xp_a_part(gain, ligne)
				verifier(ligne.begins_with(credit), code + " ressource créditée, même quand la cible change")
				verifier_egal((ligne + seconde_ligne).count(xp), 1, code + " une seule expérience")
		if a.repos > 0:
			break
	TranslationServer.set_locale(langue)
	verifier_egal(types.size(), 3, "combat, récolte et boss")
	verifier(a.repos > 0 and not a.dernier_gain.defaite, "victoire en jeu")
	vue.reveler(a.dernier_gain.espece, 2, false)
	verifier(vue.revelation.visible and not vue.adversaire.visible, "portrait rare sans superposition")
	vue.animer(5)
	verifier(not vue.revelation.visible and vue.adversaire.visible, "retour au bilan")
	jeu._sur_sauvage_apparue({"espece": "ornisoc", "niveau": 3})
	essai._vue("aventure", 320)
	var niveau := a.niveau
	essai._clic(vue.position + vue._bouton().get_center())
	verifier_egal(a.niveau, niveau - 1, "l'alerte laisse le rejeu accessible")
	verifier_egal(vue._degats, 0, "pas de coup au changement de carte")
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_recu_du_stock_presque_plein_identique_au_direct() -> void:
	var essai := Essai.new()
	essai._monter()
	var langue := TranslationServer.get_locale()
	var p := essai.jeu.partie
	DepartTrio.nouvelle(p)
	p.ressources.minerai = p.reglages.plafond_stock - 1.25
	p.avancer(12.0, true)
	var gain := p.aventure.dernier_gain
	verifier_egal([gain.credite, gain.quantite], [0.25, 1], "le compteur franchit une unité pour un quart reçu")
	var vue := essai.jeu.affichage
	var recus := {"fr": "Reçu +0,25 Minerai", "en": "Got +0.25 Ore", "zh_CN": "已得 +0.25 矿石"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		var xp := Langues.texte("AVENTURE_XP", [gain.xp])
		var attendu: String = recus[code] + " · " + xp
		for largeur: int in [320, 365]:
			essai._vue("aventure", largeur)
			var ligne := vue._texte_gain(gain, vue.largeur - vue._terrain - 6)
			var suite := vue._xp_a_part(gain, ligne)
			var recu := ligne if suite.is_empty() else ligne + " · " + suite
			verifier_egal(recu, attendu, "%s bande %d px" % [code, largeur])
		essai._clic(essai.ui.centre_du_bouton())
		var panneau := essai.ui.panneau()
		var direct := panneau.aventure.gain
		verifier_egal(direct, Langues.texte("AVENTURE_BUTIN", [Langues.nombre(0.25), Langues.ressource("minerai")]) + " · " + xp,
			code + " crédit exact en direct")
		panneau._boutons_onglets[panneau.Onglet.EXPEDITION].pressed.emit()
		verifier_egal(panneau.expedition._textes.gain.text, attendu, code + " reçu dans Expédition")
		essai.ui.fermer_panneau()
	TranslationServer.set_locale(langue)
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_les_postes_illustres_restent_recoltables_a_cote_des_residents() -> void:
	var essai := Essai.new()
	essai._monter()
	var jeu := essai.jeu
	verifier(jeu.partie.choisir_aventuriers([3]), "retour de deux travailleurs")
	essai._vue("deux", 320)
	var v := jeu.visuel(1)
	var centre := jeu.centre_du_poste("mine")
	var x := centre - jeu._demi_poste() + jeu._place_batiment(1) * 0.5
	essai._clic(Vector2(x, 35))
	verifier(jeu._derniers_coups.has("pmine") and not jeu._derniers_coups.has("c1"), "clic sur la mine")
	essai._clic(v.position - Vector2(0, 7))
	verifier(jeu._derniers_coups.has("c1"), "caresse sur son résident")
	essai._demonter()
	echecs.append_array(essai.echecs)
