## Une découverte attend sur la patte. Seul un clic crée cette vue dans le panneau existant.
extends Control

signal lue(uid: int)

const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const CreatureJeu := preload("res://scripts/jeu/creature_jeu.gd")
const Apparition := preload("res://scripts/interface/apparition.gd")
const RANGS := ["I", "II", "III"]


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
var voir_fiche := Button.new()
var continuer := Button.new()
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
	for bouton: Button in [voir_fiche, continuer]:
		bouton.size = Vector2(205, 48)
		add_child(bouton)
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


func _placer() -> void:
	_scene.position = Vector2((size.x - _scene.size.x) * 0.5, 8).round()
	voir_fiche.position = Vector2(size.x * 0.5 - 213, 524)
	continuer.position = Vector2(size.x * 0.5 + 8, 524)
