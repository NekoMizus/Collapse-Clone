extends Resource

## Reach in cells along each axis, including diagonals. 1 clears a 3×3 square, 2 clears 5×5.
@export_range(1, 31, 1, "suffix:cells") var radius := 1

## Place a black bomb in the middle of the opening stack on every restart for playtesting.
@export var force_opening_bomb := false
