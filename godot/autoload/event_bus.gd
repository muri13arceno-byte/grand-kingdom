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
@warning_ignore("unused_signal")
signal hour_passed(hour: int)
@warning_ignore("unused_signal")
signal day_started(day: int)
@warning_ignore("unused_signal")
signal season_changed(season: StringName)
@warning_ignore("unused_signal")
signal weather_changed(weather: StringName)
## Aviso do mundo para a tela (soldo, taxa, estação...).
@warning_ignore("unused_signal")
signal world_notice(text: String)
@warning_ignore("unused_signal")
signal reputation_tier_changed(faction: StringName, tier: int)
## M10: legenda de um som (acessibilidade: quem não ouve fica sabendo).
@warning_ignore("unused_signal")
signal sound_caption(text: String)
