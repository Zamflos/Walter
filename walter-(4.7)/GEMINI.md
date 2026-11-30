# GEMINI.md — Guía del proyecto Walter (4.7)

Este archivo define las convenciones técnicas, estructura de carpetas y arquitectura de **Walter (4.7)** para mantener consistencia en todo el desarrollo.

---

## 1. Versión de Godot y Configuración Base

* **Motor**: Godot Engine **4.x** (configurado con features `4.6` y `Mobile` en `project.godot`).
* **Ejecutable de consola local (para pruebas CLI)**: `C:\Users\ibarr\Downloads\Godot_v4.6.1-stable_win64.exe\Godot_v4.6.1-stable_win64_console.exe`
* **Renderizado**: `gl_compatibility` (en Windows usa el driver `d3d12`), filtro de textura por defecto `2` (`Nearest` / pixel art o nitidez según nodo) y compresión VRAM `ETC2/ASTC` habilitada para móvil.
* **Resolución base**: `1280×720` con `window/stretch/mode = "canvas_items"` y `window/stretch/aspect = "expand"`, `max_fps = 120`, `physics_interpolation = true`.
* **Capas de física 2D**:
  * Capa 1 (`1`): `Personaje`
  * Capa 2 (`2`): `Enemigos`
  * Capa 3 (`4`): `Ataque jugador`
  * Capa 4 (`8`): `Mapa`
  * Capa 5 (`16`): `Ataques enemigos`
  * Capa 6 (`32`): `DañoMapa`

---

## 2. Estructura de Carpetas (`res://`)

* `res://scenes/` — Escenas `.tscn` organizadas por dominio:
  * `res://scenes/player/` — Jugador (`Jugador.tscn`) y proyectiles (`Arpon.tscn`).
  * `res://scenes/enemies/` — Enemigos comunes (`EnemigoBasico.tscn` tiburón, `EnemigoMedusa.tscn` medusa, `EnemigoCangrejo.tscn` cangrejo), proyectiles (`OrbeMedusa.tscn`, `ProyectilAcido.tscn`, `MisilJefe.tscn`), optimizador por sección (`ZonaEnemigos.tscn`) y jefes (`jefe_1.tscn`).
  * `res://scenes/levels/` — Niveles jugables (`NivelBase.tscn`, `nivel_01.tscn`), mapas (`Mapa.tscn`) y props (`Caja.tscn`).
  * `res://scenes/menus/` — Menús de pantalla completa o superpuestos (`Main_menu.tscn`, `Opciones.tscn`, `pausa.tscn`).
  * `res://scenes/ui/` — HUD (`HUB.tscn`), controles táctiles (`ControlesTactiles.tscn`) y pantallas de estado (`PantallaMuerte.tscn`).
* `res://scripts/` — Scripts `.gd` espejo de la organización de escenas:
  * `res://scripts/player/` — Lógica del jugador, gancho, arpón, zonas de daño, partículas y muerte.
  * `res://scripts/enemies/` — IA y combate de enemigos y jefes.
  * `res://scripts/ui/` — Controladores de HUD, menús, joystick táctil y **Autoloads** (`settings_autoload.gd`, `save_manager.gd`).
* `res://assets/` — Recursos multimedia y shaders:
  * `res://assets/audio/ost/` y `res://assets/audio/sfx/` — Música y efectos de sonido.
  * `res://assets/shaders/` — Shaders de agua/abismo/HUD (`.gdshader`) y scripts auxiliares (`filtro_abismo.gd`).
  * `res://assets/sprites/` — Sprites y recursos gráficos (`player/`, `enemies/`, `environment/`, `effects/`, `ui/`).

---

## 3. Estilo de Código y Tipado en GDScript

* **Idioma**: Identificadores, variables, funciones, señales, comentarios y grupos en **español** (`salud_actual`, `recibir_danio`, `esta_atacando`, `"jugadores"`, `"enemigos"`).
* **Tipado estático estricto**:
  * Declarar tipos explícitos en variables miembro, constantes, parámetros y valores de retorno (`-> void`, `-> bool`, `-> float`, etc.):
    ```gdscript
    @export var velocidad_movimiento: float = 1200.0
    @onready var sprite: Sprite2D = $Sprite2D
    var salud_actual: float = 100.0

    func recibir_danio(cantidad: float, origen: Vector2 = Vector2.INF) -> void:
    ```
  * Preferir `:=` solo cuando el tipo sea obvio a partir del constructor o método tipado; de lo contrario, anotar el tipo explícitamente.
  * Usar `@export` y `@export_group(...)` para parámetros ajustables desde el Inspector, y `@onready` para referencias a nodos hijos.
* **Seguridad con nodos y corrutinas**:
  * Al usar `await get_tree().create_timer(...).timeout`, verificar `is_inside_tree()` antes de modificar propiedades visuales o estado del nodo.
  * Usar `set_deferred(...)` al modificar propiedades físicas (`monitoring`, `disabled`) dentro de callbacks de colisión (`body_entered`, `area_entered`).

---

## 4. Autoloads (Singletons)

Registrados en `project.godot`:
* **`Settings`** (`res://scripts/ui/settings_autoload.gd`): asegura la existencia de los buses `Music` y `SFX` y aplica los ajustes de audio desde `user://settings.cfg`.
* **`SaveManager`** (`res://scripts/ui/save_manager.gd`): persiste en `user://save.cfg` la posición (`global_position`), `salud_actual` y `tanques_reserva` del jugador. Para cargar partida desde el menú principal usa el metadato `cargar_al_iniciar`.
* **`AudioManager`** (`res://scripts/ui/audio_manager.gd`): reproduce la música de exploración/combate en el bus `Music`, gestiona un pool de `AudioStreamPlayer` en el bus `SFX` y conecta automáticamente los clics de botones de la UI.

---

## 5. Manejo de Señales y Comunicación entre Nodos

* **Desacoplamiento mediante grupos + señales**:
  * Los nodos principales se registran en grupos (`"jugadores"`, `"enemigos"`, `"controles_tactiles"`).
  * El jugador emite señales hacia el HUD (`UI.gd`) en lugar de referenciar nodos de interfaz directamente:
    * `salud_cambiada(salud, tanques)`
    * `bilis_cambiada(nuevo_valor)`
    * `inventario_alternado()`
  * Los controles táctiles (`joystick.gd`) emiten `disparar_arpón(direccion: Vector2)` hacia `jugador.gd`.
* **Sincronización inicial**: Dado que `Jugador._ready()` puede ejecutarse antes que `HUB._ready()` en la jerarquía de `NivelBase.tscn`, `UI.gd` debe leer y aplicar el estado inicial del jugador (`salud_actual`, `tanques_reserva`, `bilis_actual`) justo después de conectar las señales.
* **Sistema de daño y tanques de oxígeno**:
  * Los enemigos/trampas invocan `recibir_danio(cantidad, origen)` sobre miembros del grupo `"jugadores"`.
  * Los proyectiles (`arpon.gd`) invocan `recibir_danio(dano)` sobre miembros del grupo `"enemigos"`.
  * Cuando `salud_actual <= 0` y `tanques_reserva > 0`, se consume un tanque (`tanques_reserva -= 1`), se rellena `salud_actual = salud_maxima` y se emite `salud_cambiada(salud_actual, tanques_reserva)` para que el HUD cambie el icono correspondiente de normal (`tanqueOxigeno.png`) a dañado (`tanqueOxigenoDañado.png`).

---

## 6. Máquinas de Estados y Animaciones

* **Jugador (`jugador.gd`)**:
  * **Animaciones**: `AnimationTree` con `AnimationNodeStateMachinePlayback` (`estado_anim`), transicionando entre `idle`, `walk` y `attack`.
  * **Estados de movimiento**: resueltos en `_physics_process(delta)` mediante banderas exclusivas por prioridad (`esta_haciendo_dash`, `tiempo_retroceso > 0.0`, `gancho.esta_enganchado()`, `en_pared`, suelo/aire).
* **Gancho (`gancho.gd`)**:
  * Máquina de estados explícita basada en `enum Estado { INACTIVO, LANZANDO, ENGANCHADO, REGRESANDO }` evaluada con `match estado:` en `_physics_process(delta)`.
* **Enemigos y Jefes (`enemigo_basico.gd`, `jefe_1.gd`)**:
  * Banderas de estado (`esta_atacando`, `puede_hacer_dano`) combinadas con `AnimatedSprite2D`, `Timer` de ataque y habilitación por fotogramas clave de `ZonaDano/CollisionShape2D` (`frame_changed` y `animation_finished`).
