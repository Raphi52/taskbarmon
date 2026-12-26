## La scène du combat : elle montre le coup du moteur, sans rien compter, sans rien couvrir, et se tait quand on ne la voit pas.
extends "res://tests/cas_de_test.gd"

const Apercu := preload("res://tests/interface/apercu_combat.gd")
const Vue := Apercu.Vue
const Choregraphie := Apercu.Choregraphie
const Langues := Vue.Langues
const Panneau := preload("res://scripts/interface/panneau.gd")
const PAS := 1.0 / 30.0


func _ouvrir(places: int, carte := 3) -> Vue:
	Langues.charger_traductions()
	var v := Vue.new(Apercu.partie_de(places, false, carte))
	v.theme = Vue.Style.theme()
	v.size = Vue.REPERE
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	v.set_process(false)
	v.actualiser(true)
	return v


func _avancer(v: Vue) -> void:
	v.partie.avancer(PAS, true)
	v._process(PAS)


func test_un_seul_mon_frappe_a_chaque_coup_et_chacun_a_son_tour() -> void:
	for places: int in [1, 2, 3]:
		var v := _ouvrir(places)
		var elans := {}
		var porteurs := {}
		var recus := [0]
		v.partie.coup_porte.connect(func(c: Dictionary) -> void:
			recus[0] += 1
			porteurs[c.porteur] = porteurs.get(c.porteur, 0) + 1)
		for i: int in 90 * 30:
			_avancer(v)
			var en_avant: Array[int] = []
			for acteur: Vue.Combat.Acteur in v.combat.equipe.values():
				if absf(acteur.mon.position.x - v.combat.secousse().x - acteur.pied.x) > 45:
					en_avant.append(acteur.mon.uid)
					elans[acteur.mon.uid] = true
			verifier(en_avant.size() <= 1, "%d places : un seul Mon quitte sa place, vu %s" % [places, en_avant])
			if en_avant.size() == 1 and v.combat.apres < 0.2:
				verifier_egal(en_avant[0], v.combat.coup.porteur, "celui qui s'élance porte le coup")
		verifier(recus[0] > 15, "des coups ont été portés")
		verifier_egal(elans.size(), places, "chaque Mon s'élance")
		verifier_egal(porteurs.size(), places, "chaque Mon porte des coups")
		v.free()


func test_le_flash_precede_la_speciale_et_finit_avant_l_impact() -> void:
	var v := _ouvrir(3)
	var debuts := 0
	var vus := {}
	var visible_avant := false
	for i: int in 240 * 30:
		_avancer(v)
		var f := v.combat.flash
		if f.visible and not visible_avant:
			debuts += 1
			vus["boss" if f._boss else "equipe"] = true
			verifier(f._attaque != "" and f._nom != "", "le Mon et son attaque sont nommés")
			if not f._boss:
				var annonce: Dictionary = v.combat.suite[0]
				verifier_egal(f._attaque, v.combat.nom_attaque(v.partie.trouver(annonce.porteur).espece, annonce.speciale.id), "bonne attaque")
		if f.visible and not f._boss:
			verifier(v.combat.avant > 0.2, "la bande est partie avant le contact")
		visible_avant = f.visible
	verifier(debuts >= 6, "des flashs ont eu lieu : %d" % debuts)
	verifier(vus.has("equipe") and vus.has("boss"), "l'équipe et le boss ont chacun le leur : %s" % [vus])
	v.free()


func test_le_reglage_coupe_flashs_secousses_et_obscurite() -> void:
	var secousses := [0, 0]
	var traces: Array[Dictionary] = []
	for actif: int in 2:
		var v := _ouvrir(3)
		v.combat.flashs = actif == 1
		for i: int in 200 * 30:
			_avancer(v)
			if v._paysage.secousse != Vector2.ZERO:
				secousses[actif] += 1
			if actif == 0:
				verifier(not v.combat.flash.visible and not v.combat._eclair.visible, "aucun flash")
				verifier(v.combat.obscurite() == 0.0 and v._paysage.modulate == Color.WHITE, "aucune obscurité")
		traces.append(v.partie.vers_dict())
		v.free()
	verifier_egal(secousses[0], 0, "aucune secousse sans le réglage")
	verifier(secousses[1] > 0, "des secousses avec")
	verifier_egal(traces[0], traces[1], "le réglage ne change rien à la partie")


func test_reglage_garde_et_traduit() -> void:
	var langue := TranslationServer.get_locale()
	var chemin := "user://tests/reglages-flashs.cfg"
	var r := Panneau.Reglages.new()
	verifier(r.flashs, "actif au départ")
	r.flashs = false
	verifier(r.enregistrer(chemin), "réglage écrit")
	var relu := Panneau.Reglages.new()
	relu.charger(chemin)
	verifier(not relu.flashs, "réglage relu")
	DirAccess.remove_absolute(chemin)
	var p := Vue.Partie.new()
	p.nouvelle()
	var collection := Panneau.Collection.new()
	collection.suivre(p)
	var panneau := Panneau.new()
	panneau.preparer(p, collection, relu, null)
	(Engine.get_main_loop() as SceneTree).root.add_child(panneau)
	verifier(not panneau.aventure.combat.flashs, "la page Aventure suit le réglage relu")
	var emis: Array[String] = []
	panneau.reglage_change.connect(func(cle: String) -> void: emis.append(cle))
	panneau.montrer_onglet(Panneau.Onglet.REGLAGES)
	verifier(not panneau._case_flashs.button_pressed, "l'interrupteur montre le réglage")
	panneau._case_flashs.button_pressed = true
	verifier(relu.flashs and panneau.aventure.combat.flashs, "un clic rallume les flashs")
	verifier_egal(emis, ["flashs"] as Array[String], "le changement s'enregistre")
	for paire: Array in [["en", "Flashes and shakes"], ["fr", "Flashs et secousses"], ["zh_CN", "闪光与震动"]]:
		Langues.choisir(paire[0])
		panneau.rafraichir()
		verifier_egal(panneau._case_flashs.text, paire[1], "texte en " + paire[0])
	panneau.free()
	TranslationServer.set_locale(langue)


## Ce qu'occupe vraiment un Mon à l'écran, respiration et sautillement compris.
func _silhouette(a: Vue.Combat.Acteur) -> Rect2:
	var haut := a.mon.scale.y * Vue.Creature.HAUTEUR_IMAGE
	var large := absf(a.mon.scale.x) * Vue.Creature.HAUTEUR_IMAGE
	return Rect2(a.mon.position.x - a.contenu.size.x * large * 0.5, a.mon.position.y - haut * (1.0 - a.contenu.position.y),
		a.contenu.size.x * large, a.contenu.size.y * haut)


func test_personne_ne_se_chevauche() -> void:
	for places: int in [1, 2, 3]:
		for boss: bool in [false, true]:
			var v := _ouvrir(places)
			v.partie.aventure.depuis_dict({"niveau_debloque": 3, "niveau": 3, "etape": 4 if boss else 0, "id_rencontre": 9})
			v.actualiser(true)
			var especes: Array = v.partie.especes.keys()
			for n: int in especes.size():
				for i: int in places:
					v.partie.creatures[i].espece = especes[(n + 7 * i) % especes.size()]
					v.partie.creatures[i].stade = 1 + (n + i) % 2
				v.actualiser(true)
				v._habiller(v.adversaire, especes[n], {})
				for instant: int in 6:
					v._temps = 1.17 * instant
					v._animer()
					var cadres := {"itinéraire": Vue.CADRE_NIVEAU, "équipe": Vue.CADRE_EQUIPE, "carnet": Vue.CADRE_CARNET, "gain": Vue.CADRE_GAIN,
						"ordre": Rect2(Vue.Combat.ORDRE, Vue.Combat.Ordre.CADRE.size), "vie de la cible": v.cadre_adversaire(),
						"boutons": Rect2(1098, 14, 88, 36)}
					for i: int in v._acteurs.size():
						if v._acteurs[i].cote > 0.0:
							cadres["Mon %d" % i] = _silhouette(v._acteurs[i])
							if i < places:
								cadres["repère %d" % i] = Rect2(v._acteurs[i].haut() - Vector2(62, Vue.MARGE_REPERE + 34), Vector2(124, 34))
					var noms: Array = cadres.keys()
					for x: int in noms.size():
						for y: int in range(x + 1, noms.size()):
							if (cadres[noms[x]] as Rect2).grow(-1).intersects(cadres[noms[y]]):
								verifier(false, "%d places, %s : %s couvre %s" % [places, especes[n], noms[x], noms[y]])
			verifier(true, "")
			v.free()


func test_page_cachee_rien_ne_bouge_et_rien_ne_se_rattrape() -> void:
	var v := _ouvrir(3)
	for i: int in 100:
		_avancer(v)
	v.hide()
	var temps := v._temps
	var coup := v.combat.coup
	var place := v.equipe[0].position
	var avant := v.partie.aventure.id_rencontre
	for i: int in 60 * 30:
		_avancer(v)
	verifier(not v.is_processing(), "horloge arrêtée")
	verifier(v._temps == temps and v.equipe[0].position == place and v.combat.coup == coup, "la scène n'a pas bougé")
	verifier(v.partie.aventure.id_rencontre > avant, "le combat a continué")
	v.show()
	verifier(v.combat.coup.is_empty() and not v.combat.flash.visible and v.degats == 0, "aucun coup rattrapé au retour")
	v.free()


func test_la_vie_attend_la_riposte_sans_toucher_la_partie() -> void:
	var v := _ouvrir(3)
	var vues := 0
	for i: int in 120 * 30:
		_avancer(v)
		if v.combat.vie_en_attente() > 0:
			vues += 1
			verifier_egal(v.vie, v.partie.aventure.vie if v.partie.aventure.repos == 0 else v.vie, "la vraie vie reste celle du moteur")
		verifier(v.combat.vie_en_attente() == 0 or v.combat.apres < v.combat.instant_riposte(), "la jauge baisse à l'impact")
	verifier(vues > 0, "des ripostes ont été vues")
	v.free()
