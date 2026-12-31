extends Label

const TOTAL := 20
var score := 0


func _ready():
	update_score()


func increase_score():
	score += 1
	update_score()


func update_score():
	text = "Rats: %d / %d" % [score, TOTAL]
