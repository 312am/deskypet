extends Node
class_name PetBehaviorController

const DEFAULT_ACTIONS: Array[String] = ["idle", "walk", "run"]

var _pet: Pet
var _decision_timer: Timer
var _probabilities: Dictionary = {"idle": 60.0, "walk": 30.0, "run": 10.0}


func setup(pet: Pet, decision_interval: float, probabilities: Dictionary) -> void:
	_pet = pet
	_probabilities = probabilities.duplicate(true)

	if _decision_timer == null:
		_decision_timer = Timer.new()
		_decision_timer.one_shot = false
		_decision_timer.timeout.connect(_on_decision_timeout)
		add_child(_decision_timer)

	_decision_timer.wait_time = maxf(0.2, decision_interval)
	_decision_timer.start()


func apply_config(decision_interval: float, probabilities: Dictionary) -> void:
	_probabilities = probabilities.duplicate(true)
	if _decision_timer != null:
		_decision_timer.wait_time = maxf(0.2, decision_interval)
		_decision_timer.start()


func get_probabilities() -> Dictionary:
	return _probabilities.duplicate(true)


func _on_decision_timeout() -> void:
	if _pet == null or _pet.is_dragging():
		return

	var action: String = _choose_weighted_available_action()
	if action.is_empty():
		return

	var direction: int = 0
	if action == "walk" or action == "run":
		direction = int([-1, 1].pick_random())
	_pet.set_state(action, direction)


func _choose_weighted_available_action() -> String:
	var available: Array[String] = []
	var total_weight: float = 0.0

	for action in DEFAULT_ACTIONS:
		if _pet.has_state(action):
			var weight: float = maxf(0.0, float(_probabilities.get(action, 0.0)))
			if weight > 0.0:
				available.append(action)
				total_weight += weight

	if available.is_empty() or total_weight <= 0.0:
		return ""

	var roll: float = randf() * total_weight
	for action in available:
		roll -= float(_probabilities.get(action, 0.0))
		if roll <= 0.0:
			return action
	return available.back()
