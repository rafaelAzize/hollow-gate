extends Node2D
## Projétil de herói ou inimigo. Quem o move e julga é o campo de batalha.

const Fx := preload("res://scripts/hero_fx.gd")
const ORB := preload("res://assets/sprites/crypt/orb.png")

## Identifica o mesmo projétil em todos os jogos do grupo.
var serial := 0
var velocity := Vector2.ZERO
var time := 0.0
var damage := 1
var hostile := true
var slowed := false
## Só de heróis:
var owner_hero: Node2D
var kind := "power"
## "bolt", "arrow", "light", "star", "spear" ou "axe".
var look := "bolt"
var size := 1.0
var lifetime := 0.9
var pierce := false
var homing := false
var returns := false
var turned := false
## Puxa o inimigo atingido até quem lançou.
var pull := false
## Cura aliados atravessados e, a cada quatro acertos, o mais ferido.
var holy := false
## Acertos de perto dão barreira.
var guarding := false
var splits := 0
## Raio da explosão; zero não explode.
var blast := 0.0
var struck: Array[Node2D] = []


func _draw() -> void:
	Fx.draw_shadow(self, Vector2.ZERO, 11.0)
	if hostile:
		var frame := posmod(floori(time * 12.0), 4)
		draw_texture_rect_region(ORB, Rect2(-8, -22, 16, 16), Rect2(frame * 16, 0, 16, 16))
	else:
		Fx.draw_bolt(self, Vector2(0, -14), velocity.angle(), time, look, size)
