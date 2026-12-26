## Une découverte attend sur la patte. Seul un clic crée cette vue dans le panneau existant.
extends Control

signal lue(uid: int)
## L'image à partager vient de s'ouvrir dans la visionneuse du joueur.
signal image_ouverte

const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Apparition := preload("res://scripts/interface/apparition.gd")
const RANGS := ["I", "II", "III"]
## Format des aperçus de liens (1,91 pour 1), rendu plus finement que l'écran.
const CARTE := Vector2i(1200, 630)
const FINESSE := 1.6
const ECHELLE_CARTE := 1.65


class Decouverte:
	var espece: String
	var variante: int
	var uid: int
	var demo: bool
	var objet: String
	var compte: String

	## L'annonce d'un gain peut devancer l'inventaire. Ne jamais substituer un autre exemplaire.
	func exemplaire(partie: Partie) -> int:
		if uid > 0 and not objet.is_empty():
			var aspect := partie.steam.portee(uid)
			return uid if compte == partie.steam.compte and aspect.get("objet_steam") == objet \
				and aspect.espece == espece and aspect.variante == variante else 0
		if not objet.is_empty():
			if compte == partie.steam.compte:
				for mon: Dictionary in partie.steam.fiches():
					if mon.objet_steam == objet and mon.espece == espece and mon.variante == variante:
						return mon.uid
			return 0
		var mon := partie.trouver(uid)
		return uid if mon.get("espece") == espece and mon.variante == variante else 0


	## Ce que dit la scène : le titre, le nom, le détail.
	func textes(partie: Partie) -> PackedStringArray:
		var titre := "REVELATION_RARE" if variante else "REVELATION_ECLOSION"
		if uid > 0 and not objet.is_empty():
			titre = "REVELATION_NAISSANCE_RARE"
		var detail := Langues.texte("REVELATION_VARIANTE", [RANGS[variante - 1]]) if variante else Langues.texte("REVELATION_ESPECE")
		if demo:
			detail += "  ·  " + Langues.texte("SHINY_DEMO")
		return [Langues.texte(titre), Langues.nom_espece(partie.especes[espece]), detail]

	func scene(partie: Partie, echelle := 1.0) -> Apparition:
		var fiche: Dictionary = partie.especes[espece]
		return Apparition.new(fiche, variante, partie.decalage_teinte(fiche, variante), uid > 0, textes(partie), echelle)


const ECHELLE := 1.55
const BOUTON := Vector2(205, 48)
var voir_fiche := Button.new()
var continuer := Button.new()
var partager := Button.new()
## Remplacés par les tests : ni le dossier Images ni la visionneuse du poste.
var dossier := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
var ouvrir_image: Callable = OS.shell_open
var _image := ""
var portrait: CreatureJeu
var _partie: Partie
var _decouverte: Decouverte
var _scene: Apparition


func _init(partie: Partie, decouverte: Decouverte) -> void:
	_partie = partie
	_decouverte = decouverte
	_scene = decouverte.scene(partie, ECHELLE)
	_scene.reste = true
	portrait = _scene.portrait
	add_child(_scene)
	voir_fiche.text = Langues.texte("REVELATION_FICHE")
	continuer.text = Langues.texte("REVELATION_SUITE")
	Style.bouton_principal(voir_fiche, 18)
	Style.bouton_secondaire(continuer, 18)
	Style.bouton_secondaire(partager, 18)
	partager.tooltip_text = Langues.texte("REVELATION_PARTAGER_AIDE")
	partager.pressed.connect(_partager)
	# Une première éclosion commune se fête ici, mais seule une rare vaut une image à montrer.
	partager.visible = decouverte.variante > 0
	for bouton: Button in [voir_fiche, partager, continuer]:
		bouton.size = BOUTON
		add_child(bouton)
	_dire("REVELATION_PARTAGER")
	voir_fiche.pressed.connect(_ouvrir)
	continuer.pressed.connect(lue.emit.bind(0))
	partie.propriete_changee.connect(_actualiser.unbind(1))
	_actualiser()
	resized.connect(_placer)
	_placer()


func _actualiser() -> void:
	var indisponible := _decouverte.exemplaire(_partie) == 0
	Style.desactiver(voir_fiche, indisponible)
	voir_fiche.tooltip_text = Langues.texte("REVELATION_ATTENTE") if indisponible and _decouverte.objet != "" else ""


func _ouvrir() -> void:
	var uid := _decouverte.exemplaire(_partie)
	if uid != 0:
		lue.emit(uid)


func _dire(cle: String) -> void:
	partager.text = Langues.texte(cle)
	Pose.ajuster_bouton(partager, 18)


## La même scène que l'écran, posée sur le fond du panneau et signée du nom du jeu.
func composer_carte() -> SubViewport:
	var cadre := SubViewport.new()
	cadre.size = Vector2i(Vector2(CARTE) * FINESSE)
	cadre.size_2d_override = CARTE
	cadre.size_2d_override_stretch = true
	cadre.gui_disable_input = true
	cadre.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var page := Control.new()
	page.theme = Style.theme()
	page.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	page.size = CARTE
	cadre.add_child(page)
	var fond := Panel.new()
	fond.add_theme_stylebox_override("panel", Style.fond_panneau())
	# Ses coins ronds restent hors du cadre.
	fond.position = Vector2(-26, -26)
	fond.size = Vector2(CARTE) + Vector2(52, 52)
	page.add_child(fond)
	var scene := _decouverte.scene(_partie, ECHELLE_CARTE)
	scene.passer_l_arrivee()
	scene.position = Vector2((CARTE.x - scene.size.x) * 0.5, 12).round()
	page.add_child(scene)
	var signature := Pose.texte(page, Rect2(0, 548, CARTE.x, 64), 44, Style.ENCRE)
	Style.texte_carte(signature, 44, 900)
	signature.text = nom_du_jeu()
	return cadre


## Le nom du projet fait foi : un changement de nom du jeu suit partout.
static func nom_du_jeu() -> String:
	return str(ProjectSettings.get_setting("application/config/name"))


func _partager() -> void:
	if not _image.is_empty() and FileAccess.file_exists(_image):
		_ouvrir_image()
		return
	Style.desactiver(partager, true)
	var cadre := composer_carte()
	add_child(cadre)
	# Une image pour mesurer les étiquettes, une pour les centrer.
	for i: int in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := cadre.get_texture().get_image()
	cadre.queue_free()
	finir_partage(image)


## Images\<nom du jeu>\<Mon> <variante> <date>.png. Sans dossier ni image, le bouton le dit.
func finir_partage(image: Image) -> void:
	Style.desactiver(partager, false)
	var album := dossier.path_join(nom_du_jeu().validate_filename())
	var nom := "%s %s %s.png" % [Langues.nom_espece(_partie.especes[_decouverte.espece]), RANGS[_decouverte.variante - 1],
		Time.get_datetime_string_from_system().replace(":", "-")]
	var chemin := album.path_join(nom.validate_filename())
	if dossier.is_empty() or image == null or image.is_empty() or DirAccess.make_dir_recursive_absolute(album) != OK \
			or image.save_png(chemin) != OK:
		_dire("REVELATION_PARTAGE_RATE")
		return
	_image = chemin
	_dire("REVELATION_PARTAGE_FAIT")
	partager.tooltip_text = chemin
	_ouvrir_image()


func _ouvrir_image() -> void:
	if ouvrir_image.call(_image) == OK:
		image_ouverte.emit()


func _placer() -> void:
	_scene.position = Vector2((size.x - _scene.size.x) * 0.5, 8).round()
	var boutons: Array[Button] = [voir_fiche, continuer]
	if partager.visible:
		boutons.insert(1, partager)
	var pas := BOUTON.x + 16
	for i: int in boutons.size():
		boutons[i].position = Vector2(size.x * 0.5 + pas * (i - boutons.size() * 0.5) + 8, 524).round()
