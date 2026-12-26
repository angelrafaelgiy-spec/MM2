# Raise a Leviathan

Pesca, alimenta a tu monstruo, mira cómo crece, rompe su acuario y conviértelo en rey del océano.

## Probarlo
1. Descarga y abre `RaiseALeviathan.rbxlx` en Roblox Studio.
2. En tu otro proyecto, selecciona tus pescados y pulsa Ctrl+C.
3. En este, haz clic derecho en `ReplicatedStorage > Pescados` y elige **Paste Into**.
4. Pulsa **Play**. Si la carpeta está vacía, se usan 10 peces de ejemplo.

Dentro de Studio el monstruo crece x10 y no se guarda nada. En el juego publicado, sí.

## Copia de la versión anterior
`respaldo/RaiseALeviathan_v1.rbxlx` es el juego tal como estaba antes del rediseño visual.

## Instalar los scripts a mano
Solo hace falta si no quieres usar el `.rbxlx`. Respeta el nombre y el tipo de cada objeto.

| Archivo | Ruta en Studio | Tipo |
|---|---|---|
| `src/shared/*.luau` | `ReplicatedStorage > Compartido` (Folder) | ModuleScript |
| `src/server/Principal.server.luau` | `ServerScriptService > Leviathan` (Folder) `> Principal` | Script |
| resto de `src/server/*.luau` | `ServerScriptService > Leviathan` | ModuleScript |
| `src/client/Principal.client.luau` | `StarterPlayer > StarterPlayerScripts > LeviathanCliente` (Folder) `> Principal` | LocalScript |
| resto de `src/client/*.luau` | `StarterPlayerScripts > LeviathanCliente` | ModuleScript |

Tus pescados van en la carpeta `ReplicatedStorage > Pescados`. El mapa lo genera el servidor al pulsar Play: si quieres cambiarlo, edita `Mundo` y `Decorado`, no las piezas.

## Tus pescados
- Valen `Model`, `Tool`, `MeshPart` y `Part`. Cada uno necesita un nombre distinto.
- Rareza: mételos en una subcarpeta `Común`, `Raro`, `Épico`, `Legendario` o `Mítico`, o ponles el atributo de texto `Rareza`. Sin eso, los más grandes son los más raros.
- Elemento (decide la mutación): atributo de texto `Elemento` con `Fuego`, `Hielo`, `Abisal`, `Trueno` o `Veneno`. Sin eso, se asigna uno fijo según el nombre.

## Ajustes
Todo está en `ReplicatedStorage > Compartido > Config`: crecimiento, rarezas, huevos, combate y sonidos.

## Antes de publicar
- Limita el servidor a 10 jugadores (hay 10 acuarios).
- Los sonidos de `Config.SONIDOS` son los que trae Roblox. El rugido y el cristal son provisionales: cámbialos por los tuyos.
- Prueba en Studio con dos jugadores (`Test > Clients and Servers`) y en un celular real.

## Desarrollo
- `rojo build -o RaiseALeviathan.rbxlx`
- `lune run tests/reglas`
- `lune run tests/simulacion RaiseALeviathan.rbxlx "" propios` (también `muerte` y `ritmo`)

`capturas/` contiene vistas previas hechas con el simulador, no con Roblox Studio.

La simulación no es Roblox: detecta errores de código y de flujo, no de física, red ni aspecto final.
