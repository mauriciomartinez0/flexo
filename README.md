# Flexo

App de iOS para estirar y ganar flexibilidad: rutinas guiadas con temporizador, biblioteca de 123 estiramientos,
rutinas propias, rachas, recordatorios y registro en Salud.

## Funciones

- **12 rutinas** listas: Despertar, Pausa de oficina, Cuerpo completo, Espalda baja, Caderas, Isquiotibiales,
  Hombros y cuello, Antes de dormir, Después de correr, Calentamiento dinámico, Rodillo de espuma y Flexibilidad avanzada.
- **Sesión guiada**: fotos del movimiento, círculo de tiempo, preparación, cambio de lado automático en estiramientos
  unilaterales, pitidos, voz en español y vibración. Se puede pausar, saltar o repetir.
- **Biblioteca** con búsqueda y filtros por zona, nivel y material, e instrucciones paso a paso.
- **Rutinas propias**: elige estiramientos, ordénalos y ajusta los segundos de cada uno.
- **Progreso**: racha actual y mejor racha, minutos por semana, gráfica de 4 semanas, historial y el *Flexómetro*
  (constancia de las últimas 3 semanas, de 0 a 100).
- **Bienvenida** que pregunta nivel y zonas, y recomienda rutinas.
- **Recordatorio diario** y **Apple Salud** (cada sesión se guarda como entrenamiento de flexibilidad).

Las instrucciones de cada estiramiento están en inglés, como en el dataset original; los nombres están traducidos.

## Estructura

```
App/                       App de iOS (SwiftUI, iOS 17+)
  Sources/                 Vistas, modelo de la app y servicios (sonido, voz, Salud, recordatorios)
  Resources/Stretches/     Fotos de cada estiramiento (2 por ejercicio)
Packages/FlexoKit/         Lógica sin UI: modelos, rutinas, temporizador de sesión, rachas. Compila en Linux.
Data/nombres_es.json       Nombres en español
Data/lados.json            Qué estiramientos se hacen lado a lado (corrige la detección automática)
Scripts/fetch_dataset.py   Vuelve a descargar el dataset y las fotos
Scripts/make_sounds.py     Genera los pitidos de la sesión (App/Resources/Sounds)
project.yml                Definición del proyecto para XcodeGen
```

## Compilar

**En una Mac con Xcode 16 o posterior:**

```sh
brew install xcodegen
xcodegen generate
open Flexo.xcodeproj
```

Para instalarla en un iPhone, en `project.yml` cambia `PRODUCT_BUNDLE_IDENTIFIER` (`com.example.flexo`) por uno
tuyo y agrega `DEVELOPMENT_TEAM: <tu equipo>` bajo `settings.base`. Salud necesita un App ID registrado en tu
cuenta de desarrollador.

**Sin Mac:** sube el proyecto a GitHub. El workflow `.github/workflows/build.yml` corre las pruebas y compila la app
en una Mac de GitHub Actions con cada push.

**Solo la lógica (Linux o Mac):**

```sh
swift test --package-path Packages/FlexoKit
```

## Datos

Ver [DATA-LICENSE.md](DATA-LICENSE.md). Para actualizar el dataset: `python3 Scripts/fetch_dataset.py`.

> Flexo no sustituye el consejo médico. Estira sin dolor.

## Instalar en el iPhone desde Linux (xtool)

El proyecto también es un paquete de SwiftPM (`Package.swift` + `xtool.yml`) que
[xtool](https://github.com/xtool-org/xtool) compila e instala sin Mac:

1. Conecta el iPhone por USB, desbloquéalo y acepta "Confiar en este ordenador".
   En el iPhone activa **Ajustes → Privacidad y seguridad → Modo de desarrollador**.
2. `xtool devices` debe mostrar el iPhone.
3. `xtool dev` compila, firma e instala la app (`xtool dev build` solo compila).
4. La primera vez, en el iPhone: **Ajustes → General → VPN y gestión de dispositivos**,
   y confía en tu Apple ID.

Con una cuenta gratuita de Apple la firma dura 7 días: vuelve a ejecutar `xtool dev` para renovarla.
