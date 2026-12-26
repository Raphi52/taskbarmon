## Onglet Ressources : les quatre stocks à la couleur de leur métier, puis les Essences, les couveuses et le carburant.
## Au retour d'une absence, le reçu prend le bas de la page et les cartes se resserrent au-dessus de lui.
extends Control

const Langues := preload("res://scripts/interface/langues.gd")
const Style := preload("res://scripts/interface/style.gd")
const Partie := preload("res://scripts/jeu/partie.gd")
const Village := preload("res://scripts/interface/village.gd")
const Objets := preload("res://scripts/interface/objets_equipement.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const BilanRetour := preload("res://scripts/interface/bilan_retour.gd")
const HAUT := 62.0
const BAS := 590.0
const ECART := BilanRetour.ECART
## Essences, couveuses, carburant : avec deux écarts, la largeur des quatre cartes.
const LARGEURS_BAS := [240, 416, 390]
## Place d'un nombre d'Essence : un tiers de sa carte, marges et écarts retirés.
const LARGEUR_ESSENCE := 65.0

var partie: Partie
var titre: Label
var oeuf := Label.new()
var lignes := {}
## Essences de biome : leur nombre, par identifiant.
var essences := {}
var _icones_essences := {}
## Une entrée par place de couveuse : son état, sa barre et son œuf.
var couveuses: Array[Dictionary] = []
var debloquer_couveuse := Button.new()
var cout_couveuse := HBoxContainer.new()
var festin := CheckButton.new()
var etat_festin := Label.new()
## Surchauffe ×1, ×2, ×3.
var surchauffes: Array[Button] = []
var debit_surchauffe := HBoxContainer.new()
var etat_surchauffe := Label.new()
## Libellés fixes relus à chaque changement de langue : [Label, clé].
var _titres: Array = []
var _serre := false


func _init(p: Partie, bilan: BilanRetour) -> void:
	partie = p
	_serre = bilan != null
	size = Vector2(1200, 602)
	titre = Style.titre_page(self)
	Style.pastille_sombre(oeuf, 14)
	oeuf.mouse_filter = MOUSE_FILTER_STOP
	add_child(oeuf)
	var hauteur := 146.0 if _serre else 262.0
	var x := float(BilanRetour.MARGE)
	for poste: Dictionary in partie.postes():
		lignes[poste.ressource] = _carte_ressource(poste, Rect2(x, HAUT, BilanRetour.LARGEUR, hauteur))
		x += BilanRetour.PAS
	var haut := HAUT + hauteur + ECART
	var bas := bilan.position.y - ECART if _serre else BAS
	x = BilanRetour.MARGE
	var cles := ["RESSOURCES_ESSENCES", "RESSOURCES_COUVEUSES", "CARBURANT_TITRE"]
	var remplir := [_remplir_essences, _remplir_couveuses, _remplir_carburant]
	for i: int in 3:
		remplir[i].call(_bloc(cles[i], Rect2(x, haut, LARGEURS_BAS[i], bas - haut)))
		x += LARGEURS_BAS[i] + ECART
	if _serre:
		add_child(bilan)


static func _texte(label: Label, taille: int, poids := 700, couleur := Style.ENCRE) -> Label:
	Style.texte_carte(label, taille, poids, couleur)
	return label


static func _colonne(parent: Control, ecart: int) -> VBoxContainer:
	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", ecart)
	parent.add_child(colonne)
	return colonne


static func _rangee(parent: Control, ecart: int, centree := false) -> HBoxContainer:
	var rangee := HBoxContainer.new()
	rangee.add_theme_constant_override("separation", ecart)
	if centree:
		rangee.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(rangee)
	return rangee


static func _image(dessin: Texture2D, cote: float) -> TextureRect:
	var image := TextureRect.new()
	image.texture = dessin
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size = Vector2(cote, cote)
	image.size_flags_horizontal = SIZE_SHRINK_CENTER
	image.size_flags_vertical = SIZE_SHRINK_CENTER
	image.mouse_filter = MOUSE_FILTER_IGNORE
	return image


func _carte_ressource(poste: Dictionary, cadre: Rect2) -> Dictionary:
	var id: String = poste.id
	var carte := Panel.new()
	carte.position = cadre.position
	carte.size = cadre.size
	carte.add_theme_stylebox_override("panel", Style.carte())
	add_child(carte)
	# Le bâtiment sur la couleur de son métier : en grand au-dessus des chiffres, ou à leur droite.
	var vitrine := Rect2(cadre.size.x - 108, 10, 98, 74) if _serre else Rect2(10, 10, cadre.size.x - 20, 116)
	var fond := Style.Vedette.new(16.0)
	fond.position = vitrine.position
	fond.size = vitrine.size
	fond.montrer(id)
	fond.poser(Vector2(vitrine.size.x * 0.5, vitrine.size.y - 14), vitrine.size.y * 0.5)
	carte.add_child(fond)
	Pose.image(fond, Rect2(Vector2(0, -4), vitrine.size), Style.illustration(id))
	var colonne := _colonne(carte, 2)
	colonne.position = Vector2(16, 8 if _serre else 132)
	colonne.size = Vector2(cadre.size.x - 32, cadre.size.y - colonne.position.y - (8 if _serre else 10))
	var nom := _texte(Label.new(), 17 if _serre else 18, 800)
	# La puce du métier précède le nom.
	nom.add_theme_stylebox_override("normal", Style.boite(Color.TRANSPARENT, Color.TRANSPARENT, 0, 0, 0, 0))
	nom.get_theme_stylebox("normal").content_margin_left = 32
	nom.custom_minimum_size.y = 26
	colonne.add_child(nom)
	var puce := Style.Puce.new(id, 24)
	nom.add_child(puce)
	puce.position.y = 1
	var quantite := _texte(Label.new(), 30 if _serre else 36, 900)
	quantite.size_flags_vertical = SIZE_EXPAND_FILL
	colonne.add_child(quantite)
	var barre := ProgressBar.new()
	Style.barre(barre, Style.METIERS[id])
	colonne.add_child(barre)
	var bas := _rangee(colonne, 8)
	var rythme := _texte(Label.new(), 16, 800)
	rythme.mouse_filter = MOUSE_FILTER_STOP
	rythme.size_flags_horizontal = SIZE_EXPAND_FILL
	bas.add_child(rythme)
	var plafond := _texte(Label.new(), 13, 700, Style.SECONDAIRE)
	bas.add_child(plafond)
	return {"nom": nom, "quantite": quantite, "rythme": rythme, "plafond": plafond, "barre": barre, "poste": id}


## Une carte du bas : son titre, puis ses rangées réparties sur la hauteur.
func _bloc(cle: String, cadre: Rect2) -> VBoxContainer:
	var carte := PanelContainer.new()
	carte.name = cle
	carte.position = cadre.position
	carte.size = cadre.size
	var forme := Style.carte().duplicate() as StyleBoxTexture
	forme.content_margin_left = 16
	forme.content_margin_right = 16
	forme.content_margin_top = 8 if _serre else 12
	forme.content_margin_bottom = 8 if _serre else 14
	carte.add_theme_stylebox_override("panel", forme)
	add_child(carte)
	var colonne := _colonne(carte, 4 if _serre else 10)
	var nom := _texte(Label.new(), 17, 800)
	colonne.add_child(nom)
	_titres.append([nom, cle])
	return colonne


## Liées au compte, jamais sur le marché Steam (AGENTS.md, Économie, point 2).
func _remplir_essences(colonne: VBoxContainer) -> void:
	var ligne := _rangee(colonne, 6)
	ligne.size_flags_vertical = SIZE_EXPAND_FILL
	for essence: String in partie.aventure.essences():
		var case := _colonne(ligne, 2)
		case.alignment = BoxContainer.ALIGNMENT_CENTER
		case.size_flags_horizontal = SIZE_EXPAND_FILL
		var icone := _image(Objets.illustration(essence), 44 if _serre else 64)
		icone.mouse_filter = MOUSE_FILTER_PASS
		case.add_child(icone)
		var nombre := _texte(Label.new(), 20 if _serre else 24, 900)
		nombre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nombre.mouse_filter = MOUSE_FILTER_PASS
		case.add_child(nombre)
		essences[essence] = nombre
		_icones_essences[essence] = icone


func _remplir_couveuses(colonne: VBoxContainer) -> void:
	var ligne := _rangee(colonne, 16)
	ligne.size_flags_vertical = SIZE_EXPAND_FILL
	for place: int in 2:
		var case := _colonne(ligne, 4 if _serre else 6)
		case.size_flags_horizontal = SIZE_EXPAND_FILL
		case.size_flags_stretch_ratio = 1.0
		case.alignment = BoxContainer.ALIGNMENT_CENTER
		var dessin := _image(Style.illustration("oeuf"), 52 if _serre else 92)
		case.add_child(dessin)
		var etat := _texte(Label.new(), 13)
		etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		case.add_child(etat)
		var barre := ProgressBar.new()
		Style.barre(barre, Style.JAUNE)
		barre.max_value = 1.0
		barre.step = 0.0
		case.add_child(barre)
		couveuses.append({"etat": etat, "barre": barre, "oeuf": dessin})
		if place == 0:
			continue
		debloquer_couveuse.name = "DebloquerCouveuse"
		# Une seule action jaune par page : au retour d'une absence, c'est celle du reçu.
		if _serre:
			Style.bouton_secondaire(debloquer_couveuse, 14)
		else:
			Style.bouton_principal(debloquer_couveuse, 14)
		debloquer_couveuse.custom_minimum_size.y = 30 if _serre else 36
		debloquer_couveuse.pressed.connect(func() -> void:
			if partie.debloquer_couveuse_2():
				actualiser())
		case.add_child(debloquer_couveuse)
		cout_couveuse.alignment = BoxContainer.ALIGNMENT_CENTER
		cout_couveuse.add_theme_constant_override("separation", 2)
		case.add_child(cout_couveuse)


## Festin (interrupteur) et Surchauffe (×1 à ×3) : une fois réglés, ils tournent seuls et attendent sans stock.
func _remplir_carburant(colonne: VBoxContainer) -> void:
	festin.name = "Festin"
	Style.interrupteur(festin, 15)
	festin.toggled.connect(func(actif: bool) -> void:
		partie.activer_festin(actif)
		actualiser())
	var repas := _colonne(colonne, 0)
	repas.add_child(festin)
	repas.add_child(_texte(etat_festin, 13))
	var filet := ColorRect.new()
	filet.color = Style.RAIL_BARRE
	filet.custom_minimum_size.y = 1
	filet.mouse_filter = MOUSE_FILTER_IGNORE
	colonne.add_child(filet)
	var reglage := _rangee(colonne, 8)
	var nom := _texte(Label.new(), 15)
	nom.size_flags_horizontal = SIZE_EXPAND_FILL
	reglage.add_child(nom)
	_titres.append([nom, "CARBURANT_SURCHAUFFE"])
	var choix := Style.Capsule.new()
	reglage.add_child(choix)
	for niveau: int in range(1, partie.carburant.niveaux_surchauffe() + 1):
		var bouton := choix.ajouter("×%d" % niveau, func() -> void:
			partie.choisir_surchauffe(niveau)
			actualiser())
		bouton.name = "Surchauffe%d" % niveau
		bouton.custom_minimum_size.x = 44
		bouton.size_flags_stretch_ratio = 1.0
		surchauffes.append(bouton)
	var debit := _rangee(colonne, 6)
	debit.alignment = BoxContainer.ALIGNMENT_END
	debit_surchauffe.add_theme_constant_override("separation", 2)
	debit.add_child(debit_surchauffe)
	debit.add_child(_texte(etat_surchauffe, 13, 700, Style.SECONDAIRE))


## Montants avec l'icône vectorielle de chaque ressource (« 40 » à côté du minerai…).
func _montants(boite: HBoxContainer, montants: Dictionary, prefixe := "") -> void:
	for enfant: Node in boite.get_children():
		enfant.free()
	for id: String in montants:
		boite.add_child(_image(Objets.illustration(id), 18))
		var nombre := _texte(Label.new(), 12)
		nombre.text = prefixe + Langues.nombre(montants[id], 0)
		nombre.tooltip_text = Langues.ressource(id)
		nombre.mouse_filter = MOUSE_FILTER_PASS
		boite.add_child(nombre)


func actualiser() -> void:
	var gains := partie.revenus()
	var brule := partie.consommation_par_heure()
	for ressource: String in lignes:
		var ligne: Dictionary = lignes[ressource]
		var plafond := partie.plafond_ressource(ressource)
		(ligne.nom as Label).text = Langues.ressource(ressource)
		(ligne.quantite as Label).text = Village.stock(partie.ressources[ressource])
		(ligne.barre as ProgressBar).max_value = plafond
		(ligne.barre as ProgressBar).value = partie.ressources[ressource]
		# Débit net : la production du village moins ce que brûlent le Festin et la Surchauffe.
		var carburant := float(brule.get(ressource, 0.0))
		var net: float = float(gains[ligne.poste]) - carburant
		var rythme := ligne.rythme as Label
		rythme.text = Langues.texte("RESSOURCES_PAR_HEURE" if net >= 0.0 else "RESSOURCES_PERTE_HEURE", [Langues.taux(absf(net))])
		rythme.tooltip_text = Langues.texte("RESSOURCES_DEBIT", [Langues.taux(float(gains[ligne.poste])),
			Langues.taux(-carburant if carburant > 0.0 else 0.0)])
		rythme.add_theme_color_override("font_color", Style.REUSSITE_TEXTE if net >= 0.0 else Style.DANGER_TEXTE)
		(ligne.plafond as Label).text = Langues.texte("RESSOURCES_PLAFOND", [roundi(plafond)])
	oeuf.text = Langues.etat_oeuf(partie.avancement_oeuf())
	oeuf.tooltip_text = Langues.texte("NUR_AUTO", [oeuf.text])
	oeuf.size = Vector2(oeuf.get_minimum_size().x + 12, 28)
	oeuf.position = Vector2(1084 - oeuf.size.x, 18)
	for paire: Array in _titres:
		(paire[0] as Label).text = Langues.texte(paire[1])
	for essence: String in essences:
		var aide := "%s · %s" % [Langues.ressource(essence), Langues.texte("RESSOURCES_LIEES")]
		var nombre := essences[essence] as Label
		nombre.text = Langues.nombre(floorf(partie.ressources.get(essence, 0.0)))
		nombre.tooltip_text = aide
		(_icones_essences[essence] as Control).tooltip_text = aide
	_ajuster_essences()
	_actualiser_couveuses()
	_actualiser_carburant()


## Trois nombres, une seule taille : celle qui laisse tenir le plus long (« 12 345 ») dans sa colonne.
func _ajuster_essences() -> void:
	var taille := 20 if _serre else 24
	var police := taille
	for nombre: Label in essences.values():
		var largeur := nombre.get_theme_font("font").get_string_size(nombre.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
		police = mini(police, floori(taille * LARGEUR_ESSENCE / maxf(1.0, largeur)))
	for nombre: Label in essences.values():
		nombre.add_theme_font_size_override("font_size", police)


func _actualiser_couveuses() -> void:
	var avancements := partie.avancement_oeufs()
	var ouverte := partie.places_couveuse() > 1
	for place: int in couveuses.size():
		var etat := couveuses[place].etat as Label
		var barre := couveuses[place].barre as ProgressBar
		var avance: float = avancements[place] if place < avancements.size() else -1.0
		var libre := place < partie.places_couveuse()
		etat.visible = libre
		barre.visible = libre
		var oeuf := partie.oeufs[place] if place < partie.oeufs.size() else {}
		(couveuses[place].oeuf as TextureRect).texture = Style.oeuf(partie.metier_oeuf(oeuf))
		# Un œuf absent ou une place fermée se voit avant de se lire.
		(couveuses[place].oeuf as Control).modulate = Color(1, 1, 1, 1.0 if avance >= 0 else 0.35)
		etat.text = Langues.texte("COUVEUSE_PLACE", [place + 1, Langues.etat_oeuf(avance)])
		barre.value = maxf(avance, 0.0)
	debloquer_couveuse.visible = not ouverte
	cout_couveuse.visible = not ouverte
	if not ouverte:
		debloquer_couveuse.text = Langues.texte("COUVEUSE_DEBLOQUER")
		Style.desactiver(debloquer_couveuse, not partie.peut_debloquer_couveuse_2())
		_montants(cout_couveuse, partie.cout_couveuse_2())
		debloquer_couveuse.tooltip_text = Langues.texte("COUVEUSE_AIDE")


func _actualiser_carburant() -> void:
	var c := partie.carburant
	festin.text = Langues.texte("CARBURANT_FESTIN")
	festin.set_pressed_no_signal(c.festin)
	festin.tooltip_text = Langues.texte("CARBURANT_FESTIN_AIDE")
	var niveau := int(partie.village.niveaux.get("cuisine", 1))
	var niveau_max := partie.village.niveau_max()
	if c.festin and not partie.festin_actif():
		etat_festin.text = Langues.texte("CARBURANT_PAUSE")
		etat_festin.add_theme_color_override("font_color", Style.DANGER_TEXTE)
	else:
		etat_festin.text = Langues.texte("CARBURANT_FESTIN_DEBIT", [roundi(c.plats_par_heure(niveau)),
			roundi(c.bonus_xp_festin(niveau, niveau_max) * 100), roundi(c.bonus_aventure_festin(niveau, niveau_max) * 100)])
		etat_festin.add_theme_color_override("font_color", Style.REUSSITE_TEXTE if c.festin else Style.SECONDAIRE)
	for i: int in surchauffes.size():
		surchauffes[i].set_pressed_no_signal(c.surchauffe == i + 1)
		surchauffes[i].tooltip_text = Langues.texte("CARBURANT_SURCHAUFFE_AIDE", [i + 1])
	var cout := c.cout_surchauffe_par_heure()
	_montants(debit_surchauffe, cout, "-")
	etat_surchauffe.text = Langues.texte("CARBURANT_GRATUIT" if cout.is_empty() else "CARBURANT_PAR_OEUF")
