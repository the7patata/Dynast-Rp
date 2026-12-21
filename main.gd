extends Node3D

const PLAYER_SCRIPT = preload("res://scripts/player.gd")
const SAVE_PATH := "user://dynast_economia.cfg"

var saldo := 2500
var inventario: Dictionary = {}
var precos: Dictionary = {
    "agua": 25,
    "lanche": 60,
    "camiseta": 180,
    "calca": 240,
    "tenis": 350,
    "corrente": 500
}
var nomes_itens: Dictionary = {
    "agua": "Água mineral",
    "lanche": "Lanche",
    "camiseta": "Camiseta urbana",
    "calca": "Calça street",
    "tenis": "Tênis casual",
    "corrente": "Corrente dourada"
}
var saldo_label: Label
var economy_panel: PanelContainer
var economy_content: VBoxContainer
var toast_label: Label
var admin_panel: PanelContainer
var loja_aberta := false
var work_timer: Timer

func _ready() -> void:
    _load_economy()
    _setup_environment()
    _build_classic_city_map()
    _add_classic_city_landmarks()
    _add_shop_locations()
    _spawn_player()
    _create_hud()

func _setup_environment() -> void:
    var world := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = Sky.new()
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.72, 0.78, 0.88)
    env.ambient_light_energy = 0.8
    world.environment = env
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -28, 0)
    sun.light_energy = 1.15
    add_child(sun)

func _mat(color: Color) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color
    return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, name: String = "Building") -> void:
    var body := StaticBody3D.new()
    body.name = name
    body.position = pos
    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    mesh.mesh = box
    mesh.material_override = _mat(color)
    body.add_child(mesh)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    parent.add_child(body)

func _build_city_block() -> void:
    # Piso/base da primeira área de teste
    _box(self, Vector3(0, -0.25, 0), Vector3(90, 0.5, 90), Color(0.22, 0.25, 0.24), "Terreno")
    # Ruas e calçadas simples
    _box(self, Vector3(0, 0.02, 0), Vector3(16, 0.04, 90), Color(0.12, 0.12, 0.13), "Rua principal")
    _box(self, Vector3(0, 0.05, 0), Vector3(0.25, 0.06, 90), Color(0.9, 0.78, 0.35), "Faixa central")
    _box(self, Vector3(-10, 0.08, 0), Vector3(3, 0.16, 90), Color(0.55, 0.55, 0.52), "Calcada esquerda")
    _box(self, Vector3(10, 0.08, 0), Vector3(3, 0.16, 90), Color(0.55, 0.55, 0.52), "Calcada direita")

    # Construções provisórias para testar escala, colisão e circulação
    var colors := [Color(0.72,0.61,0.49), Color(0.62,0.67,0.7), Color(0.72,0.72,0.62), Color(0.56,0.59,0.62)]
    var positions := [
        Vector3(-22, 3, -22), Vector3(-22, 4, 0), Vector3(-22, 3, 22),
        Vector3(22, 4, -22), Vector3(22, 3, 0), Vector3(22, 5, 22),
        Vector3(-35, 4, -8), Vector3(35, 4, 10)
    ]
    for i in range(positions.size()):
        var p: Vector3 = positions[i]
        var h := 6.0 + float(i % 3) * 2.0
        _box(self, Vector3(p.x, h / 2.0, p.z), Vector3(10, h, 12), colors[i % colors.size()], "Predio de teste %d" % (i + 1))

    # Ponto de referência visual
    _box(self, Vector3(0, 1.4, -34), Vector3(8, 2.8, 0.5), Color(0.08,0.08,0.09), "Placa Dynast")
    _box(self, Vector3(0, 1.45, -33.72), Vector3(7.4, 2.1, 0.08), Color(0.9,0.48,0.08), "Painel da placa")


func _add_city_details() -> void:
    # Fachadas com janelas: geometria original e provisoria para o primeiro prototipo.
    var window_mat := _mat(Color(0.18, 0.38, 0.52))
    var trim_mat := _mat(Color(0.12, 0.12, 0.13))
    var building_positions := [Vector3(-22, 0, -22), Vector3(-22, 0, 0), Vector3(-22, 0, 22), Vector3(22, 0, -22), Vector3(22, 0, 0), Vector3(22, 0, 22), Vector3(-35, 0, -8), Vector3(35, 0, 10)]
    for i in range(building_positions.size()):
        var origin: Vector3 = building_positions[i]
        var height := 6.0 + float(i % 3) * 2.0
        for floor_index in range(1, int(height / 2.0) + 1):
            for side in [-1.0, 1.0]:
                var pane := MeshInstance3D.new()
                var pane_mesh := BoxMesh.new()
                pane_mesh.size = Vector3(1.35, 1.0, 0.08)
                pane.mesh = pane_mesh
                pane.material_override = window_mat
                pane.position = Vector3(origin.x + side * 2.1, floor_index * 1.8, origin.z - 6.06)
                add_child(pane)
                var frame := MeshInstance3D.new()
                var frame_mesh := BoxMesh.new()
                frame_mesh.size = Vector3(1.5, 1.12, 0.1)
                frame.mesh = frame_mesh
                frame.material_override = trim_mat
                frame.position = pane.position + Vector3(0, 0, -0.05)
                add_child(frame)

    # Postes de iluminacao ao longo da avenida.
    for z in range(-36, 40, 18):
        var pole := MeshInstance3D.new()
        var pole_mesh := CylinderMesh.new()
        pole_mesh.top_radius = 0.07
        pole_mesh.bottom_radius = 0.11
        pole_mesh.height = 5.0
        pole.mesh = pole_mesh
        pole.material_override = _mat(Color(0.16, 0.17, 0.18))
        pole.position = Vector3(-11.2, 2.5, float(z))
        add_child(pole)
        var arm := MeshInstance3D.new()
        var arm_mesh := BoxMesh.new()
        arm_mesh.size = Vector3(1.0, 0.09, 0.09)
        arm.mesh = arm_mesh
        arm.material_override = pole.material_override
        arm.position = Vector3(-10.75, 4.85, float(z))
        add_child(arm)
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(-10.25, 4.65, float(z))
        lamp.light_color = Color(1.0, 0.78, 0.48)
        lamp.light_energy = 0.45
        lamp.omni_range = 7.0
        add_child(lamp)

    # Arvores simples para dar escala a calcada.
    for z in [-28.0, -10.0, 8.0, 26.0]:
        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()
        trunk_mesh.top_radius = 0.18
        trunk_mesh.bottom_radius = 0.24
        trunk_mesh.height = 1.8
        trunk.mesh = trunk_mesh
        trunk.material_override = _mat(Color(0.28, 0.17, 0.1))
        trunk.position = Vector3(11.2, 0.9, z)
        add_child(trunk)
        var crown := MeshInstance3D.new()
        var crown_mesh := SphereMesh.new()
        crown_mesh.radius = 1.15
        crown_mesh.height = 2.0
        crown.mesh = crown_mesh
        crown.material_override = _mat(Color(0.13, 0.34, 0.18))
        crown.position = Vector3(11.2, 2.35, z)
        add_child(crown)


func _build_classic_city_map() -> void:
    # Mapa urbano amplo, inspirado na leitura de bairros do RP clássico.
    # Geometria provisória original: não utiliza arquivos ou assets proprietários.
    _box(self, Vector3(0, -0.35, 0), Vector3(280, 0.7, 280), Color(0.25, 0.29, 0.25), "Terreno geral")

    # Malha principal de avenidas e ruas, com calçadas dos dois lados.
    for axis in [-100.0, -50.0, 0.0, 50.0, 100.0]:
        _box(self, Vector3(axis, 0.025, 0), Vector3(13, 0.05, 260), Color(0.105, 0.11, 0.12), "Avenida norte sul")
        _box(self, Vector3(0, 0.03, axis), Vector3(260, 0.06, 13), Color(0.105, 0.11, 0.12), "Avenida leste oeste")
        for side in [-1.0, 1.0]:
            _box(self, Vector3(axis + side * 8.2, 0.12, 0), Vector3(2.8, 0.24, 260), Color(0.53, 0.52, 0.48), "Calcada avenida")
            _box(self, Vector3(0, 0.12, axis + side * 8.2), Vector3(260, 0.24, 2.8), Color(0.53, 0.52, 0.48), "Calcada avenida")
        # Faixa central interrompida em pequenos segmentos.
        for z in range(-124, 126, 18):
            _box(self, Vector3(axis, 0.07, float(z)), Vector3(0.22, 0.025, 7), Color(0.88, 0.78, 0.48), "Faixa viaria")
        for x in range(-124, 126, 18):
            _box(self, Vector3(float(x), 0.075, axis), Vector3(7, 0.025, 0.22), Color(0.88, 0.78, 0.48), "Faixa viaria")

    # Quadras com construcoes de alturas variadas. O centro fica livre para a praca.
    var block_centers := [-75.0, -25.0, 25.0, 75.0]
    var palette := [Color(0.66,0.57,0.47), Color(0.56,0.61,0.64), Color(0.72,0.69,0.59), Color(0.48,0.51,0.54), Color(0.70,0.60,0.52)]
    var building_id := 0
    for x in block_centers:
        for z in block_centers:
            if abs(x) < 30.0 and abs(z) < 30.0:
                continue
            building_id += 1
            var h1 := 7.0 + float(building_id % 4) * 2.3
            var h2 := 5.5 + float(building_id % 3) * 1.8
            _make_city_building(Vector3(x - 9, 0, z), Vector3(13, h1, 17), palette[building_id % palette.size()], "Edificio urbano %d" % building_id)
            _make_city_building(Vector3(x + 10, 0, z + 7), Vector3(12, h2, 13), palette[(building_id + 2) % palette.size()], "Predio residencial %d" % building_id)

    # Praca central e pequeno largo de convivio.
    _box(self, Vector3(0, 0.10, 0), Vector3(31, 0.2, 31), Color(0.47, 0.48, 0.42), "Praca central")
    _box(self, Vector3(0, 0.23, 0), Vector3(10, 0.12, 10), Color(0.62, 0.58, 0.48), "Calcadao praca")
    for x in [-11.0, 11.0]:
        for z in [-11.0, 11.0]:
            _add_tree(Vector3(x, 0, z))

    # Bairro de morro/comunidade: ruas inclinadas representadas por patamares e casas compactas.
    for tier in range(4):
        var y := 1.0 + float(tier) * 2.0
        var hx := -82.0 + float(tier) * 5.0
        var hz := 70.0 - float(tier) * 5.0
        _box(self, Vector3(hx, y - 0.5, hz), Vector3(42, 1.0, 35), Color(0.31, 0.34, 0.29), "Patamar morro")
        for house in range(4):
            var px := hx - 15.0 + float(house) * 10.0
            var pz := hz - 8.0 + float((house + tier) % 2) * 12.0
            _make_city_building(Vector3(px, y, pz), Vector3(7, 4.0, 7), [Color(0.72,0.55,0.38), Color(0.56,0.65,0.55), Color(0.67,0.63,0.48)][house % 3], "Casa comunidade")

    # Orla e faixa de areia na borda sul do mapa.
    _box(self, Vector3(0, 0.015, 127), Vector3(270, 0.08, 22), Color(0.78, 0.69, 0.48), "Areia da orla")
    _box(self, Vector3(0, -0.05, 143), Vector3(280, 0.12, 12), Color(0.12, 0.34, 0.48), "Agua costeira")
    _box(self, Vector3(0, 0.12, 113), Vector3(260, 0.2, 5), Color(0.42, 0.43, 0.4), "Calcadao da orla")

    # Estacionamento e terminal rodoviario como ponto de chegada/servicos.
    _box(self, Vector3(0, 0.08, -119), Vector3(38, 0.16, 19), Color(0.16, 0.17, 0.18), "Patio terminal")
    _make_city_building(Vector3(0, 0, -124), Vector3(29, 7, 12), Color(0.62,0.63,0.61), "Terminal rodoviario")

func _make_city_building(center: Vector3, size: Vector3, color: Color, label: String) -> void:
    _box(self, Vector3(center.x, center.y + size.y * 0.5, center.z), size, color, label)
    # Faixas de janelas frontais para dar leitura de predios de cidade.
    var floors := max(1, int(size.y / 2.4))
    for floor_index in range(floors):
        var pane := MeshInstance3D.new()
        var pane_mesh := BoxMesh.new()
        pane_mesh.size = Vector3(max(1.0, size.x * 0.17), 0.85, 0.08)
        pane.mesh = pane_mesh
        pane.material_override = _mat(Color(0.17, 0.34, 0.44))
        pane.position = Vector3(center.x, center.y + 1.4 + float(floor_index) * 2.1, center.z - size.z * 0.5 - 0.045)
        add_child(pane)

func _add_tree(pos: Vector3) -> void:
    var trunk := MeshInstance3D.new()
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.16
    trunk_mesh.bottom_radius = 0.22
    trunk_mesh.height = 2.2
    trunk.mesh = trunk_mesh
    trunk.material_override = _mat(Color(0.29, 0.18, 0.11))
    trunk.position = pos + Vector3(0, 1.1, 0)
    add_child(trunk)
    var crown := MeshInstance3D.new()
    var crown_mesh := SphereMesh.new()
    crown_mesh.radius = 1.25
    crown_mesh.height = 2.1
    crown.mesh = crown_mesh
    crown.material_override = _mat(Color(0.12, 0.31, 0.17))
    crown.position = pos + Vector3(0, 2.7, 0)
    add_child(crown)

func _add_classic_city_landmarks() -> void:
    _add_map_sign("CENTRO", Vector3(0, 0, -27))
    _add_map_sign("COMERCIO", Vector3(-75, 0, -28))
    _add_map_sign("BAIRRO RESIDENCIAL", Vector3(75, 0, -28))
    _add_map_sign("COMUNIDADE", Vector3(-82, 8, 48))
    _add_map_sign("ORLA", Vector3(0, 0, 105))
    _add_map_sign("TERMINAL", Vector3(0, 0, -105))
    # Postes distribuídos nas avenidas principais.
    for z in range(-100, 101, 40):
        var pole := MeshInstance3D.new()
        var pole_mesh := CylinderMesh.new()
        pole_mesh.top_radius = 0.08
        pole_mesh.bottom_radius = 0.12
        pole_mesh.height = 5.5
        pole.mesh = pole_mesh
        pole.material_override = _mat(Color(0.15, 0.16, 0.17))
        pole.position = Vector3(-9.8, 2.75, float(z))
        add_child(pole)

func _add_map_sign(text_value: String, pos: Vector3) -> void:
    var sign := Label3D.new()
    sign.text = text_value
    sign.position = pos + Vector3(0, 3.2, 0)
    sign.font_size = 48
    sign.outline_size = 8
    sign.modulate = Color(1.0, 0.72, 0.2)
    sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    add_child(sign)

func _spawn_player() -> void:
    var player := CharacterBody3D.new()
    player.name = "Jogador"
    player.set_script(PLAYER_SCRIPT)
    player.position = Vector3(0, 1.2, 18)
    add_child(player)

func _add_shop_locations() -> void:
    # Quiosques provisórios que marcam os pontos comerciais na cidade.
    _box(self, Vector3(-18.0, 1.0, 12.0), Vector3(2.8, 2.0, 2.2), Color(0.10, 0.10, 0.11), "Loja Dynast")
    _box(self, Vector3(-18.0, 2.1, 10.86), Vector3(2.6, 0.42, 0.08), Color(1.0, 0.52, 0.06), "Letreiro Loja")
    _box(self, Vector3(18.0, 1.0, 12.0), Vector3(2.8, 2.0, 2.2), Color(0.10, 0.10, 0.11), "Banco Dynast")
    _box(self, Vector3(18.0, 2.1, 10.86), Vector3(2.6, 0.42, 0.08), Color(0.95, 0.72, 0.16), "Letreiro Banco")

func _create_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "HUD"
    add_child(layer)

    var title := Label.new()
    title.text = "DYNAST RP  |  SERVIDOR 01"
    title.position = Vector2(24, 18)
    title.add_theme_font_size_override("font_size", 25)
    title.add_theme_color_override("font_color", Color(1, 0.72, 0.2))
    layer.add_child(title)

    var hint := Label.new()
    hint.text = "SUA HISTÓRIA. SUA CIDADE.  |  Joystick: mover • Lado direito: câmera"
    hint.position = Vector2(24, 54)
    hint.add_theme_font_size_override("font_size", 15)
    hint.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(hint)

    saldo_label = Label.new()
    saldo_label.position = Vector2(24, 88)
    saldo_label.add_theme_font_size_override("font_size", 20)
    saldo_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.24))
    layer.add_child(saldo_label)
    _refresh_balance()

    var run_button := Button.new()
    run_button.text = "CORRER"
    run_button.position = Vector2(1080, 590)
    run_button.size = Vector2(150, 82)
    run_button.add_theme_font_size_override("font_size", 22)
    layer.add_child(run_button)
    run_button.button_down.connect(func(): Input.action_press("correr"))
    run_button.button_up.connect(func(): Input.action_release("correr"))

    var jump_button := Button.new()
    jump_button.text = "PULAR"
    jump_button.position = Vector2(1080, 490)
    jump_button.size = Vector2(150, 82)
    jump_button.add_theme_font_size_override("font_size", 22)
    layer.add_child(jump_button)
    jump_button.button_down.connect(func(): Input.action_press("pular"))
    jump_button.button_up.connect(func(): Input.action_release("pular"))

    work_timer = Timer.new()
    work_timer.one_shot = true
    work_timer.wait_time = 30.0
    add_child(work_timer)
    var work_button := _make_hud_button(layer, "TRABALHAR", Vector2(755, 24), Color(0.22, 0.42, 0.25))
    work_button.pressed.connect(_do_work)
    var shop_button := _make_hud_button(layer, "LOJA", Vector2(875, 24), Color(0.95, 0.48, 0.06))
    shop_button.pressed.connect(_open_shop)
    var bank_button := _make_hud_button(layer, "BANCO", Vector2(995, 24), Color(0.72, 0.48, 0.08))
    bank_button.pressed.connect(_open_bank)
    var admin_button := _make_hud_button(layer, "DONO", Vector2(1115, 24), Color(0.24, 0.24, 0.26))
    admin_button.pressed.connect(_open_admin)

    toast_label = Label.new()
    toast_label.position = Vector2(420, 650)
    toast_label.size = Vector2(450, 34)
    toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    toast_label.add_theme_font_size_override("font_size", 17)
    toast_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.38))
    layer.add_child(toast_label)

    economy_panel = PanelContainer.new()
    economy_panel.position = Vector2(360, 115)
    economy_panel.size = Vector2(560, 500)
    economy_panel.visible = false
    layer.add_child(economy_panel)
    economy_content = VBoxContainer.new()
    economy_panel.add_child(economy_content)

    admin_panel = PanelContainer.new()
    admin_panel.position = Vector2(420, 180)
    admin_panel.size = Vector2(440, 330)
    admin_panel.visible = false
    layer.add_child(admin_panel)

    var note := Label.new()
    note.text = "MODO LOCAL DE TESTE • Economia salva neste aparelho"
    note.position = Vector2(24, 690)
    note.add_theme_font_size_override("font_size", 13)
    note.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
    layer.add_child(note)

func _make_hud_button(parent: Node, caption: String, pos: Vector2, color: Color) -> Button:
    var b := Button.new()
    b.text = caption
    b.position = pos
    b.size = Vector2(108, 54)
    b.add_theme_font_size_override("font_size", 18)
    b.add_theme_color_override("font_color", Color.WHITE)
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 8
    style.corner_radius_top_right = 8
    style.corner_radius_bottom_left = 8
    style.corner_radius_bottom_right = 8
    b.add_theme_stylebox_override("normal", style)
    parent.add_child(b)
    return b

func _refresh_balance() -> void:
    if is_instance_valid(saldo_label):
        saldo_label.text = "CARTEIRA: $ %s" % _money(saldo)

func _money(value: int) -> String:
    var raw := str(value)
    var out := ""
    var count := 0
    for i in range(raw.length() - 1, -1, -1):
        out = raw[i] + out
        count += 1
        if count % 3 == 0 and i > 0:
            out = "." + out
    return out

func _load_economy() -> void:
    var cfg := ConfigFile.new()
    if cfg.load(SAVE_PATH) == OK:
        saldo = int(cfg.get_value("economia", "saldo", saldo))
        inventario = cfg.get_value("economia", "inventario", {})

func _save_economy() -> void:
    var cfg := ConfigFile.new()
    cfg.set_value("economia", "saldo", saldo)
    cfg.set_value("economia", "inventario", inventario)
    cfg.save(SAVE_PATH)

func _show_toast(message: String) -> void:
    if is_instance_valid(toast_label):
        toast_label.text = message

func _clear_panel() -> void:
    for child in economy_content.get_children():
        child.queue_free()

func _do_work() -> void:
    if work_timer.time_left > 0.0:
        _show_toast("Aguarde %.0f segundos para trabalhar novamente." % work_timer.time_left)
        return
    saldo += 120
    work_timer.start()
    _save_economy()
    _refresh_balance()
    _show_toast("Serviço concluído: você recebeu $ 120.")

func _open_shop() -> void:
    admin_panel.visible = false
    economy_panel.visible = true
    loja_aberta = true
    _clear_panel()
    var title := Label.new()
    title.text = "LOJA DYNAST  •  ITENS E VESTUÁRIO"
    title.add_theme_font_size_override("font_size", 23)
    title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.12))
    economy_content.add_child(title)
    var balance := Label.new()
    balance.text = "Seu saldo: $ %s" % _money(saldo)
    balance.add_theme_font_size_override("font_size", 18)
    economy_content.add_child(balance)
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(520, 340)
    economy_content.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    scroll.add_child(list)
    for item_id in nomes_itens.keys():
        var row := HBoxContainer.new()
        list.add_child(row)
        var label := Label.new()
        label.text = "%s  •  $ %s  •  Possui: %d" % [nomes_itens[item_id], _money(int(precos[item_id])), int(inventario.get(item_id, 0))]
        label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        label.add_theme_font_size_override("font_size", 16)
        row.add_child(label)
        var buy := Button.new()
        buy.text = "COMPRAR"
        buy.custom_minimum_size = Vector2(110, 44)
        row.add_child(buy)
        var selected_id: String = str(item_id)
        buy.pressed.connect(func(): _buy_item(selected_id))
    var close := Button.new()
    close.text = "FECHAR"
    close.custom_minimum_size = Vector2(120, 44)
    close.pressed.connect(func(): economy_panel.visible = false)
    economy_content.add_child(close)

func _buy_item(item_id: String) -> void:
    var price := int(precos.get(item_id, 0))
    if price <= 0:
        _show_toast("Item indisponível.")
        return
    if saldo < price:
        _show_toast("Saldo insuficiente. Trabalhe para ganhar dinheiro.")
        return
    saldo -= price
    inventario[item_id] = int(inventario.get(item_id, 0)) + 1
    _save_economy()
    _refresh_balance()
    _open_shop()
    _show_toast("Compra realizada: %s" % nomes_itens[item_id])

func _open_bank() -> void:
    admin_panel.visible = false
    economy_panel.visible = true
    _clear_panel()
    var title := Label.new()
    title.text = "BANCO DYNAST"
    title.add_theme_font_size_override("font_size", 24)
    title.add_theme_color_override("font_color", Color(1.0, 0.68, 0.16))
    economy_content.add_child(title)
    var info := Label.new()
    info.text = "Carteira: $ %s\nConta bancária: em desenvolvimento\n\nO saldo atual é salvo neste aparelho." % _money(saldo)
    info.add_theme_font_size_override("font_size", 19)
    economy_content.add_child(info)
    var close := Button.new()
    close.text = "FECHAR"
    close.pressed.connect(func(): economy_panel.visible = false)
    economy_content.add_child(close)

func _open_admin() -> void:
    economy_panel.visible = false
    admin_panel.visible = true
    for child in admin_panel.get_children():
        child.queue_free()
    var box := VBoxContainer.new()
    admin_panel.add_child(box)
    var title := Label.new()
    title.text = "PAINEL DO DONO • ECONOMIA"
    title.add_theme_font_size_override("font_size", 20)
    title.add_theme_color_override("font_color", Color(1.0, 0.65, 0.12))
    box.add_child(title)
    var warning := Label.new()
    warning.text = "TESTE LOCAL: controles ainda não são protegidos por servidor."
    warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(warning)
    var amount := SpinBox.new()
    amount.min_value = 100
    amount.max_value = 100000
    amount.step = 100
    amount.value = 1000
    box.add_child(amount)
    var add := Button.new()
    add.text = "ADICIONAR DINHEIRO"
    add.pressed.connect(func(): _admin_adjust(int(amount.value)))
    box.add_child(add)
    var remove := Button.new()
    remove.text = "RETIRAR DINHEIRO"
    remove.pressed.connect(func(): _admin_adjust(-int(amount.value)))
    box.add_child(remove)
    var close := Button.new()
    close.text = "FECHAR"
    close.pressed.connect(func(): admin_panel.visible = false)
    box.add_child(close)

func _admin_adjust(amount: int) -> void:
    saldo = maxi(0, saldo + amount)
    _save_economy()
    _refresh_balance()
    _show_toast("Economia ajustada pelo painel local do dono.")
    _open_admin()