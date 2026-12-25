## La destination et le carnet restent ici. La composition et les priorités sont
## celles de Mon équipe, y compris pendant la comparaison des parcours.
extends Control

signal modification
signal objectif_change
signal voir_batiment(poste: String)
signal voir_fiche(uid: int)
signal voir_equipe

const Partie := preload("res://scripts/jeu/partie.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const CarnetVoyage := preload("res://scripts/interface/carnet_voyage.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const ENCRE := Style.CONTOUR
const VERT := Color("20634f")
const ROUGE := Color("9b3341")
const MENTHE := Color("a6edd0")
const PAPIER := Color("fffefd")
const BORD := Color("e6d3c3")
const MonEquipe := preload("res://scripts/interface/mon_equipe.gd")
const ROLES := MonEquipe.ROLES

var partie: Partie
var reglages: Reglages
var groupe: MonEquipe
var equipe: Array[int]:
	get: return groupe.equipe
var priorites: Dictionary:
	get: return groupe.priorites
var place: int:
	get: return groupe.place
var poste := ""
var numero := 1
## -1 suit le choix réel, 0 suit la progression, 1..10 fixe la destination.
var _destination := -1
## Palier regardé, puis celui de la destination en attente.
var ascension := 1
var _palier := 1
var _projet := {}
var _conseil := 0
var _poste_manquant := ""
var _boutons := {}
var _textes := {}
var _portraits := {}
var _barre := ProgressBar.new()
var _paysage := Control.new()
var _boss := Portrait.new()
var _preparation := Control.new()
var _ascension := Panel.new()
var carnet: CarnetVoyage
var succes: CarnetVoyage.PageSucces
## Biome de la carte montrée : l'Essence qu'on y gagne (donnees/aventure.json, biomes).
var biome := PanelContainer.new()
var _essence := TextureRect.new()
var _nom_biome := Label.new()
## Le dernier butin de biome (Essence ou pièce tombée sur un boss), vide tant que rien n'est tombé.
var dernier_butin := {}


func _init(p: Partie, r: Reglages, composition: MonEquipe) -> void:
	partie = p
	reglages = r
	groupe = composition
	groupe.parcours = parcours
	_construire()
	partie.butin_obtenu.connect(_sur_butin)


func _sur_butin(details: Dictionary) -> void:
	dernier_butin = details
	if is_visible_in_tree():
		_actualiser_butin()


func _actualiser_butin() -> void:
	var texte: Label = _textes.butin
	texte.visible = not dernier_butin.is_empty()
	if texte.visible:
		texte.text = Objets.butin(dernier_butin, partie.atelier.qualites)


static func objectif(p: Partie, choix: String) -> String:
	if p.village.niveaux.has(choix):
		return choix
	for batiment: Dictionary in p.postes():
		if not p.village.amelioration(batiment.id).is_empty():
			return batiment.id
	return "mine"


func parcours() -> Dictionary:
	var a := partie.aventure
	var cible := _destination if _destination >= 0 else a.carte_ciblee
	var palier := _palier if _destination >= 0 else a.ascension_ciblee
	return {"numero": cible if cible > 0 else a.niveau_progression,
		"ascension": palier if cible > 0 else a.ascension_progression,
		"poste": objectif(partie, reglages.objectif), "cible": cible}


func _annuler() -> void:
	_destination = -1
	groupe.annuler()
	actualiser()


func _suivre(id: String) -> void:
	reglages.objectif = id
	objectif_change.emit()
	actualiser()


func _choisir_carte(n: int, palier := ascension) -> void:
	var a := partie.aventure
	_destination = -1 if n == a.carte_ciblee and (n == 0 or palier == a.ascension_ciblee) else n
	_palier = palier
	actualiser()


## Même carte au palier voisin, ou la plus haute déjà ouverte.
func _changer_palier(pas: int) -> void:
	var palier := ascension + pas
	_choisir_carte(mini(numero, partie.aventure.cartes_ouvertes(palier)), palier)


## Le raccourci de Mon équipe revient à la validation, même après un détour par le carnet.
func montrer_preparation() -> void:
	_fermer_succes()
	if carnet != null and carnet.visible:
		_retour_carnet(0)


## Depuis Adventure, afficher d'abord l'onglet Expedition puis ouvrir_carnet(n).
## Sans numéro, montrer le prochain exploit. Feuilleter ne choisit aucune destination.
func ouvrir_carnet(n: int = 0) -> void:
	if carnet == null:
		carnet = CarnetVoyage.new(partie)
		carnet.retour.connect(_retour_carnet)
		add_child(carnet)
		carnet.voir_succes.connect(ouvrir_succes)
	_fermer_succes()
	_preparation.hide()
	carnet.ouvrir(n)
	actualiser()


## La page couvre le carnet. En sortir y revient, sur la même carte.
func ouvrir_succes() -> void:
	if succes == null:
		succes = CarnetVoyage.PageSucces.new(partie)
		succes.hide()
		succes.retour.connect(func() -> void:
			_fermer_succes()
			carnet.succes.grab_focus())
		add_child(succes)
	carnet.hide()
	succes.show()


func _fermer_succes() -> void:
	if succes != null and succes.visible:
		succes.hide()
		carnet.show()
		actualiser()


func _marque_page() -> Dictionary:
	var c := partie.aventure.carnet
	if _destination > 0 and _palier == 1 and _destination <= partie.aventure.niveau_debloque:
		var fiche := c.carte(_destination)
		if fiche.objectif != "":
			return fiche
	return c.prochain()


## Le bas de la préparation compare les cycles avec repos et les débits par minute.
## Sous le seuil du tampon, comparer le temps actif ou les deux gisements du tour.
func _resume_carnet() -> String:
	var fiche := _marque_page()
	var texte := CarnetVoyage.resume(partie, fiche)
	if _projet.refus != "" or fiche.get("numero") != numero or ascension != 1 or fiche.objectif == "boss":
		return texte
	var carte: Dictionary = _projet.cartes[numero]
	if carte.defaite:
		return texte + "\n" + MonEquipe.issue(carte)
	var valeur := Village.temps(carte.duree) if fiche.objectif == "vitesse" else str(carte.recolte_parcours)
	return texte + "\n%s · %s" % [Langues.texte("CARNET_PREVISION"), valeur]


func _retour_carnet(n: int) -> void:
	carnet.hide()
	_preparation.show()
	if n > 0 and n <= partie.aventure.niveau_debloque:
		_choisir_carte(n, 1)
		_boutons["place%d" % place].grab_focus()
	else:
		actualiser()
		_boutons.carnet.grab_focus()


func _choisir_place(i: int) -> void:
	groupe.choisir_place(i)
	actualiser()


func _priorite(i: int, role: String) -> void:
	groupe.priorite(i, role)
	actualiser()


func _lancer() -> void:
	var a := partie.aventure
	if _destination > a.cartes_ouvertes(_palier) or not groupe.appliquer():
		actualiser()
		return
	if _destination == 0:
		a.reprendre_progression()
	elif _destination > 0:
		a.choisir_carte(_destination, _palier)
	modification.emit()
	_annuler()


func _bouton(id: String, cadre: Rect2, action: Callable, taille := 14, fond := PAPIER) -> Button:
	var b := Button.new()
	b.name = id
	b.position = cadre.position
	b.size = cadre.size
	CarnetVoyage.rendre_accessible(b)
	b.add_theme_font_size_override("font_size", taille)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var actif := etat.contains("pressed")
		var couleur := Style.ORANGE if actif else fond
		if etat.contains("hover"):
			couleur = couleur.lerp(Style.OR, 0.26)
		if etat == "disabled":
			couleur = fond.lerp(Style.GRIS_DOUX, 0.17)
		b.add_theme_stylebox_override(etat, Style.boite(couleur, ENCRE if actif else BORD, 2, 10, 4, 1))
		if etat != "normal":
			b.add_theme_color_override("font_" + etat + "_color", ENCRE if etat != "disabled" else Color("715f72"))
	b.pressed.connect(action)
	_preparation.add_child(b)
	_boutons[id] = b
	return b


func _texte(id: String, cadre: Rect2, taille := 14, gras := false, couleur := ENCRE) -> void:
	var l := Label.new()
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.name = id
	l.position = cadre.position
	l.size = cadre.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", couleur)
	l.add_theme_constant_override("line_spacing", 0)
	if gras:
		l.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_preparation.add_child(l)
	_textes[id] = l




func _construire() -> void:
	_preparation.size = Vector2(840, 540)
	add_child(_preparation)
	var onglet := _bouton("carnet", Rect2(-164, 12, 150, 190),
		func() -> void: ouvrir_carnet(_marque_page().get("numero", 0)), 13, Style.CREME)
	CarnetVoyage.habiller_onglet(onglet, partie)
	_texte("tampons", Rect2(-164, 210, 150, 94), 15, true, Style.CREME)
	_textes.tampons.add_theme_stylebox_override("normal", Style.cuir())
	var x := 10
	for site: Dictionary in partie.postes():
		var largeur := 96 if site.id == "atelier" else 80
		_bouton(site.id, Rect2(x, 10, largeur, 32), _suivre.bind(site.id)).toggle_mode = true
		x += largeur + 4
	_texte("benefice", Rect2(6, 43, 354, 31), 14, true, Color.WHITE)
	_texte("stock", Rect2(364, 2, 290, 53), 15, true, Style.CREME)
	_barre.show_percentage = false
	_barre.position = Vector2(376, 58)
	_barre.size = Vector2(268, 12)
	_barre.add_theme_stylebox_override("background", Style.boite(Color("6f576a"), ENCRE, 0, 6, 0, 0))
	_barre.add_theme_stylebox_override("fill", Style.boite(MENTHE, ENCRE, 0, 6, 0, 0))
	_preparation.add_child(_barre)
	_bouton("village", Rect2(656, 14, 170, 51), func() -> void: voir_batiment.emit(poste), 15, Style.OR)

	_paysage.position = Vector2(2, 94)
	_paysage.size = Vector2(311, 120)
	_paysage.mouse_filter = MOUSE_FILTER_IGNORE
	_paysage.draw.connect(_dessiner_paysage)
	_preparation.add_child(_paysage)
	_boss.process_mode = PROCESS_MODE_DISABLED
	_boss.position = Vector2(221, 110)
	_boss.sauvage = true
	_paysage.add_child(_boss)
	_bouton("precedente", Rect2(8, 99, 34, 33), func() -> void: _choisir_carte(numero - 1), 18).text = "←"
	_bouton("suivante", Rect2(273, 99, 34, 33), func() -> void: _choisir_carte(numero + 1), 18).text = "→"
	_texte("carte", Rect2(42, 97, 231, 35), 16, true)
	_texte("boss", Rect2(7, 139, 177, 46), 14, true, Color.WHITE)
	_construire_biome()
	_construire_ascension()
	_texte("richesse", Rect2(2, 215, 311, 29), 15, true)
	_bouton("conseil", Rect2(9, 248, 297, 32), func() -> void: _choisir_carte(_conseil), 14, Style.PECHE)
	_bouton("rester", Rect2(9, 287, 146, 36), func() -> void: _choisir_carte(numero)).toggle_mode = true
	_bouton("avancer", Rect2(160, 287, 146, 36), func() -> void: _choisir_carte(0)).toggle_mode = true
	_texte("actuel", Rect2(3, 330, 309, 28), 14, true)
	_texte("gain", Rect2(3, 356, 309, 27), 14, false, VERT)

	_texte("equipe", Rect2(330, 93, 390, 34), 16, true)
	_bouton("annuler", Rect2(726, 94, 110, 31), _annuler)
	for i: int in 3:
		x = 326 + 173 * i
		var id := "place%d" % i
		var b := _bouton(id, Rect2(x, 131, 167, 107), _choisir_place.bind(i))
		b.toggle_mode = true
		_portraits[id] = MonEquipe.portrait(b, Vector2(32, 58), 1.12)
		_texte("nom%d" % i, Rect2(x + 54, 134, 111, 22), 14, true)
		_texte("niveau%d" % i, Rect2(x + 76, 158, 84, 23))
		_texte("forces%d" % i, Rect2(x, 187, 167, 48), 14)
		var rang := 0
		for role: String in ROLES:
			_bouton(role + str(i), Rect2(x + rang * 85, 242, 82, 34), _priorite.bind(i, role)).toggle_mode = true
			rang += 1
	_texte("etat", Rect2(326, 284, 513, 33), 16, true, VERT)
	_bouton("modifier", Rect2(348, 323, 468, 55), voir_equipe.emit, 18, Style.OR)
	_texte("butin", Rect2(330, 381, 506, 20), 13, true, VERT)
	_textes.butin.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_texte("prevision", Rect2(6, 403, 605, 30), 14, true)
	_texte("debit", Rect2(6, 431, 605, 32), 17, true, VERT)
	_texte("issue", Rect2(6, 464, 605, 29), 15, true)
	_texte("residents", Rect2(6, 493, 605, 42), 14)
	_bouton("lancer", Rect2(621, 414, 207, 72), _lancer, 16, MENTHE)
	_bouton("fiche", Rect2(621, 493, 207, 36), func() -> void: voir_fiche.emit(equipe[place]))


## Sous le carnet : le palier, ce qu'il coûte et ce qu'il rapporte. Absent tant que le palier 2 est fermé.
func _construire_ascension() -> void:
	_ascension.position = Vector2(-164, 352)
	_ascension.size = Vector2(150, 188)
	_ascension.add_theme_stylebox_override("panel", Style.cuir())
	_ascension.mouse_filter = MOUSE_FILTER_PASS
	_preparation.add_child(_ascension)
	_texte("ascension", Rect2(-160, 357, 142, 21), 15, true, Style.CREME)
	_bouton("palier_moins", Rect2(-156, 379, 30, 32), func() -> void: _changer_palier(-1), 17).text = "←"
	_bouton("palier_plus", Rect2(-52, 379, 30, 32), func() -> void: _changer_palier(1), 17).text = "→"
	_texte("palier", Rect2(-126, 379, 74, 32), 17, true, Style.OR)
	_texte("difficulte", Rect2(-158, 413, 138, 38), 14, true, Style.PECHE)
	_texte("avantages", Rect2(-158, 450, 138, 57), 14, true, MENTHE)
	_texte("meilleur_palier", Rect2(-158, 509, 138, 24), 13, true, Style.CREME)
	for id: String in ["ascension", "palier", "difficulte", "avantages", "meilleur_palier"]:
		_textes[id].add_theme_constant_override("line_spacing", -4)
		# Sinon un texte long élargit le libellé avant que Pose.ajuster ne le réduise.
		_textes[id].clip_text = true


func _actualiser_ascension() -> void:
	var a := partie.aventure
	var ouverte: bool = a.ascension_max > 1 and _projet.refus == ""
	_ascension.visible = ouverte
	for id: String in ["palier_moins", "palier_plus"]:
		_boutons[id].visible = ouverte
	for id: String in ["ascension", "palier", "difficulte", "avantages", "meilleur_palier"]:
		_textes[id].visible = ouverte
	if not ouverte:
		return
	Style.desactiver(_boutons.palier_moins, ascension <= 1)
	Style.desactiver(_boutons.palier_plus, ascension >= a.ascension_max)
	var ouvert := Affichage.palier_du_repos(a)
	_textes.ascension.text = Langues.texte("ASCENSION_TITRE") if ouvert == 0 else Langues.texte("ASCENSION_DEBLOQUE", [ouvert])
	_textes.ascension.add_theme_color_override("font_color", Style.CREME if ouvert == 0 else Style.OR)
	_ascension.tooltip_text = Langues.texte("ASCENSION_AIDE")
	_textes.palier.text = Langues.texte("ASCENSION_PALIER", [ascension])
	_textes.difficulte.text = "%s\n%s" % [Langues.texte("ASCENSION_VIE", [Langues.nombre(a.paliers.facteur("vie", ascension))]),
		Langues.texte("ASCENSION_RIPOSTE", [Langues.nombre(a.paliers.facteur("riposte", ascension))])]
	_textes.avantages.text = "%s\n%s\n%s" % [
		Langues.texte("ASCENSION_RECOLTE", [Langues.nombre(a.paliers.facteur("recolte", ascension))]),
		Langues.texte("ASCENSION_XP", [Langues.nombre(a.paliers.facteur("xp", ascension))]),
		Langues.texte("ASCENSION_QUALITE", [Langues.nombre(100.0 * a.chance_belle_piece(numero, ascension), 1)])]
	_textes.meilleur_palier.text = Langues.texte("ASCENSION_RECORD", [a.ascension_max])
	for id: String in ["difficulte", "avantages", "ascension", "palier"]:
		Pose.ajuster(_textes[id], {"palier": 17, "ascension": 15}.get(id, 13))


func _construire_biome() -> void:
	biome.name = "Biome"
	biome.position = Vector2(8, 189)
	biome.custom_minimum_size = Vector2(176, 22)
	biome.add_theme_stylebox_override("panel", Style.boite(Color(ENCRE, 0.88), Style.OR, 1, 11, 8, 0))
	biome.mouse_filter = MOUSE_FILTER_PASS
	_preparation.add_child(biome)
	var ligne := HBoxContainer.new()
	ligne.alignment = BoxContainer.ALIGNMENT_CENTER
	ligne.add_theme_constant_override("separation", 5)
	ligne.mouse_filter = MOUSE_FILTER_IGNORE
	biome.add_child(ligne)
	_essence.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_essence.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_essence.custom_minimum_size = Vector2(20, 20)
	_essence.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.add_child(_essence)
	_nom_biome.add_theme_font_override("font", Style.theme().get_font("font", "Button"))
	_nom_biome.add_theme_font_size_override("font_size", 13)
	_nom_biome.add_theme_color_override("font_color", Style.CREME)
	_nom_biome.mouse_filter = MOUSE_FILTER_IGNORE
	ligne.add_child(_nom_biome)


func _draw() -> void:
	Lisse.rect(self, Rect2(0, 0, 840, 80), ENCRE, 14)
	Lisse.rect(self, Rect2(0, 92, 315, 298), BORD, 14)
	Lisse.rect(self, Rect2(2, 94, 311, 294), PAPIER, 12)
	Lisse.rect(self, Rect2(0, 400, 840, 140), Color("fae9ce"), 14)


func actualiser() -> void:
	groupe.synchroniser()
	if succes != null and succes.visible:
		succes.actualiser()
		return
	var route := parcours()
	poste = route.poste
	numero = route.numero
	ascension = route.ascension
	# Le carnet compare toujours au palier 1, le seul à donner des tampons.
	var palier := 1 if carnet != null and carnet.visible else ascension
	var reel := partie.prevoir_cartes(partie.aventuriers, {}, palier)
	_projet = partie.prevoir_cartes(equipe, priorites, palier) if groupe.en_attente() else reel
	if carnet != null and carnet.visible:
		carnet.actualiser(_projet, priorites, _destination)
		return
	_boutons.carnet.text = _resume_carnet()
	var a := partie.aventure
	var nouveaux := Affichage.details_tampons(a)
	_textes.tampons.visible = not nouveaux.is_empty()
	if not nouveaux.is_empty():
		_textes.tampons.text = "%s\n%s\n%s" % [Langues.texte("CARNET_CARTE", [a.dernier_gain.niveau]),
			Affichage.gain_tampons(nouveaux.size()), "\n".join(nouveaux)]
		_textes.tampons.size.y = _textes.tampons.get_minimum_size().y + 24
	_actualiser_besoin()
	_actualiser_equipe()
	_boutons.annuler.text = Langues.texte("EXP_ANNULER")
	Style.desactiver(_boutons.annuler, _destination == -1 and not groupe.en_attente())
	var disponible: bool = _projet.refus == ""
	for id: String in ["precedente", "suivante", "rester", "avancer"]:
		_boutons[id].visible = disponible
	for id: String in ["carte", "boss", "richesse", "actuel", "gain", "debit", "issue", "residents"]:
		_textes[id].visible = disponible
	_paysage.visible = disponible
	biome.visible = disponible
	_actualiser_ascension()
	_actualiser_butin()
	if _projet.refus != "":
		_textes.prevision.text = Langues.texte("NUR_TRAVAIL" if _projet.refus == "travail" else "EXP_AJOUTER")
		Style.desactiver(_boutons.lancer, true)
		_boutons.lancer.text = Langues.texte("EXP_VIDE")
		return
	_actualiser_carte(route.cible)
	_comparer(reel)


func _actualiser_besoin() -> void:
	var v := partie.village
	for id: String in v.niveaux:
		_boutons[id].text = "%s %d" % [Village.nom(id), v.niveaux[id]]
		_boutons[id].set_pressed_no_signal(id == poste)
	var offre := partie.besoin_amelioration(poste)
	var res := partie.ressource_du_poste(poste)
	var max_atteint := offre.is_empty()
	_barre.visible = not max_atteint
	var pret := not max_atteint and partie.peut_payer(offre.cout)
	_conseil = 0
	_poste_manquant = poste
	if max_atteint:
		_textes.benefice.text = Langues.texte("EXP_MAX", [v.places(poste), roundi(v.bonus(poste) * 100)])
		_textes.stock.text = "%s %s · %s" % [Langues.ressource(res), _quantite(partie.ressources[res]), Langues.texte("VILLAGE_MAX")]
	else:
		# La projection donne la destination. Le prix et les stocks restent ceux du jeu, même sans projection.
		var manques := Langues.manques(offre.cout, partie.ressources)
		if not manques.is_empty():
			res = offre.ressource
			_poste_manquant = v.poste_de_ressource(res)
			_conseil = _projet.get("besoins", {}).get(poste, {}).get("carte", 0)
		_barre.max_value = offre.cout[res]
		_barre.value = partie.ressources[res]
		var lignes: PackedStringArray = []
		for id: String in offre.cout:
			var ligne := "%s %s / %d" % [Langues.ressource(id), _quantite(partie.ressources[id]), offre.cout[id]]
			if manques.has(id):
				ligne += " · " + Langues.texte("EXP_MANQUE", [_quantite(manques[id], true)])
			elif pret and id == res:
				ligne += " · " + Langues.texte("EXP_PRET")
			lignes.append(ligne)
		_textes.stock.text = "\n".join(lignes)
		_textes.benefice.text = Village.benefice(v.places(poste), offre.places,
			roundi(v.bonus(poste) * 100), roundi(offre.bonus * 100))
	Pose.ajuster(_textes.stock, 15)
	_boutons.village.text = Langues.texte("EXP_AMELIORER" if pret else "EXP_VOIR", [Village.nom(poste)])
	if _conseil > 0:
		_boutons.conseil.text = Langues.texte("EXP_CONSEIL", [Langues.texte(_projet.cartes[_conseil].nom)])
	else:
		_boutons.conseil.text = Langues.texte("VILLAGE_MAX" if max_atteint else ("EXP_PRET" if pret else "EXP_AUCUNE"))
		if not max_atteint and not pret:
			_indiquer_source()
	Style.desactiver(_boutons.conseil, _conseil == 0)


## Une carte verrouillée peut être consultée. Sans équipe, indiquer son nom sans proposer un départ.
func _indiquer_source() -> void:
	for i: int in partie.aventure.niveaux.size():
		var carte: Dictionary = partie.aventure.niveaux[i]
		if _poste_manquant not in carte.postes:
			continue
		var nom := Langues.texte(carte.nom)
		if i >= partie.aventure.cartes_ouvertes(ascension):
			_boutons.conseil.text = Langues.texte("EXP_DEBLOQUER", [nom])
			if _projet.refus == "":
				_conseil = i + 1
		elif _projet.refus != "":
			_boutons.conseil.text = "%d · %s" % [i + 1, nom]
		return


static func _quantite(valeur: float, manque := false) -> String:
	if valeur == floorf(valeur):
		return str(int(valeur))
	return Village.stock(valeur, manque)


func _actualiser_carte(cible: int) -> void:
	var a := partie.aventure
	var carte: Dictionary = _projet.cartes[numero]
	Style.desactiver(_boutons.precedente, numero <= 1)
	Style.desactiver(_boutons.suivante, numero == a.niveaux.size())
	_textes.carte.text = "%d · %s" % [numero, Langues.texte(carte.nom)]
	var boss := Langues.nom_espece(partie.especes[carte.boss])
	var acces := Langues.texte("EXP_OUVERTE") if carte.accessible else Langues.texte("EXP_FERMEE", [numero - 1])
	_textes.boss.text = "%s\n%s" % [acces, Langues.texte("AVENTURE_BOSS", [boss])]
	var essence := a.essence_de_carte(numero)
	biome.visible = essence != ""
	if biome.visible:
		_essence.texture = Objets.illustration(essence)
		_nom_biome.text = Langues.texte("BIOME_" + a.biome(numero).to_upper())
		biome.tooltip_text = Langues.texte("BIOME_AIDE", [Langues.ressource(essence)])
	if _boss.espece_id != carte.boss:
		_boss.configurer(partie.especes[carte.boss], {"uid": 0, "stade": 1}, 0.0)
		_boss.scale = Vector2.ONE * 1.65
		_paysage.queue_redraw()
	var richesses: PackedStringArray = []
	for id: String in partie.aventure.niveaux[numero - 1].postes:
		var res := partie.ressource_du_poste(id)
		richesses.append("%s ×%s" % [Langues.ressource(res), Langues.nombre(carte.richesse.get(id, 1))])
	_textes.richesse.text = "  ·  ".join(richesses)
	_boutons.rester.text = Langues.texte("EXP_RESTER" if carte.accessible else "EXP_VERROU")
	Style.desactiver(_boutons.rester, not carte.accessible)
	_boutons.avancer.text = Langues.texte("EXP_AVANCER" if a.carte_ciblee == 0 else "EXP_REPRENDRE", [a.niveau_progression])
	if a.ascension_progression > 1:
		_boutons.avancer.text += " · " + Affichage.sigle(a.ascension_progression)
	Pose.ajuster_bouton(_boutons.avancer, 14)
	_boutons.rester.set_pressed_no_signal(cible > 0 and carte.accessible)
	_boutons.avancer.set_pressed_no_signal(cible == 0)
	# L'équipe joue dès la première seconde. Seul un changement attend confirmation.
	var en_route: bool = _boutons.annuler.disabled
	Style.desactiver(_boutons.lancer, not carte.accessible or en_route)
	var verbe := "EXP_EN_ROUTE" if en_route else "EXP_LANCER"
	_boutons.lancer.text = "%s\n%s" % [Langues.texte(verbe if carte.accessible else "EXP_VERROU"),
		_boutons.rester.text + " · " + str(numero) if cible > 0 and carte.accessible else
		(_boutons.avancer.text if carte.accessible else acces)]
	var nom := Langues.ressource(partie.ressource_du_poste(a.cible.poste)) if a.cible.type == "ressource" \
		else Langues.nom_espece(partie.especes[a.cible.espece])
	_textes.actuel.text = Langues.texte("EXP_EN_COURS", [a.niveau, nom, a.restant, a.cible.total])
	if a.repos > 0:
		_textes.actuel.text = Langues.texte("EXP_REPOS", [a.repos, a.niveau])
	if a.ascension > 1:
		_textes.actuel.text = Affichage.sigle(a.ascension) + " · " + _textes.actuel.text
	var g := a.dernier_gain
	_textes.gain.text = Langues.texte("EXP_FILON" if a.cible.type == "ressource" else "EXP_PREMIER")
	if not g.is_empty():
		if g.defaite:
			_textes.gain.text = Langues.texte("EXP_REVERS", [g.restant]) if g.has("restant") else Langues.texte("VILLAGE_REPLI")
		else:
			_textes.gain.text = Langues.texte("ASCENSION_ENTRAINEMENT") if a.en_entrainement() and a.ascension_ciblee > 1 \
				else Langues.recu(partie.ressource_du_poste(g.poste), g) + " · " + Langues.texte("AVENTURE_XP", [g.xp])


func _actualiser_equipe() -> void:
	var specialite := groupe.specialite_carte(numero, poste, _projet)
	for i: int in 3:
		var id := "place%d" % i
		var b: Button = _boutons[id]
		b.set_pressed_no_signal(i == place)
		Style.desactiver(b, i > equipe.size())
		var libre := i >= equipe.size()
		b.text = Langues.texte("EXP_VIDE") if libre else ""
		_portraits[id].visible = not libre
		for cle: String in ["nom", "niveau", "forces"]:
			_textes[cle + str(i)].visible = not libre
		for role: String in ROLES:
			var choix: Button = _boutons[role + str(i)]
			choix.visible = not libre
			choix.text = Langues.texte(ROLES[role])
		if libre:
			continue
		var c := partie.trouver(equipe[i])
		var role := groupe.role_de(c)
		var forces := partie.forces_aventure(c, role)
		groupe.habiller(_portraits[id], c)
		_textes["nom%d" % i].text = groupe.nom(c)
		_textes["niveau%d" % i].text = Langues.texte("FICHE_NIVEAU", [c.niveau])
		_textes["forces%d" % i].text = "%s %s%s\n%s %s%s" % [
			Village.nom("combat"), Langues.nombre(forces.combat, 1), Village.baisse_du_role(partie, role, "combat"),
			Village.nom(specialite), Langues.nombre(forces[specialite], 1), Village.baisse_du_role(partie, role, specialite)]
		for choix: String in ROLES:
			_boutons[choix + str(i)].set_pressed_no_signal(choix == role)
	_textes.equipe.text = groupe.resume()
	groupe.afficher_etat(_textes.etat)
	_boutons.modifier.text = Langues.texte("EQUIPE_MODIFIER") + " →"
	_boutons.fiche.visible = place < equipe.size()
	if place < equipe.size():
		_boutons.fiche.text = Langues.texte("EXP_FICHE", [groupe.nom(partie.trouver(equipe[place]))])


func _comparer(reel: Dictionary) -> void:
	var carte: Dictionary = _projet.cartes[numero]
	var bilan := groupe.comparer(numero, poste, _projet, reel)
	_textes.prevision.text = Langues.texte("EXP_PREVISION")
	if carte.defaite:
		_textes.prevision.text = Langues.texte("EXP_RISQUE")
	elif _conseil > 0 and _poste_manquant not in partie.aventure.niveaux[numero - 1].postes:
		_textes.prevision.text = Langues.texte("EXP_ABSENT", [
			Langues.ressource(partie.ressource_du_poste(_poste_manquant)), _boutons.conseil.text])
	_textes.debit.text = bilan.debit
	_textes.issue.text = bilan.issue
	_textes.issue.add_theme_color_override("font_color", ROUGE if carte.defaite else ENCRE)
	_textes.residents.text = bilan.residents


## Petit paysage de la destination. Le boss garde son portrait du jeu.
func _dessiner_paysage() -> void:
	var ciel: Color = [Color("ffcc72"), Color("a99ee9"), Color("86d9ec"), Color("bde29f"),
		Color("ecc4ea"), Color("95ddd0"), Color("b9ccff"), Color("f5bf8b"),
		Color("ff997a"), Color("909be3")][numero - 1]
	var ombre := ciel.lerp(ENCRE, 0.53)
	var dessin := _paysage
	Lisse.rect(dessin, Rect2(0, 0, 311, 120), ciel, 12)
	Lisse.cercle(dessin, Vector2(231, 74), 40, Color(1, 1, 0.86, 0.8))
	for i: int in 6:
		var x := 28.0 + i * 51
		var hauteur := 22.0 + 8 * sin(i * 2.3 + numero)
		Lisse.ellipse(dessin, Vector2(x, 87), Vector2(26, hauteur), ombre.lightened(0.25))
	Lisse.rect(dessin, Rect2(0, 99, 311, 21), ombre, 10)
	match numero:
		1, 5:
			# La voûte de la mine encadre le boss, avec rayons de miel ou cristaux.
			Lisse.arc(dessin, Vector2(222, 90), 46, PI, TAU, ombre, 10)
			for x: int in [176, 268]:
				Lisse.ligne(dessin, Vector2(x, 88), Vector2(x, 106), ombre, 10)
			for i: int in 9:
				var points := PackedVector2Array()
				var faces := 6 if numero == 1 else 4
				var p := Vector2(283 + (i % 2) * 13, 43 + i * 8)
				for k: int in faces:
					points.append(p + Vector2.from_angle(k * TAU / faces) * 8)
				var couleur := Style.OR if numero == 1 else Color("c2fbfa")
				Lisse.polygone(dessin, points, couleur.lightened((i % 3) * 0.18))
				Lisse.polyligne(dessin, points, ombre, 1.5, true)
				Lisse.cercle(dessin, p - Vector2(2, 3), 1.6, Color.WHITE)
		2, 9:
			Lisse.polygone(dessin, PackedVector2Array([Vector2(244, 98), Vector2(271, 65),
				Vector2(291, 65), Vector2(308, 98)]), ombre)
			Lisse.ellipse(dessin, Vector2(281, 65), Vector2(12, 4), Style.ORANGE)
			for i: int in 10:
				var p := Vector2(279 + 21 * sin(i * 2.7), 43 + 6 * i)
				Lisse.cercle(dessin, p, 5, Color(Style.OR, 0.5))
				Lisse.cercle(dessin, p, 2.5, Color.WHITE)
		3, 4, 7:
			for i: int in 3:
				var p := Vector2(268 + i * 10, 61 + i * 20)
				var teinte := Style.PECHE if numero == 3 else (Style.ROSE.lightened(0.6) if numero == 4 else Color.WHITE)
				Lisse.ellipse(dessin, p, Vector2(15, 11), teinte)
				Lisse.ellipse(dessin, p - Vector2(4, 5), Vector2(5, 2), Color.WHITE)
				Lisse.ellipse(dessin, p + Vector2(12, 1), Vector2(7, 5), teinte)
		6:
			for i: int in 4:
				var p := Vector2(254 + i * 14, 53 + i * 8)
				Lisse.ligne(dessin, Vector2(p.x, 33), p, VERT, 2)
				Lisse.cercle(dessin, p, 10, Style.ROSE)
				Lisse.ellipse(dessin, p + Vector2(4, -10), Vector2(6, 3), VERT)
		8:
			Lisse.rect(dessin, Rect2(271, 60, 16, 45), ombre, 4)
			for i: int in 4:
				Lisse.ligne(dessin, Vector2(279, 65), Vector2(279, 65) + Vector2.from_angle(PI / 4 + i * PI / 2) * 26, PAPIER, 7)
			Lisse.cercle(dessin, Vector2(279, 65), 7, ombre)
		10:
			for i: int in 5:
				var p := Vector2(281 + 12 * sin(i * 2), 46 + 13 * i)
				Lisse.ligne(dessin, p - Vector2(0, 6), p + Vector2(0, 6), Style.OR, 3)
				Lisse.ligne(dessin, p - Vector2(4, 0), p + Vector2(4, 0), Style.OR, 3)
	Lisse.ellipse(dessin, Vector2(224, 107), Vector2(48, 9), Color(ENCRE, 0.4))
	Lisse.rect(dessin, Rect2(6, 44, 176, 48), ENCRE, 13)
	Lisse.rect(dessin, Rect2(36, 5, 239, 33), Color(Style.CREME, 0.95), 10)
