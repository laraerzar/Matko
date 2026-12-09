extends SceneTree

# zagon: godot --headless --path . --script res://Scenes/krozenje_nihanje/tests/test_answer_panel.gd
const AnswerPanel = preload("res://Scenes/krozenje_nihanje/answer_panel.gd")

func _init() -> void:
	assert(AnswerPanel.parse("2,01") == 2.01)
	assert(AnswerPanel.parse(" 7.5e3 ") == 7500.0)
	assert(AnswerPanel.parse("1 000") == 1000.0)
	assert(AnswerPanel.parse("abc") == null)
	assert(AnswerPanel.parse("") == null)
	assert(AnswerPanel.is_close(2.03, 2.006, 0.02))
	assert(not AnswerPanel.is_close(2.10, 2.006, 0.02))
	assert(AnswerPanel.is_close(-9.9, -10.0, 0.02))
	assert(AnswerPanel.is_close(0.0, 0.0, 0.02))
	# majhne vrednosti: 10-krat napačna kapaciteta ne sme biti pravilna
	assert(not AnswerPanel.is_close(6.9e-11, 6.9e-12, 0.02))
	assert(AnswerPanel.is_close(1.03e-17, 1.04e-17, 0.02))
	# rezultat kalkulatorja v polju za odgovor
	assert(AnswerPanel.format_result(4.905) == "4,905")
	assert(AnswerPanel.format_result(8.849999999999999e-12) == "8,85e-12")
	assert(AnswerPanel.format_result(2.0) == "2")
	assert(AnswerPanel.format_result(-0.0012345678) == "-0,00123457")
	assert(AnswerPanel.format_result(0.0) == "0")
	for v in [4.905, 8.85e-12, 1.0e-17, 6.0e24, -9.81, 123456.7]:
		assert(AnswerPanel.is_close(AnswerPanel.parse(AnswerPanel.format_result(v)), v, 1e-5))
	print("test_answer_panel: OK")
	quit()
