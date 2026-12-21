extends CharacterBody3D

const SPEED := 5.0
const RUN_SPEED := 8.0
const JUMP_VELOCITY := 5.0
const MOUSE_SENS := 0.004
const TOUCH_SENS := 0.006

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var camera_yaw := 0.0
var camera_pitch := -0.18
var move_touch_id := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var look_touch_id := -1
var last_look_pos := Vector2.ZERO
var joystick_center := Vector2(125, 590)
var joystick_radius := 75.0

var camera_pivot: Node3D
var camera: Camera3D
var joystick_draw: Control

func _ready() -> void:
    _make_character()
    _make_camera()
    _make_joystick()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _make_character() -> void:
    var mesh := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()
    capsule.radius = 0.42
    capsule.height = 1.8
    mesh.mesh = capsule
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.82, 0.66, 0.48)
    mesh.material_override = material
    mesh.position.y = 0.9
    add_child(mesh)

    var collision := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()
    shape.radius = 0.42
    shape.height = 1.8
    collision.shape = shape
    collision.position.y = 0.9
    add_child(collision)

func _make_camera() -> void:
    camera_pivot = Node3D.new()
    camera_pivot.position.y = 1.45
    add_child(camera_pivot)
    camera = Camera3D.new()
    camera.position = Vector3(0, 1.0, 5.5)
    camera.current = true
    camera_pivot.add_child(camera)
    _update_camera()

func _make_joystick() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    joystick_draw = Control.new()
    joystick_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    joystick_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_draw.draw.connect(_draw_joystick)
    layer.add_child(joystick_draw)

func _draw_joystick() -> void:
    var center := joystick_center
    joystick_draw.draw_circle(center, joystick_radius, Color(0.05,0.05,0.05,0.30))
    joystick_draw.draw_arc(center, joystick_radius, 0, TAU, 48, Color(1,1,1,0.5), 3.0)
    var knob := center + move_vector * joystick_radius
    joystick_draw.draw_circle(knob, 31, Color(0.95,0.58,0.12,0.8))

func _physics_process(delta: float) -> void:
    if not is_on_floor():
        velocity.y -= gravity * delta
    if Input.is_action_just_pressed("pular") and is_on_floor():
        velocity.y = JUMP_VELOCITY

    var input_vector := Vector2.ZERO
    input_vector.x = Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
    input_vector.y = Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    if move_vector.length() > 0.08:
        input_vector = move_vector
    input_vector = input_vector.limit_length(1.0)

    var basis := camera_pivot.global_transform.basis
    var forward := -basis.z
    var right := basis.x
    forward.y = 0
    right.y = 0
    forward = forward.normalized()
    right = right.normalized()
    var direction := (right * input_vector.x + forward * -input_vector.y).normalized()

    var speed := RUN_SPEED if Input.is_action_pressed("correr") else SPEED
    if direction:
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        var target_yaw := atan2(-direction.x, -direction.z)
        rotation.y = lerp_angle(rotation.y, target_yaw, 8.0 * delta)
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED * 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0, SPEED * 5.0 * delta)

    move_and_slide()
    joystick_draw.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x < get_viewport().get_visible_rect().size.x * 0.48 and event.position.y > 300 and move_touch_id == -1:
                move_touch_id = event.index
                move_origin = joystick_center
                _update_move_touch(event.position)
            elif event.position.x >= get_viewport().get_visible_rect().size.x * 0.48 and look_touch_id == -1:
                look_touch_id = event.index
                last_look_pos = event.position
        else:
            if event.index == move_touch_id:
                move_touch_id = -1
                move_vector = Vector2.ZERO
            if event.index == look_touch_id:
                look_touch_id = -1
    elif event is InputEventScreenDrag:
        if event.index == move_touch_id:
            _update_move_touch(event.position)
        elif event.index == look_touch_id:
            var delta := event.position - last_look_pos
            camera_yaw -= delta.x * TOUCH_SENS
            camera_pitch = clamp(camera_pitch - delta.y * TOUCH_SENS, -0.85, 0.25)
            last_look_pos = event.position
            _update_camera()
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        camera_yaw -= event.relative.x * MOUSE_SENS
        camera_pitch = clamp(camera_pitch - event.relative.y * MOUSE_SENS, -0.85, 0.25)
        _update_camera()

func _update_move_touch(pos: Vector2) -> void:
    move_vector = ((pos - joystick_center) / joystick_radius).limit_length(1.0)
    joystick_draw.queue_redraw()

func _update_camera() -> void:
    camera_pivot.rotation = Vector3(camera_pitch, camera_yaw, 0)