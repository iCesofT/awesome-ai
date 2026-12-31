# Modo incremental: actualizar sin destruir

Objetivo: que la documentación sea regenerable (documentación viva) sin perder el trabajo humano — TODOs resueltos a mano, secciones enriquecidas, decisiones añadidas.

## Marcadores

Todo bloque generado por la skill se delimita con comentarios HTML (válidos en Markdown, invisibles al renderizar):

```markdown
<!-- gen:inicio <id-bloque> hash:<hash> -->
...contenido generado, incluyendo cualquier bloque ```mermaid``` que contenga...
<!-- gen:fin <id-bloque> -->
```

- `<id-bloque>`: identificador estable del bloque (p. ej. `arc42-05-bloques`, `cu-consultar-pedido`, `diagrama-c4-contexto`). Debe ser el mismo entre ejecuciones para poder localizar el bloque.
- `hash:<hash>`: primeros 8 caracteres del SHA-256 del contenido del bloque tal y como se generó (sin los marcadores). Sirve para detectar si un humano lo editó después. Calcúlalo con `sha256sum` sobre el contenido exacto del bloque.

Un diagrama mermaid no es un fichero aparte: es un bloque más, envuelto en sus propios marcadores igual que cualquier sección de prosa o tabla. Esto simplifica el modelo respecto a AsciiDoc/PlantUML, donde el diagrama vivía en un `.puml` independiente.

## Reglas de actualización

Al re-ejecutar sobre un `docs/` existente:

1. **Bloque no modificado** (hash actual del contenido == hash del marcador): regenera el bloque con el análisis nuevo (texto, tabla o diagrama mermaid) y actualiza el hash.
2. **Bloque modificado por humano** (hash no coincide): **no lo sobrescribas.** Conserva el contenido humano y, solo si el análisis nuevo difiere sustancialmente de lo que dice, añade debajo, dentro del bloque:
   `<!-- gen:nota — el análisis actual sugiere: <resumen breve>. Revisar manualmente. -->`
   Esto aplica igual a un diagrama mermaid editado a mano: no se regenera, se anota.
3. **Contenido fuera de marcadores**: es humano por definición. No lo toques, no lo muevas, no lo reformatees.
4. **TODOs resueltos**: si un `TODO: confirmar` generado ya no está (el humano lo resolvió), no lo reintroduzcas — el dato confirmado por el humano prevalece sobre tu inferencia. Sí puedes añadir TODOs nuevos por hallazgos nuevos.
5. **Bloques obsoletos** (el elemento documentado ya no existe en el código, p. ej. un módulo eliminado): si el bloque no fue editado a mano, elimínalo; si fue editado, márcalo con `<!-- gen:nota — el elemento documentado ya no se encuentra en el código. -->`.

## Resumen de cambios

En modo incremental, termina informando: bloques actualizados, bloques respetados por edición manual (con sus `gen:nota` si las hay), bloques eliminados y TODOs nuevos.
