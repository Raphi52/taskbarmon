## Vérifie les textures réellement importées et les états successifs d'un même visuel.
extends "res://tests/cas_de_test.gd"

const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
## Les écrans posent ces images telles quelles : leur taille fait partie du contrat.
const TAILLES := {"verger": Vector2i(832, 309), "socle": Vector2i(610, 290), "oeuf": Vector2i(582, 577),
	"mine": Vector2i(414, 409), "ferme": Vector2i(414, 409), "atelier": Vector2i(414, 409), "cuisine": Vector2i(414, 409),
	"brassard": Vector2i(414, 409), "casque": Vector2i(414, 409)}
const DESSINS := ["minerai", "recolte", "outils", "plats", "combat", "grelot", "foulard", "medaille", "collier",
	"sacoche", "cape", "hotte", "ailes", "bottes", "sabots", "patins", "chaussons",
	"essence_souterrains", "essence_rivages", "essence_hauteurs"]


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


func test_quarante_especes_deux_stades_trois_rares_et_retour_a_la_commune() -> void:
	var partie := Partie.new()
	var mon := CreatureJeu.new()
	verifier_egal(partie.especes.size(), 40, "toutes les espèces du jeu")
	for id: String in partie.especes:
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
				var chemin := "res://assets/creatures/%s/stade%d%s.png" % [
					id, stade, "-v%d" % variante if variante else ""]
				verifier(mon.texture == _importee(chemin), "dessin HD dédié " + cas)
				verifier_egal(mon.scale.x > 1.0, stade == 2, "taille " + cas)
				verifier(not mon._chevrons, "évolution identifiable " + cas)
				verifier(mon.self_modulate == Color.WHITE and mon.material == null, "sans double teinte " + cas)
				verifier(not dessins.has(mon.texture), "texture distincte " + cas)
				verifier_egal(mon._etincelles != null and mon._etincelles.visible, variante > 0, "étoiles " + cas)
				dessins.append(mon.texture)
	mon.free()


func test_illustrations_communes_et_leurs_sources() -> void:
	for nom: String in TAILLES.keys() + Objets.PEINTURES:
		var texture := _importee("res://assets/caravane/%s.png" % nom)
		if texture == null:
			continue
		verifier_egal(Vector2i(texture.get_size()), TAILLES.get(nom, Vector2i(512, 512)), "taille gardée " + nom)
		if nom != "verger":
			_verifier_cartoon(FileAccess.get_file_as_string("res://art/sources/cartoon/objets/%s.svg" % nom), nom)


func test_dessins_du_code_dans_le_meme_trait() -> void:
	for id: String in DESSINS:
		_verifier_cartoon(Objets.ENTETE + Objets._dessin(id), id)
		var texture := Objets.illustration(id)
		if texture == null:
			verifier(false, "dessin illisible " + id)
			continue
		var image := texture.get_image()
		var cadre := image.get_used_rect()
		verifier(cadre.position.x > 0 and cadre.position.y > 0 and cadre.end.x < image.get_width()
			and cadre.end.y < image.get_height(), "dessin non coupé " + id)
		verifier(maxi(cadre.size.x, cadre.size.y) >= image.get_width() * 0.85, "dessin lisible en petit " + id)


## art/direction-artistique.md : trait prune, aplats, jamais de dégradé.
func _verifier_cartoon(svg: String, nom: String) -> void:
	verifier(svg.contains('stroke="#2b2033"'), "trait prune " + nom)
	verifier(not svg.contains("Gradient"), "sans dégradé " + nom)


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
		verifier(portrait.texture != null and not portrait._chevrons, "dessin HD et grade")
		verifier_egal(portrait.texture.resource_path, CreatureJeu.chemin_image(partie.especes.bouloche,
			choix.stade, choix.variante), "couleur du portrait")
		verifier(collection.a_la_rare("bouloche", 3), "la découverte ne dépend pas du portrait affiché")
		carte.free()
		partie.creatures.erase(choix)
	verifier(not partie.especes.bouloche.has("portrait"), "définition partagée intacte")
