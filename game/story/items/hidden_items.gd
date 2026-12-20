extends Resource

@export_group("Replenish (0 = never)")
## In-game days after taking the Gelatin behind the first boulder in Alderfall Wood.
@export_range(0, 30, 1, "or_greater", "suffix:days") var forest_boulder := 0
## In-game days after taking the Gelatin under the stool in the Guild Hall.
@export_range(0, 30, 1, "or_greater", "suffix:days") var guild_stool := 0
## In-game days after taking a random bomb from the crate in the Guild Hall.
@export_range(0, 30, 1, "or_greater", "suffix:days") var guild_crate := 1
## In-game days after taking the Bandage from the skeleton in the cave on White Wolf Mountain.
@export_range(0, 30, 1, "or_greater", "suffix:days") var mountain_skeleton := 1
## In-game days after taking the Mana Potion beside the Southgate apothecary.
@export_range(0, 30, 1, "or_greater", "suffix:days") var apothecary_barrel := 0
