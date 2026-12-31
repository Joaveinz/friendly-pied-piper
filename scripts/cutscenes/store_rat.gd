extends Node2D


# Rotate at the planted haunch. The nose stays level as the little paws lift.
func pose(time: float, stride := 0.0, sit := 0.0):
	var step := sin(time * 32.0) * stride
	var nibble := sin(time * 19.0) * sit
	var sniff := sin(time * 6.0) * (1.0 - sit)
	var lean := 0.93 * sit
	$Haunch.rotation = lean
	$Haunch.position.y = -51.0 - absf(step) * 5.0
	$Haunch/Head.rotation = -lean - 0.17 + sniff * 0.11 + nibble * 0.045
	$Haunch/Body.scale.y = 0.5 + 0.008 * sin(time * 4.0)
	$Tail.rotation = 0.045 * sin(time * 3.0) - stride * 0.07
	$HindFoot.position = Vector2(-5.0 + step * 13.0, -9.0 - maxf(step, 0.0) * 7.0)
	$Paws.position = Vector2(-119.0 - step * 14.0, -10.0 - maxf(-step, 0.0) * 8.0)
	$Paws.position += Vector2(26.0, -74.0 + nibble * 2.0) * sit
	$Paws/Kernel.visible = sit > 0.0
