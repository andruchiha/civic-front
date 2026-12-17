# PLAN BASE — Civic Front: Caracas (Vertical Slice en Godot 4.3+ / GDScript)

> **Propósito de este documento:** Plan rector y fuente de verdad del prototipo (Vertical Slice) de **Civic Front: Caracas**. Todo desarrollo, escena, script y recurso debe ceñirse a estos pilares, arquitectura y alcance para mantener consistencia y escalabilidad.

---

## 0. Pilares Innegociables del Proyecto

### Visión de Saga y Alcance
- **Título principal:** `Civic Front` (arquitectura escalable a futuras ciudades/campañas: Madrid, Santiago).
- **Primera entrega:** `Civic Front: Caracas` (Campaña 1: Era Chávez / Campaña 2: Era Maduro).
- **Mapas del Vertical Slice:** dos distritos ficticios de Caracas, Plaza Central y Paseo del Este, cada uno con plaza, avenidas, calles alternas y universidad.
- **Entregable del Vertical Slice:** Proyecto Godot 4 con menú de distritos y arte isométrico procedural. Versión probada: Godot 4.8.

### Core Loop
- **Ritmo:** Tiempo Real con Pausa Táctica (RTwP). La `Barra Espaciadora` pausa/reanuda la simulación permitiendo mover cámara, seleccionar y emitir órdenes en pausa.
- **Victoria:** Capturar la plaza central (alcanzar 100%) y sostenerla durante `60 segundos`.
- **Derrota:** Perder todas las unidades civiles o que la moral/apoyo popular llegue a `0`.

### Facciones y Unidades (Vertical Slice + Escalabilidad)
- **Frente Cívico / Resistencia (Jugable):**
  - **Estudiante:** Unidad rápida, genera progreso de captura en la plaza y sube la moral.
  - **Recluta universitario:** NPC civil hasta entrar en la plaza. Puede recibir curación, sufrir bajas y cambiar de ruta ante una barricada. Al llegar pasa a ser un estudiante controlable.
  - **Médico / Primeros auxilios:** Cura automáticamente a unidades civiles cercanas dentro de su radio.
  - *(Fases futuras ya previstas en `UnitStats`: Periodistas/Activistas y Líderes/Políticos).*
- **El Régimen (IA "Tramposa"):**
  - **Fuerzas de choque:** Mayor blindaje, avanzan para dispersar a los civiles en la plaza.
  - **Eventos imprevistos ("Trampas"):**
    - **Trigger:** Al llegar al `50%` de captura de la plaza se activa una **Barricada Sorpresa** o un **Apagón / Censura**.
    - **Efecto técnico:** La barricada bloquea celdas dinámicamente en `AStarGrid2D` obligando a recalcular rutas en tiempo real; el apagón reduce el radio de visión efectivo.
    - **Contramedida:** Rodear barricadas por calles alternas (en fases futuras, Periodistas disiparán la censura).

### Especificaciones Técnicas Fijas
- **Motor:** Godot 4.3+ (GDScript).
- **Vista:** 2.5D Isométrica usando `TileMapLayer` (tiles `64x32` px) + sprites/unidades 2D con ordenamiento por eje Y (`Y-Sort`).
- **Navegación:** Cuadrícula isométrica gestionada exclusivamente con `AStarGrid2D` (sin `NavigationRegion2D`) para bloqueo/desbloqueo dinámico de calles.
- **Controles:**
  - Selección individual y caja de selección por arrastre: `Clic izquierdo`.
  - Órdenes de movimiento: `Clic derecho`.
  - Pausa táctica: `Barra Espaciadora`.
  - Cámara: `WASD` o arrastre con `Clic central` (+ rueda para zoom).

---

## 1. Arquitectura Escalable de Carpetas y Escenas

La estructura separa el **núcleo reutilizable de la saga** (`core/`, `systems/`, `entities/`, `ui/`) del **contenido específico por ciudad y campaña** (`campaigns/`). Agregar Madrid o Santiago solo requerirá crear una nueva carpeta en `campaigns/` con sus recursos `.tres` y escena de distrito.

- `project.godot`: Configuración de Godot 4.3+, InputMap (`move_up`, `move_down`, `move_left`, `move_right`, `tactical_pause`, `select_primary`, `command_move`, `camera_pan`) y Autoloads (`EventBus`, `GameState`).
- `core/`
  - `autoload/event_bus.gd`: Bus global de señales desacoplado (`tactical_pause_changed`, `capture_progress_changed`, `hold_timer_changed`, `morale_changed`, `trap_triggered`, `grid_obstacles_changed`, `match_ended`).
  - `autoload/game_state.gd`: Estado de partida (pausa táctica, fase `CAPTURING`/`HOLDING`/`VICTORY`/`DEFEAT`, moral actual, conteo de civiles).
  - `resources/campaign_data.gd`: `Resource` de campaña (ciudad, era, lista de distritos).
  - `resources/district_data.gd`: `Resource` de distrito (tamaño de grilla, celdas de plaza, spawns iniciales, lista de `TrapEventData`).
  - `resources/unit_stats.gd`: `Resource` con estadísticas y rol (`STUDENT`, `MEDIC`, `RIOT_POLICE`; extensible a `JOURNALIST`, `LEADER`).
  - `resources/trap_event_data.gd`: `Resource` que define umbral de disparo (ej. 50%), tipo (`BARRICADE`, `BLACKOUT`), celdas afectadas o factor de reducción de visión y mensaje de alerta.
- `systems/`
  - `map/district_map.gd` y `map/iso_district_view.gd`: mapa isométrico 64x32 sobre `TileMapLayer` + `AStarGrid2D`, edificios, calles y vegetación procedurales y bloqueo dinámico de celdas.
  - `recruitment/campus.gd`: reservas, órdenes en pausa, tiempo entre grupos y seguimiento de estudiantes en camino.
  - `camera/tactical_camera.gd`: `Camera2D` con WASD, arrastre por clic central y zoom, activa durante pausa táctica (`PROCESS_MODE_ALWAYS`).
  - `input/selection_controller.gd`: Selección individual, caja de selección por arrastre (clic izquierdo) y órdenes de movimiento en formación (clic derecho), activo en pausa.
  - `capture/plaza_capture_zone.gd`: Lógica de captura de la plaza central (0-100%), disparador de umbrales (50%) y contador regresivo de sostén de 60s.
  - `traps/trap_director.gd`: Escucha umbrales de captura y ejecuta eventos trampa (`Barricada Sorpresa` en `AStarGrid2D` y `Apagón/Censura` con `VisionOverlay`).
  - `traps/vision_overlay.gd`: Efecto visual de Apagón/Censura reduciendo el radio de visión efectivo alrededor de unidades civiles.
  - `ai/regime_ai.gd`: IA de Fuerzas de Choque que patrulla/avanza hacia la plaza y dispersa civiles.
- `entities/`
  - `units/unit.gd`, `units/unit.tscn` y `units/unit_art.gd`: navegación, roles, dibujo de personajes en movimiento e indicadores de selección, salud y tránsito.
- `ui/`
  - `district_menu.tscn` y `district_menu.gd`: escena de inicio (F5). Vista previa de cada `DistrictData` de `caracas_campaign.tres`. Reiniciar conserva el distrito; volver al selector abandona la partida.
  - `hud.gd` y `ui/hud.tscn`: Barra de progreso de captura, temporizador de sostén 60s, barra de moral, indicador de Pausa Táctica, banner de alertas de Trampa y panel de Victoria/Derrota con reinicio.
- `campaigns/`
  - `caracas/data/`: campaña, `caracas_district_01.tres`, `caracas_district_02.tres`, estadísticas por rol y eventos del distrito.
  - `caracas/scenes/caracas_district_01.tscn`: Escena instanciable del distrito de Caracas.
  - `madrid/` y `santiago/`: Carpetas reservadas para futuras expansiones siguiendo el mismo esquema de `DistrictData`.
- `scenes/`
  - `main.gd` y `scenes/main.tscn`: Escena raíz principal que ensambla el distrito activo, cámara, controladores y HUD.

---

## 2. Arquitectura de Flujo y Pausa Táctica (RTwP)

```mermaid
flowchart LR
    Input["SelectionController + TacticalCamera (PROCESS_MODE_ALWAYS)"] -->|"Orden mover / Pausa"| EventBus["EventBus + GameState"]
    Input -->|"Solicita ruta"| Map["DistrictMap (TileMapLayer + AStarGrid2D)"]
    Units["EntitiesYSort: Unidades (PROCESS_MODE_PAUSABLE)"] -->|"Consulta celdas"| Map
    Units -->|"Presencia en plaza"| Capture["PlazaCaptureZone"]
    Capture -->|"50% captura"| Traps["TrapDirector"]
    Traps -->|"Barricada: set_cells_blocked()"| Map
    Traps -->|"Apagon: reduce vision"| Vision["VisionOverlay"]
    Map -->|"grid_obstacles_changed"| Units
    Capture -->|"100% + 60s / Moral 0"| EventBus
    EventBus --> HUD["HUD (PROCESS_MODE_ALWAYS)"]
```

---

## 3. Diseño Técnico de los Sistemas Clave

### A. Mapa Isométrico y `AStarGrid2D` (`systems/map/district_map.gd`)
- **Proyección 2.5D:** Dos `TileMapLayer` con `TileSet` isométrico (`TILE_SHAPE_ISOMETRIC`, `TILE_LAYOUT_DIAMOND_DOWN`, `tile_size = Vector2i(64, 32)`):
  - `GroundLayer`: calles transitables (avenida principal, calles laterales de desvío) y baldosas de la plaza central.
  - `ObstaclesLayer`: manzanas de edificios y barricadas dinámicas.
- **Caja gris sin dependencias externas:** `_build_procedural_tileset()` dibuja los rombos 64x32 en memoria (`Image` + `ImageTexture` + `TileSetAtlasSource`) al iniciar si no hay atlas artístico asignado. El prototipo abre directo en Godot 4.3+ y luego basta sustituir el `TileSet` por arte final.
- **Navegación sin desfase isométrico:** `AStarGrid2D` opera en coordenadas de grilla (`Vector2i`) con `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`. Las rutas se obtienen con `astar.get_id_path(from_cell, to_cell)` y cada celda se traduce a posición global usando `ground_layer.to_global(ground_layer.map_to_local(cell))`.
- **Bloqueo dinámico:** `set_cells_blocked(cells: Array[Vector2i], blocked: bool)` actualiza `astar.set_point_solid(cell, blocked)`, pinta o limpia la barricada en `ObstaclesLayer` y emite `EventBus.grid_obstacles_changed.emit(cells)`.
- **Distribución de destino en formación:** `get_formation_cells(center_cell, count)` busca las `count` celdas transitables más cercanas por BFS para evitar superposición en una sola celda.

### B. Selección Múltiple, Movimiento y Roles (`systems/input/selection_controller.gd`, `entities/units/unit.gd`)
- **Pausa Táctica:** `Espacio` alterna `get_tree().paused`. Cámara, selección, órdenes y HUD usan `PROCESS_MODE_ALWAYS`; unidades, captura, IA y trampas usan `PROCESS_MODE_PAUSABLE`. Las órdenes emitidas durante la pausa calculan y dibujan la ruta inmediatamente y se ejecutan al despausar.
- **Selección:** Clic izquierdo selecciona una unidad civil por radio de click; arrastrar clic izquierdo (>6 px) dibuja la caja de selección y selecciona todas las unidades de facción `CIVIC` dentro del rectángulo.
- **Movimiento y recálculo en vivo:** Cada `Unit` guarda `path_cells: Array[Vector2i]` y `target_cell: Vector2i`. Al recibir `EventBus.grid_obstacles_changed`, si alguna celda restante de su `path_cells` fue bloqueada, invoca automáticamente `move_to_cell(target_cell)` y rodea la barricada por calles alternas.
- **Y-Sort y Roles:** Todas las unidades viven bajo `EntitiesYSort` (`y_sort_enabled = true`) para ordenamiento 2.5D natural.
  - **Estudiante:** Alta velocidad, aporta captura en plaza y bono de moral.
  - **Médico:** Cada intervalo cura automáticamente a unidades `CIVIC` dañadas dentro de `heal_radius` (con pulso visual verde).
  - **Fuerzas de Choque:** Mayor blindaje (`armor` reduce daño recibido), dirigidas por `RegimeAI` para marchar hacia la plaza y dispersar/dañar civiles en rango.

### C. Sistema de Captura, Moral y "Evento Trampa" (`systems/capture/plaza_capture_zone.gd`, `systems/traps/trap_director.gd`)
- **Captura y Sostén:** Evalúa unidades dentro de `plaza_cells`. Ventaja cívica incrementa `capture_progress` hasta 100%; al alcanzar 100% activa `hold_timer` de 60s. Si las fuerzas de choque superan a los civiles o expulsan a todos de la plaza, el progreso retrocede y pausa el sostén.
- **Disparador al 50%:** Al cruzar `capture_progress >= 50.0`, `PlazaCaptureZone` emite `capture_threshold_reached(50.0)`.
- **Trampas del Régimen:**
  - **Barricada Sorpresa:** `TrapDirector` llama a `district_map.set_cells_blocked(trap.affected_cells, true)` bloqueando el acceso principal a la plaza (dejando libres las avenidas alternas), dispara alerta roja en HUD y opcionalmente envía un refuerzo menor de Fuerzas de Choque.
  - **Apagón / Censura:** Reduce temporalmente el multiplicador de visión de las unidades civiles y activa `VisionOverlay` (oscurecimiento del mapa con focos visibles alrededor de los civiles). Configurable vía `DistrictData` (y con disparador opcional en HUD para testeo rápido de ambos eventos).

---

### D. Reclutamiento universitario
- Clic en **+ Campus** o **Reclutar 3 estudiantes**. La orden en pausa se ejecuta al reanudar. El marcador ámbar identifica a los NPC mientras van a la plaza.
- Plaza Central: 6 estudiantes en reserva, 20 s entre grupos. Paseo del Este: 9 estudiantes, 16 s entre grupos. Cada salida consume hasta 3 reservas.
- Salen con el 40 % de salud y avanzan al 28 % de la velocidad habitual. Los médicos cercanos pueden curarlos. Cada baja descuenta 16 puntos de moral una sola vez, además del desgaste normal por golpes. Las reservas sin desplegar no cuentan como civiles vivos.

## 4. Estructura de Nodos de la Escena Principal (`scenes/main.tscn`)

El selector abre esta escena con el distrito elegido:

- `Main` (`Node2D`, script `scenes/main.gd`, `PROCESS_MODE_ALWAYS`)
  - `TacticalCamera` (`Camera2D`, script `systems/camera/tactical_camera.gd`, `PROCESS_MODE_ALWAYS`)
  - `DistrictMap` (`Node2D`, script `systems/map/district_map.gd`, `PROCESS_MODE_INHERIT`)
    - `GroundLayer` (`TileMapLayer`)
    - `ObstaclesLayer` (`TileMapLayer`, `y_sort_enabled = true`)
  - `EntitiesYSort` (`Node2D`, `y_sort_enabled = true`, `PROCESS_MODE_PAUSABLE`)
    - Instancias iniciales de `Student`, `Medic` y `RiotPolice` (generadas desde `DistrictData` o colocadas en escena)
  - `SimulationSystems` (`Node`, `PROCESS_MODE_PAUSABLE`)
    - `Campus` (`Node`, script `systems/recruitment/campus.gd`)
    - `PlazaCaptureZone` (`Node2D`, script `systems/capture/plaza_capture_zone.gd`)
    - `TrapDirector` (`Node`, script `systems/traps/trap_director.gd`)
    - `RegimeAI` (`Node`, script `systems/ai/regime_ai.gd`)
  - `VisionOverlay` (`CanvasLayer`, script `systems/traps/vision_overlay.gd`, `layer = 5`)
  - `SelectionController` (`Node2D`, script `systems/input/selection_controller.gd`, `PROCESS_MODE_ALWAYS`, `z_index = 100`)
  - `HUD` (`CanvasLayer`, instancia de `ui/hud.tscn`, `PROCESS_MODE_ALWAYS`)

---

## 5. Roadmap de Implementación (Checklist Base)

- [x] **1. Núcleo del proyecto (`setup-project-core`):** Crear `project.godot`, Autoloads (`EventBus`, `GameState`) y Resources escalables (`CampaignData`, `DistrictData`, `UnitStats`, `TrapEventData`).
- [x] **2. Mapa isométrico y AStar (`build-iso-map-astar`):** Implementar `DistrictMap` con `TileMapLayer` isométrico 64x32 procedural, `AStarGrid2D`, bloqueo dinámico de celdas y asignación de formación.
- [x] **3. Cámara, selección y RTwP (`build-camera-selection`):** Implementar `TacticalCamera` y `SelectionController` (clic, caja de selección, órdenes clic derecho y pausa táctica con Espacio).
- [x] **4. Unidades y roles (`build-units-roles`):** Implementar `Unit` base con `Y-Sort`, seguimiento/recálculo `AStarGrid2D`, Estudiante, Médico (curación en área) y Fuerzas de Choque (dispersión/blindaje).
- [x] **5. Captura, Trampas e IA (`build-capture-traps-ai`):** Implementar `PlazaCaptureZone` (captura 0-100% + sostén 60s + moral), `TrapDirector` (Barricada al 50% + Apagón/`VisionOverlay`) y `RegimeAI`.
- [x] **6. HUD, datos de Caracas y verificación (`build-hud-scenes-verify`):** Construir `HUD`, recursos `.tres` de Caracas, escenas `.tscn` listas para caja gris y validar integridad completa en Godot 4.

---

## 6. Criterios de Verificación del Vertical Slice

- Prueba de distritos: `godot --headless --fixed-fps 60 --script res://tests/district_flow.gd` después de importar el proyecto. Verifica selección, reclutamiento en pausa, reservas, bajas, curación, desvíos, incorporación, reinicio y regreso al menú.
- Sintaxis y coherencia de referencias entre `project.godot`, todos los `.gd`, `.tres` y `.tscn` (limpios para Godot 4.3+).
- Controles operativos tanto en tiempo real como en pausa táctica: selección individual y por caja, movimiento en formación con clic derecho, pausa con Espacio, cámara con WASD/clic central.
- Flujo completo reproducible de principio a fin: captura 0% -> 50% (Barricada bloquea `AStarGrid2D` + recálculo en vivo / Apagón reduce visión) -> 100% -> sostén 60s -> Victoria (y condición de Derrota por 0 civiles o moral 0).
