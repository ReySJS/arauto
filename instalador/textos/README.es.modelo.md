<!-- Gerado de instalador/textos/README.es.modelo.md por instalador/gerar.py --textos. Edite o modelo, não este arquivo. -->
# {NOME}

[Português](README.md) · [English](README.en.md) · **Español**

**Una sesión de Claude Code que se ocupa de las demás y con la que conversas por voz.** {NOME} crea esa sesión, tu Central, en la app de Claude para Windows, y la llama con un atajo de teclado.

![Demostración, con app, sesiones y conversación simuladas: la Central cuenta cómo van tres sesiones, trae la pregunta de una de ellas y espera el sí antes de publicar](docs/es/central.png)

**[Descargar el instalador](../../releases/latest)** · Windows 10 u 11 de 64 bits · en español, portugués e inglés · gratis, licencia MIT

Proyecto de la comunidad, no oficial y sin vínculo con Anthropic.

## Qué hace la Central

Hablas con una sola sesión, y ella se ocupa de las demás:

- **Estado:** te dice cómo va cada sesión y qué espera de ti.
- **Mensajes:** envía mensajes a las sesiones y te trae la respuesta.
- **Sesiones nuevas:** propone el título y la petición y, con tu «sí», abre la sesión, que ya sabe que debe avisar a la Central cuando termine o necesite una decisión.
- **Preguntas:** te trae las de las otras sesiones una por una y les devuelve tu respuesta.
- **Vistas previas:** cuando una sesión avisa que tiene una imagen, un video o una página para que la veas, muestra en la propia conversación la imagen o el video principal, con el enlace y la pregunta.
- **Tu «sí»:** pide confirmación antes de publicar, borrar o archivar.

Todo esto sale de las instrucciones que {NOME} escribe para la Central. Son orientaciones para una sesión de Claude, no un bloqueo: puede equivocarse, y los permisos de Claude Code siguen siendo tu protección.

## El atajo y el holograma

**Win+Alt+C** trae la Central al frente, o la crea si todavía no existe. En la barra de tareas, o donde quieras en la pantalla, una esfera de partículas acompaña la conversación: en reposo, escuchando, pensando y hablando. Mientras la Central se abre, la esfera gira deprisa y el texto de al lado dice en qué paso está.

![El holograma suelto en la pantalla y en la barra de tareas, pasando por abriendo, escuchando, pensando, hablando y en reposo](docs/es/animacao.gif)

## A tu manera

Tú eliges cómo te llama la Central, en qué idioma responde, su forma de hablar y reglas adicionales. El holograma puede ir a la derecha o a la izquierda de la barra de tareas, en una de las cuatro esquinas o suelto donde quieras. Viene sin fondo y sin borde, y tú decides qué se ve: el texto, el sonido de la voz, el fondo, el borde y la transparencia de la esfera. Hay ocho colores, para las ventanas y para el holograma, juntos o por separado, y tres fondos de ventana: blanco, crema y grafito. Los cambios se ven al momento, en Configurar, en la pestaña Visual.

El programa habla español, portugués e inglés. Se abre en el idioma de tu Windows, o en inglés si es otro, y puedes cambiarlo arriba, en Configurar. Si ya usabas una versión anterior, sigue en portugués hasta que lo cambies. Son tres idiomas separados y sirve cualquier combinación: el del programa, el de las respuestas de la Central y el de la app de Claude, que {NOME} detecta por sí mismo.

![Los cinco estados, suelto en la pantalla y en la barra de tareas oscura y clara: en reposo, escuchando, pensando, hablando y abriendo](docs/es/estados.png)

![Los ocho colores: verde claro, naranja, amarillo, ámbar, coral, turquesa, violeta y azul](docs/es/cores.png)

## Instalar

1. En la [página de versiones](../../releases/latest), descarga el archivo que termina en `-instalador.exe`, ábrelo y elige el idioma. Todavía no tiene firma digital, así que Windows puede mostrar una advertencia.
2. Responde a las preguntas: tu nombre, el idioma en que responde la Central y la forma de hablar. Solo el nombre es obligatorio.
3. Pulsa **Win+Alt+C** y conversa. La primera vez se crea la Central: no toques el ratón ni el teclado hasta que aparezca el aviso. Esta creación automática todavía es nueva, y más aún con la app de Claude en inglés o español, porque los nombres de los botones en esos idiomas salieron de los archivos de la app y todavía no se comprobaron en el uso. Si se detiene, el aviso muestra cómo terminar desde la propia app.

<img src="docs/es/configurar.png" width="900" alt="Las dos pestañas de la ventana de configuración, con la elección del idioma del programa arriba. Central: nombre, tratamiento, idioma, forma de hablar, reglas adicionales y entorno. Visual: lugar, posición, fondo, tamaño y colores del holograma y de las ventanas">

*La ventana de configuración, con datos de ejemplo. La imagen se hizo fuera de Windows: la fuente y los bordes cambian un poco.*

Necesitas Windows 10 u 11 de 64 bits y la app de Claude instalada, en español, portugués o inglés, con tu cuenta y Claude Code en la nube. El programa avisa cuando hay una versión nueva y, con un clic en «Actualizar ahora», la descarga, la comprueba, la instala encima y se vuelve a abrir; tu configuración se conserva. También puedes instalarla encima a mano. El archivo `AutoHotkey-…-codigo-fonte.zip` de esa página es el código fuente de AutoHotkey, que va dentro del programa y cuya licencia lo exige; no lo necesitas. Lo que cambió en cada versión está en el [CHANGELOG](CHANGELOG.md), en portugués.

## Usar

El menú se abre con el botón derecho en el holograma o en el icono junto al reloj: abrir la Central, configurar, mostrar el holograma y **Acerca de…**, con la versión, las actualizaciones y el diagnóstico. El clic izquierdo atraviesa el holograma y va a lo que está detrás. Para poner el holograma donde quieras, elige **Fuera de la barra** y **Libre** en Configurar, en la pestaña Visual; a partir de ahí, basta con arrastrarlo cuando quieras. En la barra de tareas usa un espacio vacío del lado elegido, o del otro; si no hay sitio en ninguno, vuelve a la posición anterior y avisa. Dos opciones vienen desactivadas: **Activar la voz al abrir la Central**, que solo hace clic si no hay una llamada en curso, e **Iniciar con Windows**.

En Configurar, **Reglas adicionales** admite todo lo demás que tu Central deba saber o seguir, una regla por línea. Cambiar las respuestas vale para la próxima Central que se cree; la que ya existe sigue con las instrucciones que recibió.

La Central se crea en el entorno de nube que la app de Claude ya usa. Para elegir otro, marca **Otro, que indico por su nombre** en Configurar y escribe su nombre, o también el código, que empieza por `env_`. El nombre tiene que ser igual al de la lista «Entornos» de la app. Antes de crear nada, el programa comprueba en la pantalla que el entorno es de nube; cuando la pantalla no lo muestra, te lo pregunta una vez; sin tu confirmación, no crea nada.

## Privacidad

Tu configuración se queda solo en tu ordenador, en `%LOCALAPPDATA%\{PASTA}`, y nunca en este repositorio. Al crear la Central, tus respuestas entran en las instrucciones que la app de Claude le envía. Actualizar y reinstalar no borran la configuración; la desinstalación pregunta antes. El programa lee los medidores de volumen de Windows, sin abrir el micrófono ni grabar audio.

Lo único que hace en internet sin que se lo pidas es preguntar a GitHub cuál es la última versión: una vez al día, al abrirse o mientras está abierto, y solo después de configurado. Si no hay respuesta, lo intenta más tarde, sin avisar. La consulta es igual para todo el mundo y no incluye tu nombre, tu configuración ni la versión que usas. Como en cualquier acceso a internet, GitHub ve tu dirección IP. Si hay una versión nueva, avisa una vez y la muestra en el menú, con un punto en el holograma y en el icono, y en «Acerca de…», con lo que cambió, que se lee de este repositorio cuando abres esa ventana; el instalador solo se descarga si haces clic en «Actualizar ahora». Antes de instalar, comprueba que el archivo tiene el tamaño y la suma SHA-256 que indica GitHub. Eso garantiza que el archivo de la página de la versión llegó completo, pero no sustituye a la firma digital, que el programa todavía no tiene. Para desactivar el aviso, desmarca **Avisar cuando haya una versión nueva** en «Acerca de…»: así solo pregunta cuando haces clic en «Buscar actualizaciones ahora».

El holograma aparece en capturas, grabaciones y pantallas compartidas. Desaparece de ellas solo por un instante, cuando el propio programa necesita leer la pantalla, para no tapar un botón. Para ocultarlo, desmarca **Mostrar el holograma** en el menú.

## Problemas

- **Se detuvo a la mitad:** el aviso dice cómo terminar desde la propia app. «Copiar diagnóstico», en el aviso y en «Acerca de…», reúne lo que ayuda a entender el problema, sin tu nombre, tus reglas, el entorno, enlaces ni títulos de sesiones.
- **La app de Claude no está en español, portugués ni inglés:** el programa todavía no conoce los botones en otros idiomas. Te avisa y muestra cómo crear la Central a mano desde la app; después, Win+Alt+C la encuentra en cualquier idioma.
- **El holograma no reacciona a la conversación:** consulta «Medidores de sonido» en «Acerca de…».
- **Windows lo bloqueó:** el programa todavía no tiene firma digital. No desactives la protección.

## Contribuir

¿Encontraste un problema o tienes una idea? Abre una [issue](../../issues), en español si lo prefieres. Para enviar un cambio, consulta la [guía de contribución](CONTRIBUTING.md), en inglés.

## Por dentro

Son dos procesos. El principal (`app/principal.ahk`) tiene el icono, el holograma, la configuración, el atajo de teclado, el aviso de versión nueva (`app/atualizacao.ahk`) y la actualización (`app/atualizar.ahk`). El auxiliar (`app/auxiliar.ahk`) se abre solo para manejar la app de Claude, o para descargar una versión nueva (`app/baixar.ahk`), y se cierra enseguida: si falla, el principal continúa. Los botones de la app se encuentran y se accionan por su nombre, con UI Automation (`app/acessibilidade.ahk`). Cuando alguno no aparece por esa vía, se recurre a la imagen, al color o a la lectura de texto (`app/botoes.ahk`, que también se ocupa del botón de enviar). Los menús y selectores los abre y los lee `app/lista.ahk`, que comprueba qué cambió en la pantalla antes de cada acción. Sus nombres en cada idioma están en `app/nomes-do-app.ahk`: los de portugués se comprobaron en la app; los de inglés y español se leyeron en sus archivos de traducción y falta comprobarlos en el uso. Si alguno no coincide, usa «Copiar diagnóstico»: incluye los nombres de los botones, sin títulos de sesiones. Lo que todavía no se comprobó en la app real está marcado en el código con `A-CONFIRMAR-NO-APP`.

Los textos del programa están en `app/idiomas`, un archivo por idioma (`pt.txt`, `en.txt` y `es.txt`), que lee `app/idioma.ahk`. Para añadir un idioma, consulta la [guía de contribución](CONTRIBUTING.md#add-a-language).

El nombre del producto está solo en `produto.ini`. Para cambiarlo, edita ese archivo y ejecuta `python instalador/gerar.py --textos`.

`instalador/gerar.py` monta los paquetes: el instalador y dos zips para quien trabaja con el código, que quedan solo en la página de la ejecución en Actions. El workflow de `.github/workflows/` lo hace en Windows, prueba la instalación, el aviso de versión nueva y la actualización, incluidas las que salen mal, y, al recibir una etiqueta como `v1.2.3`, publica la versión con el instalador y el código fuente de AutoHotkey. La descripción es solo la sección de esa versión en `CHANGELOG.md`, que es obligatoria; si el archivo cambia en `main`, se corrigen las páginas ya publicadas.

### Ideas para más adelante

Nada de esto existe todavía. Despertarlo por voz sería un tercer proceso, separado y desactivado de fábrica, porque necesitaría mantener el micrófono abierto; al oír la palabra acordada, le pediría al principal el mismo `OpenCentral()`, con la opción de activar la voz.

## Licencia

[MIT](LICENSE). Los componentes de terceros tienen sus propias licencias: consulta `instalador/textos/LICENCIAS.txt`.
