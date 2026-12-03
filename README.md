# Anko — Flashcards con repetición espaciada (iOS)

Proyecto final · Ingeniería en TI · BUAP. Swift + SwiftUI + SwiftData, 100 % local.

Abrir `Anko.xcodeproj` en Xcode, elegir un simulador de iPhone y ejecutar (⌘R). Requiere iOS 17+.

## Arquitectura

| Carpeta | Responsabilidad |
|---|---|
| `Anko/App` | Punto de entrada (`ModelContainer` local, sin CloudKit) y estado de navegación. |
| `Anko/Models` | Modelos SwiftData: `Deck`, `Card`, `ReviewLog`. Carpetas derivadas del nombre con `::` (`DeckPath`). |
| `Anko/Scheduler` | Planificador SM-2 con pasos de aprendizaje, colas de estudio y estadísticas. |
| `Anko/Importer` | Lector ZIP (Compression/DEFLATE), lectura de SQLite con la API C `sqlite3`, motor de plantillas `qfmt/afmt`, limpieza de HTML e incrustación de imágenes. |
| `Anko/Data` | 5 mazos académicos precargados (220 tarjetas). |
| `Anko/Theme` | Tokens de color Material 3 (tema oscuro), tipografía y estilos de botón. |
| `Anko/Views` | Pantallas: Onboarding, Principal, Carpeta, Detalle de mazo, Estudio, Repaso libre, Importar, Progreso, Ajustes. |

## Planificador (SM-2 + pasos de aprendizaje)

| Estado | Otra vez | Difícil | Bien | Fácil |
|---|---|---|---|---|
| Nueva / aprendiendo | 5 min | 10 min | 1 día (gradúa) | 4 días (gradúa) |
| Repaso (intervalo I, facilidad EF) | reaprender 5 min, EF −0.20, I × 0.5 | I × 1.2, EF −0.15 | I × EF | I × EF × 1.3, EF +0.15 |

EF mínimo 1.3. Cada respuesta guarda la fecha real de vencimiento (`due`) en SwiftData, así que los cooldowns persisten al cerrar la app. El repaso libre no modifica la programación.

## Importación .apkg

1. `ZipArchive` lee el directorio central del ZIP y descomprime con `COMPRESSION_ZLIB` (DEFLATE crudo).
2. Se prefiere `collection.anki21`, si no `collection.anki2`. Si sólo existe `collection.anki21b` (Zstandard) se muestra un error claro.
3. `sqlite3` lee `col.models` / `col.decks` (JSON), `notes` y `cards`.
4. `TemplateRenderer` aplica `qfmt`/`afmt`: `{{Campo}}`, `{{#…}}`/`{{^…}}`, `{{FrontSide}}`, `{{cloze:…}}`, `{{hint:…}}`, `{{text:…}}`.
5. Se eliminan `<script>` y `[sound:…]`, las imágenes se incrustan como `data:` URI y la tarjeta se muestra con `WKWebView`.

Limitaciones aceptadas: `.anki21b`, plantillas del esquema nuevo en protobuf (se usa campo 1 → anverso, campo 2 → reverso como respaldo) y audio.
