extends Node
## Teste de interface: a rolagem das abas precisa funcionar no celular.
##
## Confere duas coisas, que quebravam a rolagem no aparelho:
##  1. um toque que começa em cima de um botão chega até a tela rolável
##     (senão o arrasto do dedo não rola nada);
##  2. a posição da rolagem sobrevive à reconstrução da tela, que acontece
##     a cada dia de jogo (senão a tela volta para o topo sozinha).
##
## Uso (precisa de tela, real ou virtual):
##   godot --path . --resolution 720x1280 res://testes/teste_rolagem.tscn

const CENA_JOGO := "res://cenas/jogo.tscn"
var _falhas := 0


func _ready() -> void:
	OS.low_processor_usage_mode = false
	GameManager.nova_partida(42)
	GameManager.definir_velocidade(0)
	var jogo: Control = (load(CENA_JOGO) as PackedScene).instantiate()
	add_child(jogo)
	await _quadros(10)
	_fechar_modais(jogo)
	await _quadros(5)

	for id: String in ["trabalho", "banco", "vida", "relatorio"]:
		jogo.call("_mostrar_aba", id)
		var tela: ScrollContainer = (jogo.get("_telas") as Dictionary)[id]
		await _quadros(6)
		var maximo := int(tela.get_v_scroll_bar().max_value - tela.size.y)
		_ok(maximo > 0, "%s: tem conteúdo para rolar (%d px)" % [id, maximo])

		# 1. toque em cima de um botão chega à tela rolável
		var botao := _primeiro_botao_visivel(tela)
		if botao == null:
			print("  --    %s: nenhum botão no topo da tela; teste do toque pulado" % id)
		else:
			var recebidos := [0]
			var contar := func(evento: InputEvent) -> void:
				if evento is InputEventMouseButton:
					recebidos[0] += 1
			var apertos := [0]
			var contar_aperto := func() -> void: apertos[0] += 1
			tela.gui_input.connect(contar)
			botao.pressed.connect(contar_aperto)
			var ponto := botao.get_global_rect().get_center()
			_clique(ponto, true)
			_clique(ponto, false)
			await _quadros(2)
			tela.gui_input.disconnect(contar)
			if is_instance_valid(botao):
				botao.pressed.disconnect(contar_aperto)
			_ok(recebidos[0] >= 1, "%s: toque em botão chega à tela rolável" % id)
			_ok(apertos[0] == 1, "%s: o botão continua funcionando com um toque" % id)
			_fechar_modais(jogo)
			await _quadros(3)

		# 1b. nenhum controle dentro da tela barra o toque (só botões, que agora deixam passar)
		var barram := _que_barram(tela)
		_ok(barram.is_empty(), "%s: nada barra o arrasto %s" % [id, str(barram)])

		# 2. a rolagem sobrevive à passagem dos dias
		var alvo := mini(maximo, 600)
		tela.scroll_vertical = alvo
		await _quadros(3)
		for dia in 3:
			GameManager.avancar_dia()
			_fechar_modais(jogo)
			await _quadros(4)
		_ok(absi(tela.scroll_vertical - alvo) <= 2,
				"%s: rolagem mantida após 3 dias (%d -> %d)" % [id, alvo, tela.scroll_vertical])

	print("%s: %d falha(s)" % ["Rolagem", _falhas])
	get_tree().quit(1 if _falhas > 0 else 0)


func _ok(cond: bool, msg: String) -> void:
	print(("  ok    " if cond else "  FALHA ") + msg)
	if not cond:
		_falhas += 1


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _clique(ponto: Vector2, apertado: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = apertado
	ev.position = ponto
	ev.global_position = ponto
	get_viewport().push_input(ev)


func _fechar_modais(jogo: Control) -> void:
	jogo.set("_fila", [] as Array[Callable])
	for modal in (jogo.get("_camada_modais") as Control).get_children():
		if modal is ModalBase and not modal.is_queued_for_deletion():
			(modal as ModalBase).fechar()


## Controles com MOUSE_FILTER_STOP dentro da tela: cada um deles impede o arrasto.
func _que_barram(tela: ScrollContainer) -> Array:
	var achados := {}
	var pilha: Array[Node] = tela.get_children()
	while not pilha.is_empty():
		var no: Node = pilha.pop_front()
		if no is Control and (no as Control).mouse_filter == Control.MOUSE_FILTER_STOP \
				and not (no is ScrollBar):
			var nome := (no as Control).get_class()
			achados[nome] = int(achados.get(nome, 0)) + 1
		if not (no is ScrollBar):
			pilha.append_array(no.get_children())
	return achados.keys().map(func(k: String) -> String: return "%s x%d" % [k, achados[k]])


func _primeiro_botao_visivel(tela: ScrollContainer) -> BaseButton:
	var area := tela.get_global_rect()
	var pilha: Array[Node] = [tela]
	while not pilha.is_empty():
		var no: Node = pilha.pop_front()
		if no is BaseButton and (no as Control).is_visible_in_tree() \
				and area.encloses((no as Control).get_global_rect()):
			return no
		pilha.append_array(no.get_children())
	return null
