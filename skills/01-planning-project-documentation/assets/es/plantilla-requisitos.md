<!--
Plantilla (opción en español) para docs/requisitos.md
Instrucciones para la skill (no copiar estos comentarios de cabecera):
- Requisitos INFERIDOS del código: el estado por defecto es "inferido"; un humano los promociona a "validado".
- Casos de uso en lenguaje de negocio, agrupados por actor. Criterios en Dado/Cuando/Entonces.
- Envuelve cada caso de uso y cada NFR en marcadores <!-- gen:start / gen:end -->.
-->
# Requisitos — \<Nombre del sistema\>

> Requisitos inferidos del código fuente mediante ingeniería inversa. Estado `inferido` = deducido del comportamiento implementado, pendiente de validación de negocio.

## Tabla de contenidos

1. [Actores](#1-actores)
2. [Casos de uso funcionales](#2-casos-de-uso-funcionales)
3. [Requisitos no funcionales](#3-requisitos-no-funcionales)
4. [Requisitos no deducibles del código](#4-requisitos-no-deducibles-del-código)

## 1. Actores

<!-- Tabla: actor | tipo (humano/sistema) | descripción | evidencia (mecanismo de acceso: rol, pantalla, API key...)
     Los roles de seguridad configurados (p. ej. @PreAuthorize("ROLE_X")) son la mejor evidencia de actores. -->

| Actor | Tipo | Descripción | Evidencia |
|---|---|---|---|
| \<actor\> | humano / sistema | \<descripción\> | \<fichero o config\> |

## 2. Casos de uso funcionales

<!-- Agrupados por actor u área funcional. Formato por caso de uso: -->

### CU-001 — \<Nombre en lenguaje de negocio\>

| Campo | Valor |
|---|---|
| Actor | \<actor\> |
| Objetivo | \<qué consigue el actor\> |
| Disparador | \<acción de usuario / evento / programación horaria\> |
| Estado | inferido |
| Evidencia | `<fichero o endpoint principal>` |

\<Descripción breve del flujo principal en 2-5 frases, en lenguaje de negocio.\>

**Criterios de aceptación**
<!-- Derivados de validaciones, ramas y errores gestionados en el código, y de los tests existentes.
     Incluye siempre los escenarios de error gestionados: son requisitos implementados. -->
- **Dado** \<contexto\>, **cuando** \<acción\>, **entonces** \<resultado observado en el código\>.
- **Dado** \<contexto de error\>, **cuando** \<acción\>, **entonces** \<gestión de error implementada\>.

## 3. Requisitos no funcionales

<!-- Solo con evidencia en código/configuración, o como TODO: confirmar con suposición explícita.
     Formato por NFR: -->

### RNF-001 — \<Nombre\> (\<categoría: seguridad | rendimiento | disponibilidad | trazabilidad | cumplimiento | operabilidad\>)

| Campo | Valor |
|---|---|
| Estado | inferido |
| Evidencia | `<configuración o código que lo implementa>` |

\<Descripción del requisito tal y como está implementado.\>

**Criterios de aceptación**
- **Dado** \<contexto\>, **cuando** \<condición\>, **entonces** \<comportamiento garantizado por la implementación\>.

## 4. Requisitos no deducibles del código

<!-- Lista de NFRs habituales sin evidencia observable, cada uno como:
     * TODO: confirmar — <requisito> — suposición actual: <suposición razonable y por qué>.
     Típicos: SLA/disponibilidad objetivo, volumetría y picos, RTO/RPO, retención de datos, normativa aplicable. -->
