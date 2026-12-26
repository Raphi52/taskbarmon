## L'habillage de tout le jeu : couleurs, police, formes et composants (art/direction-artistique.md). Aucune autre page
## n'invente une couleur ou une forme : elle prend ici, ou le composant s'ajoute ici.
##
## COMPOSANTS (tout est `static`, à appeler par Style.<nom>) :
##   fonte(poids)                 Nunito : 800 titres, 700 libellés, 600 texte, 900 noms de Mons. Repli Noto Sans SC.
##   icone(nom)                   icône 3D cartoon en couleurs, à ne pas teinter (outils-art/icones_interface.gd) : aventure,
##                                equipe, inventaire, expedition, collection, village, atelier, ressources, reglages,
##                                metier-mine, -ferme, -atelier, -cuisine, combat, recolte, cadenas, carnet, trophee, crayon,
##                                talents.
##   fond_panneau()               dégradé bleu lavande du panneau (StyleBox).
##   carte(rayon)                 carte blanche sans bordure (StyleBox).
##   rail()                       fond du rail d'onglets sombre (StyleBox).
##   onglet_rail(bouton)          habille un onglet du rail : icône seule, ovale vert vif quand il est ouvert.
##   relief(fond, ...)            bouton épais à contour noir (StyleBox) ; son état `ENFONCE` descend de trois pixels.
##   animer(b)                    survol et appui : le bouton grossit à peine, puis se tasse. Déjà fait par les bouton_*.
##   Vedette.new(rayon)           le fond d'un Mon : couleur du métier, rayons, ombre au sol et cadre de sa rareté :
##                                `montrer(metier, rarete)`. Le Mon se pose par-dessus et peut en déborder.
##   Medaille.new(cote)           étoile I, II ou III d'une rare : `variante`.
##   bouton_principal(b, taille)  jaune, encre : UNE action par écran, la plus utile.
##   bouton_secondaire(b, taille) blanc, encre : les autres actions.
##   bouton_danger(b, taille)     corail pâle : une action qui fait perdre quelque chose.
##   bouton_rond(b)               disque sombre, signe blanc : « ? » et « × ».
##   bouton_carte(b, rayon)       carte blanche à choisir : bord jaune quand elle l'est ; `alpha` la laisse voir le fond.
##   Capsule.new()                choix entre deux à quatre vues : `ajouter(libellé, rappel)` rend chaque bouton.
##   Puce.new(metier, cote)       carré de couleur et icône d'une statistique : mine, ferme, atelier, cuisine, combat, recolte.
##                                Le même sur toutes les pages ; le dessin d'une ressource (cristal, blé) ne la remplace pas.
##   barre(b, couleur)            habille une ProgressBar en barre de progression de 8 px sur rail gris bleuté.
##   BarreVie.new()               barre de vie de 18 px, chiffre au milieu, rouge sous 30 % : `montrer(vie, total)`.
##   pastille(label, fond, encre) habille un Label en étiquette ronde ; `pastille_sombre(label)` sur une image.
##   Etiquette.new(taille)        étiquette ronde avec son icône : `montrer(texte, icône, fond, encre, teinte de l'icône)`.
##   repere(dessin, centre, r, e) disque d'état qui se lit sans la couleur : plus (LIBRE), coche (COMPLET), cadenas (VERROU).
##   couleur_effet(cle)           couleur vive d'une statistique : sa puce et sa barre.
##   fond_effet(cle)              fond pâle d'un objet ou d'une carte selon ce qu'il améliore (métier, combat, récolte).
##   ouvert_en_bas(boite)         les coins du haut deviennent droits : le pied blanc d'une carte.
##   anneau_selection(rayon)      anneau jaune de 4 px autour de l'objet choisi (StyleBox).
##   dessiner_barre(...)          même barre, dégradée, tracée par la page Aventure : « 43 / 43 » au milieu.
##   dessiner_puce(...)           la Puce, tracée par une page qui dessine déjà son cadre.
##   Socle.new()                  halo de cercles fins sous un Mon : le centre de l'ovale est le milieu du nœud.
##   titre_page(parent)           titre blanc en haut à gauche et son filet ; rend le Label.
##   texte_clair(label, taille)   texte posé sur le fond coloré : blanc à liseré pour un titre, encre sous 20 px.
##   texte_carte(label, taille)   texte sombre sur une carte blanche : poids et couleur en option.
##   defilement(barre, clair)     habille une VScrollBar : pouce fin, clair sur le fond, bleuté sur une carte.
##   bouton_capsule(b)            un bouton de Capsule posé à la main sur un fond RAIL : pilule blanche quand il est choisi.
##   bouton_choix(b, taille)      un choix parmi plusieurs sur une carte : clair, puis sombre quand il est choisi.
##   interrupteur(b, taille)      CheckButton à texte sombre, pour une carte blanche.
##   curseur(slider)              habille un HSlider : rail clair, part remplie bleue, poignée blanche.
##   L'infobulle, l'interrupteur (CheckButton), le bouton et la barre de défilement de base sont dans theme().
extends RefCounted

const Langues := preload("res://scripts/interface/langues.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
## Une classe interne ne voit pas les fonctions du fichier qui la contient : elle passe par lui.
const Style := preload("res://scripts/interface/style.gd")

# --- Couleurs ------------------------------------------------------------------------------------------------------

const ENCRE := Color("2f3142")
const SECONDAIRE := Color("666b85")
const BLANC := Color.WHITE
const FOND_HAUT := Color("7197ea")
const FOND_MILIEU := Color("a5b1f3")
const FOND_BAS := Color("dcd8f9")
const CARTE_BAS := Color("f3f5ff")
const RAIL := Color("34364a")
## L'onglet ouvert, dans le rail seulement.
const VIF := Color("b4f445")
const RAIL_BARRE := Color("e6e9f7")
const BOUTON_CLAIR := Color("eceffb")
const POUCE := Color("a9b0d3")
const PALE_SURVOL := Color("dfe4fa")
const JAUNE := Color("ffd93d")
const ETOILE := Color("f5b800")
const ETOILE_VIDE := Color("c9cde0")
const REUSSITE := Color("2fbf7c")
const DANGER := Color("ff5f6d")
const INFO := Color("4c7dff")
const COMBAT := Color("ff6b6b")
const COMBAT_PALE := Color("ffe4e4")
## La branche des compétences, posée sur le dégradé.
const BRANCHE := Color("cfd7f7")
const BRANCHE_FEUILLE := Color("7fdba6")
## Les mêmes en texte sur une carte blanche : 4,5 pour 1 au moins.
const REUSSITE_TEXTE := Color("187a4a")
const DANGER_TEXTE := Color("c62f40")
const INFO_TEXTE := Color("2f5bd0")
const JAUNE_PALE := Color("fff3bf")
## Un tampon ou une coupe pas encore gagnés, sur blanc.
const TAMPON_VIDE := Color("8489a3")
const METIERS := {"mine": Color("8b5cf6"), "ferme": Color("2fae66"), "atelier": Color("f58a1f"), "cuisine": Color("ef5a93")}
## L'icône de chaque statistique : les quatre métiers et les deux rôles d'aventure.
const ICONES_EFFETS := {"mine": "metier-mine", "ferme": "metier-ferme", "atelier": "metier-atelier",
	"cuisine": "metier-cuisine", "combat": "combat", "recolte": "recolte"}
const METIERS_PALES := {"mine": Color("efe8ff"), "ferme": Color("e2f8ea"), "atelier": Color("ffeedc"), "cuisine": Color("ffe6ef")}
## Commun, Peu commun, Rare, Épique, Légendaire : beige, vert, bleu, violet, orange, éclaircis pour des cases blanches.
## `QUALITES` borde, `QUALITES_PALES` remplit, `QUALITES_TEXTES` écrit sur le fond pâle.
const QUALITES: Array[Color] = [Color("cbaa86"), Color("5fcb72"), Color("4ea6ff"), Color("b873f2"), Color("ffa938")]
const QUALITES_PALES: Array[Color] = [Color("faf3ea"), Color("dff7e4"), Color("dcedff"), Color("f0e2ff"), Color("ffeccf")]
const QUALITES_TEXTES: Array[Color] = [Color("7a5532"), Color("1a7135"), Color("1c5fae"), Color("7a32b8"), Color("935000")]
## Ce qui n'est pas encore possible.
const ETEINT := Color("f1f2f8")
const INACTIF := Color("e4e7f4")
## Filet autour d'un bouton blanc posé sur une carte blanche.
const LISERE := Color("d5dcff")
const REUSSITE_CHOISIE := Color("d9f5e6")
## Fond d'une place à remplir, d'un camp, d'un ennemi : posés sur une carte blanche.
const PLACE := Color("f1f3fd")
const PLACE_SURVOL := Color("e6ebfd")
const INFO_PALE := Color("dfe8ff")
const DANGER_PALE := Color("ffeef0")
const REUSSITE_PALE := Color("e2f8ea")

## Le contour noir des Mons, des boutons et des titres (art/direction-artistique.md).
const CONTOUR := Color("15131f")
const CONTOUR_INACTIF := Color("b3b8d0")
## Les deux teintes du cadre d'un Mon selon sa variante : commun, puis Shiny I, II et III (l'arc-en-ciel est au shader).
const CADRES: Array[Color] = [Color("ffffff"), Color("ffcf2e"), Color("38e1ff"), Color("ff7ac8")]
const CADRES_BAS: Array[Color] = [Color("dfe4fa"), Color("ff8a00"), Color("7a4dff"), Color("7a4dff")]

## Le trait prune des Mons et des décors, et l'ombre posée sous leurs pieds.
const TRAIT := Color("2b2033")
const OMBRE_SOL := Color("1f3b4a", 0.3)
## Haut et bas des barres de vie dégradées.
const VIE_ENNEMI: Array[Color] = [Color("ff8c8c"), DANGER]
const VIE_EQUIPE: Array[Color] = [Color("5fdc9d"), REUSSITE]
const RECOLTE: Array[Color] = [Color("7fa6ff"), INFO]
## Bois de la pancarte, comme dans les décors : face, ombre, reflet.
const BOIS := Color("cf8a4e")
const BOIS_OMBRE := Color("a05d36")
const BOIS_REFLET := Color("f0bd85")
const CORDE := Color("e6c48c")

const TAILLE_TEXTE := 14
const TAILLE_PETIT := 12
## Le blanc sur le dégradé commence ici.
const TAILLE_BLANC := 20
## Le titre d'une page : blanc, cerné de noir comme le nom d'une attaque.
const TAILLE_TITRE := 30
const NUNITO := preload("res://assets/polices/Nunito.ttf")

const FILET := Rect2(114, 51, 684, 2)

# --- Mouvements ----------------------------------------------------------------------------------------------------

## Secondes : un survol, un choix, une arrivée. Rien ne bouge en permanence.
const DUREE_SURVOL := 0.12
const DUREE_ARRIVEE := 0.2
const DUREE_PAGE := 0.18
const SURVOL := 1.03
const APPUI := 0.97

static var _theme: WeakRef
static var _fontes: Dictionary[int, WeakRef] = {}
static var _boites: Dictionary[String, StyleBoxTexture] = {}


## Le moteur partage chaque image tant qu’une vue la garde. Les pages fermées et les
## bâtiments hors champ ne réservent donc rien au démarrage de la bande.
static func illustration(id: String) -> Texture2D:
	return load("res://assets/caravane/%s.png" % id) as Texture2D


## L'œuf annonce le métier du Mon qui grandit dedans. Sans métier connu : l'œuf à l'étoile.
static func oeuf(metier := "") -> Texture2D:
	return illustration("oeuf") if metier.is_empty() else load("res://assets/objets/oeuf-%s.png" % metier) as Texture2D


static func icone(nom: String) -> Texture2D:
	return load("res://assets/interface/%s.png" % nom) as Texture2D


# --- Police --------------------------------------------------------------------------------------------------------

## Partagée entre les fenêtres, relâchée avec la dernière.
static func fonte(poids := 700) -> Font:
	var gardee: FontVariation = _fontes[poids].get_ref() if _fontes.has(poids) else null
	if gardee != null:
		return gardee
	var chinois := FontVariation.new()
	chinois.base_font = preload(Langues.CHEMIN_POLICE)
	# Noto Sans SC n'est embarquée qu'en maigre : le moteur l'épaissit pour suivre les titres.
	chinois.variation_embolden = clampf((poids - 500) / 400.0, 0.0, 0.9)
	# Ses lignes sont plus hautes que celles de Nunito : sans cela, chaque texte du jeu prendrait deux pixels de plus.
	chinois.spacing_top = -2
	var v := FontVariation.new()
	v.base_font = NUNITO
	v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): poids}
	v.fallbacks = [chinois]
	_fontes[poids] = weakref(v)
	return v


## La même police resserrée, pour le titre de la bande quand même sa forme courte déborde.
static func fonte_etroite() -> Font:
	var v := FontVariation.new()
	v.base_font = fonte(700)
	v.variation_transform = Transform2D(Vector2(0.86, 0), Vector2(0, 1), Vector2.ZERO)
	# Le moteur rétrécit la lettre sans son avance : la rapprocher aussi.
	v.spacing_glyph = -1
	return v


# --- Formes --------------------------------------------------------------------------------------------------------

## Neuf zones extensibles : les angles gardent leur rayon, le dégradé s'étire en hauteur.
static func _degrade(nom: String, couleurs: Array[Color], positions: Array[float], rayon: int, hauteur := 0) -> StyleBoxTexture:
	if _boites.has(nom):
		return _boites[nom]
	var cote := rayon * 2 + 6
	var haut := maxi(hauteur, cote)
	var fondu := Gradient.new()
	fondu.colors = PackedColorArray(couleurs)
	fondu.offsets = PackedFloat32Array(positions)
	var image := Image.create_empty(cote, haut, false, Image.FORMAT_RGBA8)
	for y: int in haut:
		var teinte := fondu.sample(float(y) / (haut - 1))
		image.fill_rect(Rect2i(0, y, cote, 1), teinte)
		var bord := mini(y, haut - 1 - y) + 0.5
		if bord >= rayon:
			continue
		for x: int in rayon:
			var distance := rayon - Vector2(rayon - x - 0.5, rayon - bord).length()
			var pixel := Color(teinte, teinte.a * clampf(distance + 0.5, 0.0, 1.0))
			image.set_pixel(x, y, pixel)
			image.set_pixel(cote - 1 - x, y, pixel)
	var forme := StyleBoxTexture.new()
	forme.texture = ImageTexture.create_from_image(image)
	forme.set_texture_margin_all(rayon)
	forme.set_content_margin_all(0)
	_boites[nom] = forme
	return forme


static func fond_panneau() -> StyleBoxTexture:
	return _degrade("panneau", [FOND_HAUT, FOND_MILIEU, FOND_BAS], [0.0, 0.52, 1.0], 26, 602)


static func carte(rayon := 20) -> StyleBoxTexture:
	return _degrade("carte%d" % rayon, [BLANC, CARTE_BAS], [0.0, 1.0], rayon)


static func rail() -> StyleBoxFlat:
	return boite(Color(RAIL, 0.85), Color.TRANSPARENT, 0, 30, 0, 0)


static func couleur_effet(cle: String) -> Color:
	return METIERS.get(cle, COMBAT if cle == "combat" else REUSSITE_TEXTE)


static func fond_effet(cle: String) -> Color:
	return METIERS_PALES.get(cle, COMBAT_PALE if cle == "combat" else JAUNE_PALE)


static func ouvert_en_bas(forme: StyleBoxFlat) -> StyleBoxFlat:
	forme.corner_radius_top_left = 0
	forme.corner_radius_top_right = 0
	return forme


static func anneau_selection(rayon := 20) -> StyleBoxFlat:
	var anneau := boite(Color.TRANSPARENT, JAUNE, 4, rayon + 4, 0, 0)
	anneau.draw_center = false
	# L'anneau entoure la carte sans rien couvrir d'elle.
	anneau.set_expand_margin_all(4)
	return anneau


# --- Boutons -------------------------------------------------------------------------------------------------------

enum { LEVE, ENFONCE, INERTE }


## Un bouton qu'on a envie d'enfoncer : contour noir, tranche épaisse dessous. Enfoncé, il descend sur sa tranche. Le
## texte suit ; l'encombrement reste le même dans les trois états.
static func relief(fond: Color, rayon: int, marge: float, etat := LEVE) -> StyleBoxFlat:
	var s := boite(fond, CONTOUR if etat != INERTE else CONTOUR_INACTIF, 2, rayon, marge, 2)
	if etat == LEVE:
		s.border_width_bottom = 5
		s.content_margin_top = 0
		s.content_margin_bottom = 4
	elif etat == ENFONCE:
		s.expand_margin_top = -3
		s.content_margin_top = 3
		s.content_margin_bottom = 1
	return s


## Un mouvement court, jamais en boucle. Un bouton caché ou hors de l'arbre reste à sa taille.
static func animer(b: BaseButton) -> void:
	if b.has_meta(&"anime"):
		return
	b.set_meta(&"anime", true)
	var aller := func(echelle: float) -> void:
		if not b.is_visible_in_tree():
			b.scale = Vector2.ONE
			return
		if b.disabled:
			echelle = 1.0
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2.ONE * echelle, DUREE_SURVOL).set_ease(Tween.EASE_OUT) \
			.set_trans(Tween.TRANS_BACK)
	b.mouse_entered.connect(aller.bind(SURVOL))
	b.mouse_exited.connect(aller.bind(1.0))
	b.button_down.connect(aller.bind(APPUI))
	b.button_up.connect(func() -> void: aller.call(SURVOL if b.is_hovered() else 1.0))
	b.hidden.connect(func() -> void: b.scale = Vector2.ONE)


static func _reliefs(b: Button, normal: Color, survol: Color, appui: Color, inactif: Color, rayon: int, marge: float) -> void:
	b.add_theme_stylebox_override("normal", relief(normal, rayon, marge))
	b.add_theme_stylebox_override("hover", relief(survol, rayon, marge))
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, relief(appui, rayon, marge, ENFONCE))
	b.add_theme_stylebox_override("disabled", relief(inactif, rayon, marge, INERTE))
	b.add_theme_stylebox_override("focus", _focus(rayon))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	animer(b)


## L'anneau du clavier entoure le contour noir au lieu de le couvrir.
static func _focus(rayon: int) -> StyleBoxFlat:
	var s := boite(Color.TRANSPARENT, INFO, 3, rayon + 3, 0, 0)
	s.set_expand_margin_all(3)
	return s


static func _etats(b: Button, normal: Color, survol: Color, appui: Color, inactif: Color, rayon: int, marge: float) -> void:
	b.add_theme_stylebox_override("normal", boite(normal, Color.TRANSPARENT, 0, rayon, marge, 2))
	b.add_theme_stylebox_override("hover", boite(survol, Color.TRANSPARENT, 0, rayon, marge, 2))
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, boite(appui, Color.TRANSPARENT, 0, rayon, marge, 2))
	b.add_theme_stylebox_override("disabled", boite(inactif, Color.TRANSPARENT, 0, rayon, marge, 2))
	b.add_theme_stylebox_override("focus", boite(Color.TRANSPARENT, INFO, 3, rayon, 0, 0))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func _encre(b: Button, couleur: Color, inactive: Color) -> void:
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		b.add_theme_color_override(propriete, couleur)
	b.add_theme_color_override("font_disabled_color", inactive)


static func bouton_principal(b: Button, taille := 16) -> void:
	_reliefs(b, JAUNE, Color("ffe873"), Color("f7c91c"), INACTIF, 16, 8)
	_encre(b, CONTOUR, SECONDAIRE)
	b.add_theme_font_override("font", fonte(900))
	b.add_theme_font_size_override("font_size", taille)


static func bouton_secondaire(b: Button, taille := 14) -> void:
	_reliefs(b, BLANC, PALE_SURVOL, BRANCHE, ETEINT, 14, 8)
	_encre(b, ENCRE, SECONDAIRE)
	b.add_theme_font_override("font", fonte(800))
	b.add_theme_font_size_override("font_size", taille)


static func bouton_carte(b: Button, rayon := 18, alpha := 1.0) -> void:
	_etats(b, Color(BLANC, alpha), Color(BLANC, minf(1.0, alpha + 0.2)), Color(BLANC, minf(1.0, alpha + 0.25)), Color(BLANC, alpha * 0.5), rayon, 0)
	_encre(b, ENCRE, SECONDAIRE)
	for etat: String in ["normal", "hover"]:
		var libre: StyleBoxFlat = b.get_theme_stylebox(etat)
		libre.border_color = CONTOUR
		libre.set_border_width_all(2)
		libre.border_width_bottom = 4
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, choisie(b.get_theme_stylebox(etat)))
	animer(b)


## Ce qui est choisi : bord jaune épais, cerné de noir.
static func choisie(s: StyleBoxFlat) -> StyleBoxFlat:
	s.border_color = JAUNE
	s.set_border_width_all(4)
	s.shadow_color = CONTOUR
	s.shadow_size = 2
	return s


static func bouton_danger(b: Button, taille := 14) -> void:
	_reliefs(b, DANGER_PALE, Color("ffe0e4"), Color("ffd6db"), ETEINT, 14, 8)
	_encre(b, DANGER_TEXTE, SECONDAIRE)
	b.add_theme_font_override("font", fonte(800))
	b.add_theme_font_size_override("font_size", taille)


static func bouton_rond(b: Button) -> void:
	_reliefs(b, RAIL, Color("4a4d68"), Color("23253a"), RAIL, 18, 0)
	_encre(b, BLANC, BLANC)
	b.add_theme_font_override("font", fonte(800))
	b.add_theme_font_size_override("font_size", 19)


static func onglet_rail(b: Button) -> void:
	b.toggle_mode = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# L'image ne pousse pas la hauteur du bouton : dix onglets tiennent dans le rail.
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 40)
	_etats(b, Color.TRANSPARENT, Color(BLANC, 0.14), VIF, Color.TRANSPARENT, 28, 0)
	for etat: String in ["pressed", "hover_pressed"]:
		var ouvert: StyleBoxFlat = b.get_theme_stylebox(etat)
		ouvert.border_color = CONTOUR
		ouvert.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", boite(Color.TRANSPARENT, BLANC, 3, 28, 0, 0))
	animer(b)


static func bouton_capsule(b: Button, taille := 13) -> void:
	b.toggle_mode = true
	_etats(b, Color.TRANSPARENT, Color(BLANC, 0.14), BLANC, Color.TRANSPARENT, 15, 8)
	b.add_theme_stylebox_override("focus", boite(Color.TRANSPARENT, JAUNE, 2, 15, 0, 0))
	_encre(b, BLANC, Color("b9bdd3"))
	for etat: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(etat, ENCRE)
	b.add_theme_font_override("font", fonte(700))
	b.add_theme_font_size_override("font_size", taille)


static func bouton_choix(b: Button, taille := 13) -> void:
	bouton_secondaire(b, taille)
	b.toggle_mode = true
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, relief(RAIL, 14, 8, ENFONCE))
		b.add_theme_color_override("font_%s_color" % etat, BLANC)


static func interrupteur(b: CheckButton, taille := 15) -> void:
	_encre(b, ENCRE, SECONDAIRE)
	b.add_theme_font_override("font", fonte(700))
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_stylebox_override("focus", boite(Color.TRANSPARENT, INFO, 3, 10, 0, 0))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## « … » plutôt que déborder du cadre.
static func couper(texte: Control) -> void:
	texte.set("clip_text", true)
	texte.set("text_overrun_behavior", TextServer.OVERRUN_TRIM_ELLIPSIS)


## Tab et les flèches sautent les actions indisponibles. Le dernier clic peut
## désactiver sa propre action sans perdre la position du clavier dans la page.
static func desactiver(bouton: Button, inactif: bool) -> void:
	bouton.disabled = inactif
	bouton.focus_mode = Control.FOCUS_CLICK if inactif else Control.FOCUS_ALL


# --- Textes et étiquettes -----------------------------------------------------------------------------------------

## Texte posé sur une carte blanche.
static func texte_carte(label: Label, taille: int, poids := 700, couleur := ENCRE) -> void:
	label.add_theme_font_override("font", fonte(poids))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


## Le blanc ne se lit pas en petit sur le dégradé (2,9 pour 1) : sous 20 px, l'encre.
static func texte_clair(label: Label, taille: int, poids := 700) -> void:
	if taille < TAILLE_BLANC:
		texte_carte(label, taille, poids)
		return
	label.add_theme_font_override("font", fonte(maxi(poids, 900)))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", BLANC)
	label.add_theme_color_override("font_outline_color", CONTOUR)
	label.add_theme_constant_override("outline_size", roundi(taille * 0.3))


## Un petit chiffre blanc cerné de noir : il se lit sur un Mon comme sur la couleur d'un métier.
static func texte_cerne(label: Label, taille: int) -> void:
	texte_carte(label, taille, 900, BLANC)
	label.add_theme_color_override("font_outline_color", CONTOUR)
	label.add_theme_constant_override("outline_size", 6)


static func pastille(label: Label, fond: Color, encre: Color, taille := 13) -> void:
	label.add_theme_font_override("font", fonte(800))
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", encre)
	label.add_theme_stylebox_override("normal", boite(fond, Color.TRANSPARENT, 0, 10, 7, 1))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func pastille_sombre(label: Label, taille := 12) -> void:
	pastille(label, Color(RAIL, 0.92), BLANC, taille)


## Le filet clair sous le titre d'une page.
static func filet_titre() -> GradientTexture2D:
	var fondu := GradientTexture2D.new()
	fondu.gradient = Gradient.new()
	fondu.gradient.colors = PackedColorArray([Color(BLANC, 0.69), Color(BLANC, 0.19)])
	fondu.width = 128
	fondu.height = 1
	return fondu


static func titre_page(parent: Control) -> Label:
	var titre := Label.new()
	texte_clair(titre, TAILLE_TITRE, 900)
	titre.position = Vector2(114, 12)
	titre.size = Vector2(684, 34)
	titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	titre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(titre)
	var filet := TextureRect.new()
	filet.texture = filet_titre()
	filet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	filet.position = FILET.position
	filet.size = FILET.size
	filet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(filet)
	return titre


# --- Barres --------------------------------------------------------------------------------------------------------

static func curseur(c: HSlider) -> void:
	c.add_theme_stylebox_override("slider", boite(RAIL_BARRE, Color.TRANSPARENT, 0, 4, 0, 4))
	for etat: String in ["grabber_area", "grabber_area_highlight"]:
		c.add_theme_stylebox_override(etat, boite(INFO, Color.TRANSPARENT, 0, 4, 0, 4))
	for etat: String in ["grabber", "grabber_highlight", "grabber_disabled"]:
		c.add_theme_icon_override(etat, _poignee(INFO.darkened(0.25) if etat.ends_with("highlight") else INFO))
	c.add_theme_stylebox_override("focus", boite(Color.TRANSPARENT, INFO, 3, 8, 0, 0))
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Disque blanc cerné de 22 px, bord lissé.
static func _poignee(bord: Color) -> ImageTexture:
	var image := Image.create_empty(22, 22, false, Image.FORMAT_RGBA8)
	for y: int in 22:
		for x: int in 22:
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(11, 11))
			image.set_pixel(x, y, Color(BLANC.lerp(bord, clampf(d - 6.5, 0.0, 1.0)), clampf(11.0 - d, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)


## `rayon` : la moitié de la hauteur, pour des bouts ronds.
static func barre(b: ProgressBar, couleur: Color, fond := RAIL_BARRE, rayon := 4) -> void:
	b.show_percentage = false
	b.custom_minimum_size.y = 8
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", boite(fond, Color.TRANSPARENT, 0, rayon, 0, 0))
	b.add_theme_stylebox_override("fill", boite(couleur, Color.TRANSPARENT, 0, rayon, 0, 0))


static func defilement(b: VScrollBar, clair := true) -> void:
	# Les marges du rail fixent sa largeur, celles du curseur sa taille minimale.
	b.add_theme_stylebox_override("scroll", boite(Color(BLANC if clair else ENCRE, 0.12), Color.TRANSPARENT, 0, 3, 3, 0))
	var pouce := boite(Color(BLANC, 0.75) if clair else POUCE, Color.TRANSPARENT, 0, 3, 0, 10)
	for etat: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		b.add_theme_stylebox_override(etat, pouce)


## `texte` se lit sur le rail comme sur la couleur grâce à son liseré.
static func dessiner_barre(cible: CanvasItem, cadre: Rect2, part: float, couleurs: Array[Color], texte := "", taille := 13) -> void:
	var rayon := roundi(cadre.size.y * 0.5)
	cible.draw_style_box(boite(Color("dfe3f4"), Color.TRANSPARENT, 0, rayon, 0, 0), cadre)
	if part > 0.0:
		var pleine := Rect2(cadre.position, Vector2(maxf(cadre.size.y, cadre.size.x * minf(part, 1.0)), cadre.size.y))
		cible.draw_style_box(_degrade("barre%s%d" % [couleurs[1].to_html(), rayon], couleurs, [0.0, 1.0], rayon), pleine)
	if texte.is_empty():
		return
	var f := fonte(800)
	var origine := cadre.position + Vector2(0, (cadre.size.y + f.get_ascent(taille) - f.get_descent(taille)) * 0.5)
	cible.draw_string_outline(f, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x, taille, 4, Color(ENCRE, 0.85))
	cible.draw_string(f, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, cadre.size.x, taille, BLANC)


static func dessiner_puce(cible: CanvasItem, cadre: Rect2, metier: String, image: Texture2D) -> void:
	cible.draw_style_box(boite(couleur_effet(metier).lightened(0.25), CONTOUR, 2 if cadre.size.x >= 24 else 1,
		roundi(cadre.size.x / 3.0), 0, 0), cadre)
	if image != null:
		cible.draw_texture_rect(image, Rect2(cadre.get_center() - cadre.size * 0.46, cadre.size * 0.92), false)


# --- Repères d'état ------------------------------------------------------------------------------------------------

enum Repere { LIBRE, COMPLET, VERROU }


static func repere(cible: CanvasItem, centre: Vector2, rayon: float, etat: Repere) -> void:
	var fond: Color = [JAUNE, REUSSITE_TEXTE, SECONDAIRE][etat]
	var encre := ENCRE if etat == Repere.LIBRE else BLANC
	var r := rayon * 0.48
	Lisse.cercle(cible, centre, rayon + 2.0, BLANC)
	Lisse.cercle(cible, centre, rayon, fond)
	match etat:
		Repere.LIBRE:
			Lisse.ligne(cible, centre - Vector2(r, 0), centre + Vector2(r, 0), encre, 2.4)
			Lisse.ligne(cible, centre - Vector2(0, r), centre + Vector2(0, r), encre, 2.4)
		Repere.COMPLET:
			Lisse.polyligne(cible, PackedVector2Array([centre + Vector2(-r, 0), centre + Vector2(-r * 0.25, r * 0.75),
				centre + Vector2(r, -r * 0.75)]), encre, 2.4)
		Repere.VERROU:
			Lisse.arc(cible, centre - Vector2(0, r * 0.2), r * 0.6, PI, TAU, encre, 1.8)
			Lisse.rect(cible, Rect2(centre - Vector2(r, r * 0.2), Vector2(r * 2.0, r * 1.3)), encre, 1.5)


# --- Composants qui se dessinent -----------------------------------------------------------------------------------

## Icône d'une statistique sur son carré de couleur.
class Puce:
	extends Control
	var metier := "":
		set(valeur):
			metier = valeur
			# Gardée ici : une image chargée pendant le dessin serait rendue avant l'affichage.
			_icone = Style.icone(ICONES_EFFETS[metier]) if ICONES_EFFETS.has(metier) else null
			queue_redraw()
	var _icone: Texture2D

	func _init(p_metier := "", cote := 24.0) -> void:
		metier = p_metier
		custom_minimum_size = Vector2(cote, cote)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if _icone == null:
			return
		Style.dessiner_puce(self, Rect2(Vector2.ZERO, size), metier, _icone)


## Choix entre plusieurs vues : pilule blanche sur la vue ouverte. Les boutons se partagent la largeur selon leur texte.
class Capsule:
	extends PanelContainer
	var boutons: Array[Button] = []
	var _rangee := HBoxContainer.new()
	var _groupe := ButtonGroup.new()

	func _init() -> void:
		add_theme_stylebox_override("panel", Style.boite(RAIL, Color.TRANSPARENT, 0, 18, 3, 3))
		_rangee.add_theme_constant_override("separation", 0)
		add_child(_rangee)

	func ajouter(libelle: String, rappel: Callable) -> Button:
		var b := Button.new()
		Style.bouton_capsule(b)
		b.button_group = _groupe
		b.button_pressed = boutons.is_empty()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(rappel)
		_rangee.add_child(b)
		boutons.append(b)
		ecrire(boutons.size() - 1, libelle)
		return b

	## La part de largeur suit la longueur du texte dans la langue du joueur.
	func ecrire(i: int, libelle: String) -> void:
		boutons[i].text = libelle
		boutons[i].size_flags_stretch_ratio = maxf(1.0, Style.fonte(700).get_string_size(libelle, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 24.0)


## Étiquette ronde avec son icône : un rôle, une ressource, un gain.
class Etiquette:
	extends PanelContainer
	var image := TextureRect.new()
	var label := Label.new()

	func _init(taille := 12, cote := 16.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var rangee := HBoxContainer.new()
		rangee.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rangee.alignment = BoxContainer.ALIGNMENT_CENTER
		rangee.add_theme_constant_override("separation", 4)
		add_child(rangee)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size = Vector2(cote, cote)
		image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rangee.add_child(image)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", Style.fonte(800))
		label.add_theme_font_size_override("font_size", taille)
		rangee.add_child(label)

	func montrer(texte: String, icone_vue: Texture2D, fond: Color, encre := ENCRE, teinte := Color.WHITE) -> void:
		label.text = texte
		label.add_theme_color_override("font_color", encre)
		image.texture = icone_vue
		image.visible = icone_vue != null
		image.modulate = teinte
		add_theme_stylebox_override("panel", Style.boite(fond, Color.TRANSPARENT, 0, 11, 8, 2))
		reset_size()


## Barre de vie : le chiffre se lit sur le rail comme sur la couleur.
class BarreVie:
	extends Control
	const ROUGE_SOUS := 0.3
	var vie := 0.0
	var total := 1.0

	func _init() -> void:
		custom_minimum_size.y = 18
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func montrer(p_vie: float, p_total: float) -> void:
		vie = p_vie
		total = maxf(1.0, p_total)
		queue_redraw()

	func _draw() -> void:
		var part := clampf(vie / total, 0.0, 1.0)
		draw_style_box(Style.boite(RAIL_BARRE, Color.TRANSPARENT, 0, 9, 0, 0), Rect2(Vector2.ZERO, size))
		if part > 0.0:
			var couleur := DANGER if part < ROUGE_SOUS else REUSSITE
			draw_style_box(Style.boite(couleur, Color.TRANSPARENT, 0, 9, 0, 0), Rect2(0, 0, maxf(size.y, size.x * part), size.y))
		var police_vie := Style.fonte(800)
		var origine := Vector2(0, (size.y + police_vie.get_ascent(12) - police_vie.get_descent(12)) * 0.5)
		draw_string_outline(police_vie, origine, str(ceili(vie)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, 4, ENCRE)
		draw_string(police_vie, origine, str(ceili(vie)), HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, BLANC)


## Le fond d'un Mon : la couleur de son métier s'éclaire derrière lui, des rayons en partent, son ombre le pose au sol.
## Le cadre dit la rareté : blanc pour un commun, or, glace ou arc-en-ciel pour une rare, dont les rayons brillent.
class Vedette:
	extends ColorRect
	const CODE := """
shader_type canvas_item;
uniform vec2 taille = vec2(100.0);
uniform float rayon = 20.0;
uniform float trait = 2.5;
uniform float cadre = 4.0;
uniform vec3 couleur = vec3(0.5);
uniform vec3 cadre_haut = vec3(1.0);
uniform vec3 cadre_bas = vec3(1.0);
uniform int rarete = 0;
uniform vec2 foyer = vec2(0.5, 0.45);
uniform vec3 ombre = vec3(0.5, 0.88, 0.0);
const vec3 NOIR = vec3(0.082, 0.075, 0.122);

float boite(vec2 p, float retrait) {
	vec2 q = abs(p - taille * 0.5) - taille * 0.5 + rayon;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rayon + retrait;
}

void fragment() {
	vec2 p = UV * taille;
	vec2 v = p - foyer * taille;
	float loin = length(v) / max(taille.x, taille.y);
	vec3 clair = mix(couleur, vec3(1.0), rarete > 0 ? 0.78 : 0.62);
	vec3 fond = mix(clair, couleur, smoothstep(0.05, 0.55, loin));
	fond = mix(fond, couleur * 0.62, smoothstep(0.45, 0.95, loin));
	float nombre = 13.0;
	float flou = nombre * 0.9 / max(length(v), 1.0);
	float raie = smoothstep(-flou, flou, sin(atan(v.y, v.x) * nombre + 0.6));
	fond = mix(fond, vec3(1.0), raie * (rarete > 0 ? 0.34 : 0.13) * smoothstep(0.0, 0.3, loin));
	if (ombre.z > 0.0) {
		vec2 e = (p - ombre.xy * taille) / vec2(ombre.z, ombre.z * 0.24);
		fond = mix(fond, couleur * 0.28, 0.5 * (1.0 - smoothstep(0.75, 1.0, length(e))));
	}
	vec3 bord = mix(cadre_haut, cadre_bas, smoothstep(0.1, 0.9, UV.y));
	if (rarete == 3) {
		bord = 0.62 + 0.38 * cos(6.2832 * (UV.x * 0.55 + UV.y * 0.75) + vec3(0.0, 2.1, 4.2));
	}
	if (rarete > 0) {
		// Un reflet oblique, comme sur un métal poli.
		bord = mix(bord, vec3(1.0), 0.75 * smoothstep(0.86, 0.98, sin((p.x + p.y) * 0.045 + 0.8)));
	}
	float d = boite(p, 0.0);
	float dans = trait + cadre;
	vec3 teinte = mix(fond, NOIR, smoothstep(-dans - 2.0, -dans - 1.0, d));
	teinte = mix(teinte, bord, smoothstep(-dans - 0.5, -dans + 0.5, d));
	teinte = mix(teinte, NOIR, smoothstep(-trait - 0.5, -trait + 0.5, d));
	COLOR = vec4(teinte, COLOR.a * (1.0 - smoothstep(-1.0, 0.0, d)));
}
"""
	static var _shader: Shader
	var metier := ""
	var rarete := 0
	var _echelle := 1.0

	func _init(rayon := 20.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _shader == null:
			_shader = Shader.new()
			_shader.code = CODE
		var rendu := ShaderMaterial.new()
		rendu.shader = _shader
		rendu.set_shader_parameter(&"rayon", rayon)
		material = rendu
		# `resized` se tait hors de l'arbre : la taille suit chaque dessin.
		draw.connect(func() -> void: rendu.set_shader_parameter(&"taille", size))
		_echelle = clampf(rayon / 20.0, 0.7, 1.3)
		montrer("")

	## `p_rarete` : 0 pour un commun, 1 à 3 pour une variante rare. Un métier inconnu reste gris.
	func montrer(p_metier: String, p_rarete := 0) -> void:
		metier = p_metier
		rarete = p_rarete
		var teinte := SECONDAIRE if metier.is_empty() else Style.couleur_effet(metier)
		var haut := CADRES[rarete]
		var bas := CADRES_BAS[rarete]
		for reglage: Array in [[&"couleur", teinte], [&"cadre_haut", haut], [&"cadre_bas", bas]]:
			(material as ShaderMaterial).set_shader_parameter(reglage[0], Vector3(reglage[1].r, reglage[1].g, reglage[1].b))
		(material as ShaderMaterial).set_shader_parameter(&"rarete", rarete)
		(material as ShaderMaterial).set_shader_parameter(&"cadre", (7.0 if rarete > 0 else 3.5) * _echelle)

	## Où sont les pieds du Mon, dans ce fond, et la demi-largeur de son ombre (0 : aucune).
	func poser(pied: Vector2, largeur: float) -> void:
		(material as ShaderMaterial).set_shader_parameter(&"ombre", Vector3(pied.x / size.x, pied.y / size.y, largeur))
		(material as ShaderMaterial).set_shader_parameter(&"foyer", Vector2(pied.x / size.x, maxf(0.25, pied.y / size.y - 0.42)))


## L'étoile d'une rare, avec le numéro de sa variante. Absente pour un commun.
class Medaille:
	extends Control
	var variante := 0:
		set(valeur):
			variante = valeur
			visible = variante > 0
			queue_redraw()

	func _init(cote := 34.0) -> void:
		custom_minimum_size = Vector2(cote, cote)
		size = custom_minimum_size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _draw() -> void:
		var centre := size * 0.5
		for couche: Array in [[1.0, CONTOUR], [0.8, CADRES_BAS[variante]], [0.66, CADRES[variante]]]:
			Lisse.polygone(self, _etoile(centre, size.x * 0.5 * couche[0]), couche[1])
		var police := Style.fonte(900)
		var taille := roundi(size.x * 0.36)
		var origine := Vector2(0, centre.y + size.y * 0.03 + (police.get_ascent(taille) - police.get_descent(taille)) * 0.5)
		var texte: String = ["", "I", "II", "III"][variante]
		draw_string_outline(police, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, size.x, taille, 5, CONTOUR)
		draw_string(police, origine, texte, HORIZONTAL_ALIGNMENT_CENTER, size.x, taille, BLANC)

	static func _etoile(centre: Vector2, rayon: float) -> PackedVector2Array:
		var points := PackedVector2Array()
		for i: int in 10:
			var a := -PI * 0.5 + PI * i / 5.0
			points.append(centre + Vector2(cos(a), sin(a)) * (rayon if i % 2 == 0 else rayon * 0.62))
		return points


## Halo clair sous un Mon en grand : un ovale plein et deux cercles fins.
class Socle:
	extends Control
	## Demi-axes de l'ovale plein à l'échelle 1 ; les cercles vont jusqu'à 176 × 54.
	const OVALE := Vector2(104, 30)
	var echelle := 1.0:
		set(valeur):
			echelle = valeur
			queue_redraw()

	func _init(p_echelle := 1.0) -> void:
		echelle = p_echelle
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var centre := size * 0.5
		Lisse.polyligne(self, Lisse.points_ellipse(centre, Vector2(176, 54) * echelle, 96), Color(BLANC, 0.5), 1.0, true)
		var tirets := Lisse.points_ellipse(centre, Vector2(140, 42) * echelle, 160)
		for i: int in range(0, 160, 5):
			Lisse.polyligne(self, tirets.slice(i, i + 4), Color(BLANC, 0.7), 1.0)
		Lisse.ellipse(self, centre, OVALE * echelle, Color(BLANC, 0.45))
		Lisse.polyligne(self, Lisse.points_ellipse(centre, OVALE * echelle, 72), BLANC, 2.0, true)


# --- Thème commun --------------------------------------------------------------------------------------------------

static func _interrupteur(t: Theme) -> void:
	t.set_font_size("font_size", "CheckButton", 20)
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(propriete, "CheckButton", BLANC)
	t.set_color("font_disabled_color", "CheckButton", Color("c9cde0"))
	for etat: String in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		var actif := etat.begins_with("checked")
		var fond := REUSSITE if actif else Color("9aa0bb")
		var centre := Vector2(46 if actif else 14, 14)
		var image := Image.create_empty(60, 28, false, Image.FORMAT_RGBA8)
		for x: int in 60:
			for y: int in 28:
				var p := Vector2(x, y) + Vector2.ONE * 0.5
				var axe := Vector2(clampf(p.x, 14, 46), 14)
				var teinte := fond.lerp(Color.WHITE, clampf(11.5 - p.distance_to(centre), 0, 1))
				teinte.a = clampf(14.5 - p.distance_to(axe), 0, 1) * (0.6 if etat.ends_with("disabled") else 1.0)
				image.set_pixel(x, y, teinte)
		t.set_icon(etat, "CheckButton", ImageTexture.create_from_image(image))


static func theme() -> Theme:
	# Partager les polices entre fenêtres sans les retenir après la dernière fermeture.
	var t := _theme.get_ref() as Theme if _theme != null else null
	if t != null:
		return t
	t = Theme.new()
	t.default_font = fonte(600)
	t.default_font_size = TAILLE_TEXTE
	t.set_color("font_color", "Label", ENCRE)
	t.set_font("font", "Button", fonte(800))
	t.set_font("font", "CheckButton", fonte(800))
	t.set_stylebox("focus", "Button", boite(Color.TRANSPARENT, INFO, 3, 14, 0, 0))
	t.set_stylebox("focus", "CheckButton", boite(Color.TRANSPARENT, JAUNE, 2, 8, 0, 0))
	for propriete: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		t.set_color(propriete, "Button", ENCRE)
	t.set_color("font_disabled_color", "Button", SECONDAIRE)
	_interrupteur(t)
	t.set_stylebox("normal", "Button", relief(BLANC, 14, 8))
	t.set_stylebox("hover", "Button", relief(BOUTON_CLAIR, 14, 8))
	for etat: String in ["pressed", "hover_pressed"]:
		t.set_stylebox(etat, "Button", relief(JAUNE, 14, 8, ENFONCE))
	t.set_stylebox("disabled", "Button", relief(INACTIF, 14, 8, INERTE))
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var fond := Color(BLANC, 0.12) if etat.contains("hover") else Color.TRANSPARENT
		t.set_stylebox(etat, "CheckButton", boite(fond, Color.TRANSPARENT, 0, 8, 0, 2))
	t.set_stylebox("panel", "PanelContainer", boite(BLANC, Color.TRANSPARENT, 0, 16, 12, 10))
	t.set_stylebox("panel", "TooltipPanel", boite(RAIL, Color.TRANSPARENT, 0, 12, 12, 8))
	t.set_color("font_color", "TooltipLabel", BLANC)
	t.set_font_size("font_size", "TooltipLabel", TAILLE_PETIT)
	# Les marges du rail fixent sa largeur, celles du curseur sa taille minimale.
	t.set_stylebox("scroll", "VScrollBar", boite(Color(ENCRE, 0.08), Color.TRANSPARENT, 0, 4, 4, 0))
	var curseur := boite(POUCE, Color.TRANSPARENT, 0, 4, 0, 10)
	for etat: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(etat, "VScrollBar", curseur)
	_theme = weakref(t)
	return t


## Boîte aux coins ronds, bord lissé : `marge_x` / `marge_y` = place entre le bord et le contenu.
static func boite(fond: Color, bord: Color, epaisseur: int, rayon: int, marge_x: float, marge_y: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(epaisseur)
	s.set_corner_radius_all(rayon)
	s.corner_detail = 12
	s.anti_aliasing = true
	s.content_margin_left = marge_x
	s.content_margin_right = marge_x
	s.content_margin_top = marge_y
	s.content_margin_bottom = marge_y
	return s
