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
const Carnet := preload("res://scripts/interface/carnet_voyage.gd")
const ROLES := {"combat": "EXP_COMBAT", "recolte": "EXP_RECOLTE"}
const PAR_PAGE := 4
const TenueMon := preload("res://scripts/interface/tenue_mon.gd")
const VERT := Color("20634f")
const ROUGE := Color("9b3341")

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
var _reserve := Control.new()
var _renfort := Control.new()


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


## Expédition utilise la même validation avant de confirmer simultanément la carte.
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


func _bouton(id: String, cadre: Rect2, action: Callable, fond := Style.CREME, taille := 16,
		parent: Control = self) -> Button:
	var b := Button.new()
	b.name = id
	b.position = cadre.position
	b.size = cadre.size
	Carnet.rendre_accessible(b)
	b.add_theme_font_size_override("font_size", taille)
	b.add_theme_stylebox_override("normal", Style.boite(fond, Style.FAUVE, 2, 13, 4, 1))
	b.add_theme_stylebox_override("hover", Style.boite(fond.lerp(Style.OR, 0.55), Style.OR, 3, 13, 4, 1))
	for etat: String in ["pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(etat, Style.boite(Style.ORANGE, Style.CONTOUR, 3, 13, 4, 1))
	b.add_theme_stylebox_override("disabled", Style.boite(Style.PECHE, Style.GRIS_DOUX, 2, 13, 4, 1))
	b.add_theme_color_override("font_disabled_color", Style.GRIS_DOUX)
	b.pressed.connect(action)
	_boutons[id] = b
	parent.add_child(b)
	return b


func _texte(id: String, cadre: Rect2, taille: int, couleur := Style.CONTOUR, parent: Control = self) -> Label:
	var l := Label.new()
	l.name = id
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.position = cadre.position
	l.size = cadre.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_constant_override("line_spacing", 0)
	l.add_theme_color_override("font_color", couleur)
	parent.add_child(l)
	_textes[id] = l
	return l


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


func _socle(parent: Control, cadre: Rect2) -> void:
	var sol := TextureRect.new()
	sol.texture = Style.illustration("socle")
	sol.mouse_filter = MOUSE_FILTER_IGNORE
	sol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sol.position = cadre.position
	sol.size = cadre.size
	parent.add_child(sol)


func _place(i: int) -> void:
	var id := "place%d" % i
	var b := _bouton(id, Rect2(334 + i * 172, 69, 164, 202), func() -> void:
		choisir_place(i)
		actualiser())
	b.toggle_mode = true
	for etat: String in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		var actif := etat.contains("pressed")
		var fond := Color("fff3bc99") if actif else Color("38231333")
		if etat.contains("hover"):
			fond = fond.lightened(0.25)
		b.add_theme_stylebox_override(etat, Style.boite(fond, Style.OR if actif else Color("fff5d489"),
			4 if actif else 1, 16, 0, 0))
	_socle(b, Rect2(9, 104, 146, 44))
	_portraits[id] = portrait(b, Vector2(82, 124), 2.85)
	var nom := _texte("nom%d" % i, Rect2(4, 144, 156, 54), 14, Style.CREME, b)
	nom.add_theme_stylebox_override("normal", Style.cuir())
	var numero := _texte("numero%d" % i, Rect2(6, 6, 28, 28), 16, Style.CONTOUR, b)
	numero.text = str(i + 1)
	numero.add_theme_stylebox_override("normal", Style.dore())
	_insigne(id)


func _insigne(id: String) -> void:
	var fond := Panel.new()
	fond.mouse_filter = MOUSE_FILTER_IGNORE
	fond.add_theme_stylebox_override("panel", Style.boite(Style.CREME, Style.OR, 2, 11, 0, 0))
	_boutons[id].add_child(fond)
	for i: int in Partie.Atelier.TENUE_VIDE.size():
		var image := TextureRect.new()
		image.mouse_filter = MOUSE_FILTER_IGNORE
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fond.add_child(image)
	_insignes[id] = fond


## L'équipe les aligne sous le Mon. Dans la liste, deux rangées laissent la place du texte.
func _actualiser_insigne(id: String, c: Dictionary) -> void:
	var fond: Panel = _insignes[id]
	var portees: Array = c.get("equipements", {}).values().filter(func(piece: int) -> bool: return piece != 0)
	var liste := id.begins_with("candidat")
	var colonnes := 3 if liste else maxi(1, portees.size())
	var cote := 15.0 if liste and portees.size() > colonnes else 21.0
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
	fond.position = Vector2(6, 90 - fond.size.y) if liste else Vector2(minf(86, 157 - fond.size.x), 116)
	fond.visible = images > 0


func _construire() -> void:
	_texte("titre", Rect2(334, 10, 382, 49), 15, Style.CREME).add_theme_stylebox_override("normal", Style.capsule())
	for i: int in 3:
		_place(i)
	_reserve.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_reserve)
	_texte("autres", Rect2(21, 17, 290, 40), 21, Style.CREME, _reserve)
	for i: int in PAR_PAGE:
		var id := "candidat%d" % i
		var b := _bouton(id, Rect2(24, 64 + i * 101, 284, 93), _consulter.bind(i), Style.CREME, 14, _reserve)
		b.toggle_mode = true
		for etat: String in ["normal", "pressed", "hover", "hover_pressed"]:
			b.get_theme_stylebox(etat).content_margin_left = 77
		_portraits[id] = portrait(b, Vector2(42, 80), 1.8)
		_insigne(id)
	_renfort.mouse_filter = MOUSE_FILTER_IGNORE
	_reserve.add_child(_renfort)
	_socle(_renfort, Rect2(44, 251, 244, 68))
	_portraits.renfort = portrait(_renfort, Vector2(166, 285), 5.2)
	_texte("boss", Rect2(24, 321, 284, 67), 18, Style.OR, _renfort)
	var vide := _texte("vide", Rect2(32, 392, 268, 100), 16, Style.CREME, _reserve)
	vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bouton("avant", Rect2(29, 475, 62, 42), _feuilleter.bind(-1), Style.OR, 21, _reserve).text = "←"
	_texte("pages", Rect2(95, 475, 142, 42), 18, Style.OR, _reserve)
	_bouton("apres", Rect2(241, 475, 62, 42), _feuilleter.bind(1), Style.OR, 21, _reserve).text = "→"

	_texte("identite", Rect2(868, 18, 284, 33), 22, Style.CREME)
	_texte("niveau", Rect2(868, 51, 284, 25), 16, Style.OR)
	_socle(self, Rect2(910, 212, 200, 52))
	_portraits.detail = portrait(self, Vector2(1010, 236), 4.2)
	tenue = TenueMon.new(partie)
	tenue.inventaire.connect(voir_inventaire.emit)
	add_child(tenue)
	for role: String in ROLES:
		var x := 870 if role == "combat" else 1014
		var b := _bouton(role, Rect2(x, 401, 136, 45), func() -> void:
			priorite(place, role)
			actualiser())
		b.toggle_mode = true
	_texte("poste", Rect2(866, 399, 288, 49), 16, Style.CREME)
	_bouton("fiche", Rect2(870, 465, 136, 49), func() -> void: voir_fiche.emit(uid), Style.PECHE, 14)
	_bouton("competences", Rect2(1014, 465, 136, 49), func() -> void: voir_competences.emit(uid), Style.OR, 14)

	_texte("forces", Rect2(334, 282, 274, 48), 14, Style.CREME).add_theme_stylebox_override("normal", Style.cuir())
	_bouton("composer", Rect2(336, 284, 504, 46), _composer, Style.OR, 15)
	_texte("etat", Rect2(341, 343, 494, 30), 16, VERT)
	_texte("carte", Rect2(341, 373, 494, 26), 15)
	_texte("debit", Rect2(341, 399, 494, 24), 14, VERT)
	_texte("residents", Rect2(341, 423, 494, 44), 13).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bouton("annuler", Rect2(345, 473, 112, 46), func() -> void:
		annuler()
		actualiser())
	_bouton("appliquer", Rect2(465, 473, 192, 46), _confirmer, Color("9ceac4"), 17)
	_bouton("expedition", Rect2(665, 473, 166, 46), voir_expedition.emit, Style.OR)
	_bouton("duels", Rect2(724, 10, 118, 49), voir_duels.emit, Style.OR)


func _draw() -> void:
	draw_style_box(Style.cuir(), Rect2(12, 10, 308, 521))
	draw_style_box(Style.cuir(), Rect2(856, 10, 308, 521))
	draw_style_box(Style.boite(Style.CREME, Style.FAUVE, 3, 15, 0, 0), Rect2(334, 339, 508, 192))


func nom(c: Dictionary) -> String:
	return Langues.nom_espece(partie.especes[c.espece], c.stade)


func resume() -> String:
	var combats := 0
	for id: int in equipe:
		if role_de(partie.trouver(id)) == "combat":
			combats += 1
	return Langues.texte("EXP_EQUIPE", [combats, equipe.size() - combats])


func _actualiser_places() -> void:
	var places := partie.places_equipe()
	_textes.titre.text = "%d/%d  ·  %s" % [equipe.size(), places, resume()]
	_boutons.duels.text = Langues.texte("EQUIPE_DUELS")
	_boutons.duels.tooltip_text = Langues.texte("DUELS_TITRE")
	for i: int in 3:
		var id := "place%d" % i
		var b: Button = _boutons[id]
		var l: Label = _textes["nom%d" % i]
		b.set_pressed_no_signal(i == place)
		Style.desactiver(b, i > equipe.size() or i >= places)
		l.add_theme_stylebox_override("normal", Style.dore() if i == place else Style.cuir())
		l.add_theme_color_override("font_color", Style.CONTOUR if i == place else Style.CREME)
		_portraits[id].visible = i < equipe.size()
		var c := partie.trouver(equipe[i]) if i < equipe.size() else {}
		_actualiser_insigne(id, c)
		if i >= places:
			# Renfort, dans l'arbre du village, ouvre la place et y met un Mon libre.
			l.text = "%s\n%s" % [Langues.texte("EQUIPE_PLACE_FERMEE"), Langues.texte("TALENT_TITRE")]
		elif i >= equipe.size():
			l.text = Langues.texte("EXP_VIDE")
		else:
			habiller(_portraits[id], c)
			l.text = "%s\n%s · %s" % [nom(c), Langues.texte("FICHE_NIVEAU", [c.niveau]), Langues.texte(ROLES[role_de(c)])]
		b.accessibility_name = "%d · %s" % [i + 1, l.text]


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
				_portraits.renfort.scale = Vector2.ONE * 5.2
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
		habiller(_portraits[id], c)
		_actualiser_insigne(id, c)
		b.set_pressed_no_signal(c.uid == uid)
		b.text = "%s #%d · %s\n%s → %s\n%s" % [nom(c), c.uid, Langues.texte("FICHE_NIVEAU", [c.niveau]),
			_lieu(c), Langues.texte(ROLES[c.priorite]), _forces(c, specialite, false)]
		# La carte est trop étroite pour la baisse due au rôle : elle se lit au survol.
		b.tooltip_text = Langues.texte(ROLES[role_de(c)]) + " · " + _forces(c, specialite)


func _actualiser_detail(specialite: String) -> String:
	var c := partie.trouver(uid)
	var membre := equipe.has(uid)
	for role: String in ROLES:
		var b: Button = _boutons[role]
		b.text = Langues.texte(ROLES[role])
		b.visible = membre
		b.set_pressed_no_signal(membre and role_de(c) == role)
	_boutons.fiche.text = Langues.texte("FICHE_OUVRIR")
	_boutons.competences.text = Langues.texte("COMP_OUVRIR")
	Style.desactiver(_boutons.fiche, c.is_empty())
	Style.desactiver(_boutons.competences, c.is_empty())
	_portraits.detail.visible = not c.is_empty()
	_textes.niveau.visible = not c.is_empty()
	_textes.poste.visible = not membre
	tenue.actualiser(uid)
	var action: Button = _boutons.composer
	_textes.forces.visible = membre
	action.position.x = 616 if membre else 336
	if c.is_empty():
		_textes.identite.text = Langues.texte("EXP_VIDE")
		_textes.poste.text = Langues.texte("EQUIPE_CHOISIR")
		action.text = Langues.texte("EXP_AJOUTER")
		action.size.x = 504
		Style.desactiver(action, true)
		return ""
	habiller(_portraits.detail, c)
	var detail: Portrait = _portraits.detail
	var largeur := Portrait.HAUTEUR_IMAGE * detail.texture.get_width() / detail.texture.get_height() if detail.texture else 64.0
	detail.scale = Vector2.ONE * minf(4.2, 276.0 / largeur)
	_textes.identite.text = "%s  #%d" % [nom(c), uid]
	_textes.niveau.text = Langues.texte("FICHE_NIVEAU", [c.niveau])
	_textes.poste.text = _lieu(c) + " · " + Langues.texte(ROLES[role_de(c)])
	if membre:
		_textes.forces.text = _forces(c, specialite)
		action.text = Langues.texte("EQUIPE_RETIRER", [nom(c)])
	elif place == equipe.size():
		action.text = Langues.texte("EXP_AJOUTER") + " · " + nom(c)
	else:
		action.text = Langues.texte("EXP_REMPLACER", [nom(partie.trouver(equipe[place]))]) + " → " + nom(c)
	var motif := _refus(_essai())
	Style.desactiver(action, motif != "")
	if motif == "NUR_TRAVAIL":
		action.text = Langues.texte("EXP_GARDER")
	action.size.x = 224 if membre else 504
	return motif


func afficher_etat(texte: Label, motif := "") -> void:
	if _alerte != "":
		motif = _alerte
	var statut := "EQUIPE_BROUILLON" if en_attente() else "EQUIPE_ACTUELLE"
	texte.text = Langues.texte(motif if motif != "" else statut)
	texte.add_theme_color_override("font_color", ROUGE if motif != "" else VERT)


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
	var motif := _actualiser_detail(specialite)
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
	for id: String in ["carte", "debit", "residents"]:
		_textes[id].visible = possible
	if possible:
		var bilan := comparer(route.numero, route.poste, projet, reel)
		_afficher_carte(projet.cartes[route.numero], bilan.issue)
		_textes.debit.text = bilan.debit
		_textes.residents.text = bilan.residents


func _afficher_carte(carte: Dictionary, bilan: String) -> void:
	var ligne: Label = _textes.carte
	var titre := Langues.texte("CARNET_CARTE", [carte.numero])
	if carte.ascension > 1:
		titre = Langues.texte("ASCENSION_PALIER", [carte.ascension]) + " · " + titre
	if not carte.accessible:
		titre += " · " + Langues.texte("EXP_VERROU")
	ligne.text = titre + " · " + bilan
	# Une comparaison victoire → repli inclut les deux issues en toutes lettres.
	var largeur := ligne.get_theme_font("font").get_string_size(ligne.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var taille := mini(15, floori(15 * 494.0 / largeur))
	if ligne.get_theme_font_size("font_size") != taille:
		ligne.add_theme_font_size_override("font_size", taille)
	ligne.add_theme_color_override("font_color", ROUGE if carte.defaite else Style.CONTOUR)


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
	var variation: PackedStringArray = []
	for site: Dictionary in partie.postes():
		var id: String = site.id
		var res: String = site.ressource
		if id in partie.aventure.niveaux[numero - 1].postes:
			var taux := _evolution(Langues.nombre(avant.par_minute[res], 1), Langues.nombre(carte.par_minute[res], 1))
			rendements.append("%s %s%s" % [Langues.ressource(res), taux, Langues.texte("EXP_MINUTE")])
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
	return {"debit": "  ·  ".join(rendements), "residents": habitants,
		"issue": "%s · %s" % [_evolution(Village.temps(avant.cycle), Village.temps(carte.cycle)), resultat]}
