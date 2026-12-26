## Les cibles acceptent le même UID par clic ou glisser-déposer. Les quatre
## rendements montrent aussi ce que perd le poste de départ.
extends VBoxContainer

signal modification
signal marche_demande
## Un clic sur un Mon au travail, dans le paysage.
signal mon_choisi(uid: int)

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Paysage := preload("res://scripts/interface/paysage_village.gd")
const Pousse := preload("res://scripts/interface/pousse.gd")
const Cosmetiques := preload("res://scripts/jeu/cosmetiques.gd")
const NOMS := {"mine": "BATIMENT_MINE", "ferme": "BATIMENT_FERME", "atelier": "BATIMENT_ATELIER",
	"cuisine": "BATIMENT_CUISINE", "combat": "FICHE_COMBAT"}
const REFUS := {"dernier": "VILLAGE_DERNIER", "plein": "VILLAGE_PLEIN", "trio": "VILLAGE_TRIO",
	"travail": "VILLAGE_TRAVAIL", "inconnu": "VILLAGE_GUIDE", "nurserie": "NUR_RESERVE"}

var partie: Partie
var uid := 0
var cibles := {}
var lignes := {}
var parcours := Label.new()
var aide := Label.new()
var _survol := ""
var tout_auto := Button.new()
var paysage := Paysage.new()
var selection := "mine"
var objectif := "":
	set(id):
		objectif = id
		if not id.is_empty():
			selection = id
			_dernier_achat = ""
var _effet := Label.new()
## Carte de la Maîtrise du Village (AGENTS.md, Économie, point 4), sous le bâtiment choisi.
var maitrise := PanelContainer.new()
var maitrise_titre := Label.new()
var maitrise_barre := ProgressBar.new()
var maitrise_auto := CheckButton.new()
var tout_seul := CheckButton.new()
var _dernier_achat := ""
var _achat: Array[int] = []
## Essai de la couveuse dorée sans l'avoir : seulement dans ce paysage, oublié en quittant la page.
var essai_couveuse := false
## Le début d'un glissé : la page Village le partage entre sa liste et le paysage.
var glisser := Callable()


static func nom(cle: String) -> String:
	return Langues.texte(NOMS[cle])


## Ce que le rôle en aventure retire à cette force, à écrire à côté : le même Mon vaut plus au village.
static func baisse_du_role(partie_lue: Partie, role: String, cle: String) -> String:
	var part := partie_lue.aventure.part_du_role(role, cle)
	return "" if part >= 1.0 else " (−%d%%)" % roundi(100.0 * (1.0 - part))


static func temps(duree: int) -> String:
	return Langues.texte("VILLAGE_REPLI") if duree < 0 else Langues.texte("VILLAGE_TEMPS", [duree])


## Convention commune des stocks et des manques au centième, tenue par Langues (Atelier, Inventaire, Expédition).
static func stock(quantite: float, manque := false) -> String:
	return Langues.stock(quantite, manque)


static func portrait(p: Partie, dessin: Portrait, c: Dictionary, taille: float, inverse := false) -> void:
	dessin.visible = not c.is_empty()
	if not dessin.visible:
		return
	c = p.steam.portrait(c)
	if not dessin.montre(c):
		var espece: Dictionary = p.especes[c.espece]
		dessin.configurer(espece, c, p.decalage_teinte(espece, int(c.get("variante", 0))))
	dessin.scale = Vector2(-1 if inverse else 1, 1) * taille / Portrait.HAUTEUR_IMAGE


func _init(p: Partie) -> void:
	partie = p
	add_theme_constant_override("separation", 0)
	tout_auto.pressed.connect(_automatique)
	# Ce qu'il faut faire à gauche, ce que l'on vise puis « Tout seul » à droite, dans le ciel au-dessus des toits.
	var conseils := HBoxContainer.new()
	conseils.custom_minimum_size.y = 32
	add_child(conseils)
	for texte: Label in [aide, _effet]:
		Style.pastille(texte, Color(Style.BLANC, 0.94), Style.ENCRE)
		conseils.add_child(texte)
	aide.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_BEGIN
	_effet.hide()
	_effet.add_theme_color_override("font_color", Style.REUSSITE_TEXTE)
	tout_seul.name = "ToutSeul"
	Style.interrupteur(tout_seul, 13)
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		tout_seul.add_theme_stylebox_override(etat, Style.boite(Color(Style.BLANC, 0.94), Color.TRANSPARENT, 0, 14, 10, 0))
	tout_seul.toggled.connect(_basculer_tout_seul)
	conseils.add_child(tout_seul)
	add_child(paysage)
	paysage.couveuse.pressed.connect(_changer_couveuse)
	paysage.marche.pressed.connect(marche_demande.emit)
	var bas := VBoxContainer.new()
	bas.add_theme_constant_override("separation", 6)
	add_child(bas)
	var fond := PanelContainer.new()
	fond.custom_minimum_size.y = 66
	fond.add_theme_stylebox_override("panel", carte(12, 6))
	bas.add_child(fond)
	for poste: Dictionary in p.postes():
		_batiment(fond, poste.id)
	# Avec le décalage en profondeur, le voisin géométrique de la ferme
	# à gauche peut être le paiement au-dessous, même grisé.
	var voisin: Button
	for id: String in ["atelier", "mine", "ferme", "cuisine"]:
		var cible: Button = cibles[id]
		if voisin != null:
			voisin.focus_neighbor_right = voisin.get_path_to(cible)
			cible.focus_neighbor_left = cible.get_path_to(voisin)
		var offre: Button = lignes[id].hausse
		cible.focus_neighbor_bottom = cible.get_path_to(offre)
		offre.focus_neighbor_top = offre.get_path_to(cible)
		voisin = cible
	visibility_changed.connect(_sur_visibilite)
	var commandes := HBoxContainer.new()
	commandes.custom_minimum_size.y = 36
	commandes.add_theme_constant_override("separation", 6)
	bas.add_child(commandes)
	for role: String in ["aventure", "reserve", "auto"]:
		var bouton := _cible(role)
		Style.bouton_secondaire(bouton, 13)
		commandes.add_child(bouton)
		_habiller_role(role, false)
	Style.pastille_sombre(parcours)
	_construire_maitrise(commandes)


## Carte blanche aux marges voulues.
static func carte(x: int, y: int) -> StyleBoxTexture:
	var fond := Style.carte(16).duplicate() as StyleBoxTexture
	fond.content_margin_left = x
	fond.content_margin_right = x
	fond.content_margin_top = y
	fond.content_margin_bottom = y
	return fond


## Les trois destinations sans bâtiment prennent la même marque que les bâtiments : bord en attente d'un dépôt, jaune
## plein sous la souris, rouge quand le Mon n'y entrera pas.
func _habiller_role(role: String, refus: bool) -> void:
	var bouton: Button = cibles[role]
	var vise := _survol == role
	var fond := Style.JAUNE if vise and not refus else Style.BLANC
	var bord := Color.TRANSPARENT
	if vise:
		bord = Style.DANGER if refus else Style.ENCRE
	elif paysage.depot:
		bord = Style.ENCRE
	for etat: String in ["normal", "hover", "pressed", "hover_pressed"]:
		bouton.add_theme_stylebox_override(etat, Style.boite(fond, bord, 2, 14, 12, 2))


func _notification(quoi: int) -> void:
	if quoi != NOTIFICATION_DRAG_BEGIN and quoi != NOTIFICATION_DRAG_END:
		return
	paysage.depot = quoi == NOTIFICATION_DRAG_BEGIN and is_visible_in_tree() and _accepter(Vector2.ZERO, get_viewport().gui_get_drag_data())
	for role: String in ["aventure", "reserve", "auto"]:
		_habiller_role(role, false)


func _construire_maitrise(rangee: HBoxContainer) -> void:
	maitrise.name = "Maitrise"
	maitrise.size_flags_horizontal = SIZE_EXPAND_FILL
	maitrise.size_flags_stretch_ratio = 4
	maitrise.add_theme_stylebox_override("panel", carte(12, 2))
	rangee.add_child(maitrise)
	var ligne := HBoxContainer.new()
	ligne.add_theme_constant_override("separation", 10)
	maitrise.add_child(ligne)
	maitrise_titre.add_theme_font_override("font", Style.fonte(800))
	maitrise_titre.add_theme_font_size_override("font_size", 13)
	maitrise_titre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ligne.add_child(maitrise_titre)
	Style.barre(maitrise_barre, Style.REUSSITE)
	maitrise_barre.custom_minimum_size.x = 80
	maitrise_barre.size_flags_horizontal = SIZE_EXPAND_FILL
	maitrise_barre.size_flags_vertical = SIZE_SHRINK_CENTER
	maitrise_barre.mouse_filter = MOUSE_FILTER_PASS
	ligne.add_child(maitrise_barre)
	maitrise_auto.name = "TropPlein"
	maitrise_auto.toggled.connect(_basculer_maitrise)
	Style.interrupteur(maitrise_auto, 13)
	ligne.add_child(maitrise_auto)


## Zéro clic obligatoire : une fois allumé, le trop-plein part seul à la Maîtrise (scripts/jeu/partie.gd, _credit).
func _basculer_maitrise(actif: bool) -> void:
	partie.activer_maitrise_auto(actif)
	_actualiser_maitrise()
	modification.emit()


## Allumé dès le départ : les bâtiments s'améliorent sans clic (scripts/jeu/partie.gd, ameliorer_tout_seul).
func _basculer_tout_seul(actif: bool) -> void:
	partie.activer_tout_seul(actif)
	_actualiser_maitrise()
	modification.emit()


func _actualiser_maitrise() -> void:
	var c := partie.carburant
	var bonus := roundi((c.facteur_maitrise() - 1.0) * 100)
	maitrise_titre.text = Langues.texte("MAITRISE_TITRE", [c.rang, bonus])
	var cout := c.cout_rang(c.rang)
	maitrise_barre.max_value = cout
	maitrise_barre.value = minf(c.jauge, cout)
	maitrise_barre.tooltip_text = Langues.texte("MAITRISE_JAUGE", [floori(c.jauge), roundi(cout), c.rang + 1])
	maitrise_auto.text = Langues.texte("MAITRISE_AUTO", [roundi(c.seuil() * 100)])
	maitrise_auto.tooltip_text = Langues.texte("MAITRISE_AIDE")
	maitrise_auto.set_pressed_no_signal(c.trop_plein())
	# Compris dans « Tout seul » : montré allumé, il retrouve son propre choix quand « Tout seul » s'éteint.
	Style.desactiver(maitrise_auto, c.tout_seul)
	tout_seul.text = Langues.texte("TOUT_SEUL")
	tout_seul.tooltip_text = Langues.texte("TOUT_SEUL_AIDE")
	tout_seul.set_pressed_no_signal(c.tout_seul)


## Coût d'un palier : la ressource du bâtiment, puis la secondaire dès le niveau 5 (donnees/equilibrage.json).
func prix(cout: Dictionary, payable: bool) -> String:
	var morceaux: PackedStringArray = []
	for r: String in cout:
		if payable:
			morceaux.append("%s %s" % [Langues.nombre(cout[r]), Langues.ressource(r)])
		else:
			morceaux.append("%s / %s %s" % [stock(float(partie.ressources.get(r, 0.0))), Langues.nombre(cout[r]), Langues.ressource(r)])
	var detail := " + ".join(morceaux) if payable else " · ".join(morceaux)
	return Langues.texte("VILLAGE_PAYER", [detail]) if payable else detail


func _batiment(fond: PanelContainer, id: String) -> void:
	var taux := Label.new()
	var equipe := Node2D.new()
	paysage.ajouter(id, _cible(id), taux, equipe)
	var detail := HBoxContainer.new()
	detail.add_theme_constant_override("separation", 12)
	fond.add_child(detail)
	var puce := Style.Puce.new(id, 44)
	puce.size_flags_vertical = SIZE_SHRINK_CENTER
	detail.add_child(puce)
	var titre := Label.new()
	titre.add_theme_font_override("font", Style.fonte(800))
	titre.add_theme_font_size_override("font_size", 18)
	var etat := Label.new()
	etat.add_theme_font_size_override("font_size", 13)
	etat.add_theme_color_override("font_color", Style.SECONDAIRE)
	var identite := VBoxContainer.new()
	identite.size_flags_horizontal = SIZE_EXPAND_FILL
	identite.alignment = BoxContainer.ALIGNMENT_CENTER
	identite.add_theme_constant_override("separation", 0)
	identite.add_child(titre)
	identite.add_child(etat)
	detail.add_child(identite)
	# Au milieu, sous la place de la couveuse : la souris y arrive sans traverser un autre toit.
	var hausse := Button.new()
	hausse.custom_minimum_size = Vector2(286, 48)
	hausse.size_flags_vertical = SIZE_SHRINK_CENTER
	Style.bouton_principal(hausse, 14)
	hausse.pressed.connect(_ameliorer.bind(id))
	detail.add_child(hausse)
	var production := Label.new()
	production.size_flags_horizontal = SIZE_EXPAND_FILL
	production.size_flags_vertical = SIZE_SHRINK_CENTER
	production.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	production.add_theme_font_override("font", Style.fonte(700))
	detail.add_child(production)
	lignes[id] = {"taux": taux, "etat": etat, "hausse": hausse, "equipe": equipe,
		"detail": detail, "titre": titre, "production": production}


func _sur_visibilite() -> void:
	if not is_visible_in_tree():
		_survol = ""
		essai_couveuse = false


## Possédée, elle se pose et se range. Sinon le clic la fait essayer ici, sans rien donner.
func _changer_couveuse() -> void:
	var dorees := partie.steam.cosmetiques
	if dorees.possede(Cosmetiques.de_place(Cosmetiques.COUVEUSE)):
		partie.steam.dorer_couveuse(partie, not dorees.couveuse_posee())
		modification.emit()
	else:
		essai_couveuse = not essai_couveuse
	_actualiser_couveuse()


static func etat_accessoire(possede: bool, porte: bool, essai: bool) -> String:
	if possede:
		return Langues.texte("COSM_PORTE" if porte else "COSM_A_TOI")
	return Langues.texte("COSM_APERCU" if essai else "COSM_ESSAYER")


## Une ligne par place, dans l'ordre des socles, comme la page Ressources.
static func etat_oeufs(avancements: Array[float]) -> PackedStringArray:
	var textes := PackedStringArray()
	for place: int in avancements.size():
		var avance := avancements[place]
		var etat := Langues.etat_oeuf(avance)
		textes.append(etat if avancements.size() < 2 else Langues.texte("COUVEUSE_PLACE", [place + 1, etat]))
	return textes


## L'étiquette dit l'œuf. La couveuse dorée ne s'y nomme que pendant l'aperçu, demandé d'un clic ;
## l'infobulle porte son nom, son état et l'essai.
func _actualiser_couveuse() -> void:
	var nom_doree := Cosmetiques.de_place(Cosmetiques.COUVEUSE)
	var possedee := partie.steam.cosmetiques.possede(nom_doree)
	if possedee:
		essai_couveuse = false
	var posee := partie.steam.cosmetiques.couveuse_posee()
	var oeufs := partie.avancement_oeufs()
	var legende := etat_oeufs(oeufs)
	var doree := "%s · %s" % [Langues.texte(Cosmetiques.NOMS[nom_doree]), etat_accessoire(possedee, posee, essai_couveuse)]
	paysage.couveuse.accessibility_name = " · ".join(legende) + " · " + doree
	if essai_couveuse:
		legende.append(Langues.texte("COSM_APERCU"))
	paysage.montrer_couveuse(oeufs, posee or essai_couveuse, "\n".join(legende))
	paysage.couveuse.tooltip_text = "\n".join([doree, Langues.texte("COSM_COUVEUSE_AIDE"), Langues.texte("COSM_AIDE")])
	paysage.marche.text = Langues.texte("STEAM_MARCHE")


func _ouvriers(id: String, affectes: Array[Dictionary]) -> void:
	var equipe: Node2D = lignes[id].equipe
	while equipe.get_child_count() > affectes.size():
		equipe.get_child(-1).free()
	for i: int in affectes.size():
		var nouveau := i >= equipe.get_child_count()
		var dessin: Paysage.Ouvrier = Paysage.Ouvrier.new() if nouveau else equipe.get_child(i)
		# _ready initialise le rythme du travail à partir de la graine du portrait.
		portrait(partie, dessin, affectes[i], Portrait.HAUTEUR_IMAGE)
		dessin.choisi = dessin.uid == uid
		dessin.eclairer()
		if nouveau:
			_brancher(dessin, id)
			equipe.add_child(dessin)
		dessin.prise.tooltip_text = Pousse.aide("%s · %s" % [Langues.nom_mon(partie.especes[affectes[i].espece], affectes[i]),
			Langues.texte("INFOBULLE_NIVEAU", [affectes[i].niveau])])
	paysage.placer_ouvriers(id)


## Le même dessin change de Mon quand l'équipe bouge : l'UID se lit au moment du geste.
func _brancher(dessin: Paysage.Ouvrier, id: String) -> void:
	dessin.prise.choisie.connect(func() -> void: mon_choisi.emit(dessin.uid))
	# Il est devant son bâtiment sans le cacher : la prévision du poste reste affichée sous la souris.
	dessin.prise.mouse_entered.connect(_previsualiser.bind(id))
	dessin.prise.mouse_exited.connect(_sortir.bind(id))
	Pousse.relier(dessin.prise, func() -> int: return dessin.uid)
	dessin.prise.set_drag_forwarding(func(point: Vector2) -> Variant: return glisser.call(point, dessin.uid),
		_accepter, _deposer.bind(id))


func _cible(role: String) -> Button:
	var bouton := Button.new()
	bouton.name = role
	bouton.add_theme_font_size_override("font_size", 13)
	bouton.size_flags_horizontal = SIZE_EXPAND_FILL
	bouton.pressed.connect(_deplacer.bind(role))
	bouton.mouse_entered.connect(_previsualiser.bind(role))
	bouton.mouse_exited.connect(_sortir.bind(role))
	bouton.focus_entered.connect(_previsualiser.bind(role))
	bouton.focus_exited.connect(_sortir.bind(role))
	bouton.set_drag_forwarding(Callable(), _accepter, _deposer.bind(role))
	cibles[role] = bouton
	return bouton


func _previsualiser(role: String) -> void:
	_survol = role
	# Garder l'offre en quittant le dessin pour aller jusqu'au bouton d'achat.
	if lignes.has(role):
		selection = role
	actualiser(uid)


## Le menu d'un Mon essaie une destination : les enseignes annoncent les mêmes écarts que sous la souris.
func essayer(role: String) -> void:
	_survol = role
	actualiser(uid)


func _sortir(role: String) -> void:
	if _survol == role:
		_previsualiser("")


func _accepter(_point: Vector2, donnees: Variant) -> bool:
	return donnees is int and donnees == uid and not partie.trouver(uid).is_empty()


func _deposer(point: Vector2, donnees: Variant, role: String) -> void:
	if _accepter(point, donnees):
		_deplacer(role)


func _deplacer(role: String) -> void:
	if lignes.has(role):
		selection = role
	if partie.deplacer(uid, role):
		modification.emit()
	else:
		_previsualiser(role)


func _ameliorer(id: String) -> void:
	var v := partie.village
	var places := v.places(id)
	var bonus := roundi(v.bonus(id) * 100)
	if partie.ameliorer(id):
		objectif = id
		_dernier_achat = id
		_achat = [places, v.places(id), bonus, roundi(v.bonus(id) * 100)]
		paysage.feter(id)
		modification.emit()


func _automatique() -> void:
	partie.automatique()
	modification.emit()


func actualiser(id_mon: int) -> void:
	uid = id_mon
	if partie.trouver(uid).is_empty():
		return
	cibles.aventure.text = "%s %d/%d" % [Langues.texte("ROLE_AVENTURE"), partie.aventuriers.size(), partie.places_equipe()]
	cibles.reserve.text = Langues.texte("ROLE_RESERVE")
	cibles.auto.text = Langues.texte("ROLE_AUTO")
	tout_auto.text = Langues.texte("VILLAGE_AUTO")
	tout_auto.tooltip_text = Langues.texte("VILLAGE_AUTO_AIDE")
	var taux := partie.revenus_nets(partie.revenus())
	var duree := partie.duree_parcours()
	var projet := partie.prevoir(uid, _survol) if _survol != "" else {}
	var refus: String = projet.get("refus", "")
	var apres: Dictionary = projet.get("revenus", taux)
	var estimation := temps(duree)
	if projet.get("duree", duree) != duree:
		estimation += " → " + temps(projet.duree)
	parcours.text = Langues.texte("VILLAGE_PARCOURS", [partie.aventure.niveau, estimation])
	parcours.tooltip_text = Langues.texte("VILLAGE_ESTIMATION")
	aide.text = Langues.texte(REFUS[refus] if refus != "" else "VILLAGE_GUIDE")
	if refus == "" and partie.creatures.size() == partie.aventuriers.size():
		aide.text = Langues.texte("EXP_TOUS")
	_effet.visible = not objectif.is_empty()
	if _effet.visible:
		_effet.text = Langues.texte("EXP_OBJECTIF", [nom(objectif)])
		if _dernier_achat == objectif:
			_effet.text = "%s · %s" % [nom(objectif), benefice(_achat[0], _achat[1], _achat[2], _achat[3])]
	aide.add_theme_color_override("font_color", Style.ENCRE if refus == "" else Style.DANGER_TEXTE)
	paysage.viser(_survol, refus != "")
	for role: String in ["aventure", "reserve", "auto"]:
		_habiller_role(role, refus != "")
	_actualiser_maitrise()
	_actualiser_couveuse()
	for poste: Dictionary in partie.postes():
		var id: String = poste.id
		var village := partie.village
		var affectes: Array[Dictionary] = []
		for c: Dictionary in partie.creatures:
			if c.poste == id:
				affectes.append(c)
		_ouvriers(id, affectes)
		var niveau := Langues.texte("VILLAGE_NIVEAU", [village.niveaux[id], village.niveau_max()])
		cibles[id].text = nom(id)
		paysage.montrer_niveau(id, village.niveaux[id])
		cibles[id].tooltip_text = Langues.texte("VILLAGE_BOSS", [roundi(village.bonus_boss(id) * 100)])
		var ressource := Langues.ressource(poste.ressource)
		var gain := Langues.taux(float(taux[id]))
		var difference: float = apres[id] - taux[id]
		if not is_zero_approx(difference):
			gain += " → " + Langues.taux(float(apres[id]))
		var label: Label = lignes[id].taux
		label.text = Langues.texte("VILLAGE_TAUX", [gain])
		var actif := selection == id
		var couleur := Style.SECONDAIRE
		if not is_zero_approx(difference):
			couleur = Style.REUSSITE_TEXTE if difference > 0 else Style.DANGER_TEXTE
		label.add_theme_color_override("font_color", couleur)
		paysage.souligner(id, actif, _survol == id, label)
		lignes[id].detail.visible = actif
		lignes[id].titre.text = "%s  ·  %s" % [nom(id), niveau]
		lignes[id].etat.text = "%d/" % affectes.size() + Langues.texte("EXP_MAX", [
			village.places(id), roundi(village.bonus(id) * 100)])
		# Le plafond porte son nom : « a / b » est réservé au stock face à un prix.
		lignes[id].production.text = "%s  ·  %s  (%s)\n%s" % [ressource, stock(partie.ressources[poste.ressource]),
			Langues.texte("RESSOURCES_PLAFOND", [roundi(partie.plafond_ressource(poste.ressource))]), label.text]
		var offre := village.amelioration(id)
		var hausse: Button = lignes[id].hausse
		# L'objectif venu de l'Expédition garde un cerne vert, payable ou non.
		var bord := Style.REUSSITE if objectif == id else Color.TRANSPARENT
		for etat: String in ["normal", "disabled"]:
			var cadre := hausse.get_theme_stylebox(etat) as StyleBoxFlat
			cadre.set_border_width_all(3)
			cadre.border_color = bord
		Style.desactiver(hausse, offre.is_empty() or not partie.peut_payer(offre.cout))
		if offre.is_empty():
			hausse.text = Langues.texte("VILLAGE_MAX")
		else:
			hausse.text = "%s\n%s" % [Langues.texte("VILLAGE_PALIER", [village.niveaux[id] + 1, offre.places,
				roundi(offre.bonus * 100), roundi(offre.plafond_stock)]), prix(offre.cout, not hausse.disabled)]


static func benefice(places: int, apres: int, bonus: int, futur: int) -> String:
	return Langues.texte("EXP_BENEFICE", [places, apres, bonus, futur])
