extends CanvasLayer

const SHAPE_LABELS: PackedStringArray = [
	"Всенаправленный",
	"Конус",
	"Луч",
]

var _session: RadiationSession
var _syncing := false
var _hud_visible := true

var _panels: Array[Control] = []
var _restore_btn: Button
var _metrics_label: Label
var _scene_buttons: Array[Button] = []
var _pause_button: Button
var _reset_button: Button
var _speed_slider: HSlider
var _speed_value_label: Label

# Левая панель — Источник
var _shape_option: OptionButton
var _rate_slider: HSlider
var _rate_label: Label
var _source_speed_slider: HSlider
var _source_speed_label: Label
var _cone_slider: HSlider
var _cone_label: Label
var _beam_slider: HSlider
var _beam_label: Label
var _life_slider: HSlider
var _life_label: Label
var _charge_slider: HSlider
var _charge_label: Label

# Правая панель — Выбранный объект и Дозиметры
var _selected_title: Label
var _selected_info: Label
var _primary_slider: HSlider
var _primary_label: Label
var _secondary_slider: HSlider
var _secondary_label: Label
var _size_slider: HSlider
var _size_label: Label
var _yaw_slider: HSlider
var _yaw_label: Label

var _dosi_count_slider: HSlider
var _dosi_count_label: Label
var _dosi_size_slider: HSlider
var _dosi_size_label: Label
var _dosi_spacing_slider: HSlider
var _dosi_spacing_label: Label
var _apply_dosi_btn: Button

func _ready() -> void:
	_build_ui()
	_apply_theme()
	_connect_controls()
	_bind_session()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_H:
			_toggle_hud()
			get_viewport().set_input_as_handled()

func _bind_session() -> void:
	var parent_node := get_parent()
	if parent_node != null:
		var sim_node := parent_node.get_node_or_null("Simulation")
		if sim_node is RadiationSession:
			bind_session(sim_node as RadiationSession)
			return
	await get_tree().process_frame
	if is_inside_tree() and _session == null and get_parent() != null:
		var sim_node := get_parent().get_node_or_null("Simulation")
		if sim_node is RadiationSession:
			bind_session(sim_node as RadiationSession)

func bind_session(session: RadiationSession) -> void:
	if session == null or _session == session:
		return
	_session = session
	_session.scene_changed.connect(_on_scene_changed)
	_session.objects_changed.connect(_on_objects_changed)
	_session.selection_changed.connect(_on_selection_changed)
	_session.object_changed.connect(_on_object_changed)
	_session.source_changed.connect(_on_source_changed)
	_session.telemetry_changed.connect(_on_telemetry_changed)
	_refresh_all()

func _toggle_hud() -> void:
	_hud_visible = not _hud_visible
	for p in _panels:
		p.visible = _hud_visible
	_restore_btn.visible = not _hud_visible

func _make_panel(a_left: float, a_right: float, a_top: float, a_bottom: float, o_left: float, o_right: float, o_top: float, o_bottom: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.anchor_left = a_left
	panel.anchor_right = a_right
	panel.anchor_top = a_top
	panel.anchor_bottom = a_bottom
	panel.offset_left = o_left
	panel.offset_right = o_right
	panel.offset_top = o_top
	panel.offset_bottom = o_bottom
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	_panels.append(panel)
	return panel

func _make_margin(parent: Control, h_pad: int, v_pad: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", h_pad)
	m.add_theme_constant_override("margin_right", h_pad)
	m.add_theme_constant_override("margin_top", v_pad)
	m.add_theme_constant_override("margin_bottom", v_pad)
	parent.add_child(m)
	return m

func _add_slider_row(parent: VBoxContainer, init_text: String, min_v: float, max_v: float, step_v: float) -> Array:
	var lbl := Label.new()
	lbl.text = init_text
	parent.add_child(lbl)
	var sld := HSlider.new()
	sld.min_value = min_v
	sld.max_value = max_v
	sld.step = step_v
	parent.add_child(sld)
	return [lbl, sld]

func _build_ui() -> void:
	# Кнопка возврата интерфейса при скрытии (для проверки независимости ядра)
	_restore_btn = Button.new()
	_restore_btn.text = "Показать UI [H]"
	_restore_btn.visible = false
	_restore_btn.anchor_left = 1.0
	_restore_btn.anchor_right = 1.0
	_restore_btn.offset_left = -140.0
	_restore_btn.offset_right = -10.0
	_restore_btn.offset_top = 10.0
	_restore_btn.offset_bottom = 42.0
	add_child(_restore_btn)

	# 1. Верхняя панель — название и телеметрия
	var top_bar := _make_panel(0.0, 1.0, 0.0, 0.0, 8.0, -8.0, 8.0, 48.0)
	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	_make_margin(top_bar, 10, 4).add_child(top_hbox)

	var title_label := Label.new()
	title_label.text = "ЛАБОРАТОРИЯ ПОТОКОВ"
	top_hbox.add_child(title_label)

	_metrics_label = Label.new()
	_metrics_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metrics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_metrics_label.text = "Загрузка..."
	top_hbox.add_child(_metrics_label)

	var hide_btn := Button.new()
	hide_btn.text = "Скрыть UI [H]"
	hide_btn.pressed.connect(_toggle_hud)
	top_hbox.add_child(hide_btn)

	# 2. Нижняя панель — сцены, пауза, сброс, скорость
	var bottom_bar := _make_panel(0.0, 1.0, 1.0, 1.0, 8.0, -8.0, -54.0, -8.0)
	var bottom_hbox := HBoxContainer.new()
	bottom_hbox.add_theme_constant_override("separation", 10)
	_make_margin(bottom_bar, 10, 6).add_child(bottom_hbox)

	_scene_buttons.clear()
	for i in 3:
		var btn := Button.new()
		btn.toggle_mode = true
		btn.text = "Сцена %d" % (i + 1)
		bottom_hbox.add_child(btn)
		_scene_buttons.append(btn)

	_pause_button = Button.new()
	_pause_button.toggle_mode = true
	_pause_button.text = "Пауза"
	bottom_hbox.add_child(_pause_button)

	_reset_button = Button.new()
	_reset_button.text = "Сброс"
	bottom_hbox.add_child(_reset_button)

	var speed_lbl := Label.new()
	speed_lbl.text = "Скорость:"
	bottom_hbox.add_child(speed_lbl)

	_speed_slider = HSlider.new()
	_speed_slider.custom_minimum_size = Vector2(120, 0)
	_speed_slider.min_value = 0.1
	_speed_slider.max_value = 2.0
	_speed_slider.step = 0.05
	_speed_slider.value = 1.0
	bottom_hbox.add_child(_speed_slider)

	_speed_value_label = Label.new()
	_speed_value_label.text = "1.00x"
	bottom_hbox.add_child(_speed_value_label)

	# 3. Левая панель — все параметры источника
	var left_panel := _make_panel(0.0, 0.0, 0.0, 1.0, 8.0, 260.0, 56.0, -62.0)
	var left_scroll := ScrollContainer.new()
	left_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_make_margin(left_panel, 10, 10).add_child(left_scroll)

	var left_vbox := VBoxContainer.new()
	left_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vbox.add_theme_constant_override("separation", 5)
	left_scroll.add_child(left_vbox)

	var src_header := Label.new()
	src_header.text = "ИСТОЧНИК ИЗЛУЧЕНИЯ"
	left_vbox.add_child(src_header)

	_shape_option = OptionButton.new()
	for s in SHAPE_LABELS:
		_shape_option.add_item(s)
	left_vbox.add_child(_shape_option)

	var r1 := _add_slider_row(left_vbox, "Поток: 0 /с", 0.0, 2500.0, 10.0)
	_rate_label = r1[0]
	_rate_slider = r1[1]

	var r2 := _add_slider_row(left_vbox, "Скорость частиц: 0.0", 0.1, 30.0, 0.1)
	_source_speed_label = r2[0]
	_source_speed_slider = r2[1]

	var r3 := _add_slider_row(left_vbox, "Угол конуса: 0.0°", 0.25, 89.0, 0.25)
	_cone_label = r3[0]
	_cone_slider = r3[1]

	var r4 := _add_slider_row(left_vbox, "Расходимость луча: 0.0°", 0.05, 8.0, 0.05)
	_beam_label = r4[0]
	_beam_slider = r4[1]

	var r5 := _add_slider_row(left_vbox, "Время жизни (макс): 0.0 с", 0.2, 20.0, 0.1)
	_life_label = r5[0]
	_life_slider = r5[1]

	var r6 := _add_slider_row(left_vbox, "Заряд частиц: 0.0", -4.0, 4.0, 0.2)
	_charge_label = r6[0]
	_charge_slider = r6[1]

	# 4. Правая панель — выбранный объект + генератор ряда дозиметров
	var right_panel := _make_panel(1.0, 1.0, 0.0, 1.0, -268.0, -8.0, 56.0, -62.0)
	var right_scroll := ScrollContainer.new()
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_make_margin(right_panel, 10, 10).add_child(right_scroll)

	var right_vbox := VBoxContainer.new()
	right_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vbox.add_theme_constant_override("separation", 5)
	right_scroll.add_child(right_vbox)

	_selected_title = Label.new()
	_selected_title.text = "ОБЪЕКТ НЕ ВЫБРАН"
	right_vbox.add_child(_selected_title)

	_selected_info = Label.new()
	_selected_info.text = "Кликни по объекту на сцене\n(Shift + тянуть — по высоте)"
	right_vbox.add_child(_selected_info)

	var o1 := _add_slider_row(right_vbox, "Параметр: —", 0.0, 10.0, 0.1)
	_primary_label = o1[0]
	_primary_slider = o1[1]
	_primary_slider.editable = false

	var o2 := _add_slider_row(right_vbox, "Доп. параметр: —", 0.1, 10.0, 0.1)
	_secondary_label = o2[0]
	_secondary_slider = o2[1]
	_secondary_slider.editable = false

	var o3 := _add_slider_row(right_vbox, "Размер / толщина: —", 0.1, 5.0, 0.05)
	_size_label = o3[0]
	_size_slider = o3[1]
	_size_slider.editable = false

	var o4 := _add_slider_row(right_vbox, "Поворот (Yaw): —", -180.0, 180.0, 1.0)
	_yaw_label = o4[0]
	_yaw_slider = o4[1]
	_yaw_slider.editable = false

	var sep := HSeparator.new()
	right_vbox.add_child(sep)

	var dosi_hdr := Label.new()
	dosi_hdr.text = "РЯД ДОЗИМЕТРОВ"
	right_vbox.add_child(dosi_hdr)

	var d1 := _add_slider_row(right_vbox, "Количество: 4", 1.0, 16.0, 1.0)
	_dosi_count_label = d1[0]
	_dosi_count_slider = d1[1]
	_dosi_count_slider.value = 4.0

	var d2 := _add_slider_row(right_vbox, "Диаметр: 0.70", 0.2, 2.0, 0.05)
	_dosi_size_label = d2[0]
	_dosi_size_slider = d2[1]
	_dosi_size_slider.value = 0.7

	var d3 := _add_slider_row(right_vbox, "Шаг между ними: 1.50", 0.4, 4.0, 0.1)
	_dosi_spacing_label = d3[0]
	_dosi_spacing_slider = d3[1]
	_dosi_spacing_slider.value = 1.5

	_apply_dosi_btn = Button.new()
	_apply_dosi_btn.text = "Перестроить дозиметры"
	right_vbox.add_child(_apply_dosi_btn)

func _connect_controls() -> void:
	_restore_btn.pressed.connect(_toggle_hud)
	for i in _scene_buttons.size():
		_scene_buttons[i].pressed.connect(func() -> void:
			if _session != null:
				_session.load_scene(i)
		)
	_pause_button.pressed.connect(func() -> void:
		if _session != null and _session.simulation != null:
			var next_paused := not _session.simulation.paused
			_session.set_paused(next_paused)
			_update_pause_button(next_paused)
	)
	_reset_button.pressed.connect(func() -> void:
		if _session != null:
			_session.reset()
	)
	_speed_slider.value_changed.connect(func(val: float) -> void:
		_speed_value_label.text = "%.2fx" % val
		if not _syncing and _session != null:
			_session.set_speed(val)
	)
	_shape_option.item_selected.connect(func(idx: int) -> void:
		if not _syncing and _session != null:
			_session.set_source({"shape": idx})
	)
	_rate_slider.value_changed.connect(func(val: float) -> void:
		_rate_label.text = "Поток: %d /с" % int(round(val))
		if not _syncing and _session != null:
			_session.set_source({"particles_per_second": val})
	)
	_source_speed_slider.value_changed.connect(func(val: float) -> void:
		_source_speed_label.text = "Скорость частиц: %.1f" % val
		if not _syncing and _session != null:
			_session.set_source({"speed": val})
	)
	_cone_slider.value_changed.connect(func(val: float) -> void:
		_cone_label.text = "Угол конуса: %.1f°" % val
		if not _syncing and _session != null:
			_session.set_source({"half_angle_degrees": val})
	)
	_beam_slider.value_changed.connect(func(val: float) -> void:
		_beam_label.text = "Расходимость луча: %.2f°" % val
		if not _syncing and _session != null:
			_session.set_source({"beam_half_angle_degrees": val})
	)
	_life_slider.value_changed.connect(func(val: float) -> void:
		_life_label.text = "Время жизни: %.1f с" % val
		if not _syncing and _session != null:
			_session.set_source({"min_lifetime": maxf(0.1, val * 0.6), "max_lifetime": val})
	)
	_charge_slider.value_changed.connect(func(val: float) -> void:
		_charge_label.text = "Заряд частиц: %.1f" % val
		if not _syncing and _session != null:
			_session.set_source({"charge": val})
	)

	_primary_slider.value_changed.connect(func(val: float) -> void:
		if _syncing or _session == null or _session.selected_id == &"":
			return
		var st := _session.object_state(_session.selected_id)
		if st.has("density"):
			_session.set_object(_session.selected_id, {"density": val})
		elif st.has("strength"):
			_session.set_object(_session.selected_id, {"strength": val})
		elif st.has("drag"):
			_session.set_object(_session.selected_id, {"drag": val})
		elif st.has("threshold"):
			_session.set_object(_session.selected_id, {"threshold": val})
		elif st.has("saturation"):
			_session.set_object(_session.selected_id, {"saturation": val})
	)

	_secondary_slider.value_changed.connect(func(val: float) -> void:
		if _syncing or _session == null or _session.selected_id == &"":
			return
		var st := _session.object_state(_session.selected_id)
		if st.has("mass_attenuation"):
			_session.set_object(_session.selected_id, {"mass_attenuation": val})
		elif st.has("radius"):
			_session.set_object(_session.selected_id, {"radius": val})
	)

	_size_slider.value_changed.connect(func(val: float) -> void:
		if _syncing or _session == null or _session.selected_id == &"":
			return
		var st := _session.object_state(_session.selected_id)
		if st.is_empty():
			return
		var sz: Vector3 = st.get("size", Vector3.ONE)
		if String(st.get("model", "")) == "dosimeter":
			_session.set_object(_session.selected_id, {"size": Vector3.ONE * val})
		else:
			_session.set_object(_session.selected_id, {"size": Vector3(val, sz.y, sz.z)})
	)

	_yaw_slider.value_changed.connect(func(val: float) -> void:
		if _syncing or _session == null or _session.selected_id == &"":
			return
		_session.set_object(_session.selected_id, {"yaw": deg_to_rad(val)})
	)

	_dosi_count_slider.value_changed.connect(func(val: float) -> void:
		_dosi_count_label.text = "Количество: %d" % int(round(val))
	)
	_dosi_size_slider.value_changed.connect(func(val: float) -> void:
		_dosi_size_label.text = "Диаметр: %.2f" % val
	)
	_dosi_spacing_slider.value_changed.connect(func(val: float) -> void:
		_dosi_spacing_label.text = "Шаг между ними: %.2f" % val
	)
	_apply_dosi_btn.pressed.connect(func() -> void:
		if _session != null:
			_session.set_dosimeter_layout(
				int(round(_dosi_count_slider.value)),
				_dosi_size_slider.value,
				_dosi_spacing_slider.value,
				Vector3(3.0, 0.9, 0.0)
			)
	)

func _refresh_all() -> void:
	if _session == null or _session.simulation == null:
		return
	_sync_scene_buttons(_session.current_scene)
	_sync_source_ui()
	_sync_selected_ui()
	_on_telemetry_changed(_session.telemetry())

func _on_scene_changed(index: int) -> void:
	_sync_scene_buttons(index)
	_sync_source_ui()
	_sync_selected_ui()

func _on_objects_changed() -> void:
	_sync_selected_ui()

func _on_selection_changed(_id: StringName) -> void:
	_sync_selected_ui()

func _on_object_changed(id: StringName) -> void:
	if _session != null and id == _session.selected_id:
		_sync_selected_ui()

func _on_source_changed() -> void:
	_sync_source_ui()

func _on_telemetry_changed(snapshot: Dictionary) -> void:
	var fps := int(snapshot.get("fps", 0))
	var particles := int(snapshot.get("active_particles", 0))
	var objs := int(snapshot.get("objects", 0))
	var cpu_ms := float(snapshot.get("render_cpu_ms", 0.0))
	var gpu_ok := bool(snapshot.get("render_timing_available", false))
	var gpu_ms := float(snapshot.get("render_gpu_ms", -1.0))
	var gpu_str := "%.1f мс" % gpu_ms if gpu_ok and gpu_ms >= 0.0 else "н/д"
	_metrics_label.text = "FPS: %d  |  CPU: %.1f мс  |  GPU: %s  |  Частицы: %d  |  Объекты: %d" % [
		fps, cpu_ms, gpu_str, particles, objs
	]
	_update_pause_button(bool(snapshot.get("paused", false)))
	if _session != null and _session.selected_id != &"":
		_sync_selected_ui()

func _update_pause_button(paused_state: bool) -> void:
	_pause_button.button_pressed = paused_state
	_pause_button.text = "Продолжить" if paused_state else "Пауза"

func _sync_scene_buttons(active_idx: int) -> void:
	for i in _scene_buttons.size():
		_scene_buttons[i].button_pressed = (i == active_idx)
		if i < RadiationSession.SCENES.size():
			_scene_buttons[i].text = "%d. %s" % [i + 1, RadiationSession.SCENES[i]]

func _sync_source_ui() -> void:
	if _session == null or _session.simulation == null:
		return
	var st := _session.source_state()
	_syncing = true
	_shape_option.select(clampi(int(st.get("shape", 0)), 0, _shape_option.item_count - 1))
	var rate := float(st.get("particles_per_second", 0.0))
	_rate_slider.value = rate
	_rate_label.text = "Поток: %d /с" % int(round(rate))
	var spd := float(st.get("speed", 0.0))
	_source_speed_slider.value = spd
	_source_speed_label.text = "Скорость частиц: %.1f" % spd
	var cone := float(st.get("half_angle_degrees", 20.0))
	_cone_slider.value = cone
	_cone_label.text = "Угол конуса: %.1f°" % cone
	var beam := float(st.get("beam_half_angle_degrees", 1.0))
	_beam_slider.value = beam
	_beam_label.text = "Расходимость луча: %.2f°" % beam
	var max_l := float(st.get("max_lifetime", 2.0))
	_life_slider.value = max_l
	_life_label.text = "Время жизни: %.1f с" % max_l
	var chg := float(st.get("charge", 1.0))
	_charge_slider.value = chg
	_charge_label.text = "Заряд частиц: %.1f" % chg
	_speed_slider.value = float(_session.simulation.time_scale)
	_speed_value_label.text = "%.2fx" % _speed_slider.value
	_syncing = false

func _sync_selected_ui() -> void:
	if _session == null or _session.simulation == null:
		return
	_syncing = true
	var sel_id := _session.selected_id
	if sel_id == &"":
		_selected_title.text = "ОБЪЕКТ НЕ ВЫБРАН"
		_selected_info.text = "Кликни по объекту на сцене\n(Shift + тянуть — по высоте)"
		_primary_slider.editable = false
		_secondary_slider.editable = false
		_size_slider.editable = false
		_yaw_slider.editable = false
		_primary_label.text = "Параметр: —"
		_secondary_label.text = "Доп. параметр: —"
		_size_label.text = "Размер / толщина: —"
		_yaw_label.text = "Поворот (Yaw): —"
		_syncing = false
		return

	var st := _session.object_state(sel_id)
	if st.is_empty():
		_syncing = false
		return

	var model_name := String(st.get("model", sel_id))
	_selected_title.text = "%s (%s)" % [String(sel_id), model_name]

	var info_lines: PackedStringArray = []
	if st.has("dose"):
		info_lines.append("Накопленная доза: %.1f" % float(st["dose"]))
	if st.has("hits"):
		info_lines.append("Попаданий: %d" % int(st["hits"]))
	if st.has("active"):
		info_lines.append("Вторичная эмиссия: %s" % ("АКТИВНА" if bool(st["active"]) else "Ожидание порога"))
	if info_lines.is_empty():
		info_lines.append("Модель: %s" % model_name)
	_selected_info.text = "\n".join(info_lines)

	var sz: Vector3 = st.get("size", Vector3.ONE)
	_size_slider.editable = true
	_size_slider.value = sz.x
	_size_label.text = "Размер / толщина: %.2f" % sz.x

	var deg := rad_to_deg(float(st.get("yaw", 0.0)))
	_yaw_slider.editable = true
	_yaw_slider.value = deg
	_yaw_label.text = "Поворот (Yaw): %d°" % int(round(deg))

	_secondary_slider.editable = false
	_secondary_label.text = "Доп. параметр: —"

	if st.has("density"):
		_primary_slider.editable = true
		_primary_slider.min_value = 0.0
		_primary_slider.max_value = 10.0
		_primary_slider.step = 0.1
		var d := float(st["density"])
		_primary_slider.value = d
		_primary_label.text = "Плотность: %.1f" % d
		_secondary_slider.editable = true
		_secondary_slider.min_value = 0.0
		_secondary_slider.max_value = 10.0
		_secondary_slider.step = 0.1
		var mu := float(st.get("mass_attenuation", 0.9))
		_secondary_slider.value = mu
		_secondary_label.text = "Коэф. ослабления μ: %.1f" % mu
	elif st.has("strength"):
		_primary_slider.editable = true
		_primary_slider.min_value = -12.0
		_primary_slider.max_value = 12.0
		_primary_slider.step = 0.2
		var s := float(st["strength"])
		_primary_slider.value = s
		_primary_label.text = "Сила магнита: %.1f" % s
		_secondary_slider.editable = true
		_secondary_slider.min_value = 0.5
		_secondary_slider.max_value = 10.0
		_secondary_slider.step = 0.1
		var rad := float(st.get("radius", 2.0))
		_secondary_slider.value = rad
		_secondary_label.text = "Радиус поля: %.1f" % rad
	elif st.has("drag"):
		_primary_slider.editable = true
		_primary_slider.min_value = 0.0
		_primary_slider.max_value = 15.0
		_primary_slider.step = 0.1
		var g := float(st["drag"])
		_primary_slider.value = g
		_primary_label.text = "Замедление в газе: %.1f" % g
	elif st.has("threshold"):
		_primary_slider.editable = true
		_primary_slider.min_value = 5.0
		_primary_slider.max_value = 200.0
		_primary_slider.step = 1.0
		var th := float(st["threshold"])
		_primary_slider.value = th
		_primary_label.text = "Порог эмиссии: %.0f" % th
	elif st.has("saturation"):
		_primary_slider.editable = true
		_primary_slider.min_value = 10.0
		_primary_slider.max_value = 500.0
		_primary_slider.step = 5.0
		var sat := float(st["saturation"])
		_primary_slider.value = sat
		_primary_label.text = "Шкала насыщения: %.0f" % sat
	else:
		_primary_slider.editable = false
		_primary_label.text = "Спец. параметр: —"

	_syncing = false

func _apply_theme() -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.055, 0.095, 0.12, 0.88)
	panel.border_color = Color(0.25, 0.58, 0.72, 0.55)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(6)

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.09, 0.16, 0.20, 0.92)
	btn_norm.border_color = Color(0.28, 0.55, 0.68, 0.45)
	btn_norm.set_border_width_all(1)
	btn_norm.set_corner_radius_all(4)

	var btn_act := StyleBoxFlat.new()
	btn_act.bg_color = Color(0.14, 0.42, 0.54, 0.95)
	btn_act.border_color = Color(0.39, 0.95, 1.0, 0.9)
	btn_act.set_border_width_all(1)
	btn_act.set_corner_radius_all(4)

	var ui_theme := Theme.new()
	ui_theme.set_stylebox("panel", "PanelContainer", panel)
	ui_theme.set_stylebox("normal", "Button", btn_norm)
	ui_theme.set_stylebox("hover", "Button", btn_act)
	ui_theme.set_stylebox("pressed", "Button", btn_act)
	ui_theme.set_color("font_color", "Label", Color(0.90, 0.95, 0.98, 1.0))
	ui_theme.set_color("font_color", "Button", Color(0.92, 0.97, 1.0, 1.0))
	ui_theme.set_color("font_pressed_color", "Button", Color(0.39, 0.95, 1.0, 1.0))

	for child in get_children():
		if child is Control:
			child.theme = ui_theme
