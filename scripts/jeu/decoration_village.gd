## Le verger de la bande porte le sol du village. Son dessin reste en mémoire
## entre deux placements de la fenêtre, indépendamment des pas et des stocks.
extends Polygon2D

const Bande := preload("res://scripts/bande.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
const Style := preload("res://scripts/interface/style.gd")
# Réduction du paysage Village : la mine et la grange sont en hauteur,
# la porte de la boulangerie est à gauche. Aucun chargement du panneau.
const COTES := {"mine": 19, "ferme": 21, "atelier": 24, "cuisine": 23}
const PORTES := {"mine": 1, "ferme": 0, "atelier": 1, "cuisine": -3.5}
const SEUIL_GROUPE := 3
# Le dessin commun (art/direction-artistique.md) : contour noir, un volume, une ombre, un reflet.
const TRAIT := Style.TRAIT
const FEUILLE := Color("7cc93f")
const OMBRE := Color("3f8f35")
const REFLET := Color("d3f27a")
const SABLE := Color("ffdc93")
const BORD := Color("d99a4e")
const BOIS := Color("f0bd85")

var facades: Dictionary[String, Rect2] = {}
var chemin := PackedVector2Array()
var _puits: Vector2
var _couveuse: Vector2
var _atelier_groupe := false


## Trois apparences par bâtiment : niveaux 1 à 3, 4 à 7, 8 à 10. Les mêmes sur la bande et dans la page Village.
static func palier(niveau: int) -> int:
	return 1 if niveau < 4 else 2 if niveau < 8 else 3


static func image(nom: String) -> Texture2D:
	return load("res://assets/village/%s.png" % nom) as Texture2D


static func batiment(id: String, rang: int) -> Texture2D:
	return image("%s%d" % [id, rang])


## Le même bâtiment en petit, ailes et roue peintes dessus : rien ne tourne sur la bande.
static func nom_facade(id: String, niveau: int) -> String:
	return "facade-%s%d" % [id, palier(niveau)]


static func cote_ouvrier(id: String) -> float:
	return -1.0 if id == "atelier" else 1.0


static func place_entree(demi: float, nombre: int) -> float:
	# Un résident dispose d'une place et demie face à la porte.
	return minf(24.0, 2.0 * demi / (nombre + 1.5))


## Le même quinconce que dans le grand Village. Le chemin suit les appuis
## des Mons, indépendamment de la petite excursion de chaque pas.
static func appui(demi: float, nombre: int, rang: int) -> Vector2:
	return Vector2((2 * rang + 1 - nombre) * demi / nombre, 1 if rang % 2 == 0 else -3)


func placer(cadre: Rect2, centres: Dictionary[String, float], demi: float, couveuse: Vector2, occupants: Dictionary) -> void:
	Bande.placer_verger(self, cadre)
	# Cadrer la clairière entre les deux arbres du verger.
	var prairie := PackedVector2Array()
	var largeur := maxf(780, cadre.size.x / 0.45)
	for sommet: Vector2 in polygon:
		var point := (sommet - cadre.position) / cadre.size
		prairie.append(Vector2(26, 134) + point * Vector2(largeur, 139))
	uv = prairie
	_couveuse = couveuse
	_puits = Vector2((centres.ferme + centres.atelier) * 0.5, couveuse.y - 7)
	_atelier_groupe = occupants.get("atelier", []).size() >= SEUIL_GROUPE
	if _atelier_groupe:
		_puits -= Vector2(3, 5)
	chemin.clear()
	for id: String in centres:
		var nombre: int = occupants.get(id, []).size()
		var cote: float = COTES[id]
		var retrait := demi - cote * 0.5
		if nombre >= SEUIL_GROUPE:
			# Reculer la maison en gardant des tuiles au-dessus du Mon extérieur.
			cote = 16
			retrait = demi - maxf(cote * 0.5, demi / nombre + 3)
		var x := centres[id] - cote_ouvrier(id) * retrait
		facades[id] = Rect2(roundf(x - cote * 0.5), 18, cote, cote)
		if id == "atelier":
			_virage(_puits)
		var etapes: Array[Vector2] = [_seuil(id)]
		if nombre >= SEUIL_GROUPE:
			for i: int in nombre:
				var pied := Vector2(centres[id], couveuse.y) + appui(demi, nombre, i)
				etapes.append(Vector2(pied.x, minf(pied.y, couveuse.y - 0.5)))
		else:
			etapes.append(Vector2(centres[id] + cote_ouvrier(id) * place_entree(demi, 1) * 0.5, couveuse.y - 0.5))
		etapes.sort()
		for point: Vector2 in etapes:
			_virage(point)
	_virage(_couveuse - Vector2(0, 5))
	queue_redraw()


func _seuil(id: String) -> Vector2:
	var cadre := facades[id]
	return Vector2(cadre.get_center().x + PORTES[id], cadre.end.y - 1.5)


func _virage(fin: Vector2) -> void:
	if chemin.is_empty():
		chemin.append(fin)
		return
	var debut := chemin[-1]
	var tangente := Vector2((fin.x - debut.x) * 0.45, 0)
	for i: int in range(1, 9):
		chemin.append(debut.bezier_interpolate(debut + tangente, fin - tangente, fin, i / 8.0))


func _draw() -> void:
	if chemin.is_empty():
		return
	_relief(_seuil("mine"))
	_champ(_seuil("ferme"))
	if _atelier_groupe:
		_buisson(_seuil("atelier") - Vector2(23, 9), 2.8)
	else:
		_buisson(_seuil("atelier") - Vector2(13, 7), 3.8)
	_buisson(_seuil("cuisine") + Vector2(14, -4), 4.3)
	_buisson(_couveuse - Vector2(18, 8), 4)
	# Le bord puis le sable se fondent dans les parvis et la place du puits.
	for i: int in 2:
		var couleur := SABLE if i else BORD
		Lisse.polyligne(self, chemin, couleur, 7.4 - i * 2.4)
		Lisse.ellipse(self, _puits + Vector2.DOWN * 2, Vector2(11, 5.2) - Vector2.ONE * i * 1.2, couleur)
	for i: int in range(4, chemin.size(), 8):
		Lisse.ellipse(self, chemin[i], Vector2(1.5, 0.6), Color("efbf70"))
	for cadre: Rect2 in facades.values():
		var pied := Vector2(cadre.get_center().x, cadre.end.y - 2)
		Lisse.ellipse(self, pied, Vector2(cadre.size.x * 0.51, 2.4), Color("3f9a45"))
	_dessiner_puits()
	for pied: Vector2 in [_seuil("ferme") + Vector2(-14, 8), _seuil("atelier") + Vector2(12, 5),
			_couveuse + Vector2(-22, 1)]:
		_buisson(pied, 2.5)
		Lisse.cercle(self, pied - Vector2(1.5, 2.9), 1.7, TRAIT)
		Lisse.cercle(self, pied - Vector2(1.5, 2.9), 1.1, Color("ff9dc0"))


func _relief(seuil: Vector2) -> void:
	for i: int in 3:
		var p := seuil + Vector2(i * 9 - 5, -2 + i * 2)
		var roche := PackedVector2Array([p + Vector2(-6, 1), p + Vector2(-5, -8),
			p + Vector2(1, -12), p + Vector2(7, -9), p + Vector2(10, -1), p + Vector2(6, 1)])
		Lisse.polygone(self, roche, Color("a29aae"))
		Lisse.polygone(self, PackedVector2Array([roche[2], roche[3], roche[4], roche[5], p + Vector2(3, -4)]), Color("6d6580"))
		Lisse.ligne(self, p + Vector2(-3.4, -3), p + Vector2(-3, -7), Color("dcd6e4"), 1)
		Lisse.polyligne(self, roche, TRAIT, 1.2, true)
		_buisson(p - Vector2(0, 9), 3.6)


## Trois boules sous un seul trait : le contour d'abord, puis l'ombre, l'aplat et un reflet.
func _buisson(p: Vector2, r: float) -> void:
	for couche: int in 3:
		for i: int in [-1, 1, 0]:
			var centre := p + Vector2(i, -1.1 + absf(i) * 0.4) * r
			var rayon := r * (1.0 - absf(i) * 0.18)
			if couche == 0:
				Lisse.cercle(self, centre, rayon + 0.5, TRAIT)
			elif couche == 1:
				Lisse.cercle(self, centre, rayon - 0.5, OMBRE)
			else:
				Lisse.cercle(self, centre - Vector2(0.12, 0.2) * r, rayon * 0.76, FEUILLE)
	Lisse.ellipse(self, p - Vector2(0.4, 1.6) * r, Vector2(0.34, 0.2) * r, REFLET)


func _champ(seuil: Vector2) -> void:
	for j: int in 2:
		var rang := seuil + Vector2(17 + 3 * j, -10 + 5 * j)
		Lisse.ellipse(self, rang, Vector2(12.6, 3.9), TRAIT)
		Lisse.ellipse(self, rang, Vector2(11.8, 3.1), Color("b8764a"))
		for i: int in 4:
			var p := rang + Vector2(5 * i - 7, 0)
			Lisse.cercle(self, p, 2.6, TRAIT)
			Lisse.cercle(self, p, 1.8, Color("ff9a2e") if (i + j) % 2 else Color("f0484e"))
			Lisse.cercle(self, p - Vector2(0.6, 0.6), 0.6, Color("ffd9a8"))
			Lisse.ellipse(self, p - Vector2(0, 2.3), Vector2(1.7, 0.8), FEUILLE)
	var pied := seuil + Vector2(11, 0)
	Lisse.ligne(self, pied, pied + Vector2(22, 0), TRAIT, 3)
	Lisse.ligne(self, pied, pied + Vector2(22, 0), BOIS, 1.2)
	for i: int in 3:
		var p := pied + Vector2(10 * i, 0)
		Lisse.rect(self, Rect2(p - Vector2(1.7, 4), Vector2(3.4, 6)), TRAIT, 1)
		Lisse.rect(self, Rect2(p - Vector2(0.9, 3.2), Vector2(1.8, 4.4)), BOIS, 0.6)


func _dessiner_puits() -> void:
	var p := _puits
	Lisse.ellipse(self, p + Vector2(0, 1), Vector2(6.4, 1.8), BORD)
	Lisse.rect(self, Rect2(p - Vector2(5.4, 4), Vector2(10.8, 5.4)), TRAIT, 1.8)
	Lisse.rect(self, Rect2(p - Vector2(4.5, 3), Vector2(9, 3.5)), Color("b9b3c4"), 1.2)
	Lisse.ellipse(self, p - Vector2(0, 3.4), Vector2(5, 1.9), TRAIT)
	Lisse.ellipse(self, p - Vector2(0, 3.4), Vector2(4, 1.1), Color("5cc8ff"))
	for sens: int in [-1, 1]:
		var bord := p + Vector2(4 * sens, -3)
		Lisse.ligne(self, bord, bord + Vector2.UP * 5, TRAIT, 1.7)
	var toit := PackedVector2Array([p + Vector2(-6, -7), p + Vector2(0, -12), p + Vector2(6, -7)])
	Lisse.polygone(self, toit, Color("f0484e"))
	Lisse.polygone(self, PackedVector2Array([toit[1], toit[2], p + Vector2(1.5, -7)]), Color("c02f45"))
	Lisse.polyligne(self, toit, TRAIT, 1.3, true)
	Lisse.ligne(self, p + Vector2(-3.4, -8), p + Vector2(-1, -10), Color("ff9a94"), 0.9)
