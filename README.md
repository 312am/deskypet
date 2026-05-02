<<<<<<< HEAD
# deskypet
Objetivo: Crear una app de mascotas virtuales para escritorio. Las mascotas deben mostrarse sobre una ventana transparente, sin bordes y always-on-top, existiendo sobre el escritorio. La app debe permitir cargar spritesheets externos y controlar el comportamiento básico de una o varias mascotas.
=======
# DeskyPet MVP

## Arquitectura breve
1. `DesktopWindow` configura la ventana transparente, sin bordes y always-on-top.
2. `PetManager` crea, elimina, restaura y guarda mascotas activas.
3. `Pet` representa una mascota clickeable y coordina sus controladores.
4. `AnimationController` carga un atlas/grid por mascota y anima rangos por estado.
5. `BehaviorController` decide acciones por intervalo usando probabilidades editables.
6. `WalkAreaController` limita el punto de suelo a area automatica, manual o multiple.
7. `ConfigUI` muestra botones minimos, panel de edicion y dialogo de atlas.
8. `SaveLoadManager` persiste la configuracion local en `user://deskypet_config.json`.
9. Cada mascota guarda atlas, animaciones por estado, posicion, offset, intervalo, probabilidades y area.
10. El sistema solo ejecuta estados que tengan textura cargada.
11. Una mascota nueva usa un placeholder `idle` generado en memoria si no hay sprites.
12. Movimiento MVP: lineal horizontal, izquierda/derecha, con volteo del sprite.
13. Multi-mascota: cada instancia tiene temporizador y configuracion independiente.
14. La UI intenta ser minima: botones `Config` y `Salir`, panel ocultable.
15. La estructura esta preparada para agregar estados, UI avanzada e interacciones futuras.

## Ejecutar en Godot

1. Instala Godot 4.x para Windows.
2. Abre Godot y elige `Import`.
3. Selecciona este archivo: `C:\Users\DobleD\Downloads\deskypet\project.godot`.
4. Presiona `F5` o el boton `Run`.

La ventana se ajusta al tamano de la pantalla principal, queda transparente, sin bordes y always-on-top. En el editor puede verse distinta segun permisos del sistema y compositor de Windows.

## Exportar para Windows

1. En Godot, abre `Project > Export`.
2. Agrega preset `Windows Desktop`.
3. Descarga las plantillas de exportacion si Godot lo solicita.
4. Activa opciones de ventana transparente/borderless si tu version las muestra en el preset.
5. Exporta el `.exe`.

## Uso MVP

- `Config`: abre/cierra el panel.
- `Salir`: cierra la app.
- `1 Mascota > Crear mascota`: crea otra mascota con placeholder.
- `Mascota > Tamano en pantalla`: agranda o reduce el sprite sin tocar el PNG.
- `Sprite`: vincula un PNG por estado y define que frames pertenecen a ese estado.
- `Movimiento`: ajusta intervalo y probabilidades de acciones.
- `Area`: ajusta los limites donde puede moverse.
- `Area > Dibujar area`: arrastra un rectangulo en pantalla para definir el suelo/area caminable.
- `Area > Areas designadas`: lista `Desktop principal` y subareas dibujadas; desde ahi puedes agregar mascotas a cada area.
- `Desktop principal` siempre existe y no se puede borrar; las subareas creadas si pueden borrarse.
- El boton `Area` tambien aparece fuera del config, abajo a la derecha, junto a `Cfg` y `Salir`.
- `Cargar PNG`: asigna una imagen grid al estado seleccionado, por ejemplo `walk -> Walk-Anim.png`.
- `Estado a configurar`: elige `idle`, `walk`, `run`, `drag`, etc.
- `Tamano frame W/H`: define el ancho y alto de cada celda del grid.
- `Offset atlas X/Y`: define donde empieza la grilla dentro de una imagen con espacio vacio arriba/izquierda.
- `Limpiar bordes px`: recorta 1 o 2 pixeles internos para evitar que se vean pixeles del frame vecino.
- `Ajuste dibujo X/Y`: mueve el sprite dibujado sin cambiar el recorte; ayuda a alinear la base visual con el punto de suelo.
- `Fila / columna inicial`: define donde empieza la animacion dentro del atlas.
- `Frames / FPS`: define cuantos frames reproduce y a que velocidad.
- `Frame preview`: permite revisar frame por frame el recorte que se aplicara.
- El marco rojo del preview indica exactamente el area visible final, despues de aplicar `Limpiar bordes px`.
- `Auto desde AnimData.xml`: intenta autollenar tamano, frames y timing desde un XML ubicado junto al PNG cargado.
- `Aplicar animacion al estado`: guarda ese rango para el estado seleccionado.
- Clic izquierdo sobre una mascota: arrastra.
- Clic derecho sobre una mascota: abre submenu con `Comer`, `Dormir`, `Socializar` y `Config`.
- Al soltar una mascota por encima del suelo, cae con gravedad y hace un rebote pequeno.
- Al pasar el cursor sobre una mascota, aparece su nombre.
- Cada mascota dibuja una sombra ovalada bajo el sprite para marcar su punto de suelo.

Los atlas se interpretan como una grilla. Por ejemplo, si cada celda mide `32x32`, `idle` puede ser `fila 0`, `columna inicial 0`, `8 frames`, y `walk` puede ser `fila 1`, `columna inicial 0`, `8 frames`.

## Configurar un atlas como el ejemplo

1. Elige `Estado a configurar`, por ejemplo `walk`.
2. Carga la imagen completa con `Cargar PNG`; queda vinculada a ese estado al presionar `Aplicar`.
3. Mira el preview y determina el tamano de cada celda/frame.
4. Para `Tamano frame W/H`, usa el ancho y alto de una celda, no el tamano total del atlas.
5. Ajusta `Offset atlas X/Y` hasta que `Preview frame seleccionado` muestre el primer sprite real, no el espacio vacio.
6. Usa `Fila` para elegir la fila de animacion, empezando desde `0`.
7. Usa `Columna inicial` para elegir el primer frame de esa animacion, empezando desde `0`.
8. Usa `Frames` para indicar cuantos cuadros consecutivos reproduce.
9. Si se ven pixeles vecinos, sube `Limpiar bordes px` a `1` o `2`.
10. Presiona `Aplicar`.
11. Repite para `idle`, `walk`, `run`, `drag`, etc. Cada estado puede tener otro PNG.

Ejemplo: si `walk` es la tercera fila visible de la grilla, usa `Fila = 2`. Si la grilla empieza despues de espacio vacio, ajusta `Offset atlas X/Y` mirando el preview del frame.

Si la definicion se sale de los limites del atlas, la UI mostrara un mensaje y no aplicara esa animacion.

## Usar los PNG del paquete de ejemplo

Si cargas `Walk-Anim.png`, presiona `Auto desde XML`. La app buscara `AnimData.xml` en la misma carpeta y autollenara `Tamano frame W/H`, `Frames` y un `FPS` calculado desde las duraciones del XML.

Despues ajusta `Fila / columna inicial`. Si la caminata lateral esta en la tercera fila visible, usa `Fila = 2`, `Columna inicial = 0`, `Frames = 8`, y presiona `Aplicar animacion al estado`.

Si el frame seleccionado muestra bien un sprite pero la animacion completa parece saltar, el problema ya no es el recorte: el spritesheet probablemente usa offsets/pivots por frame. El MVP soporta `Ajuste dibujo X/Y` global por animacion; el siguiente paso es importar offsets por frame desde los archivos `*-Offsets.png`.

## Si no ves la mascota caminando

1. En `Sprite`, ajusta `Offset atlas X/Y` hasta que `Preview frame seleccionado` muestre un solo sprite correcto.
2. Presiona `Aplicar animacion al estado`.
3. Presiona `Probar estado seleccionado`; esto centra la mascota y fuerza ese estado.
4. Si quieres probar desde la pestaña de mascota, ve a `1 Mascota`, elige `Forzar estado = walk` y presiona `Probar estado forzado`.
5. Si aparece quieta, revisa que el estado sea exactamente `walk`; solo `walk` y `run` activan movimiento horizontal automatico.
6. Si no aparece, presiona `Centrar y reset area` y revisa que el recorte no sea transparente.

Nota: las coordenadas de la mascota usan el viewport de Godot, no el tamano fisico del monitor. Si ves una posicion como `Y=886` en un viewport de `720px`, la mascota esta fuera de pantalla; `Centrar y reset area` corrige ese caso.

## Limitaciones conocidas

- El click-through de la zona transparente depende de soporte de ventana por pixel y puede variar entre versiones de Godot/Windows.
- No hay editor visual de multiples rectangulos; se ingresan como texto: `x,y,w,h;x,y,w,h`.
- Las probabilidades editables cubren `idle`, `walk` y `run`; otros estados se pueden forzar manualmente.
- No hay interaccion entre mascotas ni fisicas complejas.
- Hay preview del atlas, pero todavia no hay overlay de grilla clickeable; las filas/columnas se configuran con numeros.
- El MVP no interpreta todavia offsets por frame desde `*-Offsets.png`; por eso algunos sprites pueden verse con jitter aunque el recorte sea correcto.

## Proximos pasos

1. Agregar editor visual de areas caminables.
2. Agregar overlay visual del atlas con grid clickeable y playback por estado.
3. Importar offsets por frame desde `*-Offsets.png` para eliminar jitter visual en spritesheets complejos.
4. Agregar click-through real para zonas transparentes y focus handling avanzado en Windows.
5. Crear sistema de estados extensible con acciones custom.
6. Empaquetar plantilla de exportacion y un instalador simple.
>>>>>>> bad516e (primer commit)
