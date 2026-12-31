extends RefCounted

# Receitas visuais dos aneis do feedback. Tudo em unidades de mundo (a celula
# tem 2.0) e em cores quentes e baixas: o feedback sublinha o mundo, nao o cobre.
# Chaves: color, peak (alfa maximo), radius (meio-lado do quad), from/to (raio
# do anel como fracao do quad), fill (brilho do disco), life (s), fade_in.

const BIRTH: Dictionary = {
	"color": Color(1.0, 0.90, 0.62), "peak": 0.55, "radius": 2.6,
	"from": 0.18, "to": 0.85, "fill": 0.35, "life": 1.9, "fade_in": 0.12,
}
const BIRTH_INNER: Dictionary = {
	"color": Color(1.0, 0.97, 0.84), "peak": 0.4, "radius": 1.3,
	"from": 0.1, "to": 0.7, "fill": 0.55, "life": 1.3, "fade_in": 0.1,
}
const DIVERGENCE_OUTER: Dictionary = {
	"color": Color(1.0, 0.66, 0.84), "peak": 0.6, "radius": 7.5,
	"from": 0.1, "to": 0.88, "fill": 0.12, "life": 3.2, "fade_in": 0.08,
}
const DIVERGENCE_INNER: Dictionary = {
	"color": Color(1.0, 0.86, 0.55), "peak": 0.55, "radius": 4.6,
	"from": 0.1, "to": 0.8, "fill": 0.35, "life": 2.6, "fade_in": 0.08,
}
const DEATH: Dictionary = {
	"color": Color(0.74, 0.82, 0.96), "peak": 0.26, "radius": 2.0,
	"from": 0.55, "to": 0.7, "fill": 0.45, "life": 2.8, "fade_in": 0.3,
}
const INFLUENCE: Dictionary = {
	"color": Color(0.62, 0.98, 0.80), "peak": 0.42, "radius": 1.5,
	"from": 0.25, "to": 0.75, "fill": 0.3, "life": 1.1, "fade_in": 0.1,
}
const TARGET_MARK: Dictionary = {
	"color": Color(1.0, 0.78, 0.44), "peak": 0.5, "radius": 1.5,
	"from": 0.55, "to": 0.55, "fill": 0.35, "life": 0.0, "fade_in": 0.1,
}
const TARGET_DONE: Dictionary = {
	"color": Color(1.0, 0.86, 0.58), "peak": 0.6, "radius": 2.4,
	"from": 0.3, "to": 0.9, "fill": 0.2, "life": 1.3, "fade_in": 0.1,
}
const SELECTION: Dictionary = {
	"color": Color(0.61, 0.96, 0.80), "peak": 0.36, "radius": 1.45,
	"from": 0.62, "to": 0.62, "fill": 0.5, "life": 0.0, "fade_in": 0.1,
}
const NEED_THIRST: Dictionary = {
	"color": Color(0.50, 0.80, 1.0), "peak": 0.34, "radius": 1.7,
	"from": 0.66, "to": 0.66, "fill": 0.28, "life": 0.0, "fade_in": 0.1,
}
const NEED_HUNGER: Dictionary = {
	"color": Color(1.0, 0.70, 0.36), "peak": 0.34, "radius": 1.7,
	"from": 0.66, "to": 0.66, "fill": 0.28, "life": 0.0, "fade_in": 0.1,
}
const NEED_REST: Dictionary = {
	"color": Color(0.76, 0.68, 1.0), "peak": 0.32, "radius": 1.7,
	"from": 0.66, "to": 0.66, "fill": 0.28, "life": 0.0, "fade_in": 0.1,
}
const NEED_HEALTH: Dictionary = {
	"color": Color(1.0, 0.56, 0.62), "peak": 0.32, "radius": 1.7,
	"from": 0.66, "to": 0.66, "fill": 0.28, "life": 0.0, "fade_in": 0.1,
}
