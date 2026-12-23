# Domino community engine — Build 27 source preview

## Español

Este repositorio contiene una selección del motor de dominó de la versión 27, destinada a revisión y propuestas de la comunidad. No es una distribución de la aplicación oficial. Se incluyen el motor TypeScript, el motor Swift, pruebas independientes de reglas y experimentos de estrategia. Los servicios en línea, las interfaces, la marca, las fotos y la música no se incluyen.

**Cómo contribuir:** abra un issue en el repositorio indicando que corresponde a la rama `community-engine-build27`. Incluya una posición reproducible (fichas, extremos, turno, modalidad y semilla si aplica), la jugada esperada y una prueba. Para una propuesta de código, use una rama de trabajo basada en esta rama y solicite revisión antes de integrar.

**Reglas:** el motor web admite parejas de cuatro jugadores y duelo de 14 fichas. En Juego de 14 se reparten las 28 fichas, sin pila; el doble seis abre cada mano de la modalidad de serie por manos, y la serie puede ser al mejor de 3, 5 o 7. Un tranque se resuelve por tantos según las reglas del motor. Las reglas e idea de esta modalidad se acreditan a Ramón Isidro Rodríguez. Las pruebas Swift también cubren el duelo de 7 fichas con robo. La etiqueta del algoritmo no implica que exista una garantía de fuerza en todas las situaciones.

**Licencia:** todavía no se ha elegido una licencia nueva de código abierto para esta selección. El código está disponible para inspección y propuestas por los canales del repositorio, sin conceder aquí una licencia adicional de redistribución o explotación comercial. La aplicación, sus marcas y recursos visuales y sonoros quedan fuera de esta selección.

## English

This is a selected source snapshot of the Build 27 domino engine for community review and proposals, not a distribution of the official app. It contains TypeScript and Swift rules engines, independent rules tests and strategy experiments. The hosted services, UI, brand, photos and music are not included.

**Contribute:** open a repository issue identifying branch `community-engine-build27`. Include a reproducible position (tiles, ends, turn, format and seed where relevant), expected move and test. For code proposals, base a working branch on this branch and request review before integration.

**Rules:** the web engine supports four-player partnerships and 14-tile duels. Game of 14 deals all 28 tiles, with no stock; the double six opens each hand in the hands-scored series mode, which supports best of 3, 5 or 7. Blocks are settled by pip count according to the engine rules. Rules and idea for that format: Ramón Isidro Rodríguez. Swift tests also cover seven-tile draw duels. Solver and bot labels are not a promise of strength in every situation.

**License:** no new open-source license has been selected for this snapshot yet. Code is available for inspection and proposals via repository channels, without an additional redistribution or commercial-use license granted here. The official app, brand and audiovisual resources are outside this snapshot.

## Run locally / Ejecutar localmente

- Node 26 (verified) with built-in TypeScript support. No dependencies to install.
- `npm test` — independent web engine tests.
- `npm run verify:strategy` — exact endgame regression positions.
- `npm run benchmark:strategy` — optional paired-deal experiment (can be computationally intensive; not a publication gate).
- On macOS with Swift: `./test-swift.sh` — standalone native engine rules fixtures. This is not an app or simulator build.

See [SOURCE.md](SOURCE.md) for the source revision and scope.
