## Chasse ciblée : une espèce manquante sort plus souvent, et chaque décor a ses propres sauvages.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")


func _partie(graine: int) -> Partie:
	var p := Partie.new()
	p.hasard.seed = graine
	p.nouvelle()
	return p


func _habitats(p: Partie) -> Array:
	return p.aventure.biomes.keys()


func test_chaque_espece_a_un_decor_et_les_decors_sont_equilibres() -> void:
	var p := _partie(1)
	var nombres := {}
	for id: String in p.especes:
		var habitat: String = p.especes[id].get("habitat", "")
		verifier(habitat in _habitats(p), "%s vit dans un décor du jeu : « %s »" % [id, habitat])
		nombres[habitat] = nombres.get(habitat, 0) + 1
	verifier_egal(nombres.size(), 3, "les trois décors sont habités")
	verifier(nombres.values().max() - nombres.values().min() <= 1, "partage égal : %s" % nombres)


func test_une_sauvage_vit_dans_le_decor_explore() -> void:
	var p := _partie(2)
	for numero: int in range(1, p.aventure.niveaux.size() + 1):
		p.aventure.niveau = numero
		var vues := {}
		for i: int in 300:
			var id: String = p._nouvelle_sauvage().espece
			vues[id] = true
			verifier_egal(p.especes[id].habitat, p.aventure.biome(numero), "carte %d : %s" % [numero, id])
		var attendues := p.especes.keys().filter(func(id: String) -> bool:
			return p.especes[id].habitat == p.aventure.biome(numero))
		verifier_egal(vues.size(), attendues.size(), "carte %d : toutes celles du décor passent" % numero)


func test_un_oeuf_peut_donner_toutes_les_especes() -> void:
	var p := _partie(3)
	var vues := {}
	for i: int in 2000:
		vues[p._espece_au_hasard()] = true
	verifier_egal(vues.size(), p.especes.size(), "aucun décor n'enferme les œufs")


func test_une_manquante_sort_trois_fois_plus_souvent() -> void:
	var p := _partie(4)
	p.creatures.clear()
	p.oeufs.assign([{}])
	var ids: Array = p.especes.keys()
	for id: String in ids.slice(0, 20):
		p.succes.especes_obtenues[id] = true
	var manquantes := 0
	for i: int in 8000:
		manquantes += int(ids.find(p._espece_au_hasard()) >= 20)
	verifier(absf(manquantes / 8000.0 - 0.75) < 0.02, "20 connues, 20 manquantes : %.3f pour 0,75" % (manquantes / 8000.0))


func test_une_espece_deja_dans_un_oeuf_ne_manque_plus() -> void:
	var p := _partie(5)
	p.creatures.clear()
	p.reglages.chasse.poids_manquante = 1000000
	var ids: Array = p.especes.keys()
	for id: String in ids.slice(0, 38):
		p.succes.especes_obtenues[id] = true
	p.oeufs.assign([{"espece": ids[38], "avancement": 0.0, "duree": 1.0}])
	for i: int in 50:
		verifier_egal(p._espece_au_hasard(), ids[39], "la seule qui manque encore")


func test_tout_obtenu_ou_poids_un_redonne_le_tirage_egal() -> void:
	for complete: bool in [true, false]:
		var p := _partie(6)
		p.creatures.clear()
		p.reglages.chasse.poids_manquante = 3 if complete else 1
		var ids: Array = p.especes.keys()
		if complete:
			for id: String in ids:
				p.succes.especes_obtenues[id] = true
		var temoin := RandomNumberGenerator.new()
		temoin.seed = 60
		p.hasard.seed = 60
		for i: int in 200:
			verifier_egal(p._espece_au_hasard(), ids[temoin.randi_range(0, ids.size() - 1)], "tirage %d" % i)


## Le gain promis : de 10 espèces à toutes, environ 160 tirages à égalité et moins de la moitié avec le poids.
func test_completer_la_collection_demande_deux_fois_moins_de_tirages() -> void:
	var moyennes := {}
	for poids: int in [1, 3]:
		var p := _partie(7)
		p.creatures.clear()
		p.oeufs.assign([{}])
		p.reglages.chasse.poids_manquante = poids
		var total := 0
		for essai: int in 300:
			p.succes.especes_obtenues.clear()
			for id: String in p.especes.keys().slice(0, 10):
				p.succes.especes_obtenues[id] = true
			while p.succes.especes_obtenues.size() < p.especes.size():
				p.succes.especes_obtenues[p._espece_au_hasard()] = true
				total += 1
		moyennes[poids] = total / 300.0
	print("Chasse ciblée : %.0f tirages à égalité, %.0f avec le poids 3." % [moyennes[1], moyennes[3]])
	verifier(absf(moyennes[1] - 160.0) < 12.0, "à égalité : %.0f" % moyennes[1])
	verifier(moyennes[3] < moyennes[1] / 2.0, "avec le poids : %.0f" % moyennes[3])


func test_la_collection_dit_ou_vit_une_espece_manquante() -> void:
	var Panneau := preload("res://scripts/interface/panneau.gd")
	var Collection := preload("res://scripts/interface/collection.gd")
	var langue := TranslationServer.get_locale()
	Panneau.Langues.choisir("fr")
	var p := _partie(8)
	var collection := Collection.new()
	collection.suivre(p)
	collection.noter_vue("poelpe")
	var panneau := Panneau.new()
	panneau.preparer(p, collection, preload("res://scripts/interface/reglages.gd").new(),
		preload("res://scripts/interface/demarrage_windows.gd").new())
	(Engine.get_main_loop() as SceneTree).root.add_child(panneau)
	panneau.montrer_onglet(Panneau.Onglet.COLLECTION)
	var lire := func(id: String) -> String: return panneau._grille.get_node("Carte_" + id).tooltip_text
	verifier(lire.call("poelpe").ends_with("Vue en liberté\nHabitat : Rivages (cartes 4, 5, 6, 7)"), lire.call("poelpe"))
	verifier(lire.call("edelune").ends_with("Pas encore vue\nHabitat : Hauteurs (cartes 8, 9, 10)"), lire.call("edelune"))
	var acquise: String = p.creatures[0].espece
	verifier(not lire.call(acquise).contains("Souterrains"), "rien sur une espèce obtenue : " + lire.call(acquise))
	panneau.free()
	TranslationServer.set_locale(langue)
