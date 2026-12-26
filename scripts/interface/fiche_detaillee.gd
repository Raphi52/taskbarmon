## La fiche d'un Mon en grand : portrait, identité, expérience, potentiels et tenue à gauche ; ligne d'évolution,
## variantes rares et apparences à droite. Elle montre ; fiche_mon.gd choisit le Mon et agit sur les apparences.
extends Control

signal voir_inventaire(uid: int, place: String)
signal voir_competences

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Village := preload("res://scripts/interface/village.gd")
const TenueMon := preload("res://scripts/interface/tenue_mon.gd")
const CarteMon := preload("res://scripts/interface/carte_mon.gd")
const Collection := preload("res://scripts/interface/collection.gd")

const MINIMUM := Vector2(830, 516)
const GAUCHE := 336.0
const ECART := 12.0
## Pieds du grand portrait, et haut de la carte d'identité posée dessous.
const PIED := Vector2(172, 222)
const HAUT_CARTE := 250.0
## Une apparence Steam n'a que son nom : sa carte raccourcit et le Mon descend au milieu de la colonne.
const DESCENTE_ASPECT := 90.0
const HAUTEUR_ASPECT := 72.0
const HAUT_LIGNEE := 200.0
const VARIANTES := 3
const NOMS_VARIANTES := ["I", "II", "III"]

var partie: Partie
## Les variantes déjà trouvées ; sans elle, seules celles de ce Mon se voient.
var collection: Collection
var competences := Button.new()
var tenue: TenueMon
var nom: Label
var niveau: Label
var etat: Label
var xp := ProgressBar.new()
var barres := {}
var marques: Array[Style.Etiquette] = []
var stades: Array[Label] = []
var variantes: Array[Label] = []
var _uid := 0
var _montre := {}
var _apercu: Portrait
var _aspect := false
var _socle := Style.Socle.new(0.92)
var _identite := Panel.new()
var _lignee := Panel.new()
var _trait := Control.new()
var _aspects := PanelContainer.new()
var _puce := Style.Puce.new("", 28)
var _colonne_marques := VBoxContainer.new()
var _titre_xp: Label
var _compte_xp: Label
var _seuil := Style.Etiquette.new(13)
var _compte_variantes: Label
var _vignettes: Array[CarteMon.Vignette] = []
var _etoiles := CarteMon.Etoiles.new([] as Array[bool], 14.0)


## `apercu` et `apparence` restent à fiche_mon.gd, qui les remplit : ils sont seulement posés ici.
func _init(p: Partie, apercu: Portrait, apparence: Control) -> void:
	partie = p
	_apercu = apercu
	custom_minimum_size = MINIMUM
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	_construire_portrait()
	_construire_identite()
	_construire_lignee()
	_aspects.add_theme_stylebox_override("panel", _marge(Style.carte().duplicate(), 14, 10))
	add_child(_aspects)
	var defilement := ScrollContainer.new()
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	defilement.follow_focus = true
	_aspects.add_child(defilement)
	apparence.size_flags_horizontal = SIZE_EXPAND_FILL
	apparence.size_flags_vertical = SIZE_EXPAND_FILL
	defilement.add_child(apparence)
	resized.connect(_disposer)
	visibility_changed.connect(_sur_visibilite)


static func _marge(boite: StyleBox, x: float, y: float) -> StyleBox:
	boite.content_margin_left = x
	boite.content_margin_right = x
	boite.content_margin_top = y
	boite.content_margin_bottom = y
	return boite


func _construire_portrait() -> void:
	add_child(_socle)
	_apercu.avec_ombre = false
	_apercu.process_mode = PROCESS_MODE_DISABLED
	add_child(_apercu)
	_colonne_marques.mouse_filter = MOUSE_FILTER_IGNORE
	_colonne_marques.add_theme_constant_override("separation", 4)
	add_child(_colonne_marques)
	for i: int in 3:
		var marque := Style.Etiquette.new(12)
		marque.size_flags_horizontal = SIZE_SHRINK_BEGIN
		_colonne_marques.add_child(marque)
		marques.append(marque)
	competences.name = "VoirCompetences"
	Style.bouton_secondaire(competences, 13)
	competences.pressed.connect(voir_competences.emit)
	add_child(competences)


## La barre se place une fois habillée : avant, elle garde la hauteur de son pourcentage.
static func _barrer(barre: ProgressBar, cadre: Rect2, couleur: Color) -> void:
	Style.barre(barre, couleur)
	barre.position = cadre.position
	barre.size = cadre.size


func _construire_identite() -> void:
	_identite.mouse_filter = MOUSE_FILTER_IGNORE
	_identite.add_theme_stylebox_override("panel", Style.carte())
	add_child(_identite)
	_puce.position = Vector2(12, 11)
	_identite.add_child(_puce)
	nom = Pose.texte(_identite, Rect2(48, 8, 206, 32), 20, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	nom.add_theme_font_override("font", Style.fonte(900))
	niveau = Pose.texte(_identite, Rect2(256, 8, 68, 32), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	etat = Pose.texte(_identite, Rect2(12, 40, 312, 20), 13, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_titre_xp = Pose.texte(_identite, Rect2(12, 62, 90, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT)
	_identite.add_child(xp)
	_barrer(xp, Rect2(104, 68, 128, 8), Style.ETOILE)
	_compte_xp = Pose.texte(_identite, Rect2(238, 62, 86, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 87.0
	for cle: String in Partie.Caracteristiques.APTITUDES:
		var ligne := Control.new()
		ligne.name = cle
		ligne.position = Vector2(12, y)
		ligne.size = Vector2(312, 21)
		_identite.add_child(ligne)
		var barre := ProgressBar.new()
		ligne.add_child(barre)
		_barrer(barre, Rect2(92, 6, 108, 8), Style.METIERS.get(cle, Style.COMBAT))
		barres[cle] = {
			"ligne": ligne, "barre": barre,
			"nom": Pose.texte(ligne, Rect2(0, 0, 88, 20), 13, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_LEFT),
			"potentiel": Pose.texte(ligne, Rect2(204, 0, 54, 20), 12, Style.SECONDAIRE, true, HORIZONTAL_ALIGNMENT_RIGHT),
			"valeur": Pose.texte(ligne, Rect2(260, 0, 52, 20), 14, Style.ENCRE, true, HORIZONTAL_ALIGNMENT_RIGHT),
		}
		y += 21.0
	tenue = TenueMon.new(partie, 6, 52.0, false)
	tenue.position = Vector2(12, 202)
	tenue.inventaire.connect(voir_inventaire.emit)
	_identite.add_child(tenue)


func _construire_lignee() -> void:
	_lignee.mouse_filter = MOUSE_FILTER_IGNORE
	_lignee.add_theme_stylebox_override("panel", Style.carte())
	add_child(_lignee)
	_trait.mouse_filter = MOUSE_FILTER_IGNORE
	_trait.draw.connect(_peindre_lignee)
	_lignee.add_child(_trait)
	for i: int in 2 + VARIANTES:
		var vignette := CarteMon.Vignette.new()
		vignette.avec_ombre = false
		_lignee.add_child(vignette)
		_vignettes.append(vignette)
		var l := Pose.texte(_lignee, Rect2(), 13, Style.ENCRE)
		(stades if i < 2 else variantes).append(l)
	_lignee.add_child(_seuil)
	_compte_variantes = Pose.texte(_lignee, Rect2(), 13, Style.ENCRE)
	_lignee.add_child(_etoiles)


func _disposer() -> void:
	_colonne_marques.position = Vector2.ZERO
	competences.size = Vector2(118, 34)
	competences.position = Vector2(GAUCHE - competences.size.x, 0)
	var bas := DESCENTE_ASPECT if _aspect else 0.0
	_socle.position = PIED + Vector2(0, bas - 4)
	_apercu.position = PIED + Vector2(0, bas)
	_identite.position = Vector2(0, HAUT_CARTE + bas)
	_identite.size = Vector2(GAUCHE, HAUTEUR_ASPECT if _aspect else size.y - HAUT_CARTE)
	var x := GAUCHE + ECART
	var l := size.x - x
	_lignee.position = Vector2(x, 0)
	_lignee.size = Vector2(l, HAUT_LIGNEE)
	_trait.size = _lignee.size
	_aspects.position = Vector2(x, HAUT_LIGNEE + ECART)
	_aspects.size = Vector2(l, size.y - HAUT_LIGNEE - ECART)
	for i: int in 2:
		var cadre := _cadre_stade(i)
		stades[i].position = Vector2(cadre.position.x, cadre.end.y + 2)
		stades[i].size = Vector2(cadre.size.x, 20)
		_vignettes[i].cadrer(minf(cadre.size.y - 12, cadre.size.x * 0.94), Vector2(cadre.get_center().x, cadre.end.y - 6))
	var debut := _debut_variantes()
	var pas := (l - 8 - debut) / VARIANTES
	_compte_variantes.position = Vector2(debut, 14)
	_compte_variantes.size = Vector2(l - 10 - debut, 20)
	_etoiles.position = Vector2(debut, 36)
	_etoiles.size = Vector2(l - 8 - debut, 18)
	for i: int in VARIANTES:
		var centre := debut + pas * (i + 0.5)
		# Au stade 2, l'engin élargit le dessin : il garde sa colonne.
		_vignettes[2 + i].cadrer(minf(84, pas * (0.82 if _montre.get("stade", 1) == 2 else 1.0)), Vector2(centre, 150))
		variantes[i].position = Vector2(centre - pas * 0.5, 166)
		variantes[i].size = Vector2(pas, 20)
	_placer_seuil()
	_trait.queue_redraw()


func _debut_variantes() -> float:
	return _lignee.size.x * 0.6


func _cadre_stade(i: int) -> Rect2:
	var cote := minf(134, (_debut_variantes() - 26 - 40) * 0.5)
	return Rect2(12 if i == 0 else _debut_variantes() - 14 - cote, 34, cote, 130)


func _placer_seuil() -> void:
	var milieu := (_cadre_stade(0).end.x + _cadre_stade(1).position.x) * 0.5
	_seuil.position = Vector2(milieu - _seuil.size.x * 0.5, 8)


## Les deux stades reliés, l'actuel dans son cadre jaune ; les variantes derrière un filet.
func _peindre_lignee() -> void:
	var actuel: int = _montre.get("stade", 1)
	for i: int in 2:
		var cadre := _cadre_stade(i)
		var bord := Style.JAUNE if i + 1 == actuel else Color.TRANSPARENT
		_trait.draw_style_box(Style.boite(Style.METIERS_PALES.get(_puce.metier, Style.RAIL_BARRE), bord, 4, 20, 0, 0), cadre)
	var a := _cadre_stade(0).end + Vector2(4, -65)
	var b := Vector2(_cadre_stade(1).position.x - 4, a.y)
	Lisse.ligne(_trait, a, b, Style.ENCRE, 3)
	Lisse.polyligne(_trait, PackedVector2Array([b + Vector2(-7, -6), b, b + Vector2(-7, 6)]), Style.ENCRE, 3)
	var x := _debut_variantes() - 3
	Lisse.ligne(_trait, Vector2(x, 18), Vector2(x, _lignee.size.y - 18), Style.RAIL_BARRE, 2)


## Relu chaque seconde : les images ne se rechargent que pour un autre Mon.
func montrer(c: Dictionary, titre: String, role: String) -> void:
	_uid = c.uid
	var espece: Dictionary = partie.especes[c.espece]
	var liee := partie.steam.liee(c.uid)
	if _aspect != liee:
		_aspect = liee
		_disposer()
	_puce.metier = partie.metier(c) if not liee else str(espece.metier)
	nom.text = titre
	Pose.ajuster(nom, 20)
	competences.text = Langues.texte("COMP_OUVRIR")
	competences.visible = not liee
	niveau.visible = not liee
	etat.text = role
	if not liee:
		niveau.text = Langues.texte("FICHE_NIVEAU", [c.niveau])
		var bonus := " +%d%%" % roundi(100 * float(partie.aventure.specialites.get(c.espece, 0))) if c.boss else ""
		etat.text = Langues.metier(_puce.metier) + bonus + " · " + role
	Pose.ajuster(etat, 13)
	_actualiser_marques(c, liee)
	_actualiser_progres(c, liee)
	tenue.actualiser(c.uid)
	_actualiser_lignee(c, espece)


func _actualiser_marques(c: Dictionary, liee: bool) -> void:
	var textes: Array[Dictionary] = []
	if not liee and c.boss:
		textes.append({"texte": Langues.texte("AVENTURE_BOSS", [Langues.nom_espece(partie.especes[c.espece])]), "aide": ""})
	if c.get("vigoureuse", false):
		textes.append({"texte": Langues.texte("SAUVAGE_VIGOUREUSE"),
			"aide": Langues.texte("SAUVAGE_VIGOUREUSE_AIDE", [int(partie.reglages.sauvages.vigoureuse.potentiel_min)])})
	var aspect := c if liee else partie.steam.portee(c.uid)
	if not aspect.is_empty():
		textes.append({"texte": _type(aspect.variante) + " · Steam", "aide": ""})
	elif c.variante > 0:
		textes.append({"texte": _type(c.variante) + " · " + Langues.texte("SHINY_DEMO" if c.get("demo", false) else "STEAM_SUR_PC"), "aide": ""})
	elif c.has("ascendance"):
		textes.append({"texte": Langues.texte("NUR_PARENTS", [c.ascendance.a.uid, c.ascendance.b.uid]), "aide": ""})
	for i: int in marques.size():
		var marque := marques[i]
		marque.visible = i < textes.size()
		if marque.visible:
			marque.montrer(textes[i].texte, null, Style.RAIL, Style.BLANC)
			marque.tooltip_text = textes[i].aide
			marque.mouse_filter = MOUSE_FILTER_STOP if textes[i].aide != "" else MOUSE_FILTER_IGNORE


func _actualiser_progres(c: Dictionary, liee: bool) -> void:
	for controle: Control in [_titre_xp, xp, _compte_xp]:
		controle.visible = not liee
	for cle: String in barres:
		barres[cle].ligne.visible = not liee
	if liee:
		return
	_titre_xp.text = Langues.texte("TALENT_XP")
	var fini: bool = c.niveau >= partie._niveau_max()
	var besoin := partie.xp_pour_niveau(c.niveau)
	xp.value = 100.0 if fini else 100.0 * c.xp / maxf(1.0, besoin)
	_compte_xp.text = "" if fini else "%s/%s" % [Langues.nombre(floorf(c.xp), 0), Langues.nombre(besoin, 0)]
	Pose.ajuster(_titre_xp, 13)
	Pose.ajuster(_compte_xp, 13)
	var stats := partie.stats(c)
	for cle: String in barres:
		var ligne: Dictionary = barres[cle]
		ligne.nom.text = Village.nom(cle)
		ligne.barre.value = c.potentiel[cle]
		ligne.potentiel.text = "%d/100" % c.potentiel[cle]
		ligne.valeur.text = Langues.nombre(float(stats[cle]), 1)
		var aide := Langues.texte("FICHE_POTENTIEL", [c.potentiel[cle]])
		if c.has("ascendance"):
			var parent: Dictionary = c.ascendance[c.ascendance.sources[cle]]
			aide += "\n" + Langues.texte("NUR_ORIGINE", [parent.uid, parent.potentiel[cle], c.ascendance.gain])
		ligne.ligne.tooltip_text = aide


func _type(variante: int) -> String:
	return Langues.texte("SHINY_TYPE", [NOMS_VARIANTES[variante - 1]])


func _trouvee(c: Dictionary, variante: int) -> bool:
	return c.variante == variante or (collection != null and collection.a_la_rare(c.espece, variante))


func _actualiser_lignee(c: Dictionary, espece: Dictionary) -> void:
	var obtenues: Array[bool] = []
	for i: int in VARIANTES:
		obtenues.append(_trouvee(c, i + 1))
	var stade: int = c.get("stade", 1)
	for i: int in 2:
		stades[i].text = Langues.nom_espece(espece, i + 1)
		Pose.ajuster(stades[i], 14)
	for i: int in VARIANTES:
		variantes[i].text = _type(i + 1)
		Pose.ajuster(variantes[i], 12)
	_seuil.montrer(Langues.texte("FICHE_NIVEAU", [partie._niveau_evolution()]), null, Style.BOUTON_CLAIR)
	_placer_seuil()
	_compte_variantes.text = Langues.texte("COLLECTION_VARIANTES", [obtenues.count(true), VARIANTES])
	Pose.ajuster(_compte_variantes, 13)
	_etoiles.obtenues = obtenues
	var montre := {"espece": c.espece, "stade": stade, "variante": c.variante, "obtenues": obtenues}
	if montre == _montre:
		return
	_montre = montre
	for i: int in _vignettes.size():
		var variante: int = c.variante if i < 2 else i - 1
		var fiche := espece.duplicate()
		fiche.portrait = {"uid": 0, "stade": i + 1 if i < 2 else stade, "variante": variante,
			"decalage_teinte": partie.decalage_teinte(espece, variante)}
		_vignettes[i].montrer(fiche, CarteMon.Etat.OBTENUE if i < 2 or obtenues[i - 2] else CarteMon.Etat.INCONNUE)
	_disposer()


## Cinq dessins de 512 px : ils repartent avec la fiche.
func _sur_visibilite() -> void:
	if is_visible_in_tree() or not is_inside_tree():
		return
	_montre = {}
	for vignette: CarteMon.Vignette in _vignettes:
		vignette.vider()
