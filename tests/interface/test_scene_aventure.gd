## La scène suit la partie réelle. Elle n'accorde ni capture, ni XP, ni temps.
extends "res://tests/cas_de_test.gd"

const DepartTrio := preload("res://tests/depart_trio.gd")
const Vue := preload("res://scripts/interface/aventure.gd")
const Langues := Vue.Langues
const Panneau := preload("res://scripts/interface/panneau.gd")
const TAILLE_VUE := Vector2(1200, 602)
const Paysage := Vue.Paysage


func _ouvrir(p: Vue.Partie) -> Vue:
	var v := Vue.new(p)
	v.theme = Vue.Style.theme()
	v.size = TAILLE_VUE
	(Engine.get_main_loop() as SceneTree).root.add_child(v)
	v.actualiser(true)
	return v


func _jusqu_au_repos(v: Vue) -> void:
	for i: int in 120:
		v.partie.avancer(1, true)
		v._process(1)
		if v.partie.aventure.repos > 0:
			return
	verifier(false, "repos jamais atteint")


func test_recu_du_premier_combat_en_aventure_et_expedition() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	for cas: Array in [[9200.0, true, 0.0, 1.0, "Minerai → +1 Maîtrise"],
			[9199.75, true, 0.25, 0.75, "+0,25 Minerai · +0,75 Maîtrise"],
			[11500.0, false, 0.0, 0.0, "Minerai · Stock plein"]]:
		var p := Vue.Partie.new()
		p.hasard.seed = 7
		DepartTrio.nouvelle(p)
		p.village.niveaux.mine = 2
		p.ressources.minerai = cas[0]
		p.activer_maitrise_auto(cas[1])
		for i: int in 60:
			p.avancer(1, true)
			if not p.aventure.dernier_gain.is_empty():
				break
		var g := p.aventure.dernier_gain
		verifier_egal([g.credite, g.maitrise], [cas[2], cas[3]], "répartition du butin")
		verifier_egal(p.carburant.verse, g.maitrise, "un seul versement en jeu")
		var avant := p.vers_dict()
		var collection := Panneau.Collection.new()
		collection.suivre(p)
		var panneau := Panneau.new()
		panneau.preparer(p, collection, Panneau.Reglages.new(), null)
		(Engine.get_main_loop() as SceneTree).root.add_child(panneau)
		var xp := " · " + Langues.texte("AVENTURE_XP", [g.xp])
		panneau.montrer_onglet(Panneau.Onglet.EXPEDITION, true)
		verifier_egal(panneau.aventure.gain, cas[4] + xp, "reçu Aventure")
		var cadre := Vue.CADRE_GAIN
		var echelle := TAILLE_VUE / Vue.REPERE
		var zone := Rect2(cadre.position * echelle, cadre.size * echelle)
		verifier(not zone.intersects(Panneau.Pancarte.CADRE), "reçu dégagé même quand une pancarte descend")
		panneau.montrer_onglet(Panneau.Onglet.EXPEDITION)
		var etiquette: Label = panneau.expedition._textes.gain
		var prefixe := "Reçu " if g.credite > 0 else ""
		verifier_egal(etiquette.text, prefixe + cas[4] + xp, "reçu Expédition")
		verifier(etiquette.get_minimum_size().x <= 309, "gain et XP dans la colonne Expédition")
		panneau.free()
		verifier_egal(p.vers_dict(), avant, "consulter les deux vues ne reverse ni gain, ni Maîtrise, ni XP")
	TranslationServer.set_locale(langue)


func test_compagnon_et_reprise() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("en")
	var p := Vue.Partie.new()
	p.hasard.seed = 13
	DepartTrio.nouvelle(p)
	var v := _ouvrir(p)
	verifier_egal(v.nom_carte, "Honey Mine", "nom dès la première rencontre")
	verifier_egal(v.etat, Vue.Etat.COMBAT, "première cible")
	verifier_egal(v._boss, "Knitpaca", "destination connue dès l'ouverture")
	var trio := p.aventuriers.duplicate()
	_jusqu_au_repos(v)
	verifier_egal(v.titre, "Caught Knitpaca!", "première prise")
	verifier_egal(v.etat, Vue.Etat.CAPTURE, "la jauge cède la place au souvenir")
	verifier_egal(v.specialite, "Crafter +40%", "souvenir du métier et de son avantage")
	verifier_egal(v.compagnon.uid, p.aventure.boss_vaincus.tricopaga, "l'exemplaire réellement recruté")
	verifier(v.compagnon.visible and not v.adversaire.visible, "un seul Mon rejoint le trio")
	var avant := p.vers_dict()
	var depart := v.compagnon.position
	verifier(depart.x > v.size.x * 0.8 and v.compagnon.scale.x < 0, "départ du socle du boss")
	v._process(0.61)
	verifier(v.compagnon.position.y < depart.y - 20 and v.compagnon.position.x < depart.x, "bond vers le trio")
	var en_vol := v.compagnon.position
	v.actualiser()
	verifier(v.compagnon.position.is_equal_approx(en_vol), "rafraîchir ne relance pas le saut")
	v._process(1.5)
	verifier(v.compagnon.position.x < 0.65 * v.size.x and v.compagnon.scale.x > 0, "la prise rejoint le trio")
	verifier_egal(p.aventuriers, trio, "le trio n'est pas remplacé")
	verifier_egal(p.vers_dict(), avant, "l'accueil ne touche pas à la partie")
	v.hide()
	verifier(not v.is_processing(), "horloge de la vue arrêtée hors champ")
	var t := v._paysage._t
	p.avancer(1, true)
	v._process(5)
	verifier_egal(v._paysage._t, t, "aucun mouvement caché")
	v.show()
	verifier(v.is_processing() and v._accueil == Vue.DUREE_ACCUEIL and v.degats == 0, "retour sans saut ni impact")
	verifier_egal(v._secondes_repos, p.aventure.repos, "le repos continue page masquée")
	verifier_egal(v.niveau, 1, "le décor suit le reçu")
	verifier_egal(p.aventure.niveau, 2, "le moteur a déjà choisi la suite")
	var relue := Vue.Partie.new()
	relue.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	var retour := _ouvrir(relue)
	verifier_egal([retour.etat, retour.specialite, retour.gain], [v.etat, v.specialite, v.gain], "souvenir relu")
	verifier_egal(retour._accueil, Vue.DUREE_ACCUEIL, "pas d'animation après rechargement")
	retour.free()
	var recu := v.gain
	p.avancer(p.aventure.repos, true)
	v._process(0.1)
	verifier_egal([v.nom_carte, v.etat, v.gain], ["Firefly Forge", Vue.Etat.COMBAT, recu], "enchaînement automatique")
	verifier(v.adversaire.visible and v.adversaire.scale.x < 0 and not v.compagnon.visible, "nouvel adversaire")
	verifier(p.aventure.rejouer(1), "retour au premier boss")
	v._process(0.1)
	_jusqu_au_repos(v)
	verifier_egal([v.etat, v.titre, v.specialite], [Vue.Etat.VICTOIRE, "Victory!", ""], "aucune seconde prise")
	verifier(not v.compagnon.visible and v.adversaire.visible, "le boss reste en face")
	v.free()
	TranslationServer.set_locale(langue)


func test_cinq_etapes_et_dix_paysages() -> void:
	var p := Vue.Partie.new()
	DepartTrio.nouvelle(p)
	var a := p.aventure
	var v := _ouvrir(p)
	var lieux := {}
	var etapes := {}
	# Observer chaque coup, y compris les replis. Dès la fin du repos,
	# le paysage suivant doit être installé avant le premier coup.
	var secondes := 0
	while secondes < 8 * 3600:
		if a.repos == 0:
			lieux[v._paysage.lieu] = true
			verifier_egal(v._paysage.lieu, a.niveaux[a.niveau - 1].nom, "paysage de la rencontre")
			if a.niveau == 1 and not etapes.has(a.etape):
				etapes[a.etape] = true
				var filon: bool = a.cible.type == "ressource"
				verifier_egal(v.etat, Vue.Etat.GISEMENT if filon else Vue.Etat.COMBAT, "étape %d" % a.etape)
				var visuel := v.gisement.texture if filon else v.adversaire.texture
				verifier(visuel != null and v._parcours[a.etape] == visuel, "repère de la vraie cible")
		if lieux.size() == a.niveaux.size():
			break
		var pas := a.repos if a.repos > 0 else a.secondes_par_coup
		p.avancer(pas, true)
		v._process(pas)
		secondes += pas
	verifier_egal([lieux.size(), etapes.size()], [10, 5], "les dix lieux et le premier trajet sans intervention")
	v.free()


func test_coup_final_hors_champ_et_repli() -> void:
	var p := Vue.Partie.new()
	DepartTrio.nouvelle(p)
	var v := _ouvrir(p)
	v.hide()
	_jusqu_au_repos(v)
	v.show()
	verifier(v.compagnon.visible and v.compagnon.scale.x > 0 and not v._coeurs.visible, "prise déjà passée")
	verifier_egal(v._accueil, Vue.DUREE_ACCUEIL, "pas de rattrapage")
	var uid: int = p.aventure.boss_vaincus.tricopaga
	verifier(p.choisir_aventuriers([1, uid, 3]), "le compagnon entre dans le trio")
	v._process(0.1)
	verifier(v.equipe[1].uid == uid and not v.compagnon.visible and not v._socles[3].visible, "aucun doublon pendant le repos")
	var mon := v.equipe[1]
	var hauteur: float = Vue._proportions[mon.texture.resource_path].y * mon.scale.y * Vue.Creature.HAUTEUR_IMAGE
	verifier(mon.position.y - hauteur > Vue.CADRE_NIVEAU.end.y * v.size.y / Vue.REPERE.y, "tête dégagée sous le trajet")
	verifier(p.choisir_aventuriers([1]), "équipe réduite")
	p.aventure.depuis_dict({"niveau_debloque": 10, "niveau": 10, "etape": 4, "id_rencontre": 200})
	v.actualiser(true)
	_jusqu_au_repos(v)
	verifier_egal([v.etat, v.niveau, p.aventure.niveau], [Vue.Etat.REVERS, 10, 9], "repli sur une autre carte")
	verifier(v.restant > 0 and v.specialite.is_empty() and not v.gain.contains("+"), "aucun faux gain")
	v.free()


func _verifier_socles(v: Vue) -> void:
	for i: int in v._socles.size():
		var sol := v._socles[i].get_rect()
		verifier(Rect2(Vector2.ZERO, v.size).encloses(sol), "socle %d dans le paysage" % i)
		var mon := v.equipe[i] if i < 3 else (v.compagnon if v.compagnon.visible else v.adversaire)
		verifier(absf(mon.position.x - sol.get_center().x) < 1 and sol.has_point(mon.position), "pied sur le socle %d" % i)
		var echelle := v.size / Vue.REPERE
		for carte: Rect2 in [Vue.CADRE_NIVEAU, Vue.CADRE_CIBLE, Vue.CADRE_EQUIPE, Vue.CADRE_CARNET, Vue.CADRE_GAIN]:
			verifier(not sol.intersects(Rect2(carte.position * echelle, carte.size * echelle)), "socle %d dégagé de %s" % [i, carte])
	verifier(v._socles[0].get_rect().end.x < v._socles[3].position.x, "les deux socles au premier plan restent distincts")


func test_socles_et_langues() -> void:
	var langue := TranslationServer.get_locale()
	var p := Vue.Partie.new()
	DepartTrio.nouvelle(p)
	var v := _ouvrir(p)
	for largeur: int in [760, 960, 1200, 1440]:
		v.size = Vector2(largeur, roundi(largeur * Vue.REPERE.y / Vue.REPERE.x))
		_verifier_socles(v)
	_jusqu_au_repos(v)
	v._process(2)
	var titres := {"fr": "Mine de miel", "en": "Honey Mine", "zh_CN": "蜂蜜矿场"}
	var metiers := {"fr": "Artisan +40%", "en": "Crafter +40%", "zh_CN": "工匠 +40%"}
	for code: String in Langues.CODES:
		Langues.choisir(code)
		v.actualiser()
		verifier_egal([v.nom_carte, v.specialite], [titres[code], metiers[code]], "carte et spécialité en " + code)
		verifier(v._taille(v.titre, 268, 23, v._titres) >= 18 and v._taille(v._repos, 260, 14) >= 13, "titres lisibles en " + code)
		for largeur: int in [760, 960, 1200, 1440]:
			v.size = Vector2(largeur, roundi(largeur * Vue.REPERE.y / Vue.REPERE.x))
			_verifier_socles(v)
			var cadre := v.carnet.get_global_rect()
			verifier(v.get_global_rect().encloses(cadre), "%s · carnet entier à %d px : %s" % [code, largeur, cadre])
			verifier(cadre.position.x >= Vue.CADRE_GAIN.end.x * v.size.x / Vue.REPERE.x, "le carnet ne recouvre pas le reçu")
			for ligne: Label in [v.ligne_carnet, v.ligne_objectif]:
				var corps := ligne.get_theme_font_size("font_size")
				verifier(corps >= 12 and ligne.get_minimum_size().x <= ligne.size.x + 1, "%s · %s lisible (%d px)" % [code, ligne.text, corps])
	v.free()
	TranslationServer.set_locale(langue)


## Chaque carte a son dessin (outils-art/paysages.py), aux cotes de la page, et le décor couvre tout cadre sans se déformer.
func test_dix_decors_dessines() -> void:
	var p := Vue.Partie.new()
	DepartTrio.nouvelle(p)
	var images := {}
	var decor := Paysage.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(decor)
	for carte: Dictionary in p.aventure.niveaux:
		verifier(Paysage.LIEUX.has(carte.nom), "décor de " + carte.nom)
		for taille: Vector2 in [Vector2(1200, 602), Vector2(592, 190), Vector2(1000, 460)]:
			decor.size = taille
			decor.ouvrir(carte.nom)
			images[decor._decor.texture.resource_path] = true
			var cotes := decor._decor.texture.get_size()
			verifier(cotes.x >= Paysage.CADRE.x and absf(cotes.aspect() / Paysage.CADRE.aspect() - 1) < 0.005,
				"net et sans déformation : " + decor._decor.texture.resource_path)
			for i: int in 2:
				var voisin := decor._voisins[i]
				verifier(voisin.flip_h and voisin.texture == decor._decor.texture and voisin.size == Paysage.CADRE
					and voisin.position == Vector2(Paysage.CADRE.x * (2 * i - 1), 0), "bord prolongé en miroir : " + carte.nom)
			verifier(decor._scene.scale.x == decor._scene.scale.y and Rect2(decor._scene.position, decor._scene.size * decor._scene.scale)
				.grow(0.1).encloses(Rect2(Vector2.ZERO, taille)), "%s couvre %s" % [carte.nom, taille])
	verifier_egal(images.size(), 10, "dix dessins différents")
	decor.free()
