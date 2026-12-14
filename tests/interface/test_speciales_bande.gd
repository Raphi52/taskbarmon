## La scène réelle reçoit les attaques de Partie, sans clic et sans avancer sa propre horloge.
extends "res://tests/cas_de_test.gd"

const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Vue := preload("res://scripts/jeu/affichage_aventure.gd")


func _trio(largeur: int) -> Essai:
	var essai := Essai.new()
	essai._monter_neuve()
	var p := essai.jeu.partie
	var chef := p.ajouter_creature("baobo", 10, 0, "capture")
	verifier_egal(chef.stade, 2, "les deux attaques sont disponibles")
	verifier(p.choisir_aventuriers([chef.uid, 2, 3]), "Baobo devant")
	# Laisser l'ennemi debout pour comparer les trois coups sur la même cible.
	verifier(p.choisir_priorite(chef.uid, Vue.Partie.Aventure.RECOLTE), "Baobo récolteur")
	p.aventure.depuis_dict({"niveau_debloque": 10, "niveau": 10})
	if largeur == 1920:
		# fix-ok: Essai._vue pose 48 px de haut, ce qui active le mode compact même à 1920 px.
		essai.ui.reglages.vue = "grand"
		essai.bande.poser(Rect2i(0, 0, largeur, Vue.Bande.HAUTEUR))
	else:
		essai._vue("aventure", largeur)
	essai.jeu._process(0.0)
	return essai


func test_bond_sur_les_deux_speciales_et_partie_inchangee() -> void:
	for largeur: int in [320, 365, 1920]:
		var essai := _trio(largeur)
		var jeu := essai.jeu
		var vue := jeu.affichage
		verifier_egal(vue.compacte, largeur != 1920, "hauteur de la bande")
		var p := jeu.partie
		var temoin := Vue.Partie.new()
		temoin.depuis_dict(p.vers_dict())
		temoin.hasard.state = p.hasard.state
		var chef: Vue.CreatureJeu = vue.heros[p.aventuriers[0]]
		var fond := PackedVector2Array()
		var ordinaire := 0.0
		for coup: String in ["", "baobo_a1", "baobo_a2"]:
			var evenements := []
			var bond := 0.0
			for i: int in 15:
				var delta := 0.05 if i > 0 else p.aventure.secondes_par_coup - p.fraction_seconde
				jeu._process(delta)
				evenements.append_array(temoin.avancer(delta, true).speciales)
				if fond.is_empty():
					fond = vue._verger.uv
				verifier(vue._verger.uv == fond and vue._marche == 0, "décor immobile pendant le coup")
				var h := Vue.CreatureJeu.HAUTEUR_IMAGE
				var corps := chef.transform * Rect2(-h / 2, -h, h, h)
				bond = maxf(bond, vue.position.y + vue._point.y - corps.end.y)
			var ids := evenements.map(func(f: Dictionary) -> String: return f.id)
			verifier_egal(ids, [] if coup.is_empty() else [coup], "coup réel")
			if coup.is_empty():
				ordinaire = bond
				verifier(vue._speciales.is_empty(), "le premier coup reste ordinaire")
			else:
				verifier(bond > ordinaire + 3, "%d px, %s : bond distinct du coup normal" % [largeur, coup])
				verifier_egal(vue._speciales.get(chef.uid), evenements, "le bon Mon joue son attaque")
				verifier_egal(vue._etourdi, coup == "baobo_a2", "les étoiles suivent l'étourdissement")
			jeu._process(0.2)
			temoin.avancer(0.2, true)
			verifier(vue._speciales.is_empty() and not vue._etourdi, "tout est fini avant une seconde")
			verifier_egal(p.vers_dict(), temoin.vers_dict(), "mêmes PV, compétences, stocks et horloges")
		essai._demonter()
		echecs.append_array(essai.echecs)


func test_les_vingt_attaques_sur_leur_cible_et_sortie_avant_la_marche() -> void:
	var essai := Essai.new()
	essai._monter_neuve()
	essai._vue("aventure", 320)
	var jeu := essai.jeu
	var vue := jeu.affichage
	var p := jeu.partie
	var annonces := []
	p.speciale_declenchee.connect(func(f: Dictionary) -> void: annonces.append(f.id))
	for espece: String in p.especes:
		var mon := p.ajouter_creature(espece, 10, 0, "capture")
		verifier(p.choisir_aventuriers([mon.uid, 2, 3]), espece)
		for f: Dictionary in p.competences.bonus(mon).attaques:
			# Reprise juste avant un vrai dernier coup, avec seulement cette attaque prête.
			var charges := {"%d:%s" % [mon.uid, f.id]: f.periode - 1}
			p.aventure.depuis_dict({"niveau": 10, "niveau_debloque": 10, "restant": 1,
				"etape": 1 if f.effet == "gisement" else 0, "charges": charges, "vie": 99})
			jeu._process(0.0)
			jeu._process(p.aventure.secondes_par_coup - p.fraction_seconde)
			var effets: Array = vue._speciales.get(mon.uid, [])
			verifier_egal(effets.map(func(a: Dictionary) -> String: return a.id), [f.id], "geste sur la cible sortante")
			verifier(vue._sortant != null and vue._recolte == (f.effet == "gisement"), f.id)
			if f.effet == "soin" and not effets.is_empty():
				verifier_egal(effets[0].valeur, 1, "seul le PV manquant est annoncé")
			jeu._process(0.6)
			verifier(vue._marche > 0 and vue._speciales.is_empty() and not vue._etourdi, "fin avant la marche " + f.id)
	verifier_egal(annonces.size(), 20, "deux attaques par espèce")
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_attaques_simultanees_du_meme_mon_et_de_son_voisin() -> void:
	var essai := _trio(320)
	var jeu := essai.jeu
	var p := jeu.partie
	var vue := jeu.affichage
	var uid := p.aventuriers[0]
	p.gagner_xp(p.trouver(3), p.xp_pour_niveau(1))
	var charges := {"%d:baobo_a1" % uid: 1, "%d:baobo_a2" % uid: 2, "3:bricolin_a1": 3}
	p.aventure.depuis_dict({"niveau": 10, "niveau_debloque": 10, "charges": charges, "vie": 70})
	jeu._process(0.0)
	jeu._process(p.aventure.secondes_par_coup)
	verifier_egal(vue._speciales.get(uid, []).size(), 2, "les deux gestes du chef")
	verifier_egal(vue._speciales.get(3, []).size(), 1, "le geste de Bricolin au même coup")
	verifier(not vue._etourdi, "le soin passe en premier")
	jeu._process(0.45)
	verifier(vue._etourdi, "la seconde attaque n'est pas écrasée par le soin")
	essai._vue("village", 320)
	essai._vue("aventure", 320)
	verifier(vue._speciales.is_empty() and not vue._etourdi, "aucun effet rejoué à la réouverture")
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_aucune_speciale_en_prevision_hors_ligne_ou_bande_cachee() -> void:
	var essai := _trio(365)
	var jeu := essai.jeu
	var p := jeu.partie
	var vue := jeu.affichage
	p.prevoir_aventure()
	p.avancer(12, false)
	verifier(vue._annonces.is_empty() and vue._speciales.is_empty(), "aucun effet en prévision ou pendant l'absence")
	var coups := []
	p.speciale_declenchee.connect(func(f: Dictionary) -> void: coups.append(f.id))
	essai._vue("village", 365)
	jeu._process(2 * p.aventure.secondes_par_coup)
	verifier_egal(coups, ["baobo_a1"], "le combat continue hors écran")
	verifier(vue._annonces.is_empty() and vue._speciales.is_empty(), "aucun mouvement caché")
	essai._vue("aventure", 365)
	jeu._process(0.1)
	verifier(vue._speciales.is_empty(), "aucun rattrapage")
	essai._demonter()
	echecs.append_array(essai.echecs)
