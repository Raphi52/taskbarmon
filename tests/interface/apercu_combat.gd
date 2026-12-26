## Photographies du combat d'Aventure à des instants choisis, pour juger la scène sur pièces. Une vraie partie avance
## par petits pas jusqu'à l'instant demandé, s'arrête, et la page est photographiée. À lancer sur un bureau caché :
##
## Godot_console.exe --path <dépôt> --log-file <dossier>/godot.log -s res://tests/interface/apercu_combat.gd --
##     --dossier <dossier> [--places 1,2,3] [--instants repos,flash,…] [--langue fr] [--cible] [--sans-flashs] [--carte 3]
##
## Un instant « t-0.40 » ou « t0.30 » se compte en secondes autour du contact d'une attaque spéciale.
## --cible : les Mons et le décor de art/cible/v2 à la place de ceux du jeu, pour comparer côte à côte.
extends SceneTree

const Vue := preload("res://scripts/interface/aventure.gd")
const Partie := Vue.Partie
const Choregraphie := Vue.Combat.Choregraphie
const PAS := 1.0 / 60.0
const INSTANTS: Array[String] = ["repos", "elan", "coup", "riposte", "flash", "impact", "boss", "boss-impact", "rare", "sortie"]
const MODELES: Array[String] = ["geolynx", "cervest", "wokraken", "kilnossus"]

var _dessins: Array[Texture2D] = []
var _decor: Texture2D


func _initialize() -> void:
	_jouer.call_deferred()


static func option(nom: String, defaut: String) -> String:
	var arguments := OS.get_cmdline_user_args()
	var i := arguments.find(nom)
	return arguments[i + 1] if i >= 0 and i + 1 < arguments.size() else defaut


static func partie_de(places: int, rare: bool, carte: int) -> Partie:
	var p := Partie.new()
	p.hasard.seed = 7
	p.hasard_butin.seed = 7
	p.nouvelle()
	p.creatures.clear()
	p.aventuriers.clear()
	var especes := ["capioche", "patatou", "flambulot"].filter(func(id: String) -> bool: return p.especes.has(id))
	for id: String in ["capioche", "patatou", "bouloche", "ornisoc"]:
		if especes.size() < 3 and not especes.has(id):
			especes.append(id)
	var equipe: Array[int] = []
	for i: int in places:
		if i == 0 and rare:
			p.demonstration = true
			p.ajouter_creature("capioche", 12, 2, "depart")
			p.demonstration = false
		else:
			p.ajouter_creature(especes[i], 12, 0, "depart")
		equipe.append(p.creatures.back().uid)
	for c: Dictionary in p.creatures:
		c.niveau = 12
		c.stade = 2
		c.poste = ""
	p.aventuriers.assign(equipe)
	p.aventure.depuis_dict({"niveau_debloque": carte, "niveau": carte, "etape": 0, "id_rencontre": 1})
	return p


func _jouer() -> void:
	OS.low_processor_usage_mode = false
	Vue.Langues.choisir(option("--langue", "en"))
	var cible := OS.get_cmdline_user_args().has("--cible")
	if cible:
		for nom: String in MODELES:
			_dessins.append(_charger(nom, nom == "kilnossus"))
		_decor = _charger("decor-combat", false)
	var instants := option("--instants", ",".join(INSTANTS)).split(",")
	for places: String in option("--places", "3").split(","):
		for instant: String in instants:
			var image := await _photographier(int(places), instant)
			var fichier := "%s/combat-%s-%s%s.png" % [option("--dossier", "."), instant, places, "-cible" if cible else ""]
			if image == null or image.save_png(fichier) != OK:
				printerr("Image non écrite : ", fichier)
				quit(1)
				return
			print("Écrit : ", fichier)
	quit(0)


## Les dessins de la cible sont hors du projet importé : lus directement, avec leurs mipmaps.
func _charger(nom: String, retourner: bool) -> Texture2D:
	var chemin := "res://art/cible/v2/%s.png" % nom
	var image := Image.load_from_file(ProjectSettings.globalize_path(chemin))
	if retourner:
		image.flip_x()
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.take_over_path(chemin)
	return texture


func _atteint(v: Vue, instant: String) -> bool:
	var c := v.combat
	var avant_flash := -c.avant - Choregraphie.FLASH_DEBUT
	var speciale: bool = not c.coup.is_empty() and not c.coup.speciale.is_empty()
	if instant.begins_with("t"):
		# Film d'une spéciale : « t-1.30 » avant le contact, « t0.30 » après.
		var t := float(instant.substr(1))
		return v.etat == Vue.Etat.COMBAT and (c.speciale_a_venir() and not c._flash_boss and -c.avant >= t if t < 0.0 \
			else speciale and not c.coup.fatal and c.apres >= t)
	match instant:
		"repos":
			return v.etat == Vue.Etat.COMBAT and c.avant < 1.3 and not c._flash_boss and not c.speciale_a_venir() and c.apres > 1.2 and not c.coup.is_empty()
		"elan":
			return v.etat == Vue.Etat.COMBAT and not c.speciale_a_venir() and c.avant < 0.05
		"coup":
			return v.etat == Vue.Etat.COMBAT and not speciale and c.apres > 0.09 and c.apres < 0.2
		"riposte":
			return c.a_riposte() and not c._flash_boss and c.apres > c.instant_riposte() + 0.1 and c.apres < 1.1
		"flash", "rare":
			return c.speciale_a_venir() and v.etat == Vue.Etat.COMBAT and avant_flash > 0.55 and avant_flash < 0.7 \
				and (instant == "flash" or c.suite[0].porteur == v.partie.aventuriers[0])
		"impact":
			return v.etat == Vue.Etat.COMBAT and speciale and not c.coup.fatal and c.apres > 0.13 and c.apres < 0.3
		"boss":
			return c._flash_boss and c.apres > Choregraphie.FLASH_BOSS + 0.55
		"boss-impact":
			return c._flash_boss and c.apres > Choregraphie.RIPOSTE_BOSS + 0.13
		"sortie":
			return not c.coup.is_empty() and c.coup.fatal and c.coup.type != "boss" and c.apres > 0.25 and c.apres < 0.4
	return false


func _photographier(places: int, instant: String) -> Image:
	var cadre := SubViewport.new()
	cadre.size = Vector2i(Vue.REPERE)
	cadre.transparent_bg = true
	cadre.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(cadre)
	var v := Vue.new(partie_de(places, instant == "rare", int(option("--carte", "3"))))
	v.theme = Vue.Style.theme()
	v.size = Vue.REPERE
	v.combat.flashs = not OS.get_cmdline_user_args().has("--sans-flashs")
	cadre.add_child(v)
	v.set_process(false)
	if instant.begins_with("boss"):
		v.partie.aventure.depuis_dict({"niveau_debloque": 3, "niveau": 3, "etape": 4, "id_rencontre": 9})
		v.actualiser(true)
	for i: int in 60 * 900:
		v.partie.avancer(PAS, true)
		v._process(PAS)
		if _atteint(v, instant):
			break
		if i == 60 * 900 - 1:
			printerr("Instant jamais atteint : ", instant, " ", [v.etat, v.combat.avant, v.combat.apres, v.combat.coup, v.partie.aventure.cible, v.partie.aventuriers])
			return null
	if not _dessins.is_empty():
		for i: int in v.equipe.size():
			v.equipe[i].texture = _dessins[i]
			v.equipe[i].material = null
			v.equipe[i]._parures = []
			v.equipe[i].queue_redraw()
		v.adversaire.texture = _dessins[3]
		v.adversaire.queue_redraw()
		v._paysage._decor.texture = _decor
		for couche: CanvasItem in [v._paysage._vie] + v._paysage._nuages:
			couche.visible = false
		v.combat._prepare = ""
		v._process(0.0)
		v.combat._contexte = v.combat._decrire(v.combat.coup.get("porteur", 0), v.combat.coup.get("speciale", {}))
	v._process(0.0)
	v._indications.queue_redraw()
	for i: int in 3:
		await RenderingServer.frame_post_draw
	var image := cadre.get_texture().get_image()
	cadre.queue_free()
	return image
