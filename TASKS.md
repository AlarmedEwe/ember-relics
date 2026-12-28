# TASKS.md — Ember Relics

Lista de tarefas para entrega do MVP jogável de **Ember Relics** na Godot 4, baseada nas diretrizes do [AGENTS.md](AGENTS.md) e nos assets organizados em `res://assets/`.

---

## Etapa 0 — Preparação & Organização (Concluído)
- [x] Definir arquitetura e regras do projeto em `AGENTS.md`
- [x] Importar e validar pacotes de assets CC0 em `res://assets/` (`fantasy_props`, `medieval_village`, `modular_men`, `modular_ruins`)
- [x] Limpar arquivos desnecessários (`.zip`, `OBJ`, `Blends`, `Preview*.jpg`, `Normals-UnrealEngine`)
- [x] Criar estrutura base de pastas (`autoload/`, `scenes/`, `scripts/`, `ui/`)

---

## Etapa 1 — Setup & Cena Base (Concluído)
- [x] Configurar `InputMap` no `project.godot` (`move_forward`, `move_backward`, `move_left`, `move_right`, `sprint`, `zoom_in`, `zoom_out`, `restart`)
- [x] Criar `res://autoload/game_manager.gd` (estado da run, contagem de relíquias, timer da tocha e sinais globais)
- [x] Criar `res://scenes/world/World.tscn` (cena principal da run)
- [x] Montar bloqueio inicial do cenário usando `res://assets/modular_ruins/` e `res://assets/medieval_village/` com colisões simples (`BoxShape3D`) e layout em grade tipada (`res://levels/ArenaLayout_01.json`)
- [x] Configurar `WorldEnvironment` base (fundo escuro, `Fog` atmosférico, *tonemapping*)

---

## Etapa 2 — Movimentação & Estamina
- [x] Criar `res://scripts/player/stamina_component.gd` (consumo no sprint, regeneração com delay e sinal `stamina_changed`)
- [x] Criar `res://scripts/player/isometric_camera.gd` (câmera fixa isométrica, *follow* suave e zoom com roda do mouse)
- [x] Criar `res://scenes/player/Player.tscn` e `res://scripts/player/player_controller.gd` (`CharacterBody3D`, modelo de `res://assets/modular_men/`, `Marker3D` para carregar relíquia)
- [x] Implementar penalidade de carga (redução de velocidade e aumento do custo de estamina ao carregar 1 relíquia)

---

## Etapa 3 — Relíquias, Altar & Tocha
- [ ] Criar `res://scenes/items/Relic.tscn` e `res://scripts/items/relic.gd` (`Area3D` coletável usando prop de `res://assets/fantasy_props/`, luz sutil e retorno ao spawn original em caso de queda)
- [ ] Criar `res://scenes/world/Altar.tscn` e `res://scripts/world/altar.gd` (`Area3D` central para entrega de relíquias e ponto de respawn seguro)
- [x] Implementar sorteio de spawns das relíquias entre `Marker3D` espalhados pela arena
- [x] Implementar lógica da Tocha (`OmniLight3D` no `Player.tscn`): redução proporcional de `light_range` e `light_energy` conforme o tempo restante, com bônus de tempo ao entregar relíquia
- [x] Criar `res://scenes/world/PitHazard.tscn` e `res://scripts/world/pit_hazard.gd` (`Area3D` de queda em buracos com penalidade de 5.0s de respawn)

---

## Etapa 4 — Iluminação Dark Fantasy & Áudio
- [x] Refinar iluminação da arena (`DirectionalLight3D` fria/suave com sombras duras + `OmniLight3D` quentes nas tochas e altar)
- [x] Adicionar partículas/brilho sutil na tocha, altar e relíquias para leitura no escuro
- [x] Adicionar SFX básicos (passos, coleta de relíquia, entrega no altar, queda, vitória/derrota)

---

## Etapa 5 — UI de Run & Restart
- [x] Criar `res://ui/HUD.tscn` e `res://scripts/ui/hud.gd` (barra de estamina, contador de relíquias `X/5`, barra/timer da tocha, aviso de respawn de 5s)
- [x] Criar tela inicial mínima (Título + botão Jogar) e tela de Vitória/Derrota (tempo final + botão de *restart* instantâneo)
- [ ] Testar loop completo de início, coleta, entrega, queda em buraco, vitória, derrota e *restart* (`R` e botão)
