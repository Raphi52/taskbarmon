## Vérifie les textures réellement importées et les états successifs d'un même visuel.
extends "res://tests/cas_de_test.gd"

const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const ESPECES := ["bouloche", "escarwagon", "capioche", "patatou", "ornisoc",
	"ratelou", "tricopaga", "bricolin", "baobo", "poelpe"]
const COMMUNES := ["verger", "socle", "oeuf", "mine", "ferme", "atelier", "cuisine", "brassard", "casque"]


func _importee(chemin: String) -> Texture2D:
	var texture := load(chemin) as Texture2D if ResourceLoader.exists(chemin) else null
	verifier(texture is CompressedTexture2D, "texture importée absente " + chemin)
	if texture == null:
		return null
	var image := texture.get_image()
	verifier(image != null and image.has_mipmaps(), "mipmaps de " + chemin)
	if image != null and not chemin.ends_with("/verger.png"):
		var cadre := image.get_used_rect()
		verifier(cadre.has_area() and cadre.position.x > 0 and cadre.position.y > 0
			and cadre.end.x < image.get_width() and cadre.end.y < image.get_height(), "fond transparent " + chemin)
		if chemin.begins_with("res://assets/creatures/"):
			verifier_egal(image.get_size(), Vector2i(512, 512), chemin)
			verifier_egal(cadre.end.y, 504, "pieds alignés " + chemin)
			verifier(absf(cadre.get_center().x - 256) <= 1, "centrage " + chemin)
	return texture


func test_dix_especes_deux_stades_trois_rares_et_retour_a_la_commune() -> void:
	var partie := Partie.new()
	var mon := CreatureJeu.new()
	for id: String in ESPECES:
		var fiche: Dictionary = partie.especes.get(id, {})
		verifier(not fiche.is_empty(), "espèce du jeu " + id)
		var base := _importee("res://assets/creatures/%s/stade1.png" % id)
		if base == null:
			continue
		var vignette := Panneau.Vignette.new(fiche, Panneau.Etat.OBTENUE)
		verifier(vignette._creature.texture == base, "portrait de Collection " + id)
		verifier_egal(vignette._creature.texture_filter, CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
			"réduction lissée dans la fenêtre secondaire " + id)
		vignette.free()
		for stade: int in [1, 2]:
			var dessins: Array[Texture2D] = []
			for variante: int in [1, 2, 3, 0]:
				mon.configurer(fiche, {"stade": stade, "variante": variante}, partie.decalage_teinte(fiche, variante))
				var cas := "%s stade %d variante %d" % [id, stade, variante]
				var evolue := stade == 2 and ResourceLoader.exists("res://assets/creatures/%s/stade2.png" % id)
				var chemin := "res://assets/creatures/%s/stade%d%s.png" % [
					id, 2 if evolue else 1, "-v%d" % variante if variante else ""]
				verifier(mon.texture == _importee(chemin), "dessin HD dédié " + cas)
				verifier_egal(mon.scale.x > 1.0, stade == 2, "taille " + cas)
				verifier_egal(mon._chevrons, stade == 2 and not evolue, "évolution identifiable " + cas)
				verifier(mon.self_modulate == Color.WHITE and mon.material == null, "sans double teinte " + cas)
				verifier(not dessins.has(mon.texture), "texture distincte " + cas)
				verifier_egal(mon._etincelles != null and mon._etincelles.visible, variante > 0, "étoiles " + cas)
				dessins.append(mon.texture)
	mon.free()


func test_neuf_illustrations_communes() -> void:
	for nom: String in COMMUNES:
		var texture := _importee("res://assets/caravane/%s.png" % nom)
		if texture != null and nom == "verger":
			verifier_egal(texture.get_size(), Vector2(832, 309), "verger HD")


func test_dessin_dedie_prioritaire_sans_double_teinte() -> void:
	var essai := "res://tests/donnees/creature_essai.png"
	var fiche := {"id": "essai", "variantes": [{"indice": 1, "stade1": essai}]}
	var mon := CreatureJeu.new()
	var rare := {"stade": 2, "variante": 1}
	mon.configurer(fiche, rare, 0.33)
	verifier(mon.texture == load(essai) and mon._chevrons, "rare de premier stade réutilisée")
	verifier_egal(mon.self_modulate, Color.WHITE, "la rare a déjà ses couleurs")
	fiche.images = {"stade2": essai}
	mon.configurer(fiche, rare, 0.33)
	verifier(mon.texture == load(essai) and not mon._chevrons, "le second dessin prime")
	verifier(mon.self_modulate == Color.WHITE and mon.material is ShaderMaterial
		and is_equal_approx(mon.material.get_shader_parameter("rotation_hsv"), 0.33), "rotation HSV sur le second dessin")
	mon.free()


func test_portrait_de_collection_suit_les_exemplaires_presents_et_garde_les_etoiles() -> void:
	var partie := Partie.new()
	partie.nouvelle()
	var collection := Panneau.Collection.new()
	collection.suivre(partie)
	var niveau: int = partie.reglages.niveaux.niveau_evolution
	var evoluee := partie.ajouter_creature("bouloche", niveau, 0, "capture")
	var rare := partie.ajouter_creature("bouloche", 1, 2, "rare")
	var rare_evoluee := partie.ajouter_creature("bouloche", niveau, 3, "rare")
	for choix: Dictionary in [rare_evoluee, rare, evoluee]:
		var carte := Panneau.Vignette.new(collection.fiche("bouloche"), Panneau.Etat.OBTENUE)
		var portrait := carte._creature
		verifier_egal([portrait.uid, portrait.stade, portrait.variante], [choix.uid, choix.stade, choix.variante],
			"portrait du meilleur exemplaire encore présent")
		var evolue: bool = choix.stade == 2 and ResourceLoader.exists("res://assets/creatures/bouloche/stade2.png")
		verifier(portrait.texture != null and portrait._chevrons == (choix.stade == 2 and not evolue), "dessin HD et grade")
		verifier_egal(portrait.texture.resource_path, CreatureJeu.chemin_image(partie.especes.bouloche,
			2 if evolue else 1, choix.variante), "couleur du portrait")
		verifier(collection.a_la_rare("bouloche", 3), "la découverte ne dépend pas du portrait affiché")
		carte.free()
		partie.creatures.erase(choix)
	verifier(not partie.especes.bouloche.has("portrait"), "définition partagée intacte")
