@tool extends TerminalPort

var current_player_num : int = 0
signal player_playing(player_num : int)

# timeout time changeable, just make sure not too small (0.01>)
func _on_interaction_started(player: Player) -> void:
	current_player_num = player.player_number
	player_playing.emit(current_player_num)

# polled instead of read from input events, so virtual controllers (the tutorial crew) can leave too
func _interaction_process(_player: Player, _delta: float) -> void:
	if not current_player_num:
		return
	if Input.is_action_just_pressed(get_player_input().B):
		current_player_num = 0
		player_playing.emit(0)
		end_interaction()
