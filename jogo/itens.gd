# Blocos, itens, ferramentas e receitas
extends RefCounted

# blocos: nome, item que cai, dureza (s na mão), ferramenta que ajuda, [topo, lado, baixo], som
enum {AR, GRAMA, TERRA, PEDRA, AREIA, MADEIRA, FOLHA, TABUA, TIJOLO, VIDRO, CARVAO, FERRO, CRISTAL, ROCHA, NEVE, AGUA, CAMA, FOLHA_FRUTA, TOCHA}
const BLOCOS := {
	GRAMA: ["grama", "terra", 0.7, "", [0, 1, 2], "terra"],
	TERRA: ["terra", "terra", 0.7, "", [2, 2, 2], "terra"],
	PEDRA: ["pedra", "pedra", 3.6, "picareta", [3, 3, 3], "rocha"],
	AREIA: ["areia", "areia", 0.6, "", [4, 4, 4], "terra"],
	MADEIRA: ["madeira", "madeira", 2.0, "machado", [6, 5, 6], "madeira"],
	FOLHA: ["folha", "folha", 0.3, "", [7, 7, 7], "terra"],
	TABUA: ["tabua", "tabua", 1.4, "machado", [8, 8, 8], "madeira"],
	TIJOLO: ["tijolo", "tijolo", 3.0, "picareta", [9, 9, 9], "rocha"],
	VIDRO: ["vidro", "vidro", 0.5, "", [10, 10, 10], "rocha"],
	CARVAO: ["minério de carvão", "carvao", 4.0, "picareta", [11, 11, 11], "rocha"],
	FERRO: ["minério de ferro", "ferro", 5.0, "picareta", [12, 12, 12], "rocha"],
	CRISTAL: ["cristal", "cristal", 6.0, "picareta", [13, 13, 13], "rocha"],
	ROCHA: ["rocha funda", "rocha", 7.0, "picareta", [14, 14, 14], "rocha"],
	NEVE: ["neve", "neve", 0.5, "", [15, 16, 2], "terra"],
	AGUA: ["água", "", 0.0, "", [17, 17, 17], "agua"],
	CAMA: ["cama", "cama", 0.8, "", [18, 8, 8], "madeira"],
	FOLHA_FRUTA: ["folha com fruta", "fruta", 0.3, "", [19, 19, 19], "terra"],
	TOCHA: ["tocha", "tocha", 0.1, "", [8, 8, 8], "madeira"],
}
const NOMES := {"grama": "Grama", "terra": "Terra", "pedra": "Pedra", "areia": "Areia", "madeira": "Madeira", "folha": "Folhas",
	"tabua": "Tábua", "tijolo": "Tijolo", "vidro": "Vidro", "rocha": "Rocha funda", "neve": "Neve", "cama": "Cama", "tocha": "Tocha",
	"carvao": "Carvão", "ferro": "Ferro", "cristal": "Cristal", "fruta": "Fruta", "carne": "Carne",
	"espada_madeira": "Espada de madeira", "espada_pedra": "Espada de pedra", "espada_ferro": "Espada de ferro", "espada_cristal": "Espada de cristal",
	"picareta_madeira": "Picareta de madeira", "picareta_pedra": "Picareta de pedra", "picareta_ferro": "Picareta de ferro", "picareta_cristal": "Picareta de cristal",
	"machado_madeira": "Machado de madeira", "machado_pedra": "Machado de pedra", "machado_ferro": "Machado de ferro", "machado_cristal": "Machado de cristal"}
const BLOCO_DO_ITEM := {"grama": GRAMA, "terra": TERRA, "pedra": PEDRA, "areia": AREIA, "madeira": MADEIRA, "folha": FOLHA,
	"tabua": TABUA, "tijolo": TIJOLO, "vidro": VIDRO, "rocha": ROCHA, "neve": NEVE, "cama": CAMA, "tocha": TOCHA}
const COMIDA := {"fruta": 18.0, "carne": 40.0}
const FORCA := {"madeira": 1, "pedra": 2, "ferro": 3, "cristal": 4}
# [resultado, quantidade, ingredientes]
const RECEITAS := [
	["tabua", 4, {"madeira": 1}], ["tocha", 4, {"madeira": 1, "carvao": 1}], ["cama", 1, {"tabua": 6, "folha": 4}],
	["tijolo", 4, {"pedra": 4}], ["vidro", 2, {"areia": 2, "carvao": 1}],
	["picareta_madeira", 1, {"madeira": 3}], ["machado_madeira", 1, {"madeira": 3}], ["espada_madeira", 1, {"madeira": 2}],
	["picareta_pedra", 1, {"pedra": 3, "madeira": 2}], ["machado_pedra", 1, {"pedra": 3, "madeira": 2}], ["espada_pedra", 1, {"pedra": 2, "madeira": 1}],
	["picareta_ferro", 1, {"ferro": 3, "madeira": 2}], ["machado_ferro", 1, {"ferro": 3, "madeira": 2}], ["espada_ferro", 1, {"ferro": 2, "madeira": 1}],
	["picareta_cristal", 1, {"cristal": 3, "ferro": 1}], ["machado_cristal", 1, {"cristal": 3, "ferro": 1}], ["espada_cristal", 1, {"cristal": 2, "ferro": 1}],
]

static func ferramenta(item: String) -> Array:
	var p := item.split("_")
	if p.size() == 2 and FORCA.has(p[1]):
		return [p[0], FORCA[p[1]]]
	return ["", 0]
