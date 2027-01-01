extends TestCase

## Player name: the lobby asks for it once after the first sign-in, «Аккаунт» changes it,
## the server's verdict closes the dialog or shows why the name is refused.

var _names: Array = []
var _suggests: int = 0


var _finds: Array = []


func _on_find(mode: String, seats: int, _fee: int) -> void:
	_finds.append([mode, seats])


func _open(profile: PlayerProfile, data: Dictionary = {}) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(720, 1280)
	tree.root.add_child(viewport)
	var scene: Node = load("res://src/game/scenes/lobby/lobby.tscn").instantiate()
	# A private profile: the shared player_profile.tres must stay untouched for other cases.
	scene.profile = profile
	viewport.add_child(scene)
	_names.clear()
	_finds.clear()
	_suggests = 0
	scene.online_events.ev_find_table.connect(_on_find)
	scene.initialize(data if not data.is_empty() else scene._default_data())
	scene.online_events.ev_set_name.connect(_on_set_name)
	scene.online_events.ev_suggest_name.connect(_on_suggest)
	for i in 3:
		await tree.process_frame
	return scene


func _close(scene: Node) -> void:
	scene.online_events.ev_find_table.disconnect(_on_find)
	scene.online_events.ev_set_name.disconnect(_on_set_name)
	scene.online_events.ev_suggest_name.disconnect(_on_suggest)
	scene.deinit()
	scene.get_parent().queue_free()
	await tree.process_frame


func _on_set_name(player_name: String) -> void:
	_names.append(player_name)


func _on_suggest() -> void:
	_suggests += 1


## A guest who has already been through the first invitation (the name is asked at once).
func _guest() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "u1", "name": "Хитрый Лис", "named": false, "visited": true})
	return profile


## A guest who has never been in the club: the first invitation (intro) is shown.
func _newcomer() -> PlayerProfile:
	var profile := PlayerProfile.new()
	profile.apply({"user_id": "u2", "name": "Хитрый Лис", "named": false})
	return profile


func test_first_sign_in_asks_for_a_name_once() -> void:
	var profile := _guest()
	var scene := await _open(profile)
	var dialog: ModalDialog = scene.name_dialog
	expect(dialog.visible, "a fresh guest is asked for a name")
	expect_eq(scene.name_edit.text, "Хитрый Лис", "the server's random name is offered")
	scene.name_edit.text = "  "
	dialog.ev_primary.emit()
	expect(_names.is_empty(), "an empty name is not sent")
	expect(scene.name_error.visible, "an empty name explains itself")
	scene.name_edit.text = "  Маша "
	dialog.ev_primary.emit()
	expect_eq(_names, ["Маша"], "the trimmed name goes to the server")
	expect(dialog.primary_button.disabled, "no double send while the server answers")
	scene.online_events.ev_name_failed.emit("Такое имя нельзя")
	expect(dialog.visible, "a refused name keeps the dialog open")
	expect_eq(scene.name_error.text, "Такое имя нельзя", "the reason is shown")
	expect(not dialog.primary_button.disabled, "the player can try again")
	profile.display_name = "Маша"
	profile.named = true
	profile.emit_changed()
	scene.online_events.ev_name_saved.emit("Маша")
	expect(not dialog.visible, "a saved name closes the dialog")
	profile.emit_changed()
	expect(not dialog.visible, "profile updates do not ask again")
	await _close(scene)


func test_named_player_renames_from_account() -> void:
	var profile := _guest()
	profile.apply({"named": true, "name": "Маша"})
	var scene := await _open(profile)
	var dialog: ModalDialog = scene.name_dialog
	expect(not dialog.visible, "a named player is not asked")
	var account: AccountWindow = scene.account_window
	expect_eq(account.name_label.text, "Маша", "account shows the name")
	account.rename_button.pressed.emit()
	expect(dialog.visible, "«Изменить имя» opens the dialog")
	expect_eq(scene.name_edit.text, "Маша", "the current name is prefilled")
	scene.name_random_button.pressed.emit()
	expect_eq(_suggests, 1, "↻ asks the server for a random name")
	scene.online_events.ev_name_suggested.emit("Ловкая Сова")
	expect_eq(scene.name_edit.text, "Ловкая Сова", "the suggestion fills the field")
	scene.name_edit.text_submitted.emit(scene.name_edit.text)
	expect_eq(_names, ["Ловкая Сова"], "Enter saves the name")
	await _close(scene)


var _lessons: int = 0


func _on_lesson() -> void:
	_lessons += 1


func _open_intro(profile: PlayerProfile) -> Node:
	var scene := await _open(profile)
	_lessons = 0
	scene.online_events.ev_start_lesson.connect(_on_lesson)
	await tree.process_frame
	return scene


func _close_intro(scene: Node) -> void:
	scene.online_events.ev_start_lesson.disconnect(_on_lesson)
	await _close(scene)


func test_first_invitation_defers_the_name_until_after_the_first_visit() -> void:
	var profile := _newcomer()
	var scene := await _open(profile)
	var home: HomeWindow = scene.home_window
	expect(home.first_visit_hint.visible and home.intro.visible, "a newcomer sees the intro")
	expect(not home.tagline.visible, "the intro replaces the tagline")
	expect(not home.lesson_button.is_visible_in_tree(), "the old strip stays hidden")
	expect(not scene.name_dialog.visible, "no name question over the first invitation")
	profile.emit_changed()
	expect(not scene.name_dialog.visible, "profile updates do not bring the question early")
	profile.apply({"visited": true})
	expect(home.intro.visible and not scene._welcome.visible, "after a visit only the inline offer remains")
	expect(scene.name_dialog.visible, "the name is asked once the player is back from the lesson or a game")
	await _close(scene)
	var done := _newcomer()
	done.apply({"lesson_done": true})
	scene = await _open(done)
	expect(scene.name_dialog.visible, "a finished lesson also lets the question through")
	await _close(scene)


func test_spotlight_and_lesson_replay() -> void:
	var profile := _newcomer()
	var scene := await _open_intro(profile)
	expect(scene._welcome.visible and not scene._offer.visible, "only the challenge appears first")
	var skip: Button = scene.get_node("Welcome/Box/SkipSlot/Skip")
	var challenge: FirstIntro = scene._challenge
	expect_eq(challenge.balloon_line.text, "Три короля.\nВеришь?", "her question stands over the cards")
	expect_eq([scene.prompt_delay, scene._prompt_box.get_node("Text").text], [6.0, "Переверни\nлюбую карту"], "the prompt comes after 6 s")
	expect(scene._prompt_box.is_waiting(), "it waits, invisible")
	expect(not skip.is_visible_in_tree() and not scene._offer.visible, "no early skip")
	challenge.backs[2].pressed.emit()
	challenge.backs[0].pressed.emit()
	expect(not skip.is_visible_in_tree() and not scene._offer.visible, "wait for the flip")
	await tree.create_timer(challenge.flip_sec + 0.3).timeout
	expect(challenge.faces[2].visible and not challenge.faces[0].visible, "only the first tap counts")
	expect(scene._offer.visible and skip.is_visible_in_tree() and _lessons == 0, "one flip reveals both buttons")
	var play: Button = scene._offer.get_node("Play")
	expect_eq(play.text, "Поиграй со мной!\nПокажу, как играть\nи блефовать", "Masha's offer is one cloud")
	expect(skip.global_position.x < play.global_position.x and skip.global_position.y > play.get_global_rect().end.y, "the way out lies lower and to the left")
	expect(play.get_global_rect().position.y >= challenge.cards_rect().end.y, "the offer stands under the cards")
	expect(scene.get_viewport_rect().encloses(play.get_global_rect()), "whole on screen")
	skip.pressed.emit()
	profile.apply({"visited": true})
	expect(not scene._welcome.visible and not scene.name_dialog.visible, "declining leaves the tables accessible")
	profile.apply({"completed_games": 1})
	expect(scene.home_window.intro.visible, "offer remains after one game")
	profile.apply({"completed_games": 2})
	expect(not scene.home_window.intro.visible and scene.home_window.tagline.visible, "two completions retire the offer")
	scene.settings_button.pressed.emit()
	scene.settings_dialog.primary_button.pressed.emit()
	expect(_lessons == 1 and not scene.settings_dialog.visible, "settings replay still works")
	await _close_intro(scene)


## The welcome of a guest who signs in after the lobby is open, with short delays.
func _open_welcome(profile: PlayerProfile, question_delay: float, prompt_delay: float) -> Node:
	var scene := await _open_intro(profile)
	expect(not scene._challenge.balloon.is_waiting(), "nothing counts before the welcome shows")
	scene.question_delay = question_delay
	scene.prompt_delay = prompt_delay
	profile.apply({"user_id": "u2", "name": "Хитрый Лис", "named": false})
	return scene


func test_welcome_captions_change_and_move_nothing() -> void:
	var profile := PlayerProfile.new()
	var scene := await _open_welcome(profile, 0.15, 0.7)
	var title: ComicBox = scene._title_box
	var challenge: FirstIntro = scene._challenge
	var question: ComicBox = challenge.balloon
	var prompt: ComicBox = scene._prompt_box
	await tree.process_frame
	await tree.process_frame
	expect(title.modulate.a > 0.0 and question.is_waiting(), "the greeting comes first")
	var title_at := title.get_global_rect()
	var cards_at := challenge.cards_rect()
	await tree.create_timer(0.3).timeout
	expect(question.modulate.a > 0.0 and prompt.is_waiting(), "then the question, the prompt still waits")
	var waiting := prompt._tween
	profile.emit_changed()
	profile.apply({"balance": 1200})
	expect(prompt._tween == waiting and question.modulate.a > 0.0, "profile updates replay nothing")
	await tree.create_timer(0.9).timeout
	expect_eq([title.modulate.a, question.modulate.a, prompt.modulate.a], [1.0, 1.0, 1.0], "a player who waits sees all three")
	expect(prompt.get_global_rect().position.y >= cards_at.end.y - 12.0, "the prompt stands under the cards")
	expect(scene.get_viewport_rect().encloses(prompt.get_global_rect()), "whole on screen")
	challenge.backs[1].pressed.emit()
	await tree.create_timer(title.leave_sec * 0.5).timeout
	expect([title, question, prompt].all(func(box: ComicBox) -> bool: return box.modulate.a > 0.0 and box.modulate.a < 1.0), "all melt away while the card turns")
	await tree.create_timer(challenge.flip_sec + question.pop_sec).timeout
	expect_eq([title.modulate.a, prompt.modulate.a, question.modulate.a, challenge.balloon_line.text], [0.0, 0.0, 1.0, "Ну всё,\nпопалась!"], "the verdict takes the place of the question")
	expect_eq([title.get_global_rect(), challenge.cards_rect()], [title_at, cards_at], "the offer moves nothing")
	await _close_intro(scene)


func test_welcome_tap_before_the_question() -> void:
	var scene := await _open_welcome(PlayerProfile.new(), 0.4, 0.8)
	var challenge: FirstIntro = scene._challenge
	scene._welcome.hide()
	scene._welcome.show()
	expect(challenge.balloon.is_waiting() and scene._prompt_box.is_waiting(), "shown again: the delays count from now")
	await tree.process_frame
	challenge.backs[0].pressed.emit()
	challenge.backs[1].pressed.emit()
	expect_eq(challenge.picked, 0, "the cards answer from the first moment, one of them")
	await tree.create_timer(challenge.flip_sec * 0.8).timeout
	expect_eq(challenge.balloon.modulate.a, 0.0, "the question does not come any more")
	await tree.create_timer(0.7).timeout
	expect_eq([challenge.revealed, challenge.balloon_line.text, challenge.balloon.modulate.a], [true, "Ну всё,\nпопалась!", 1.0], "the verdict")
	expect_eq([scene._prompt_box.modulate.a, scene._backdrop.light()], [0.0, 0.0], "no prompt after a tap, the light at the cards is out")
	scene._welcome.hide()
	scene._welcome.show()
	expect(not scene._prompt_box.is_waiting() and challenge.revealed, "shown again: the opened card stays, no replay")
	await _close_intro(scene)


func test_welcome_left_in_the_middle() -> void:
	var waiting := await _open_welcome(PlayerProfile.new(), 0.1, 0.2)
	await _close_intro(waiting)
	var flipping := await _open_welcome(PlayerProfile.new(), 0.1, 0.2)
	flipping._challenge.backs[1].pressed.emit()
	await _close_intro(flipping)
	await tree.create_timer(0.6).timeout
	expect(not is_instance_valid(waiting) and not is_instance_valid(flipping), "nothing holds or wakes a left lobby")
	expect_eq(_lessons, 0, "no lesson starts by itself")


func test_intro_fixed_faces() -> void:
	var ranks := {}
	for card in FirstIntro.REVEALED_CARDS:
		expect(Cards.rank_of(card) != 11, "no king behind the cards")
		ranks[Cards.rank_of(card)] = true
	expect_eq(ranks.size(), 3, "three different ranks")


func test_intro_lesson_button_starts_the_lesson_at_once() -> void:
	var scene := await _open_intro(_newcomer())
	var intro: FirstIntro = scene.home_window.intro
	expect(intro.action_button.visible and intro.action_button.text == "Обучение", "the lesson button sits under the cards")
	expect_eq(intro.replica.text, "Я Маша.\nУчу играть!", "Masha's invitation")
	expect(intro.replica.visible and not intro.balloon.visible and intro.shade.visible, "a plain line: no box, its own shade")
	var tip: Vector2 = (intro.action_button.get_node("Tail/Edge") as Line2D).points[1]
	expect(tip.x < -20.0 and tip.y < 0.0, "the button is Masha's cloud: its tail points left and up to her")
	var hero: Rect2 = scene.home_window.hero.get_global_rect()
	expect(hero.encloses(intro.replica.get_global_rect()) and hero.encloses(intro.action_button.get_global_rect()), "her line and her cloud fit the art")
	intro.action_button.pressed.emit()
	intro.action_button.pressed.emit()
	expect_eq(_lessons, 1, "the lesson starts once without opening a card")
	expect_eq(intro.picked, -1, "no card was opened")
	await _close_intro(scene)


func test_intro_lesson_button_waits_for_the_flip() -> void:
	var scene := await _open_intro(_newcomer())
	var intro: FirstIntro = scene.home_window.intro
	intro.backs[2].pressed.emit()
	expect(intro.action_button.disabled, "no start while the card turns")
	intro.action_button.pressed.emit()
	expect_eq(_lessons, 0, "a press during the flip starts nothing")
	await tree.create_timer(intro.flip_sec + 0.3).timeout
	expect(not intro.action_button.disabled and intro.action_button.text == "Начать урок", "after the flip: start the lesson")
	intro.action_button.pressed.emit()
	expect_eq(_lessons, 1, "the lesson starts after the flip")
	await _close_intro(scene)


func test_card_intro_opens_one_fixed_card_and_starts_the_lesson_once() -> void:
	var profile := _newcomer()
	var scene := await _open_intro(profile)
	var intro: FirstIntro = scene.home_window.intro
	expect(intro.fan.visible and intro.action_button.visible, "three cards and the lesson button")
	expect_eq(intro.backs.size(), 3, "three cards")
	expect(intro._light.target > 0 and intro._light.tint() == Color.WHITE, "white light invites a tap")
	for back in intro.backs:
		expect(not back.disabled and back.claim_rank == 11, "a real, pressable «К ?» card")
	intro.backs[1].pressed.emit()
	intro.backs[0].pressed.emit()
	expect_eq(intro.picked, 1, "the first tap wins")
	expect_eq(intro._light.target, 0.0, "the cue fades as soon as a card is picked")
	await tree.create_timer(intro.flip_sec + 0.3).timeout
	expect(intro.faces[1].visible and not intro.backs[1].visible, "the chosen card turned over in place")
	expect_eq(intro.faces[1].card, FirstIntro.REVEALED_CARDS[1], "a fixed card, no random swap")
	expect(intro.backs[0].visible and intro.backs[2].visible and not intro.faces[0].visible, "the others stay shut")
	expect_eq(intro.replica.text, "Блеф!\nСтопка моя.", "the bluff line")
	expect(intro.action_button.visible and intro.action_button.text == "Начать урок", "the button now says «Начать урок»")
	profile.emit_changed()
	profile.apply({"balance": 1200})
	expect(intro.revealed and intro.faces[1].visible, "profile updates keep the opened card")
	intro.action_button.pressed.emit()
	intro.action_button.pressed.emit()
	expect_eq(_lessons, 1, "the lesson starts once for repeated presses")
	await _close_intro(scene)


func test_old_lesson_button_and_account_repeat_still_work() -> void:
	var scene := await _open_intro(_newcomer())
	scene.home_window.lesson_button.pressed.emit()
	expect_eq(_lessons, 1, "the old lesson button still starts the lesson")
	scene.account_window.ev_settings.emit()
	scene.settings_dialog.primary_button.pressed.emit()
	expect_eq(_lessons, 2, "«Повторить» from the account still works")
	await _close_intro(scene)


func _quick_profile(named: bool) -> PlayerProfile:
	var profile := _guest()
	profile.apply({"named": named, "lesson_done": true})
	return profile


func test_lesson_quick_starts_directly_when_named_once() -> void:
	var profile := _quick_profile(true)
	var scene := await _open(profile, {"window": "lesson_quick"})
	expect_eq(_finds, [["quick", 4]], "a named player goes straight to a four-seat game")
	expect(not scene.name_dialog.visible, "no name question")
	profile.emit_changed()
	scene.online_events.ev_name_saved.emit("Маша")
	expect_eq(_finds.size(), 1, "it never starts twice")
	await _close(scene)


func test_lesson_quick_asks_name_then_plays_once() -> void:
	var profile := _quick_profile(false)
	var scene := await _open(profile, {"window": "lesson_quick"})
	var dialog: ModalDialog = scene.name_dialog
	expect(dialog.visible and dialog.primary_button.text == "Играть вчетвером", "the name prompt carries the play button")
	expect(_finds.is_empty(), "no game before the name is saved")
	scene.name_edit.text = "Маша"
	dialog.ev_primary.emit()
	scene.online_events.ev_name_failed.emit("Такое имя нельзя")
	expect(_finds.is_empty(), "a refused name starts nothing")
	profile.apply({"named": true, "name": "Маша"})
	expect(_finds.is_empty(), "the profile update alone waits for the open dialog")
	scene.online_events.ev_name_saved.emit("Маша")
	expect_eq(_finds, [["quick", 4]], "the saved name starts the game")
	scene.online_events.ev_name_saved.emit("Маша")
	profile.emit_changed()
	expect_eq(_finds.size(), 1, "once only")
	await _close(scene)


func test_lesson_quick_cancelled_by_closing_the_dialog() -> void:
	var profile := _quick_profile(false)
	var scene := await _open(profile, {"window": "lesson_quick"})
	scene.name_dialog.close()
	account_rename_then_save(scene)
	expect(_finds.is_empty(), "a closed dialog cancels the autoplay, also for a later rename")
	await _close(scene)


func account_rename_then_save(scene: Node) -> void:
	scene.account_window.rename_button.pressed.emit()
	scene.name_edit.text = "Ловкая Сова"
	scene.name_dialog.ev_primary.emit()
	scene.online_events.ev_name_saved.emit("Ловкая Сова")


func test_standalone_lobby_does_not_ask() -> void:
	var scene := await _open(PlayerProfile.new())
	expect(not scene.name_dialog.visible, "no sign-in, no question (F6 run)")
	await _close(scene)
