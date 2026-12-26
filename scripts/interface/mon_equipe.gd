## Un seul brouillon pour Mon équipe, les prévisions d'Expédition et le carnet.
## Seuls les choix confirmés passent dans Partie. La carte reste à Expédition.
extends Control

signal modification
signal selection_changee(uid: int)
signal voir_fiche(uid: int)
signal voir_competences(uid: int)
signal voir_expedition
signal voir_duels
signal voir_inventaire(uid: int, place: String)

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Village := preload("res://scripts/interface/village.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const ROLES := {"combat": "EXP_COMBAT", "recolte": "EXP_RECOLTE"}
const PAR_PAGE := 4
const TenueMon := preload("res://scripts/interface/tenue_mon.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const ICONES_ROLES := {"combat": "combat", "recolte": "recolte"}
## Trois colonnes : les autres Mons, l'équipe en vedette, le Mon choisi.
const GAUCHE := 114.0
const CENTRE := 360.0
const DROITE := 872.0
const L_GAUCHE := 232.0
const L_CENTRE := 498.0
const L_DROITE := 314.0
const VEDETTE := Vector2(162, 246)
const PIED_VEDETTE := Vector2(81, 180)
const FOND_VEDETTE := Vector2(162, 198)
const CARTE_MON := Vector2(232, 106)
const CARTE_PREVISION := Rect2(CENTRE, 364, L_CENTRE, 176)
const CARTE_DETAIL := Rect2(DROITE, 262, L_DROITE, 328)


var parcours: Callable
var partie: Partie
var equipe: Array[int] = []
var priorites := {}
var place := 0
## Individu affiché en grand, y compris un résident consulté avant l'échange.
var uid := 0
var tenue: TenueMon
var _origine: Array[int] = []
var _roles_initiaux := {}
var _alerte := ""
var _page := 0
var _candidats: Array[int] = []
var _boutons := {}
var _textes := {}
var _portraits := {}
var _insignes := {}
## Étiquettes rondes : le rôle de chaque Mon, ses forces, l'issue et les gains de la carte.
var _etiquettes := {}
var _puces := {}
## Les cinq forces du Mon choisi, équipement compris : {aptitude: {ligne, icone, nom, barre, valeur, baisse}}.
var _forces_detail := {}
var _bascule := Style.Capsule.new()
var _carte_detail := Panel.new()
## Le fond de chaque grand portrait, à la couleur du métier et au cadre de la rareté.
var _fonds := {}
var _medailles := {}
var _titre_page: Label
var _reserve := Control.new()
var _renfort := Panel.new()


func _init(p: Partie) -> void:
	partie = p
	_construire()
	annuler()


func _selectionner(id: int) -> void:
	if uid != id:
		uid = id
		selection_changee.emit(uid)


func annuler() -> void:
	_origine = partie.aventuriers.duplicate()
	equipe = _origine.duplicate()
	_roles_initiaux.clear()
	priorites.clear()
	_alerte = ""
	place = clampi(place, 0, maxi(0, equipe.size() - 1))
	_selectionner(equipe[place] if not equipe.is_empty() else 0)


func en_attente() -> bool:
	return equipe != _origine or not priorites.is_empty()


## Une autre affectation, un départ ou une réservation à la nurserie peuvent
## intervenir pendant que le panneau reste ouvert. Ne jamais rejouer un vieux choix.
func synchroniser() -> bool:
	var change := _origine != partie.aventuriers
	var motif := "EQUIPE_CHANGE"
	for id: int in equipe:
		var c := partie.trouver(id)
		if partie.reproduction.reserve(id):
			motif = "NUR_RESERVE"
			change = true
		elif c.is_empty() or (priorites.has(id) and c.priorite != _roles_initiaux[id]):
			change = true
	if change:
		var avertir := en_attente()
		annuler()
		if avertir:
			_alerte = motif
		return false
	return true


func choisir_place(i: int) -> void:
	place = mini(i, mini(equipe.size(), partie.places_equipe() - 1))
	_alerte = ""
	_selectionner(equipe[place] if place < equipe.size() else 0)


func role_de(c: Dictionary) -> String:
	return priorites.get(c.uid, c.priorite)


func priorite(i: int, role: String) -> void:
	if not synchroniser() or i >= equipe.size():
		return
	choisir_place(i)
	var avant: String = partie.trouver(uid).priorite
	if role == avant:
		priorites.erase(uid)
		_roles_initiaux.erase(uid)
	else:
		priorites[uid] = role
		_roles_initiaux[uid] = avant


func _consulter(i: int) -> void:
	var rang := _page * PAR_PAGE + i
	if rang < _candidats.size():
		_alerte = ""
		_selectionner(_candidats[rang])
		actualiser()


func _essai() -> Array[int]:
	var choix := equipe.duplicate()
	if choix.has(uid):
		choix.erase(uid)
	elif place < choix.size():
		choix[place] = uid
	else:
		choix.append(uid)
	return choix


func _refus(choix: Array[int]) -> String:
	if choix.is_empty():
		return "EQUIPE_MINIMUM"
	if partie.reproduction.reserve(uid):
		return "NUR_RESERVE"
	match partie.prevoir_aventure(choix).refus:
		"travail":
			return "NUR_TRAVAIL"
		"":
			return ""
	return "EQUIPE_CHANGE"


func _composer() -> void:
	if synchroniser() and uid != 0:
		var choix := _essai()
		_alerte = _refus(choix)
		if _alerte.is_empty():
			if place < equipe.size():
				priorites.erase(equipe[place])
				_roles_initiaux.erase(equipe[place])
			equipe = choix
			choisir_place(place)
	actualiser()


## Seule validation du groupe : Expédition montre ce brouillon et ne confirme que la carte.
func appliquer() -> bool:
	if not synchroniser():
		return false
	var projet := partie.prevoir_aventure(equipe, priorites)
	if projet.refus != "" or (equipe != _origine and not partie.choisir_aventuriers(equipe, true)):
		_alerte = "NUR_TRAVAIL" if projet.refus == "travail" else "EQUIPE_CHANGE"
		return false
	for id: int in priorites:
		partie.choisir_priorite(id, priorites[id])
	annuler()
	return true


func _confirmer() -> void:
	if en_attente() and appliquer():
		modification.emit()
	actualiser()


func _feuilleter(pas: int) -> void:
	_page += pas
	_consulter(0)
	_boutons.candidat0.grab_focus()


func _bouton(id: String, cadre: Rect2, action: Callable, taille := 14, parent: Control = self) -> Button:
	var b := Button.new()
	b.name = id
	b.position = cadre.position
	b.size = cadre.size
	Style.bouton_secondaire(b, taille)
	b.pressed.connect(action)
	_boutons[id] = b
	parent.add_child(b)
	return b


func _texte(id: String, cadre: Rect2, taille: int, couleur := Style.ENCRE, parent: Control = self,
		alignement := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Pose.texte(parent, cadre, taille, couleur, true, alignement)
	l.name = id
	_textes[id] = l
	return l


func _etiquette(id: String, parent: Control, taille := 12, cote := 16.0) -> Style.Etiquette:
	var e := Style.Etiquette.new(taille, cote)
	parent.add_child(e)
	_etiquettes[id] = e
	return e


func _carte_blanche(parent: Control, cadre: Rect2, fond: Panel = Panel.new()) -> Panel:
	fond.position = cadre.position
	fond.size = cadre.size
	fond.mouse_filter = MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", Style.carte())
	parent.add_child(fond)
	return fond


static func portrait(parent: Control, pied: Vector2, taille: float) -> Portrait:
	var v := Portrait.new()
	v.process_mode = PROCESS_MODE_DISABLED
	v.position = pied
	v.scale = Vector2.ONE * taille
	parent.add_child(v)
	return v


func habiller(v: Portrait, c: Dictionary) -> void:
	c = partie.steam.portrait(c)
	if not v.montre(c):
		var fiche: Dictionary = partie.especes[c.espece]
		var taille := v.scale
		v.self_modulate = Color.WHITE
		v.configurer(fiche, c, partie.decalage_teinte(fiche, c.variante))
		v.scale = taille


func _fond(id: String, parent: Control, cadre: Rect2, pied: Vector2, rayon := 20.0) -> void:
	var fond := Style.Vedette.new(rayon)
	fond.position = cadre.position
	fond.size = cadre.size
	fond.poser(pied - Vector2(0, 5), cadre.size.x * 0.32)
	parent.add_child(fond)
	_fonds[id] = fond


## L'étoile d'une rare, posée après le Mon pour rester lisible.
func _medaille(id: String, parent: Control, coin: Vector2, cote: float) -> void:
	_medailles[id] = Style.Medaille.new(cote)
	_medailles[id].position = coin
	parent.add_child(_medailles[id])


func _colorer(id: String, c: Dictionary) -> void:
	var variante: int = partie.steam.portrait(c).variante if not c.is_empty() else 0
	_fonds[id].montrer(partie.metier(c) if not c.is_empty() else "", variante)
	if _medailles.has(id):
		_medailles[id].variante = variante


## Le dessin entier tient dans `place`, quelles que soient ses proportions ; ses pieds ne bougent pas.
static func _cadrer(v: Portrait, place: Vector2) -> void:
	var proportion := v.texture.get_width() / float(v.texture.get_height()) if v.texture != null else 1.6
	v.scale = Vector2.ONE * minf(place.y, place.x / proportion) / Portrait.HAUTEUR_IMAGE


func _place(i: int) -> void:
	var id := "place%d" % i
	var b := _bouton(id, Rect2(Vector2(CENTRE + i * 168, 64), VEDETTE), func() -> void:
		choisir_place(i)
		actualiser())
	b.toggle_mode = true
	Style.bouton_carte(b, 20)
	Pousse.relier(b, func() -> int: return equipe[i] if i < equipe.size() else 0)
	_fond(id, b, Rect2(Vector2.ZERO, FOND_VEDETTE), PIED_VEDETTE)
	_portraits[id] = portrait(b, PIED_VEDETTE, 3.3)
	_portraits[id].avec_ombre = false
	var signe := Pose.image(b, Rect2(57, 92, 48, 48), Style.icone("cadenas"))
	signe.name = "Cadenas"
	var plus := _texte("plus%d" % i, Rect2(41, 84, 80, 64), 52, Style.ENCRE, b)
	plus.text = "+"
	# Le lecteur d'écran a déjà « Place libre ».
	plus.accessibility_name = " "
	var numero := _texte("numero%d" % i, Rect2(8, 8, 26, 26), 14, Style.BLANC, b)
	numero.text = str(i + 1)
	Style.pastille_sombre(numero, 14)
	_medaille(id, b, Vector2(118, 150), 40)
	_etiquette(id, b)
	_insigne(id)
	_texte("nom%d" % i, Rect2(6, 200, 150, 22), 17, Style.ENCRE, b).add_theme_font_override("font", Style.fonte(900))
	_puces[id] = Style.Puce.new("", 18)
	b.add_child(_puces[id])
	_texte("niveau%d" % i, Rect2(0, 221, 90, 18), 13, Style.ENCRE, b)


func _insigne(id: String) -> void:
	var fond := Panel.new()
	fond.mouse_filter = MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", Style.boite(Style.BLANC, Style.RAIL_BARRE, 1, 9, 0, 0))
	_boutons[id].add_child(fond)
	for i: int in Partie.Atelier.TENUE_VIDE.size():
		Pose.image(fond, Rect2())
	_insignes[id] = fond


## L'équipe les aligne sous le Mon. Dans la liste, deux rangées laissent la place du texte.
func _actualiser_insigne(id: String, c: Dictionary) -> void:
	var fond: Panel = _insignes[id]
	var portees: Array = c.get("equipements", {}).values().filter(func(piece: int) -> bool: return piece != 0)
	var liste := id.begins_with("candidat")
	var colonnes := 3 if liste else maxi(1, portees.size())
	var cote := 15.0 if liste and portees.size() > colonnes else 20.0
	var images := 0
	for piece: int in portees:
		var image := fond.get_child(images) as TextureRect
		image.size = Vector2.ONE * cote
		image.position = Vector2(4 + cote * (images % colonnes), 2 + cote * floori(float(images) / colonnes))
		image.texture = TenueMon.Objets.illustration(partie.atelier.pieces[piece])
		image.show()
		images += 1
	for i: int in range(images, fond.get_child_count()):
		fond.get_child(i).hide()
	fond.size = Vector2(8 + cote * mini(images, colonnes), 4 + cote * ceili(float(images) / colonnes))
	fond.position = Vector2(10, 96 - fond.size.y) if liste else Vector2((VEDETTE.x - fond.size.x) * 0.5, 177)
	fond.visible = images > 0


## Le Mon de cette carte de la liste, 0 au-delà du dernier.
func _uid_candidat(i: int) -> int:
	var rang := _page * PAR_PAGE + i
	return _candidats[rang] if rang < _candidats.size() else 0


func _candidat(i: int) -> void:
	var id := "candidat%d" % i
	var b := _bouton(id, Rect2(Vector2(0, 92 + i * 112), CARTE_MON), _consulter.bind(i), 14, _reserve)
	b.toggle_mode = true
	Pousse.relier(b, _uid_candidat.bind(i))
	Style.bouton_carte(b, 18)
	var fond := _carte_blanche(b, Rect2(8, 8, 76, 90))
	fond.name = "Fond"
	_portraits[id] = portrait(b, Vector2(46, 88), 1.8)
	_insigne(id)
	var x := 92.0
	var l := CARTE_MON.x - x - 8
	_texte(id + "_nom", Rect2(x, 7, l, 21), 15, Style.ENCRE, b, HORIZONTAL_ALIGNMENT_LEFT)
	_texte(id + "_lieu", Rect2(x, 27, l, 18), 12, Style.SECONDAIRE, b, HORIZONTAL_ALIGNMENT_LEFT)
	_etiquette(id, b).position = Vector2(x - 2, 47)
	for j: int in 2:
		var cle := ["combat", "metier"][j] as String
		# Celle du métier suit la spécialité demandée par la carte.
		var puce := Style.Puce.new("combat" if cle == "combat" else "", 18)
		puce.position = Vector2(x + j * 66, 76)
		b.add_child(puce)
		_puces[id + "_" + cle] = puce
		_texte(id + "_" + cle, Rect2(x + j * 66 + 21, 75, 44, 20), 13, Style.ENCRE, b, HORIZONTAL_ALIGNMENT_LEFT)


func _force(cle: String, y: float) -> void:
	var ligne := Control.new()
	ligne.name = "ligne_" + cle
	ligne.position = Vector2(DROITE + 12, y)
	ligne.size = Vector2(L_DROITE - 24, 22)
	add_child(ligne)
	var icone := Style.Puce.new(cle, 18)
	icone.position.y = 2
	ligne.add_child(icone)
	var barre := ProgressBar.new()
	ligne.add_child(barre)
	Style.barre(barre, Style.couleur_effet(cle))
	barre.position = Vector2(96, 7)
	barre.size = Vector2(88, 8)
	barre.mouse_filter = MOUSE_FILTER_IGNORE
	_forces_detail[cle] = {
		"ligne": ligne,
		"icone": icone,
		"nom": _texte("force_" + cle, Rect2(23, 0, 70, 22), 13, Style.ENCRE, ligne, HORIZONTAL_ALIGNMENT_LEFT),
		"barre": barre,
		"valeur": _texte("valeur_" + cle, Rect2(188, 0, 48, 22), 14, Style.ENCRE, ligne, HORIZONTAL_ALIGNMENT_RIGHT),
		"baisse": _texte("baisse_" + cle, Rect2(236, 0, 54, 22), 13, Style.DANGER_TEXTE, ligne, HORIZONTAL_ALIGNMENT_RIGHT),
	}


func _construire() -> void:
	_titre_page = Style.titre_page(self)
	_titre_page.size.x = 380
	_texte("titre", Rect2(500, 14, 298, 30), 13, Style.BLANC)
	Style.pastille_sombre(_textes.titre, 13)
	for i: int in 3:
		_place(i)
	_reserve.mouse_filter = MOUSE_FILTER_IGNORE
	_reserve.position.x = GAUCHE
	add_child(_reserve)
	_texte("autres", Rect2(4, 62, L_GAUCHE - 8, 26), 16, Style.ENCRE, _reserve, HORIZONTAL_ALIGNMENT_LEFT)
	for i: int in PAR_PAGE:
		_candidat(i)
	_carte_blanche(_reserve, Rect2(0, 92, L_GAUCHE, 498), _renfort)
	_fond("renfort", _renfort, Rect2(10, 10, L_GAUCHE - 20, 296), Vector2(L_GAUCHE * 0.5 - 10, 266))
	_portraits.renfort = portrait(_renfort, Vector2(L_GAUCHE * 0.5, 272), 4.6)
	_portraits.renfort.avec_ombre = false
	var boss := _texte("boss", Rect2(12, 316, L_GAUCHE - 24, 60), 15, Style.ENCRE, _renfort)
	boss.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var vide := _texte("vide", Rect2(18, 484, L_GAUCHE - 36, 92), 14, Style.SECONDAIRE, _reserve)
	vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bouton("avant", Rect2(0, 548, 62, 40), _feuilleter.bind(-1), 20, _reserve).text = "←"
	_texte("pages", Rect2(66, 548, 100, 40), 15, Style.ENCRE, _reserve)
	_bouton("apres", Rect2(170, 548, 62, 40), _feuilleter.bind(1), 20, _reserve).text = "→"

	_carte_blanche(self, CARTE_DETAIL, _carte_detail)
	var pied := Vector2(DROITE + L_DROITE * 0.5, 240)
	_fond("detail", self, Rect2(DROITE, 62, L_DROITE, 192), Vector2(L_DROITE * 0.5, 180), 24.0)
	_portraits.detail = portrait(self, pied, 4.2)
	_portraits.detail.avec_ombre = false
	_medaille("detail", self, Vector2(DROITE + L_DROITE - 62, 74), 50)
	_puces.detail = Style.Puce.new("", 26)
	_puces.detail.position = Vector2(DROITE + 12, 272)
	add_child(_puces.detail)
	var identite := _texte("identite", Rect2(DROITE + 45, 270, 190, 30), 19, Style.ENCRE, self, HORIZONTAL_ALIGNMENT_LEFT)
	identite.add_theme_font_override("font", Style.fonte(900))
	_texte("niveau", Rect2(DROITE + 236, 270, 66, 30), 14, Style.SECONDAIRE, self, HORIZONTAL_ALIGNMENT_RIGHT)
	tenue = TenueMon.new(partie, 6, (L_DROITE - 24) / 6, false)
	tenue.position = Vector2(DROITE + 12, 484)
	tenue.inventaire.connect(voir_inventaire.emit)
	add_child(tenue)
	_bascule.position = Vector2(DROITE + 12, 306)
	_bascule.size = Vector2(L_DROITE - 24, 36)
	add_child(_bascule)
	for role: String in ROLES:
		var b := _bascule.ajouter(Langues.texte(ROLES[role]), func() -> void:
			priorite(place, role)
			actualiser())
		b.name = role
		b.icon = Style.icone(ICONES_ROLES[role])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 18)
		_boutons[role] = b
	_texte("poste", Rect2(DROITE + 12, 306, L_DROITE - 24, 36), 14)
	for cle: String in Partie.Caracteristiques.APTITUDES:
		_force(cle, 350 + _forces_detail.size() * 25)
	_bouton("fiche", Rect2(DROITE + 12, 542, 141, 38), func() -> void: voir_fiche.emit(uid), 13)
	_bouton("competences", Rect2(DROITE + 161, 542, 141, 38), func() -> void: voir_competences.emit(uid), 13)

	_bouton("composer", Rect2(CENTRE, 318, L_CENTRE, 38), _composer)
	_carte_blanche(self, CARTE_PREVISION)
	var x := CENTRE + 12
	var l := L_CENTRE - 24
	_texte("etat", Rect2(x, 370, l, 24), 16, Style.REUSSITE_TEXTE)
	_texte("carte", Rect2(x, 393, l, 20), 14)
	for rangee: Array in [["issue", 414, ["duree", "issue"]], ["debit", 440, ["gain0", "gain1"]]]:
		var ligne := HBoxContainer.new()
		ligne.name = rangee[0]
		ligne.mouse_filter = MOUSE_FILTER_IGNORE
		ligne.position = Vector2(x, rangee[1])
		ligne.size = Vector2(l, 24)
		ligne.alignment = BoxContainer.ALIGNMENT_CENTER
		ligne.add_theme_constant_override("separation", 8)
		add_child(ligne)
		for id: String in rangee[2]:
			_etiquette(id, ligne, 13, 18.0)
	_texte("residents", Rect2(x, 467, l, 70), 13, Style.ENCRE).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bouton("annuler", Rect2(CENTRE, 548, 120, 42), func() -> void:
		annuler()
		actualiser())
	Style.bouton_principal(_bouton("appliquer", Rect2(CENTRE + 128, 548, 196, 42), _confirmer))
	_bouton("expedition", Rect2(CENTRE + 332, 548, 166, 42), voir_expedition.emit)
	_bouton("duels", Rect2(DROITE, 14, 222, 36), voir_duels.emit)


## Le rôle se lit par son mot, son icône et sa couleur.
func _montrer_role(id: String, role: String) -> void:
	var combat := role == "combat"
	_etiquettes[id].montrer(Langues.texte(ROLES[role]), Style.icone(ICONES_ROLES[role]),
		Style.COMBAT_PALE if combat else Style.METIERS_PALES.ferme, Style.ENCRE)


func nom(c: Dictionary) -> String:
	return Langues.nom_mon(partie.especes[c.espece], c)


func resume() -> String:
	var combats := 0
	for id: int in equipe:
		if role_de(partie.trouver(id)) == "combat":
			combats += 1
	return Langues.texte("EXP_EQUIPE", [combats, equipe.size() - combats])


func _actualiser_places() -> void:
	var places := partie.places_equipe()
	_titre_page.text = Langues.texte("ONGLET_EQUIPE")
	_textes.titre.text = "%d/%d  ·  %s" % [equipe.size(), places, resume()]
	Pose.ajuster(_textes.titre, 13)
	_boutons.duels.text = Langues.texte("EQUIPE_DUELS")
	_boutons.duels.tooltip_text = Langues.texte("DUELS_TITRE")
	for i: int in 3:
		var id := "place%d" % i
		var b: Button = _boutons[id]
		var l: Label = _textes["nom%d" % i]
		var niveau: Label = _textes["niveau%d" % i]
		var puce: Style.Puce = _puces[id]
		b.set_pressed_no_signal(i == place)
		Style.desactiver(b, i > equipe.size() or i >= places)
		var occupee := i < equipe.size()
		for controle: CanvasItem in [_portraits[id], _etiquettes[id], niveau, puce]:
			controle.visible = occupee
		b.get_node("Cadenas").visible = i >= places
		_textes["plus%d" % i].visible = not occupee and i < places
		var c := partie.trouver(equipe[i]) if occupee else {}
		_actualiser_insigne(id, c)
		_colorer(id, c)
		# Deux lignes seulement sur une place fermée ou libre : le niveau n'y est pas.
		l.size.y = 22 if occupee else 40
		b.accessibility_name = "%d · " % (i + 1)
		if occupee:
			habiller(_portraits[id], c)
			_cadrer(_portraits[id], Vector2(184, 170))
			_montrer_role(id, role_de(c))
			_etiquettes[id].position = Vector2(VEDETTE.x - _etiquettes[id].size.x - 8, 9)
			l.text = nom(c)
			Pose.ajuster_nom(l, 16)
			niveau.text = Langues.texte("FICHE_NIVEAU", [c.niveau])
			puce.metier = partie.metier(c)
			var largeur := niveau.get_theme_font("font").get_string_size(niveau.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			puce.position = Vector2((VEDETTE.x - largeur - 24) * 0.5, 221)
			niveau.position.x = puce.position.x + 24
			niveau.size.x = largeur
			b.accessibility_name += "%s · %s · %s · %s" % [l.text, niveau.text, Langues.texte(ROLES[role_de(c)]), Langues.metier(puce.metier)]
		else:
			# Renfort, dans l'arbre du village, ouvre la place et y met un Mon libre.
			l.text = Langues.texte("EXP_VIDE") if i < places else "%s\n%s" % [Langues.texte("EQUIPE_PLACE_FERMEE"), Langues.texte("TALENT_TITRE")]
			b.accessibility_name += l.text.replace("\n", " · ")
		b.tooltip_text = Langues.texte("COMP_CLIC_DROIT") if occupee else ""
		Pose.ajuster(l, 16 if occupee else 14)


func _lieu(c: Dictionary) -> String:
	if partie.reproduction.reserve(c.uid):
		return Langues.texte("ONGLET_NURSERIE")
	if _origine.has(c.uid):
		return Langues.texte("ROLE_AVENTURE")
	return Village.nom(c.poste) if c.poste != "" else Langues.texte("ROLE_RESERVE")


func _forces(c: Dictionary, specialite: String, avec_baisse := true) -> String:
	var role := role_de(c)
	var stats := partie.forces_aventure(c, role)
	var baisse := func(cle: String) -> String: return Village.baisse_du_role(partie, role, cle) if avec_baisse else ""
	return "%s %s%s · %s %s%s" % [Langues.texte("EXP_ATTAQUE_COURTE"), Langues.nombre(stats.combat, 1),
		baisse.call("combat"), Village.nom(specialite), Langues.nombre(stats[specialite], 1), baisse.call(specialite)]


func _actualiser_liste(specialite: String) -> void:
	_candidats.clear()
	for c: Dictionary in partie.creatures:
		if not equipe.has(c.uid):
			_candidats.append(c.uid)
	var pages := maxi(1, ceili(float(_candidats.size()) / PAR_PAGE))
	_page = clampi(_page, 0, pages - 1)
	var vide := _candidats.is_empty()
	_textes.autres.text = Langues.texte("EXP_RENFORT") if vide else Langues.texte("EQUIPE_AUTRES", [_candidats.size()])
	_textes.vide.visible = vide
	_textes.vide.text = Langues.texte("EXP_TOUS")
	_renfort.visible = vide
	if vide:
		var prochain := partie.aventure.carnet.prochain()
		_renfort.visible = prochain.get("objectif") == "boss"
		if _renfort.visible:
			var niveau: Dictionary = partie.aventure.niveaux[prochain.numero - 1]
			var fiche: Dictionary = partie.especes[niveau.boss]
			if _portraits.renfort.espece_id != niveau.boss:
				_portraits.renfort.configurer(fiche, {}, 0.0)
				_cadrer(_portraits.renfort, Vector2(L_GAUCHE - 4, 240))
				_fonds.renfort.montrer(fiche.metier)
			_textes.boss.text = Langues.texte("AVENTURE_BOSS", [Langues.nom_espece(fiche)]) + "\n" + Langues.texte(niveau.nom)
	for controle: Control in [_boutons.avant, _textes.pages, _boutons.apres]:
		controle.visible = not vide
	_textes.pages.text = "%d / %d" % [_page + 1, pages]
	Style.desactiver(_boutons.avant, _page == 0)
	Style.desactiver(_boutons.apres, _page == pages - 1)
	for i: int in PAR_PAGE:
		var id := "candidat%d" % i
		var rang := _page * PAR_PAGE + i
		var b: Button = _boutons[id]
		b.visible = rang < _candidats.size()
		if not b.visible:
			continue
		var c := partie.trouver(_candidats[rang])
		var metier := partie.metier(c)
		habiller(_portraits[id], c)
		_cadrer(_portraits[id], Vector2(84, 84))
		b.get_node("Fond").add_theme_stylebox_override("panel", Style.boite(Style.METIERS[metier].lightened(0.3), Style.CONTOUR, 2, 14, 0, 0))
		_actualiser_insigne(id, c)
		b.set_pressed_no_signal(c.uid == uid)
		var stats := partie.forces_aventure(c, role_de(c))
		_textes[id + "_nom"].text = "%s #%d" % [nom(c), c.uid]
		_textes[id + "_lieu"].text = "%s · %s" % [Langues.texte("FICHE_NIVEAU", [c.niveau]), _lieu(c)]
		_textes[id + "_combat"].text = Langues.nombre(stats.combat, 1)
		_textes[id + "_metier"].text = Langues.nombre(stats[specialite], 1)
		_puces[id + "_metier"].metier = specialite
		_montrer_role(id, c.priorite)
		Pose.ajuster_nom(_textes[id + "_nom"], 15)
		for cle: String in ["_lieu", "_combat", "_metier"]:
			Pose.ajuster(_textes[id + cle], 12 if cle == "_lieu" else 13)
		# La carte est trop étroite pour la baisse due au rôle : elle se lit au survol.
		b.tooltip_text = Pousse.aide(Langues.texte(ROLES[role_de(c)]) + " · " + _forces(c, specialite))
		b.accessibility_name = "%s · %s → %s · %s" % [_textes[id + "_nom"].text, _textes[id + "_lieu"].text,
			Langues.texte(ROLES[c.priorite]), _forces(c, specialite, false)]


func _actualiser_forces(c: Dictionary) -> void:
	for ligne: Dictionary in _forces_detail.values():
		ligne.ligne.visible = not c.is_empty()
	if c.is_empty():
		return
	var role := role_de(c)
	var stats := partie.forces_aventure(c, role)
	var pleine: float = maxf(0.1, _forces_detail.keys().map(func(cle: String) -> float: return stats[cle]).max())
	for cle: String in _forces_detail:
		var ligne: Dictionary = _forces_detail[cle]
		ligne.nom.text = Langues.texte("EXP_ATTAQUE_COURTE") if cle == "combat" else Village.nom(cle)
		Pose.ajuster(ligne.nom, 13)
		ligne.valeur.text = Langues.nombre(stats[cle], 1)
		Pose.ajuster(ligne.valeur, 14)
		ligne.barre.value = 100.0 * stats[cle] / pleine
		ligne.baisse.text = Village.baisse_du_role(partie, role, cle).strip_edges()
		ligne.baisse.visible = ligne.baisse.text != ""
		# En vert, une force que l'équipement augmente. L'infobulle nomme les pièces.
		var apports := _apports(c, cle)
		ligne.valeur.add_theme_color_override("font_color", Style.ENCRE if apports.is_empty() else Style.REUSSITE_TEXTE)
		ligne.ligne.tooltip_text = "\n".join([Langues.texte("FICHE_POTENTIEL", [c.potentiel[cle]])] + apports)


## Les pièces portées qui augmentent cette force. Un bonus de récolte vaut pour les quatre métiers.
func _apports(c: Dictionary, cle: String) -> Array[String]:
	var atelier := partie.atelier
	var apports: Array[String] = []
	for id: int in c.equipements.values():
		if id == 0:
			continue
		var recette: String = atelier.pieces[id]
		var modele: Dictionary = atelier.recettes[recette]
		if modele.effet == cle or (modele.effet == Partie.Aventure.RECOLTE and cle != Partie.Aventure.COMBAT):
			apports.append("%s · %s" % [TenueMon.Objets.nom(recette), TenueMon.Objets.bonus(modele, atelier.bonus_piece(id))])
	return apports


func _actualiser_detail() -> String:
	var c := partie.trouver(uid)
	var membre := equipe.has(uid)
	_bascule.visible = membre
	for i: int in ROLES.size():
		var role: String = ROLES.keys()[i]
		_bascule.ecrire(i, Langues.texte(ROLES[role]))
		_boutons[role].set_pressed_no_signal(membre and role_de(c) == role)
	_boutons.fiche.text = Langues.texte("FICHE_OUVRIR")
	_boutons.competences.text = Langues.texte("COMP_OUVRIR")
	Style.desactiver(_boutons.fiche, c.is_empty())
	Style.desactiver(_boutons.competences, c.is_empty())
	for controle: CanvasItem in [_portraits.detail, _textes.niveau, _puces.detail]:
		controle.visible = not c.is_empty()
	_textes.poste.visible = not membre
	_actualiser_forces(c)
	_colorer("detail", c)
	tenue.actualiser(uid)
	var action: Button = _boutons.composer
	_textes.identite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if c.is_empty() else HORIZONTAL_ALIGNMENT_LEFT
	_textes.identite.position.x = DROITE + (62 if c.is_empty() else 45)
	if c.is_empty():
		_textes.identite.text = Langues.texte("EXP_VIDE")
		_textes.poste.text = Langues.texte("EQUIPE_CHOISIR")
		action.text = Langues.texte("EXP_AJOUTER")
		Style.desactiver(action, true)
		return ""
	habiller(_portraits.detail, c)
	_cadrer(_portraits.detail, Vector2(310, 192))
	_puces.detail.metier = partie.metier(c)
	_textes.identite.text = "%s #%d" % [nom(c), uid]
	Pose.ajuster_nom(_textes.identite, 19)
	_textes.niveau.text = Langues.texte("FICHE_NIVEAU", [c.niveau])
	_textes.poste.text = _lieu(c) + " · " + Langues.texte(ROLES[role_de(c)])
	if membre:
		action.text = Langues.texte("EQUIPE_RETIRER", [nom(c)])
	elif place == equipe.size():
		action.text = Langues.texte("EXP_AJOUTER") + " · " + nom(c)
	else:
		action.text = Langues.texte("EXP_REMPLACER", [nom(partie.trouver(equipe[place]))]) + " → " + nom(c)
	var motif := _refus(_essai())
	Style.desactiver(action, motif != "")
	if motif == "NUR_TRAVAIL":
		action.text = Langues.texte("EXP_GARDER")
	return motif


func afficher_etat(texte: Label, motif := "") -> void:
	if _alerte != "":
		motif = _alerte
	var statut := "EQUIPE_BROUILLON" if en_attente() else "EQUIPE_ACTUELLE"
	texte.text = Langues.texte(motif if motif != "" else statut)
	texte.add_theme_color_override("font_color", Style.DANGER_TEXTE if motif != "" else Style.REUSSITE_TEXTE)


func actualiser() -> void:
	synchroniser()
	if uid != 0 and partie.trouver(uid).is_empty():
		choisir_place(place)
		_alerte = "EQUIPE_CHANGE"
	var route: Dictionary = parcours.call()
	var reel := partie.prevoir_cartes(partie.aventuriers, {}, route.ascension)
	var projet := partie.prevoir_cartes(equipe, priorites, route.ascension) if en_attente() else reel
	var possible: bool = projet.refus == ""
	_actualiser_places()
	var specialite := specialite_carte(route.numero, route.poste, projet)
	_actualiser_liste(specialite)
	var motif := _actualiser_detail()
	_boutons.annuler.text = Langues.texte("EXP_ANNULER")
	Style.desactiver(_boutons.annuler, not en_attente())
	Style.desactiver(_boutons.appliquer, not en_attente() or not possible)
	_boutons.appliquer.text = Langues.texte("EQUIPE_APPLIQUER")
	_boutons.expedition.text = Langues.texte("ONGLET_EXPEDITION") + " →"
	if projet.refus == "travail":
		motif = "NUR_TRAVAIL"
	# Le Mon de départ seul : « Retirer » reste grisé, sans message rouge à chaque visite.
	if motif == "EQUIPE_MINIMUM" and not en_attente():
		motif = ""
	afficher_etat(_textes.etat, motif)
	for id: String in ["carte", "residents"]:
		_textes[id].visible = possible
	for id: String in ["duree", "issue", "gain0", "gain1"]:
		_etiquettes[id].visible = possible
	if possible:
		var bilan := comparer(route.numero, route.poste, projet, reel)
		_afficher_carte(projet.cartes[route.numero], bilan)
		_textes.residents.text = bilan.residents


func _afficher_carte(carte: Dictionary, bilan: Dictionary) -> void:
	var titre := Langues.texte("CARNET_CARTE", [carte.numero])
	if carte.ascension > 1:
		titre = Langues.texte("ASCENSION_PALIER", [carte.ascension]) + " · " + titre
	if not carte.accessible:
		titre += " · " + Langues.texte("EXP_VERROU")
	_textes.carte.text = titre
	_etiquettes.duree.montrer(bilan.duree, null, Style.BOUTON_CLAIR)
	_etiquettes.issue.montrer(bilan.resultat, Style.icone("combat"), Style.COMBAT_PALE if carte.defaite else Style.METIERS_PALES.ferme,
		Style.DANGER_TEXTE if carte.defaite else Style.ENCRE)
	for i: int in 2:
		var gain: Style.Etiquette = _etiquettes["gain%d" % i]
		gain.visible = i < bilan.gains.size()
		if gain.visible:
			gain.montrer(bilan.gains[i].texte, TenueMon.Objets.illustration(bilan.gains[i].ressource), Style.BOUTON_CLAIR)


func specialite_carte(numero: int, poste: String, projet: Dictionary) -> String:
	var niveau: Dictionary = partie.aventure.niveaux[numero - 1]
	if poste in niveau.postes:
		return poste
	if projet.refus == "":
		for id: String in niveau.postes:
			if partie.ressource_du_poste(id) == projet.cartes[numero].dominante:
				return id
	return niveau.postes[0]


static func _evolution(avant: String, apres: String) -> String:
	return avant if avant == apres else avant + " → " + apres


static func issue(carte: Dictionary) -> String:
	if carte.defaite:
		return Langues.texte("EXP_ECHEC", [carte.etape_echec + 1])
	return Langues.texte("EXP_VICTOIRE", [str(carte.vie_min)])


func comparer(numero: int, poste: String, projet: Dictionary, reel: Dictionary) -> Dictionary:
	if reel.refus != "":
		reel = projet
	var carte: Dictionary = projet.cartes[numero]
	var avant: Dictionary = reel.cartes[numero]
	var rendements: PackedStringArray = []
	var gains: Array[Dictionary] = []
	var variation: PackedStringArray = []
	for site: Dictionary in partie.postes():
		var id: String = site.id
		var res: String = site.ressource
		if id in partie.aventure.niveaux[numero - 1].postes:
			var taux := _evolution(Langues.nombre(avant.par_minute[res], 1), Langues.nombre(carte.par_minute[res], 1))
			rendements.append("%s %s%s" % [Langues.ressource(res), taux, Langues.texte("EXP_MINUTE")])
			gains.append({"ressource": res, "texte": rendements[-1]})
		var ecart: float = projet.revenus[id] - reel.revenus[id]
		if not is_zero_approx(ecart):
			variation.append("%s %s%s" % [Langues.ressource(res), "+" if ecart > 0.0 else "", Langues.taux(ecart / 60.0)])
	var habitants: String
	if partie.creatures.size() == equipe.size() and variation.is_empty():
		habitants = Langues.texte("EXP_SANS_RESIDENT")
	elif variation.is_empty():
		var net: float = projet.revenus[poste] / 60.0
		if net < 0.0:
			habitants = "%s · %s %s%s" % [Langues.texte("ONGLET_VILLAGE"), Village.nom(poste), Langues.taux(net),
				Langues.texte("EXP_MINUTE")]
		else:
			habitants = Langues.texte("EXP_RESIDENTS", [Village.nom(poste), Langues.taux(net)])
	else:
		var separateur := "\n" if variation.size() > 2 else " · "
		habitants = Langues.texte("EXP_ECART") + separateur + "  ·  ".join(variation)
	var resultat := _evolution(issue(avant), issue(carte))
	if not avant.defaite and not carte.defaite:
		resultat = Langues.texte("EXP_VICTOIRE", [_evolution(str(avant.vie_min), str(carte.vie_min))])
	var duree := _evolution(Village.temps(avant.cycle), Village.temps(carte.cycle))
	return {"debit": "  ·  ".join(rendements), "gains": gains, "residents": habitants,
		"duree": duree, "resultat": resultat, "issue": "%s · %s" % [duree, resultat]}
