## La vraie scène de la bande, sur une partie et des réglages jetables.
extends "res://tests/cas_de_test.gd"

const Essai := preload("res://tests/interface/test_bande_compacte.gd")
const Bande := preload("res://scripts/bande.gd")
const Mon := preload("res://scripts/jeu/creature_jeu.gd")


func _peupler() -> Essai:
	var essai := Essai.new()
	essai._monter_neuve()
	var p := essai.jeu.partie
	for id: String in ["capioche", "patatou", "bricolin", "poelpe"]:
		var c := p.ajouter_creature(id, 1, 0, "capture")
		verifier(p.deplacer(c.uid, p.metier(c)), "affectation de " + id)
	return essai


func test_les_travailleurs_restent_dans_leur_poste_sous_le_stock() -> void:
	var essai := _peupler()
	var jeu := essai.jeu
	for largeur: int in [320, 365]:
		for mode: String in ["village", "deux"]:
			essai._vue(mode, largeur)
			var cadres := jeu.cadres_stocks()
			verifier_egal(cadres.size(), 4, "quatre stocks")
			for i: int in 4:
				var poste: String = jeu.partie.postes()[i].id
				var mon := jeu.visuel(4 + i)
				var cas := "%s %s %d" % [poste, mode, largeur]
				verifier(mon != null and mon.is_visible_in_tree() and jeu.partie.trouver(mon.uid).poste == poste, cas)
				if mon == null:
					continue
				for extremite: float in [mon.x_min, mon.x_max]:
					mon.position.x = extremite
					var clic := mon.intervalle_clic()
					var haut := mon.position.y - (Mon.HAUTEUR_IMAGE * 1.08 + Mon.HAUTEUR_REBOND) * mon.scale.y
					verifier(haut >= cadres[i].end.y + 1, cas + " même en plein pas sous le compteur")
					verifier(clic.x >= cadres[i].position.x - 1 and clic.y <= cadres[i].end.x + 1,
						cas + " caresse sans déborder sur le voisin")
					verifier(essai.ui.creature_sous(mon.position - Vector2(0, 7)) == mon, cas + " bon résident")
			for uid: int in jeu.partie.aventuriers:
				verifier(jeu.visuel(uid) == null, "aucun aventurier doublé au village")
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_chemin_des_quatre_seuils_a_la_couveuse_et_postes_partages() -> void:
	var essai := _peupler()
	var jeu := essai.jeu
	var decor := jeu._verger
	for largeur: int in [320, 365]:
		essai._vue("village", largeur)
		var chemin := decor.chemin
		var cadres := jeu.cadres_stocks()
		verifier(decor.is_visible_in_tree() and not decor.is_processing(), "décor fixe")
		verifier_egal(decor.facades.size(), 4, "quatre façades")
		verifier(jeu.cadre_couveuse().has_point(chemin[-1]), "arrivée sous la couveuse")
		var precedent := chemin[0]
		for point: Vector2 in chemin:
			verifier(point.x >= precedent.x and point.y + 4 <= Bande.LIGNE, "sentier continu dans la première ligne")
			precedent = point
		var sols := {}
		for i: int in 4:
			var id: String = jeu.partie.postes()[i].id
			var facade := decor.facades[id]
			var mon := jeu.visuel(4 + i)
			sols[facade.end.y] = true
			verifier(Bande.cadre_jeu(largeur).encloses(facade) and not cadres[i].grow(1).intersects(facade),
				id + " entre le stock et le chemin")
			var seuil := false
			var pieds := false
			for point: Vector2 in chemin:
				seuil = seuil or (facade.has_point(point) and facade.end.y - point.y < 3)
				pieds = pieds or (point.distance_to(mon.position) <= 6)
			verifier(seuil and pieds, id + " relié par la porte et sous le résident")
		verifier(sols.size() >= 3, "la mine en hauteur, plusieurs plans de sol")
		essai._vue("deux", largeur)
		verifier_egal(decor.chemin, chemin, "même village sur deux lignes")
	var facades := decor.facades.duplicate()
	verifier(jeu.partie.deplacer(4, "atelier"), "deux Mons à l'atelier")
	for i: int in 30:
		jeu.visuel(4)._process(1.0 / 15)
		jeu.visuel(6)._process(1.0 / 15)
	verifier(jeu.visuel(4).intervalle_clic().y < jeu.visuel(6).intervalle_clic().x, "deux caresses distinctes")
	verifier_egal(decor.facades, facades, "la mine vide et l'atelier occupé gardent leurs façades")
	verifier(jeu.partie.deplacer(4, "reserve") and jeu.visuel(4) == null, "pas de figurant à la place du Mon retiré")
	essai.ui.reglages.vue = "grand"
	essai.bande.poser(Rect2i(0, 0, 1280, Bande.HAUTEUR))
	verifier(not decor.is_visible_in_tree() and jeu.visuel(6).position.y == Bande.SOL, "grand format sans décor continu")
	essai._demonter()
	echecs.append_array(essai.echecs)


func test_trois_silhouettes_et_trois_caresses_sous_le_toit_recoltable() -> void:
	for largeur: int in [320, 365]:
		for mode: String in ["village", "deux"]:
			var essai := _peupler()
			var jeu := essai.jeu
			var p := jeu.partie
			var cas := "%s %d · " % [mode, largeur]
			essai._vue(mode, largeur)
			var facade_seul := jeu._verger.facades.atelier
			verifier(p.deplacer(4, "atelier") and p.deplacer(5, "atelier"), "trois travailleurs")
			for i: int in 30:
				for uid: int in [4, 5, 6]:
					jeu.visuel(uid)._process(1.0 / 15)
			for uid: int in [4, 5, 6]:
				var mon := jeu.visuel(uid)
				var sur_chemin := false
				for point: Vector2 in jeu._verger.chemin:
					sur_chemin = sur_chemin or point.distance_to(mon.position) <= 3
				verifier(sur_chemin, cas + "chemin sous les pieds de %d" % uid)
				var hauteur := Mon.HAUTEUR_IMAGE * mon.scale.y
				verifier(hauteur >= (13.0 if largeur == 320 else 15.0),
					cas + "Mon %d trop petit à %.1f px" % [uid, hauteur])
				var sommet := mon.position.y - (Mon.HAUTEUR_IMAGE * 1.08 + Mon.HAUTEUR_REBOND + 10) * mon.scale.y
				verifier(sommet >= jeu.cadres_stocks()[2].end.y + 1, cas + "saut de joie sous le compteur")
				if uid > 4:
					var voisin := jeu.visuel(uid - 1)
					var marge := mon.x_min - voisin.x_max - (mon.scale.x + voisin.scale.x) * Mon.HAUTEUR_IMAGE / 2
					verifier(marge > 0, cas + "portraits séparés même au plus près")
				var point := mon.position - Vector2(0, 4)
				verifier(essai.ui.creature_sous(point) == mon, cas + "caresse distincte sur %d" % uid)
				var xp: float = p.trouver(uid).xp
				essai._clic(point)
				verifier(p.trouver(uid).xp > xp, cas + "caresse reçue par %d" % uid)
			var facade := jeu._verger.facades.atelier
			var image := jeu._illustration("atelier").get_image()
			var toit := Vector2(jeu.visuel(6).position.x, facade.get_center().y - 3)
			for x: float in [jeu.visuel(6).x_min, toit.x, jeu.visuel(6).x_max]:
				var cible := Vector2(x, toit.y)
				var pixel := Vector2i((cible - facade.position) / facade.size * Vector2(image.get_size()))
				verifier(facade.has_point(cible) and image.get_pixelv(pixel).a > 0.8
					and essai.ui.creature_sous(cible) == null, cas + "tuile visible et libre au-dessus du troisième Mon")
			var stock: float = p.ressources.outils
			essai._clic(toit)
			verifier(p.ressources.outils > stock, cas + "récolte sur le toit")
			verifier(p.deplacer(4, "mine") and p.deplacer(5, "ferme"), "retour aux postes")
			verifier_egal(jeu._verger.facades.atelier, facade_seul, cas + "retour à un seul résident")
			essai._demonter()
			echecs.append_array(essai.echecs)


func test_recolte_caresse_oeuf_molette_et_interstices() -> void:
	for largeur: int in [320, 365]:
		for mode: String in ["village", "deux"]:
			var essai := _peupler()
			var jeu := essai.jeu
			var p := jeu.partie
			p.oeuf = {"espece": "tricopaga", "duree": 10800.0, "avancement": 300.0}
			essai._vue(mode, largeur)
			var cadre := Bande.cadre_jeu(largeur)
			for x: float in [cadre.position.x - 1, cadre.end.x + 1]:
				var vide := Vector2(x, 30)
				verifier(not essai._garde(vide), "interstice traversant à %d px" % largeur)
				essai._clic(vide)
			verifier(jeu._derniers_coups.is_empty() and not essai.ui.panneau_ouvert(), "aucun geste hors jeu")
			for i: int in 4:
				var poste := p.postes()[i]
				var mon := jeu.visuel(4 + i)
				var xp: float = p.trouver(mon.uid).xp
				var stock: float = p.ressources[poste.ressource]
				essai._clic(jeu._verger.facades[poste.id].get_center())
				verifier(p.ressources[poste.ressource] > stock and p.trouver(mon.uid).xp == xp, poste.id + " récolté seul")
				essai._clic(mon.position - Vector2(0, 7))
				verifier(p.trouver(mon.uid).xp > xp, "caresse sur " + poste.id)
			var charge := p.avancement_oeuf()
			essai._clic(jeu.cadre_couveuse().get_center())
			verifier(p.avancement_oeuf() > charge, "l’œuf se réchauffe")
			essai._clic(cadre.get_center(), MOUSE_BUTTON_WHEEL_UP)
			verifier_egal(essai.ui.reglages.vue, "aventure", "molette vers l’aventure")
			essai._vue("aventure", largeur)
			verifier(not jeu._verger.is_visible_in_tree() and jeu._illustrations.is_empty()
				and jeu.intervalles_clic().is_empty(), "pas de village invisible")
			essai._demonter()
			echecs.append_array(essai.echecs)


func test_la_facade_suit_le_niveau_du_batiment() -> void:
	var essai := _peupler()
	var jeu := essai.jeu
	essai._vue("village", 365)
	for poste: Dictionary in jeu.partie.postes():
		var vues := {}
		for niveau: int in range(1, 11):
			jeu.partie.village.niveaux[poste.id] = niveau
			var image := jeu._illustration(poste.id)
			verifier(image.get_size() == Vector2(192, 192) and image.get_image().has_mipmaps(), "façade lissée " + poste.id)
			vues[image] = vues.get(image, 0) + 1
		verifier_egal(vues.values(), [3, 4, 3], "trois façades " + poste.id)
	essai._demonter()
	echecs.append_array(essai.echecs)
