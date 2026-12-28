# AGENTS.md — Ember Relics

## 1. Visão Geral do Projeto
- **Título:** Ember Relics
- **Gênero:** Exploração / Coleta sob pressão em 3D (*Top-Down Isométrico*)
- **Estética:** Medieval *Dark Fantasy* (*low-poly* com iluminação escura, sombras marcadas, luz quente de tochas/altar e *fog* atmosférico)
- **Engine:** Godot 4.7.2
- **Linguagem:** GDScript estritamente tipado (`var`, parâmetros e retornos com tipos explícitos)
- **Duração alvo da run:** 5 a 10 minutos, com alta rejogabilidade por sorteio de *spawns* das relíquias e reinício instantâneo.

---

## 2. Regra de Escopo
Este é um projeto de escopo enxuto. Siga estritamente o princípio de **entregar o loop jogável completo sem over-engineering**:
- **PROIBIDO adicionar:** inimigos, IA de combate, sistema de inventário multi-slot, árvore de habilidades, diálogos, sistema de save/load complexo ou seleção de fases.
- **OBRIGATÓRIO manter simples:** arquitetura direta baseada em sinais (*signals*), cenas modulares pequenas e scripts coesos.
- **Polimento mínimo obrigatório:** tela inicial simples (Título + Jogar), HUD funcional, tela de vitória/derrota com tempo final e botão de *restart* instantâneo.

---

## 3. Regra de Assets (`res://assets/`)
- **NÃO monte cenas 3D definitivas usando primitivas (`MeshInstance3D` de caixa/cápsula) como arte final.**
- Antes de construir `Player.tscn`, `Relic.tscn`, `Altar.tscn` ou `Arena.tscn`, inspecione `res://assets/` para listar os modelos disponíveis (Kenney, Quaternius ou KayKit).
- Se `res://assets/` estiver vazia ou não contiver os modelos necessários (personagem, terreno/pisos, paredes/ruínas, altar, relíquias, tochas/props), **pare e solicite ao usuário que adicione os pacotes em `res://assets/` antes de montar as cenas**.
- Mantenha consistência visual: utilize apenas **um pacote artístico principal** por categoria (personagens vs. ambiente) para evitar conflito de proporções e texturas.
- Configure colisões otimizadas nos props importados (preferir `BoxShape3D`, `CapsuleShape3D` ou `ConvexPolygonShape3D` simples; evitar `ConcavePolygonShape3D` em objetos repetidos).
- **PROIBIDO usar coordenadas chutadas ou assumir `1u = 1m` sem constar no manifesto:** toda posição, escala, offset de pivô e módulo de encaixe (*snap*) de assets 3D deve ser consultado em `res://build/asset_manifest.json` (gerado por `res://tools/scan_assets.gd`).
- **Layout da Arena:** O layout geométrico da arena é definido pela grade tipada em `res://levels/ArenaLayout_01.json` (`cell_size`, `floor`, `pit`, `bridge_ns`, `bridge_ew`, `altar`, `spawn`, `wall_mask`, `relic_slot`, `elevation`, `seed`), sem uso de ASCII art.

---

## 4. Especificação de Gameplay e Mecânicas

### 4.1. Câmera (Top-Down Isométrica + Zoom Suave)
- Câmera fixa em ângulo isométrico (ex.: rotação em torno de `(-45°, 45°, 0°)` ou `(-50°, 45°, 0°)`), sem rotação controlada pelo jogador.
- Deve seguir suavemente a posição do jogador (`lerp` no `global_position` do *rig* da câmera).
- **Zoom suave:** controlado pela roda do mouse (`mouse_wheel_up` / `mouse_wheel_down`), interpolando suavemente a distância/`size` dentro de limites seguros (`min_zoom` e `max_zoom`) para preservar a leitura do cenário escuro.

### 4.2. Movimentação, Estamina e Carga
- Controlador baseado em `CharacterBody3D` com movimento no plano XZ alinhado à orientação fixa da câmera isométrica.
- **Sprint:** ativado via `Shift`, consome barra de estamina contínua e regenera após curto atraso quando não está correndo.
- **Regra de 1 Relíquia por vez:**
  - O jogador só pode carregar **1 relíquia** simultaneamente.
  - Enquanto carrega uma relíquia:
    1. A velocidade base e de *sprint* sofre uma **penalidade leve** (ex.: `-15%` a `-20%`).
    2. O custo de estamina ao correr aumenta (ex.: `+35%` a `+50%` de consumo).
    3. A relíquia fica visualmente acoplada a um `Marker3D` no jogador (ou flutuando/brilhando junto a ele).

### 4.3. Objetivo, Cronômetro e Tocha
- **Meta:** Coletar e entregar uma quantidade fixa de relíquias no Altar central (padrão: **5 relíquias** por *run*, configurável via `@export`).
- **Pontos de Spawn:** As relíquias são instanciadas no início da *run* em posições sorteadas a partir de um conjunto maior de `Marker3D` espalhados pelo mapa (ex.: 5 relíquias sorteadas entre 12+ pontos possíveis).
- **Cronômetro e Tocha:**
  - A *run* começa com um tempo limite regressivo (ex.: `120.0` segundos, `@export`).
  - Cada relíquia entregue no Altar concede um **pequeno bônus de tempo** (ex.: `+15.0` a `+20.0` segundos, sem exceder o teto máximo).
  - A luz da tocha do jogador (`OmniLight3D` / `SpotLight3D`) reduz proporcionalmente seu `light_range` e `light_energy` conforme a razão `tempo_restante / tempo_maximo` diminui.
  - Se o tempo chegar a `0.0`, a tocha se apaga e a *run* termina em derrota.

### 4.4. Obstáculos e Buracos (Respawn de 5s)
- Não existem inimigos nem combate. O desafio vem da navegação no escuro, gestão de estamina/tempo e obstáculos estáticos (ruínas, paredes, estreitos e buracos/abismos).
- **Queda em buracos (`Area3D` de morte/queda):**
  - Ao cair em um buraco, o jogador entra no estado de *respawn*: movimentação desabilitada, modelo oculto/desativado e contador de **5.0 segundos** exibido na UI.
  - Se o jogador estava carregando uma relíquia no momento da queda, a relíquia é devolvida ao seu ponto de *spawn* original (não é perdida permanentemente).
  - Após os 5.0 segundos, o jogador reaparece no ponto seguro do Altar e retoma o controle (o cronômetro global da tocha continua correndo durante a penalidade).

---

## 5. Arquitetura e Estrutura de Pastas

Organize o projeto seguindo rigorosamente esta estrutura:

```text
res://
├── AGENTS.md
├── assets/                 # Modelos 3D, texturas e áudios importados (fornecidos pelo usuário)
├── scenes/
│   ├── main/
│   │   └── Main.tscn       # Cena raiz: gerencia fluxo de estado (Menu, Jogando, Vitória, Derrota)
│   ├── world/
│   │   ├── Arena.tscn      # Terreno, obstáculos, buracos, iluminação dark fantasy e SpawnPoints
│   │   └── Altar.tscn      # Ponto central de entrega e respawn seguro
│   ├── entities/
│   │   ├── Player.tscn     # CharacterBody3D, tocha (OmniLight3D), Marker3D de carga e câmera isométrica
│   │   └── Relic.tscn      # Area3D coletável com luz/partícula sutil para leitura no escuro
│   └── ui/
│       └── HUD.tscn        # Tempo/tocha, contador de relíquias (X/5), estamina, aviso de respawn (5s) e telas de fim
└── scripts/
    ├── autoload/
    │   └── GameManager.gd  # Estado da run, sinais globais, contagem de relíquias, timer e high score local
    ├── player/
    │   ├── Player.gd       # Movimento isométrico, sprint, estamina, penalidade de carga e respawn
    │   └── IsometricCamera.gd # Rig de câmera fixa isométrica com follow e zoom suave
    ├── world/
    │   ├── Altar.gd        # Detecção de entrega de relíquia e emissão de sinal
    │   ├── Relic.gd        # Coleta, estado carregado e retorno ao spawn original
    │   └── PitHazard.gd    # Area3D de buracos que dispara o respawn de 5s do jogador
    └── ui/
        └── HUD.gd          # Atualização reativa via sinais do GameManager e Player
```

---

## 6. Convenções de Código (Godot 4.7.2 + GDScript Tipado)

* **Tipagem obrigatória:** Use static typing em todas as variáveis, parâmetros e retornos de função (`func deliver_relic() -> void:`). Evite `Variant` implícito.
* **Signals:** Declare sinais tipados no topo do script (`signal relic_delivered(current_count: int, target_count: int)`) e conecte via código no `_ready()` ou explicitamente nas cenas.
* **Nomenclatura:**
* Arquivos de cena: `PascalCase.tscn`
* Arquivos de script: `PascalCase.gd`
* Nós na árvore de cena: `PascalCase`
* Variáveis e funções: `snake_case`
* Constantes: `UPPER_SNAKE_CASE`
* Sinais: `snake_case` no passado (`relic_picked_up`, `player_fell`, `run_finished`)
* **Input Map (`project.godot`):** Configure ações explícitas no `ProjectSettings`:
* `move_forward` (W / Up)
* `move_backward` (S / Down)
* `move_left` (A / Left)
* `move_right` (D / Right)
* `sprint` (Shift)
* `zoom_in` (Mouse Wheel Up)
* `zoom_out` (Mouse Wheel Down)
* `restart` (R)

---

## 7. Fluxo de Trabalho do Agente com a Godot Aberta

1. **Passo 1 — Inspeção:** Verifique `project.godot` e a pasta `res://assets/`. Se `res://assets/` estiver vazia, informe o usuário imediatamente quais categorias de modelos faltam antes de criar as cenas 3D.
2. **Passo 2 — Configuração Base:** Configure `InputMap` em `project.godot`, crie o `GameManager.gd` (Autoload) e os scripts base tipados.
3. **Passo 3 — Montagem das Cenas:** Construa `Player.tscn`, `Relic.tscn`, `Altar.tscn` e `Arena.tscn` usando os modelos encontrados em `res://assets/`, configurando iluminação *dark fantasy* (`WorldEnvironment` com *fog* escuro e *tonemapping* adequado, luz direcional suave e luzes pontuais na tocha e no altar).
4. **Passo 4 — HUD e Loop Completo:** Monte `HUD.tscn` e `Main.tscn`, conectando início de *run*, entrega de relíquias, penalidade de 5s nos buracos, vitória, derrota e *restart* rápido.
5. **Validação:** Após editar arquivos `.gd` ou `.tscn`, garanta que não há referências quebradas de caminhos (`res://...`) ou erros de sintaxe de tipagem na Godot 4.7.2.