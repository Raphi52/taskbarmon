## Le verger de la bande porte le sol du village. Son dessin reste en mémoire
## entre deux placements de la fenêtre, indépendamment des pas et des stocks.
extends Polygon2D

const Bande := preload("res://scripts/bande.gd")
const Lisse := preload("res://scripts/dessin_lisse.gd")
# Réduction du paysage Village : la mine et la grange sont en hauteur,
# la porte de la boulangerie est à gauche. Aucun chargement du panneau.
const COTES := {"mine": 19, "ferme": 21, "atelier": 24, "cuisine": 23}
const PORTES := {"mine": 1, "ferme": 0, "atelier": 1, "cuisine": -3.5}
const SEUIL_GROUPE := 3
const BOIS := Color("743d27")
const FEUILLE := Color("628b39")
const OMBRE := Color("485733")
const SABLE := Color("f6ce83")

var facades: Dictionary[String, Rect2] = {}
var chemin := PackedVector2Array()
var _puits: Vector2
var _couveuse: Vector2
var _atelier_groupe := false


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
	# Les trois traits se fondent dans les parvis et la place du puits.
	for i: int in 3:
		var couleur: Color = [Color("975531"), Color("e6ad58"), SABLE][i]
		Lisse.polyligne(self, chemin, couleur, 7.4 - i * 1.7)
		Lisse.ellipse(self, _puits + Vector2.DOWN * 2, Vector2(11 - i, 5.2 - i), couleur)
	for i: int in range(4, chemin.size(), 8):
		var pierre := chemin[i]
		Lisse.ellipse(self, pierre, Vector2(1.7, 0.9), Color("ce894b"))
		Lisse.ellipse(self, pierre - Vector2(0.3, 0.6), Vector2(1.5, 0.7), Color("ffedb9"))
	for cadre: Rect2 in facades.values():
		var pied := Vector2(cadre.get_center().x, cadre.end.y - 2)
		Lisse.ellipse(self, pied, Vector2(cadre.size.x * 0.51, 2.4), Color("5639239f"))
	_dessiner_puits()
	for pied: Vector2 in [_seuil("ferme") + Vector2(-14, 8), _seuil("atelier") + Vector2(12, 5),
			_couveuse + Vector2(-22, 1)]:
		_buisson(pied, 2.5)
		Lisse.cercle(self, pied - Vector2(1.5, 2.9), 1.5, Bande.IVOIRE)
		Lisse.cercle(self, pied - Vector2(1.5, 2.9), 0.7, Color("f88525"))


func _relief(seuil: Vector2) -> void:
	for i: int in 3:
		var p := seuil + Vector2(i * 9 - 5, -2 + i * 2)
		var roche := PackedVector2Array([p + Vector2(-6, 1), p + Vector2(-5, -8),
			p + Vector2(1, -12), p + Vector2(7, -9), p + Vector2(10, -1), p + Vector2(6, 1)])
		Lisse.polygone(self, roche, Color("927882"))
		Lisse.polygone(self, PackedVector2Array([roche[0], roche[1], roche[2], roche[3], p]), Color("e2be94"))
		Lisse.polyligne(self, roche, Color("503347"), 1.2, true)
		_buisson(p - Vector2(0, 9), 3.6)


func _buisson(p: Vector2, r: float) -> void:
	for i: int in [-1, 1, 0]:
		var centre := p + Vector2(i, -1.1 + absf(i) * 0.4) * r
		var rayon := r * (1.0 - absf(i) * 0.18)
		Lisse.cercle(self, centre, rayon, OMBRE)
		Lisse.cercle(self, centre - Vector2(0.2, 0.5), rayon * 0.82, FEUILLE)
		Lisse.ellipse(self, centre - Vector2(0.25, 0.5) * rayon, Vector2(0.63, 0.37) * rayon, Color("c9d941"))


func _champ(seuil: Vector2) -> void:
	for j: int in 2:
		var rang := seuil + Vector2(17 + 3 * j, -10 + 5 * j)
		Lisse.ellipse(self, rang, Vector2(12, 3.3), Color("915031"))
		for i: int in 4:
			var p := rang + Vector2(5 * i - 7, 0)
			Lisse.cercle(self, p, 2.3, Color("fb9232") if (i + j) % 2 else Color("da4634"))
			Lisse.cercle(self, p - Vector2(0.6, 0.6), 0.8, Bande.OR)
			Lisse.ellipse(self, p - Vector2(0, 2), Vector2(2, 1), FEUILLE)
	var pied := seuil + Vector2(11, 0)
	Lisse.ligne(self, pied, pied + Vector2(22, 0), BOIS, 3)
	Lisse.ligne(self, pied, pied + Vector2(22, 0), Bande.OR, 1)
	for i: int in 3:
		var p := pied + Vector2(10 * i, 0)
		Lisse.rect(self, Rect2(p - Vector2(1.7, 4), Vector2(3.4, 6)), BOIS, 1)
		Lisse.rect(self, Rect2(p - Vector2(1, 3), Vector2(1.8, 4)), Color("ffbf64"), 0.8)


func _dessiner_puits() -> void:
	var p := _puits
	Lisse.ellipse(self, p + Vector2(0, 1), Vector2(6, 1.8), Color("9b643e90"))
	Lisse.rect(self, Rect2(p - Vector2(5, 4), Vector2(10, 5)), BOIS, 1.8)
	Lisse.ellipse(self, p - Vector2(0, 2), Vector2(4, 2), Color("d69975"))
	Lisse.ellipse(self, p - Vector2(0, 3), Vector2(4, 1.4), Color("52c7cf"))
	for sens: int in [-1, 1]:
		var bord := p + Vector2(4 * sens, -3)
		Lisse.ligne(self, bord, bord + Vector2.UP * 5, BOIS, 1.5)
	var toit := PackedVector2Array([p + Vector2(-6, -7), p + Vector2(0, -12), p + Vector2(6, -7)])
	Lisse.polygone(self, toit, Color("e35b32"))
	Lisse.polyligne(self, toit, BOIS, 1.3, true)
	Lisse.ligne(self, toit[0] + Vector2(2, -0.5), toit[1] + Vector2.DOWN * 1.3, Bande.OR, 1)
