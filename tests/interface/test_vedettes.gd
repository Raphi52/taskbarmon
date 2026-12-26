## Le Mon en vedette : fond de son métier, cadre de sa rareté, boutons épais à contour noir et icônes en couleurs.
extends "res://tests/cas_de_test.gd"

const Souris := preload("res://tests/interface/test_village.gd")
const Panneau := Souris.Panneau
const Style := Panneau.Style
const ICONES := ["aventure", "equipe", "inventaire", "expedition", "collection", "village", "atelier", "ressources",
	"reglages", "metier-mine", "metier-ferme", "metier-atelier", "metier-cuisine", "combat", "recolte", "cadenas",
	"carnet", "trophee", "crayon", "talents"]


func test_un_bouton_s_enfonce_sans_changer_de_place() -> void:
	for habiller: Callable in [Style.bouton_principal, Style.bouton_secondaire, Style.bouton_danger]:
		var b := Button.new()
		habiller.call(b, 14)
		var leve: StyleBoxFlat = b.get_theme_stylebox("normal")
		var enfonce: StyleBoxFlat = b.get_theme_stylebox("pressed")
		verifier_egal(leve.border_color, Style.CONTOUR, "contour noir")
		verifier(leve.border_width_bottom > leve.border_width_top, "tranche épaisse dessous")
		verifier(enfonce.expand_margin_top < 0 and enfonce.border_width_bottom < leve.border_width_bottom, "il descend sur sa tranche")
		verifier_egal(enfonce.get_minimum_size(), leve.get_minimum_size(), "la page ne bouge pas à l'appui")
		b.free()


func test_une_rare_se_repere_dans_la_collection() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	for variante: int in [1, 2, 3]:
		cas.p.ajouter_creature(["tricopaga", "ratelou", "ornisoc"][variante - 1], 2, variante, "rare")
	cas._disposer(vue)
	var cadres := {}
	for paire: Array in [["tricopaga", 1], ["ratelou", 2], ["ornisoc", 3], ["bouloche", 0]]:
		var carte := vue._grille.get_node("Carte_" + paire[0]) as Panneau.Carte
		verifier_egal([carte._fond.rarete, carte._medaille.variante, carte._medaille.visible], [paire[1], paire[1], paire[1] > 0],
			"cadre et étoile " + paire[0])
		verifier_egal(carte._fond.metier, str(cas.p.especes[paire[0]].metier), "couleur du métier " + paire[0])
		cadres[(carte._fond.material as ShaderMaterial).get_shader_parameter(&"cadre_haut")] = true
		cas._bouger(carte.get_global_rect().get_center())
		verifier_egal([vue._vedette_collection.rarete, vue._medaille_collection.variante], [paire[1], paire[1]], "le grand portrait suit " + paire[0])
	verifier_egal(cadres.size(), 4, "un cadre par rareté")
	for carte: Panneau.Carte in vue._grille.get_children():
		if carte.etat == Panneau.Etat.INCONNUE:
			verifier_egal([carte._fond.metier, carte._fond.rarete], ["", 0], "une inconnue ne dévoile rien")
	cas._demonter()


## Le glissement est un effet : dès le clic, la page est à sa place et tous ses boutons répondent.
func test_changer_d_onglet_ne_retarde_aucun_clic() -> void:
	var cas := Souris.new()
	cas._monter()
	var vue := cas.panneau
	for i: int in [Panneau.Onglet.EQUIPE, Panneau.Onglet.INVENTAIRE, Panneau.Onglet.COLLECTION]:
		cas._cliquer(vue._boutons_onglets[i])
		verifier_egal([vue.onglet, vue._zone_pages.position], [i, Vector2.ZERO], "page en place dès le clic")
	cas._demonter()


func test_les_icones_sont_en_couleurs_et_detourees() -> void:
	for nom: String in ICONES:
		var texture := Style.icone(nom)
		verifier(texture != null and texture.get_size() == Vector2(128, 128), "icône " + nom)
		if texture == null:
			continue
		var image := texture.get_image()
		if image.is_compressed():
			image.decompress()
		var vives := 0
		for x: int in range(0, 128, 4):
			for y: int in range(0, 128, 4):
				var c := image.get_pixel(x, y)
				if c.a > 0.9 and c.s > 0.3 and c.v > 0.3:
					vives += 1
		verifier(vives > 60 and image.get_pixel(0, 0).a < 0.05, "%s colorée et détourée : %d" % [nom, vives])
