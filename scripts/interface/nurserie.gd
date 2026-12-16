## La nurserie de la Collection. Le premier clic dans la grille donne le parent A, le second le parent B : le bébé prend
## l'espèce de A. On choisit par UID, même entre deux Mons de même espèce. Après paiement, seule la filiation
## enregistrée sert.
extends "res://scripts/interface/cadre_collection.gd"

signal ouvrir_fiche(uid: int)

## Les autres refus n'arrivent pas ici : la grille n'offre que des Mons libres.
const REFUS := {"choix": "NUR_GUIDE", "travail": "NUR_TRAVAIL", "plats": "NUR_PLATS", "absent": "STEAM_ATTENTE"}
const NOMS := ["A", "B"]

var chance: Label
var cout: Label
var regle: Label
var aide: Label
var progression := ProgressBar.new()
var lancer: Button
var fiche: Button
var nouveau: Button
var _oeuf: TextureRect
## Le dernier bébé né, jusqu'au choix d'un nouveau duo.
var _bebe := {}
var _dernier_vu := 0


func _init(p: Partie) -> void:
	super(p)
	choix = [0, 0]
	_ajouter_place(0)
	_ajouter_place(228)
	_oeuf = Pose.image(self, Rect2(107, 2, 115, 108), Style.illustration("oeuf"))
	_dessin(self, Vector2(164.5, 92), _portrait)
	_ajouter_entetes(116)
	for i: int in 2:
		_lignes.append(_rangee(133 + 19 * i, 19, 14))
	_ajouter_filet(173)
	resultat = _rangee(175, 27, 18)
	resultat[0].text = "="
	for note: Label in resultat.slice(1):
		# « 61/44 » et « 21/20 » se liraient comme un seul nombre.
		note.position.x += 5
		note.size.x -= 10
	chance = Pose.texte(self, Rect2(2, 203, 325, 18), 14, Style.OR)
	cout = Pose.texte(self, Rect2(2, 221, 325, 18), 14, Style.OR)
	regle = Pose.texte(self, Rect2(2, 239, 325, 36), 13, Style.CREME, false)
	aide = Pose.texte(self, Rect2(2, 275, 325, 34), 12, Style.CREME)
	for label: Label in [regle, aide]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Village.jauge(progression)
	progression.position = Vector2(4, 322)
	progression.size = Vector2(321, 16)
	add_child(progression)
	lancer = Pose.bouton(self, Rect2(0, 311, 329, 38), _lancer, 18, Style.OR)
	lancer.name = "Incuber"
	fiche = Pose.bouton(self, Rect2(0, 311, 160, 38), func() -> void: ouvrir_fiche.emit(_bebe.uid), 16)
	nouveau = Pose.bouton(self, Rect2(169, 311, 160, 38), _nouveau, 16, Style.OR)
	actualiser()


func _incube() -> bool:
	return not partie.reproduction.oeuf.is_empty()


## La filiation à montrer, celle de l'œuf ou du bébé. {} quand le duo reste à choisir.
func _dossier() -> Dictionary:
	return partie.reproduction.oeuf if _incube() else _bebe.get("ascendance", {})


func refus(uid: int) -> String:
	var motif := partie.refus_parent(uid)
	return "occupe" if motif == "" and _incube() else motif


func consigne(pile: String) -> String:
	if _incube():
		return Langues.texte("NUR_UN_OEUF")
	if pile.is_empty():
		return Langues.texte("NUR_CHOISIR")
	return Langues.texte("NUR_CHOISIR_PILE", [Langues.nom_espece(partie.especes[pile])])


func etiquette(libres: int) -> String:
	return Langues.texte("NUR_ATTENDRE") if _incube() else super(libres)


## Le duo est complet : un autre clic change le parent B. Rien n'est payé avant le bouton.
func basculer(uid: int) -> void:
	if not _bebe.is_empty():
		_oublier_bebe()
	if choix.has(uid):
		choix[choix.find(uid)] = 0
	elif refus(uid) == "":
		choix[0 if choix[0] == 0 else 1] = uid
	actualiser()
	selection_changee.emit()


func _lancer() -> void:
	if partie.reproduire(choix[0], choix[1]):
		modification.emit()
	actualiser()


func _oublier_bebe() -> void:
	_dernier_vu = _bebe.uid
	_bebe = {}
	choix = [0, 0]


func _nouveau() -> void:
	_oublier_bebe()
	actualiser()
	selection_changee.emit()


func _derniere_naissance() -> Dictionary:
	# Une vérification Steam peut remettre un ancien Mon en fin de liste.
	# Lui seul a changé de position, pas l'ordre des naissances locales.
	for i: int in range(partie.creatures.size() - 1, -1, -1):
		var c: Dictionary = partie.creatures[i]
		if c.has("ascendance"):
			return c if c.uid > _dernier_vu else {}
	return {}


## Une filiation enregistrée contient l'espèce et l'UID, même après un départ.
## Le nom et le portrait suivent le même individu, même pendant l'incubation.
func _individu(c: Dictionary) -> Dictionary:
	if c.is_empty() or c.has("stade"):
		return c
	var actuel := partie.trouver(c.uid)
	return c if actuel.is_empty() else actuel


func actualiser() -> void:
	for i: int in choix.size():
		# Un duel, une équipe changée ailleurs ou l'œuf lui-même peut reprendre un Mon déjà placé. Un doute de Steam
		# passe : le parent attend, sauf s'il a vraiment été vendu.
		if partie.fiche(choix[i]).is_empty() or partie.refus_parent(choix[i]) not in ["", "absent"]:
			choix[i] = 0
	_bebe = {} if _incube() else _derniere_naissance()
	var dossier := _dossier()
	var libre := dossier.is_empty()
	for i: int in NOMS.size():
		var c := partie.fiche(choix[i]) if libre else _individu(dossier[Partie.Reproduction.PARENTS[i]])
		_remplir_place(i, c, NOMS[i], "%s  #%d" % [NOMS[i], c.get("uid", 0)])
		if not libre:
			Style.desactiver(places[i], true)
	_oeuf.visible = _bebe.is_empty()
	Village.portrait(partie, _portrait, _bebe, 88)
	_traduire_entetes()
	_actualiser_notes()
	lancer.visible = libre
	fiche.visible = not _bebe.is_empty()
	nouveau.visible = fiche.visible
	progression.visible = _incube()
	if libre:
		_afficher_offre(partie.prevoir_reproduction(choix[0], choix[1]))
	elif _incube():
		_afficher_incubation(dossier)
	else:
		_afficher_naissance(dossier)
	Pose.ajuster(cout, 14)
	queue_redraw()


## Les parents en haut, ce que le bébé peut recevoir en bas. Un Mon survolé s'essaie dans la première place vide.
func _actualiser_notes() -> void:
	var dossier := _dossier()
	var duo: Array[Dictionary] = []
	var essai := -1
	if dossier.is_empty():
		var uids := choix.duplicate()
		if _survol != 0 and not choix.has(_survol) and refus(_survol) == "":
			essai = choix.find(0)
			if essai >= 0:
				uids[essai] = _survol
		duo.assign(uids.map(partie.fiche))
	else:
		duo.assign([dossier.a, dossier.b])
	for i: int in duo.size():
		_noter_ligne(_lignes[i], duo[i], i == essai)
	var complet := not duo[0].is_empty() and not duo[1].is_empty()
	var gain := int(dossier.get("gain", partie.reglages.nurserie.gain_potentiel))
	for i: int in CLES.size():
		var note := resultat[i + 1]
		note.add_theme_color_override("font_color", Style.OR)
		note.modulate.a = PALE if essai >= 0 else 1.0
		if not _bebe.is_empty():
			_noter(note, _bebe.potentiel[CLES[i]])
			note.text += " " + str(_bebe.ascendance.sources[CLES[i]]).to_upper()
		elif complet:
			var a := Partie.Reproduction.valeur(duo[0], CLES[i], gain)
			var b := Partie.Reproduction.valeur(duo[1], CLES[i], gain)
			note.text = str(a) if a == b else "%d/%d" % [a, b]
		else:
			note.text = "?"
	_egaliser(resultat.slice(1), 18)
	chance.visible = complet
	if complet:
		var buts := Partie.Reproduction.objectifs(duo[0], duo[1], gain)
		chance.text = Langues.texte("NUR_CHANCE", [Village.nom(buts.a), duo[0].potentiel[buts.a],
			Village.nom(buts.b), duo[1].potentiel[buts.b], buts.chance])
		chance.modulate.a = PALE if essai >= 0 else 1.0
		Pose.ajuster(chance, 14)


func _expliquer(texte: String, couleur: Color) -> void:
	aide.text = texte
	aide.add_theme_color_override("font_color", couleur)


func _afficher_offre(offre: Dictionary) -> void:
	cout.text = Langues.texte("NUR_COUT", [offre.cout.plats, offre.duree, Village.stock(partie.ressources.plats)])
	lancer.text = Langues.texte("NUR_LANCER")
	Style.desactiver(lancer, offre.refus != "")
	regle.text = Langues.texte("NUR_REGLE", [offre.gain])
	if choix[0] != 0:
		var espece: Dictionary = partie.especes[partie.fiche(choix[0]).espece]
		regle.text = Langues.texte("NUR_ESPECE", [Langues.nom_espece(espece)]) + "\n" + regle.text
	_expliquer(Langues.texte(REFUS.get(offre.refus, "NUR_OCCUPE")),
		Style.CREME if offre.refus in ["", "choix"] else Style.ROSE.lightened(0.55))


func _afficher_incubation(oeuf: Dictionary) -> void:
	progression.value = 100.0 * (1.0 - float(oeuf.restant) / oeuf.duree)
	cout.text = Langues.texte("NUR_INCUBATION", [oeuf.cout.plats, ceili(oeuf.restant), oeuf.duree])
	regle.text = Langues.texte("NUR_ESPECE", [Langues.nom_espece(partie.especes[oeuf.a.espece])]) + "\n" \
		+ Langues.texte("NUR_REGLE", [oeuf.gain])
	var absent := partie.trouver(oeuf.a.uid).is_empty() or partie.trouver(oeuf.b.uid).is_empty()
	_expliquer(Langues.texte("NUR_DEPART" if absent else "NUR_OCCUPE"), Style.CREME)


func _afficher_naissance(dossier: Dictionary) -> void:
	var buts := Partie.Reproduction.objectifs(dossier.a, dossier.b, dossier.gain)
	var reussis := 0
	for id: String in Partie.Reproduction.PARENTS:
		if _bebe.potentiel[buts[id]] >= dossier[id].potentiel[buts[id]]:
			reussis += 1
	cout.text = Langues.texte("NUR_NAISSANCE", [_titre(_bebe)])
	regle.text = Langues.texte("NUR_LETTRES")
	_expliquer(Langues.texte("NUR_SUCCES") if reussis == 2 else Langues.texte("NUR_ECART", [reussis]),
		Style.VERT.lightened(0.4) if reussis == 2 else Style.CREME)
	fiche.text = Langues.texte("NUR_FICHE", [_bebe.uid])
	nouveau.text = Langues.texte("NUR_NOUVEAU")
	for bouton: Button in [fiche, nouveau]:
		Pose.ajuster_bouton(bouton, 16)
