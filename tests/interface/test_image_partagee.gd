## L'image à partager d'une découverte rare : le bouton, le fichier, la visionneuse. Sans écran, le moteur ne rend
## aucune image : la photo se lit sur une capture (scripts/interface/apercu_panneau.gd, --rare et --carte).
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Revelation := preload("res://scripts/interface/revelation_rare.gd")
const DOSSIER := "user://tests/images-partagees"

var ouvertes: Array[String] = []


func _vue(variante: int) -> Revelation:
	Langues.choisir("fr")
	var p := Partie.new()
	p.nouvelle()
	var d := Revelation.Decouverte.new()
	d.espece = "capioche"
	d.variante = variante
	var vue := Revelation.new(p, d)
	vue.dossier = ProjectSettings.globalize_path(DOSSIER)
	vue.ouvrir_image = func(chemin: String) -> Error:
		ouvertes.append(chemin)
		return OK
	(Engine.get_main_loop() as SceneTree).root.add_child(vue)
	vue.size = Vector2(1200, 602)
	return vue


func _image() -> Image:
	return Image.create_empty(8, 8, false, Image.FORMAT_RGB8)


func test_bouton_reserve_aux_rares_et_range_sans_chevauchement() -> void:
	var commune := _vue(0)
	verifier(not commune.partager.visible and commune.is_ancestor_of(commune.partager), "pas d'image pour une première éclosion commune")
	commune.free()
	for rang: int in [1, 2, 3]:
		var vue := _vue(rang)
		var trio: Array[Button] = [vue.voir_fiche, vue.partager, vue.continuer]
		verifier(trio.all(func(b: Button) -> bool: return b.is_visible_in_tree()), "trois boutons")
		for i: int in 2:
			verifier(trio[i].get_rect().end.x < trio[i + 1].position.x, "boutons séparés")
		verifier(absf(trio[1].get_rect().get_center().x - 600) < 1, "le partage au milieu : %s" % trio[1].get_rect())
		vue.free()


func test_enregistre_ouvre_puis_rouvre_la_meme() -> void:
	var vue := _vue(2)
	var signaux := [0]
	vue.image_ouverte.connect(func() -> void: signaux[0] += 1)
	vue.finir_partage(_image())
	verifier_egal([ouvertes.size(), signaux[0]], [1, 1], "ouverte une fois")
	var chemin: String = ouvertes[0]
	verifier(FileAccess.file_exists(chemin) and Image.load_from_file(chemin).get_size() == Vector2i(8, 8), "PNG lisible")
	verifier(chemin.get_file().contains(" II ") and chemin.get_base_dir().get_file() == Revelation.nom_du_jeu(),
		"variante et nom du jeu : " + chemin)
	vue.partager.pressed.emit()
	verifier_egal([ouvertes.size(), ouvertes[-1]], [2, chemin], "le second clic rouvre la même image")
	DirAccess.remove_absolute(chemin)
	vue.free()


func test_echec_dit_et_panneau_garde() -> void:
	for cause: String in ["image", "dossier"]:
		var vue := _vue(1)
		var signaux := [0]
		vue.image_ouverte.connect(func() -> void: signaux[0] += 1)
		if cause == "dossier":
			vue.dossier = ""
		vue.finir_partage(_image() if cause == "dossier" else null)
		verifier_egal([vue.partager.text, vue.partager.disabled, ouvertes.size(), signaux[0]],
			[Langues.texte("REVELATION_PARTAGE_RATE"), false, 0, 0], cause)
		vue.free()


func test_carte_signee_sans_bouton() -> void:
	var vue := _vue(3)
	var cadre := vue.composer_carte()
	vue.add_child(cadre)
	verifier_egal(cadre.size, Vector2i(1920, 1008), "assez fine pour être agrandie")
	var textes: Array = cadre.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	verifier(textes.has(Revelation.nom_du_jeu()), "nom du jeu")
	verifier(textes.has(Langues.nom_espece(vue._partie.especes.capioche)), "nom du Mon")
	verifier(textes.has(Langues.texte("REVELATION_VARIANTE", ["III"])), "variante")
	verifier(cadre.find_children("*", "Button", true, false).all(func(b: Button) -> bool: return not b.visible), "aucun bouton")
	vue.free()
