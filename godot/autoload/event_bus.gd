extends Node
## Barramento global de sinais. Sistemas emitem e escutam aqui,
## sem se conhecerem diretamente.

@warning_ignore("unused_signal")
signal game_started
@warning_ignore("unused_signal")
signal game_paused(paused: bool)
@warning_ignore("unused_signal")
signal scene_change_requested(scene_path: String)
@warning_ignore("unused_signal")
signal flag_changed(flag: StringName, value: Variant)
@warning_ignore("unused_signal")
signal coins_changed(total: int)
@warning_ignore("unused_signal")
signal skill_raised(skill: StringName, level: int)
@warning_ignore("unused_signal")
signal scar_gained(text: String)
@warning_ignore("unused_signal")
signal quest_changed(id: String, state: String)
@warning_ignore("unused_signal")
signal rank_changed(rank: int)
