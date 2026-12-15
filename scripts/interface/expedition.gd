## Les choix restent dans cette page jusqu'à « Lancer ». Le village et l'aventure
## continuent à tourner avec les vrais membres pendant la comparaison.
extends Control

signal modification
signal objectif_change
signal voir_batiment(poste: String)
signal voir_fiche(uid: int)

const Partie := preload("res://scripts/jeu/partie.gd")
const Affichage := preload("res://scripts/jeu/affichage_aventure.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Village := preload("res://scripts/interface/village.gd")
const CarnetVoyage := preload("res://scripts/interface/carnet_voyage.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const ENCRE := Style.CONTOUR
const VERT := Color("20634f")
const ROUGE := Color("9b3341")
const MENTHE := Color("a6edd0")
const PAPIER := Color("fffefd")
const BORD := Color("e6d3c3")
const ROLES := {"combat": "EXP_COMBAT", "recolte": "EXP_RECOLTE"}

var partie: Partie
var reglages: Reglages
var equipe: Array[int] = []
var priorites := {}
var poste := ""
var numero := 1
var place := 0
var _page := 0
var _origine: Array[int] = []
## -1 suit le choix réel, 0 suit la progression, 1..10 fixe la destination.
var _destination := -1
var _projet := {}
var _conseil := 0
var _candidats: Array[int] = []
var _boutons := {}
var _textes := {}
var _portraits := {}
var _barre := ProgressBar.new()
var _paysage := Control.new()
var _boss := Portrait.new()
var _preparation := Control.new()
var carnet: CarnetVoyage


func _init(p: Partie, r: Reglages) -> void:
	partie = p
	reglages = r
	_construire()
	_repartir()


static func objectif(p: Partie, choix: String) -> String:
	if p.village.niveaux.has(choix):
		return choix
	for batiment: Dictionary in p.postes():
		if not p.village.amelioration(batiment.id).is_empty():
			return batiment.id
	return "mine"


func _repartir() -> void:
	_origine = partie.aventuriers.duplicate()
	equipe = _origine.duplicate()
	priorites.clear()
	_destination = -1
	place = equipe.size() if equipe.size() < 3 else 0
	_page = 0


func _annuler() -> void:
	_repartir()
	actualiser()


func _suivre(id: String) -> void:
	reglages.objectif = id
	objectif_change.emit()
	actualiser()


func _choisir_carte(n: int) -> void:
	_destination = -1 if n == partie.aventure.carte_ciblee else n
	actualiser()


## Depuis Adventure, afficher d'abord l'onglet Expedition puis ouvrir_carnet(n).
## Sans numéro, montrer le prochain exploit. Feuilleter ne choisit aucune destination.
func ouvrir_carnet(n: int = 0) -> void:
	if carnet == null:
		carnet = CarnetVoyage.new(partie)
		carnet.retour.connect(_retour_carnet)
		add_child(carnet)
	_preparation.hide()
	carnet.ouvrir(n)
	actualiser()


func _marque_page() -> Dictionary:
	var c := partie.aventure.carnet
	if _destination > 0 and _destination <= partie.aventure.niveau_debloque:
		var fiche := c.carte(_destination)
		if fiche.objectif != "":
			return fiche
	return c.prochain()


## Le bas de la préparation compare les cycles avec repos et les débits par minute.
## Sous le seuil du tampon, comparer le temps actif ou les deux gisements du tour.
func _resume_carnet() -> String:
	var fiche := _marque_page()
	var texte := CarnetVoyage.resume(partie, fiche)
	if _projet.refus != "" or fiche.get("numero") != numero or fiche.objectif == "boss":
		return texte
	var carte: Dictionary = _projet.cartes[numero]
	if carte.defaite:
		return texte + "\n" + _issue(carte)
	var valeur := Village.temps(carte.duree) if fiche.objectif == "vitesse" else str(carte.recolte_parcours)
	return texte + "\n%s · %s" % [Langues.texte("CARNET_PREVISION"), valeur]


func _retour_carnet(n: int) -> void:
	carnet.hide()
	_preparation.show()
	if n > 0 and n <= partie.aventure.niveau_debloque:
		_choisir_carte(n)
		_boutons["place%d" % place].grab_focus()
	else:
		actualiser()
		_boutons.carnet.grab_focus()


func _choisir_place(i: int) -> void:
	place = i
	actualiser()


func _priorite(i: int, role: String) -> void:
	var uid := equipe[i]
	if role == partie.trouver(uid).priorite:
		priorites.erase(uid)
	else:
		priorites[uid] = role
	actualiser()


func _remplacer(i: int) -> void:
	var entrant := _candidats[_page * 2 + i]
	if place < equipe.size():
		priorites.erase(equipe[place])
		equipe[place] = entrant
	else:
		equipe.append(entrant)
		place = mini(2, equipe.size())
	actualiser()


func _lancer() -> void:
	# La simulation a pu avancer depuis le dernier affichage. Revalider avant
	# toute écriture, y compris si un parent ou un achat n'est plus disponible.
	var a := partie.aventure
	if _origine != partie.aventuriers or _destination > a.niveau_debloque \
			or partie.prevoir_aventure(equipe, priorites).refus != "":
		_annuler()
		return
	if equipe != _origine and not partie.choisir_aventuriers(equipe, true):
		_annuler()
		return
	for uid: int in priorites:
		partie.choisir_priorite(uid, priorites[uid])
	if _destination == 0:
		a.reprendre_progression()
	elif _destination > 0:
		a.choisir_carte(_destination)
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


func _portrait(id: String, origine: Vector2, taille: float) -> void:
	var v := Portrait.new()
	v.process_mode = PROCESS_MODE_DISABLED
	v.position = origine
	v.scale = Vector2.ONE * taille
	_boutons[id].add_child(v)
	_portraits[id] = v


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
	_texte("stock", Rect2(364, 9, 292, 33), 16, true, Style.CREME)
	_barre.show_percentage = false
	_barre.position = Vector2(376, 49)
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
	_texte("boss", Rect2(7, 147, 177, 52), 14, true, Color.WHITE)
	_texte("richesse", Rect2(2, 215, 311, 29), 15, true)
	_bouton("conseil", Rect2(9, 248, 297, 32), func() -> void: _choisir_carte(_conseil), 14, Style.PECHE)
	_bouton("rester", Rect2(9, 287, 146, 36), func() -> void: _choisir_carte(numero)).toggle_mode = true
	_bouton("avancer", Rect2(160, 287, 146, 36), _choisir_carte.bind(0)).toggle_mode = true
	_texte("actuel", Rect2(3, 330, 309, 28), 14, true)
	_texte("gain", Rect2(3, 356, 309, 27), 14, false, VERT)

	_texte("equipe", Rect2(330, 93, 390, 34), 16, true)
	_bouton("annuler", Rect2(726, 94, 110, 31), _annuler)
	for i: int in 3:
		x = 326 + 173 * i
		var id := "place%d" % i
		var b := _bouton(id, Rect2(x, 131, 167, 107), _choisir_place.bind(i))
		b.toggle_mode = true
		_portrait(id, Vector2(32, 58), 1.12)
		_texte("nom%d" % i, Rect2(x + 54, 134, 111, 22), 14, true)
		_texte("niveau%d" % i, Rect2(x + 76, 158, 84, 23))
		_texte("forces%d" % i, Rect2(x, 187, 167, 48), 14)
		var rang := 0
		for role: String in ROLES:
			_bouton(role + str(i), Rect2(x + rang * 85, 242, 82, 34), _priorite.bind(i, role)).toggle_mode = true
			rang += 1
	_texte("remplacement", Rect2(326, 282, 412, 32), 14, true)
	_bouton("avant", Rect2(749, 282, 40, 31), func() -> void:
		_page -= 1
		actualiser()).text = "←"
	_bouton("apres", Rect2(795, 282, 40, 31), func() -> void:
		_page += 1
		actualiser()).text = "→"
	for i: int in 2:
		var id := "candidat%d" % i
		var b := _bouton(id, Rect2(326 + 259 * i, 318, 253, 71), _remplacer.bind(i), 13)
		_portrait(id, Vector2(27, 55), 1.1)
		for etat: String in ["normal", "hover", "pressed", "disabled"]:
			b.get_theme_stylebox(etat).content_margin_left = 61
	_texte("vide", Rect2(326, 317, 513, 72))
	_texte("prevision", Rect2(6, 403, 605, 30), 14, true)
	_texte("debit", Rect2(6, 431, 605, 32), 17, true, VERT)
	_texte("issue", Rect2(6, 464, 605, 29), 15, true)
	_texte("residents", Rect2(6, 493, 605, 42), 14)
	_bouton("lancer", Rect2(621, 414, 207, 72), _lancer, 16, MENTHE)
	_bouton("fiche", Rect2(621, 493, 207, 36), func() -> void: voir_fiche.emit(equipe[place]))


func _draw() -> void:
	Lisse.rect(self, Rect2(0, 0, 840, 80), ENCRE, 14)
	Lisse.rect(self, Rect2(0, 92, 315, 298), BORD, 14)
	Lisse.rect(self, Rect2(2, 94, 311, 294), PAPIER, 12)
	Lisse.rect(self, Rect2(0, 400, 840, 140), Color("fae9ce"), 14)


func actualiser() -> void:
	if _origine != partie.aventuriers:
		_repartir()
	poste = objectif(partie, reglages.objectif)
	var reel := partie.prevoir_cartes()
	var change := equipe != _origine or not priorites.is_empty()
	_projet = partie.prevoir_cartes(equipe, priorites) if change else reel
	if _projet.refus != "" and change:
		_repartir()
		_projet = reel
	var a := partie.aventure
	var cible := _destination if _destination >= 0 else a.carte_ciblee
	numero = cible if cible > 0 else a.niveau_progression
	if carnet != null and carnet.visible:
		carnet.actualiser(_projet, priorites, _destination)
		return
	_boutons.carnet.text = _resume_carnet()
	var nouveaux := Affichage.details_tampons(a)
	_textes.tampons.visible = not nouveaux.is_empty()
	if not nouveaux.is_empty():
		_textes.tampons.text = "%s\n%s\n%s" % [Langues.texte("CARNET_CARTE", [a.dernier_gain.niveau]),
			Affichage.gain_tampons(nouveaux.size()), "\n".join(nouveaux)]
		_textes.tampons.size.y = _textes.tampons.get_minimum_size().y + 24
	_actualiser_besoin()
	_actualiser_equipe()
	_boutons.annuler.text = Langues.texte("EXP_ANNULER")
	Style.desactiver(_boutons.annuler, _destination == -1 and equipe == _origine and priorites.is_empty())
	var disponible: bool = _projet.refus == ""
	for id: String in ["precedente", "suivante", "rester", "avancer"]:
		_boutons[id].visible = disponible
	for id: String in ["carte", "boss", "richesse", "actuel", "gain", "debit", "issue", "residents"]:
		_textes[id].visible = disponible
	_paysage.visible = disponible
	if _projet.refus != "":
		_textes.prevision.text = Langues.texte("EXP_AJOUTER")
		Style.desactiver(_boutons.lancer, true)
		_boutons.lancer.text = Langues.texte("EXP_VIDE")
		return
	_actualiser_carte(cible)
	_comparer(reel if reel.refus == "" else _projet)


func _actualiser_besoin() -> void:
	var v := partie.village
	for id: String in v.niveaux:
		_boutons[id].text = "%s %d" % [Village.nom(id), v.niveaux[id]]
		_boutons[id].set_pressed_no_signal(id == poste)
	var offre: Dictionary = _projet.get("besoins", {}).get(poste, {})
	var res := partie.ressource_du_poste(poste)
	var stock: float = partie.ressources[res]
	var max_atteint := v.amelioration(poste).is_empty()
	_barre.visible = not max_atteint
	var pret := false
	_conseil = 0
	if max_atteint:
		_textes.benefice.text = Langues.texte("EXP_MAX", [v.places(poste), roundi(v.bonus(poste) * 100)])
		_textes.stock.text = "%s %s · %s" % [Langues.ressource(res), _quantite(stock), Langues.texte("VILLAGE_MAX")]
	else:
		if offre.is_empty():
			offre = v.amelioration(poste)
			offre.merge({"places_actuelles": v.places(poste), "bonus_actuel": v.bonus(poste),
				"manque": maxf(0, offre.cout[res] - stock), "carte": 0})
		_conseil = offre.carte
		pret = offre.manque == 0
		_barre.max_value = offre.cout[res]
		_barre.value = stock
		var besoin := Langues.texte("EXP_PRET") if pret else Langues.texte("EXP_MANQUE", [_quantite(offre.manque, true)])
		_textes.stock.text = "%s %s / %d · %s" % [Langues.ressource(res), _quantite(stock), offre.cout[res], besoin]
		_textes.benefice.text = Village.benefice(offre.places_actuelles, offre.places,
			roundi(offre.bonus_actuel * 100), roundi(offre.bonus * 100))
	_boutons.village.text = Langues.texte("EXP_AMELIORER" if pret else "EXP_VOIR", [Village.nom(poste)])
	# Pas de recommandation jouable si la ressource n'existe pas encore sur
	# les cartes ouvertes. Montrer alors sa première source en aperçu seul.
	if _conseil == 0 and not pret and not max_atteint and _projet.refus == "":
		for carte: Dictionary in _projet.cartes.values():
			if poste in partie.aventure.niveaux[carte.numero - 1].postes:
				if not carte.accessible:
					_conseil = carte.numero
				break
	Style.desactiver(_boutons.conseil, _conseil == 0)
	if _conseil > 0:
		var destination: Dictionary = _projet.cartes[_conseil]
		_boutons.conseil.text = Langues.texte("EXP_CONSEIL" if destination.accessible else "EXP_DEBLOQUER",
			[Langues.texte(destination.nom)])
	else:
		_boutons.conseil.text = Langues.texte("VILLAGE_MAX" if max_atteint else ("EXP_PRET" if pret else "EXP_AUCUNE"))


static func _quantite(valeur: float, manque := false) -> String:
	if valeur == floorf(valeur):
		return str(int(valeur))
	return "%.2f" % (ceilf(valeur * 100) / 100) if manque else Village.stock(valeur)


func _actualiser_carte(cible: int) -> void:
	var a := partie.aventure
	var carte: Dictionary = _projet.cartes[numero]
	Style.desactiver(_boutons.precedente, numero <= 1)
	Style.desactiver(_boutons.suivante, numero == a.niveaux.size())
	_textes.carte.text = "%d · %s" % [numero, Langues.texte(carte.nom)]
	var boss := Langues.nom_espece(partie.especes[carte.boss])
	var acces := Langues.texte("EXP_OUVERTE") if carte.accessible else Langues.texte("EXP_FERMEE", [numero - 1])
	_textes.boss.text = "%s\n%s" % [acces, Langues.texte("AVENTURE_BOSS", [boss])]
	if _boss.espece_id != carte.boss:
		_boss.configurer(partie.especes[carte.boss], {"uid": 0, "stade": 1}, 0.0)
		_boss.scale = Vector2.ONE * 1.65
		_paysage.queue_redraw()
	var richesses: PackedStringArray = []
	for id: String in partie.aventure.niveaux[numero - 1].postes:
		var res := partie.ressource_du_poste(id)
		richesses.append("%s ×%.2f" % [Langues.ressource(res), carte.richesse.get(id, 1)])
	_textes.richesse.text = "  ·  ".join(richesses)
	_boutons.rester.text = Langues.texte("EXP_RESTER" if carte.accessible else "EXP_VERROU")
	Style.desactiver(_boutons.rester, not carte.accessible)
	_boutons.avancer.text = Langues.texte("EXP_AVANCER" if a.carte_ciblee == 0 else "EXP_REPRENDRE", [a.niveau_progression])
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
	var g := a.dernier_gain
	_textes.gain.text = Langues.texte("EXP_FILON" if a.cible.type == "ressource" else "EXP_PREMIER")
	if not g.is_empty():
		if g.defaite:
			_textes.gain.text = Langues.texte("EXP_REVERS", [g.restant]) if g.has("restant") else Langues.texte("VILLAGE_REPLI")
		else:
			_textes.gain.text = Langues.recu(partie.ressource_du_poste(g.poste), g) + " · " + Langues.texte("AVENTURE_XP", [g.xp])


func _nom(c: Dictionary) -> String:
	return Langues.nom_espece(partie.especes[c.espece], c.stade)


func _habiller(id: String, c: Dictionary) -> void:
	var portrait: Portrait = _portraits[id]
	if portrait.uid != c.uid or portrait.stade != c.stade or portrait.espece_id != c.espece or portrait.variante != c.variante:
		var fiche: Dictionary = partie.especes[c.espece]
		var taille := portrait.scale
		portrait.self_modulate = Color.WHITE
		portrait.configurer(fiche, c, partie.decalage_teinte(fiche, c.variante))
		portrait.scale = taille


func _actualiser_equipe() -> void:
	var combats := 0
	var niveau: Dictionary = partie.aventure.niveaux[numero - 1]
	var specialite: String = poste if poste in niveau.postes else niveau.postes[0]
	if poste not in niveau.postes and _projet.refus == "":
		for id: String in niveau.postes:
			if partie.ressource_du_poste(id) == _projet.cartes[numero].dominante:
				specialite = id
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
		var role: String = priorites.get(c.uid, c.priorite)
		var forces := partie.forces_aventure(c, role)
		if role == "combat":
			combats += 1
		_habiller(id, c)
		_textes["nom%d" % i].text = _nom(c)
		_textes["niveau%d" % i].text = Langues.texte("FICHE_NIVEAU", [c.niveau])
		_textes["forces%d" % i].text = "%s %.1f\n%s %.1f" % [Village.nom("combat"), forces.combat,
			Village.nom(specialite), forces[specialite]]
		for choix: String in ROLES:
			_boutons[choix + str(i)].set_pressed_no_signal(choix == role)
	_textes.equipe.text = Langues.texte("EXP_EQUIPE", [combats, equipe.size() - combats])
	_boutons.fiche.visible = place < equipe.size()
	if place < equipe.size():
		_boutons.fiche.text = Langues.texte("EXP_FICHE", [_nom(partie.trouver(equipe[place]))])
	_candidats.clear()
	for c: Dictionary in partie.creatures:
		if not equipe.has(c.uid) and not partie.reproduction.reserve(c.uid):
			_candidats.append(c.uid)
	_page = mini(_page, maxi(0, ceili(_candidats.size() / 2.0) - 1))
	var pages := ceili(_candidats.size() / 2.0)
	_boutons.avant.visible = pages > 1
	_boutons.apres.visible = pages > 1
	Style.desactiver(_boutons.avant, _page == 0)
	Style.desactiver(_boutons.apres, _page + 1 >= pages)
	_textes.vide.visible = _candidats.is_empty()
	_textes.vide.text = Langues.texte("EXP_TOUS" if partie.creatures.size() == equipe.size() else "NUR_RESERVE")
	var titre := Langues.texte("EXP_REMPLACER", [_nom(partie.trouver(equipe[place]))]) if place < equipe.size() else Langues.texte("EXP_AJOUTER")
	_textes.remplacement.text = titre + ("   %d/%d" % [_page + 1, pages] if pages > 1 else "")
	if _candidats.is_empty():
		_textes.remplacement.text = Langues.texte("EXP_RENFORT")
	for i: int in 2:
		var id := "candidat%d" % i
		var b: Button = _boutons[id]
		var rang := _page * 2 + i
		b.visible = rang < _candidats.size()
		if not b.visible:
			continue
		var c := partie.trouver(_candidats[rang])
		_habiller(id, c)
		var essai := equipe.duplicate()
		if place < equipe.size():
			essai[place] = c.uid
		else:
			essai.append(c.uid)
		Style.desactiver(b, partie.prevoir_aventure(essai).refus != "")
		var forces := partie.forces_aventure(c)
		var lieu := Village.nom(c.poste) if c.poste != "" else Langues.texte("ROLE_RESERVE")
		if _origine.has(c.uid):
			lieu = Langues.texte("ROLE_AVENTURE")
		var stats := "%s %.1f · %s %.1f" % [Langues.texte("EXP_ATTAQUE_COURTE"), forces.combat,
			Village.nom(specialite), forces[specialite]]
		b.text = "%s #%d · %s\n%s\n%s" % [_nom(c), c.uid, Langues.texte("FICHE_NIVEAU", [c.niveau]),
			lieu + " → " + Langues.texte(ROLES[c.priorite]),
			Langues.texte("EXP_GARDER") if b.disabled else stats]


static func _evolution(avant: String, apres: String) -> String:
	return avant if avant == apres else avant + " → " + apres


static func _issue(carte: Dictionary) -> String:
	if carte.defaite:
		return Langues.texte("EXP_ECHEC", [carte.etape_echec + 1])
	return Langues.texte("EXP_VICTOIRE", [carte.vie_min])


func _comparer(reel: Dictionary) -> void:
	var carte: Dictionary = _projet.cartes[numero]
	var avant: Dictionary = reel.cartes[numero]
	var rendements: PackedStringArray = []
	var variation: PackedStringArray = []
	for site: Dictionary in partie.postes():
		var id: String = site.id
		var res: String = site.ressource
		if id in partie.aventure.niveaux[numero - 1].postes:
			var taux := _evolution("%.1f" % avant.par_minute[res], "%.1f" % carte.par_minute[res])
			rendements.append("%s %s%s" % [Langues.ressource(res), taux, Langues.texte("EXP_MINUTE")])
		var ecart: float = _projet.revenus[id] - reel.revenus[id]
		if not is_zero_approx(ecart):
			variation.append("%s %+.2f" % [Langues.ressource(res), ecart / 60.0])
	_textes.prevision.text = Langues.texte("EXP_PREVISION")
	if carte.defaite:
		_textes.prevision.text = Langues.texte("EXP_RISQUE")
	elif _conseil > 0 and poste not in partie.aventure.niveaux[numero - 1].postes:
		_textes.prevision.text = Langues.texte("EXP_ABSENT", [
			Langues.ressource(partie.ressource_du_poste(poste)), _boutons.conseil.text])
	_textes.debit.text = "    ·    ".join(rendements)
	_textes.issue.text = "%s   ·   %s" % [_evolution(Village.temps(avant.cycle), Village.temps(carte.cycle)),
		_evolution(_issue(avant), _issue(carte))]
	_textes.issue.add_theme_color_override("font_color", ROUGE if carte.defaite else ENCRE)
	if partie.creatures.size() == equipe.size() and variation.is_empty():
		_textes.residents.text = Langues.texte("EXP_SANS_RESIDENT")
	elif variation.is_empty():
		_textes.residents.text = Langues.texte("EXP_RESIDENTS", [Village.nom(poste), _projet.revenus[poste] / 60.0])
	else:
		var separateur := "\n" if variation.size() > 2 else " · "
		_textes.residents.text = Langues.texte("EXP_ECART") + separateur + "  ·  ".join(variation)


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
	Lisse.rect(dessin, Rect2(6, 48, 176, 61), ENCRE, 13)
	Lisse.rect(dessin, Rect2(36, 5, 239, 33), Color(Style.CREME, 0.95), 10)
