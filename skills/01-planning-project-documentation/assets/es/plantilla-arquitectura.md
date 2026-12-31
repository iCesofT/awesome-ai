<!--
Plantilla arc42 (opción en español) para docs/arquitectura.md
Instrucciones para la skill (no copiar estos comentarios de cabecera al documento final):
- Sustituye los <marcadores> por contenido real derivado del análisis.
- Envuelve cada sección generada (y cada bloque ```mermaid``` que contenga) en marcadores
  <!-- gen:start / gen:end --> (ver references/incremental.md).
- Ninguna sección se deja vacía: contenido con evidencia, o "TODO: confirmar — <suposición>".
- Las notas "Qué poner:" son guía para ti; elimínalas del documento final.
-->
# Documentación de arquitectura — \<Nombre del sistema\>

> Documento generado a partir del análisis del código fuente (estructura arc42). Los puntos marcados `TODO: confirmar` requieren validación humana.
>
> **Generado por:** skill `project-documentation` · **Fecha de análisis:** \<YYYY-MM-DD\>

## Tabla de contenidos

1. [Introducción y objetivos](#1-introducción-y-objetivos)
2. [Restricciones de la arquitectura](#2-restricciones-de-la-arquitectura)
3. [Contexto y alcance](#3-contexto-y-alcance)
4. [Estrategia de solución](#4-estrategia-de-solución)
5. [Vista de bloques](#5-vista-de-bloques)
6. [Vista de ejecución](#6-vista-de-ejecución)
7. [Vista de despliegue](#7-vista-de-despliegue)
8. [Conceptos transversales](#8-conceptos-transversales)
9. [Decisiones de arquitectura](#9-decisiones-de-arquitectura)
10. [Requisitos de calidad](#10-requisitos-de-calidad)
11. [Riesgos y deuda técnica](#11-riesgos-y-deuda-técnica)
12. [Glosario](#12-glosario)

## 1. Introducción y objetivos

<!-- Qué poner: propósito del sistema deducido del código/README, funcionalidad esencial (3-7 bullets),
     objetivos de calidad top-3 CON evidencia, y tabla de stakeholders (normalmente TODO: confirmar). -->

## 2. Restricciones de la arquitectura

<!-- Qué poner: restricciones técnicas observadas (versiones de lenguaje/framework fijadas, plataforma
     de despliegue, BD corporativa, convenciones impuestas). Organizativas → TODO: confirmar. -->

## 3. Contexto y alcance

### 3.1. Contexto de negocio

```mermaid
C4Context
    title Diagrama de contexto — <Sistema>
    %% Sustituir por el inventario de integraciones real (fase 3)
```

<!-- Tabla: interlocutor | entrada/salida | descripción. Derivada del inventario de integraciones (fase 3). -->

### 3.2. Contexto técnico

<!-- Tabla de interfaces técnicas: canal (REST/SOAP/cola/fichero...) | protocolo | dirección | evidencia (fichero). -->

## 4. Estrategia de solución

<!-- Qué poner: decisiones fundamentales observables: estilo arquitectónico (monolito/microservicios/hexagonal...),
     stack elegido, patrones dominantes, estrategia de persistencia e integración. Breve: es un resumen. -->

## 5. Vista de bloques

```mermaid
C4Container
    title Diagrama de contenedores — <Sistema>
    %% Un contenedor por repo/servicio/front/BD relevante
```

<!-- Nivel 1: contenedores. Por cada contenedor relevante, subsección 5.N con su diagrama de componentes
     (```mermaid / C4Component```) y tabla: componente | responsabilidad | dependencias destacadas. -->

## 6. Vista de ejecución

<!-- Un subapartado 6.N por flujo clave (fase 5), cada uno con: descripción breve del escenario y por qué
     es relevante, seguido de su ```mermaid``` / sequenceDiagram. Ejemplo de subsección:

### 6.1. <Nombre del flujo>

<descripción>

```mermaid
sequenceDiagram
    title <Nombre del flujo>
```
-->

## 7. Vista de despliegue

<!-- Qué poner: lo que evidencien Dockerfile, docker-compose, manifiestos K8s, pipelines CI/CD, perfiles de config.
     Si no hay evidencia de infraestructura: TODO: confirmar con la suposición razonable. -->

## 8. Conceptos transversales

<!-- Solo los que tengan evidencia: seguridad (authn/authz), gestión de errores, logging/trazabilidad,
     transaccionalidad, caché, i18n, validación. Cada uno con referencia a dónde está implementado. -->

### 8.1. Modelo de datos

<!-- Si aplica (fase 4): incluir el ```mermaid``` / erDiagram + notas: motor de BD, gestión de migraciones,
     tablas técnicas excluidas del diagrama. Si no aplica: indicar que el sistema no tiene persistencia
     propia y eliminar esta subsección. -->

```mermaid
erDiagram
    %% Modelo de datos — sustituir por las entidades reales
```

## 9. Decisiones de arquitectura

<!-- ADRs existentes en el repo si los hay; si no, decisiones significativas deducidas del código
     (¿por qué X?) con estado "deducida — TODO: confirmar motivación". -->

## 10. Requisitos de calidad

<!-- Escenarios de calidad CON evidencia (rendimiento, seguridad, disponibilidad...) — ver fase 6.
     Detalle completo de NFRs en requisitos.md; aquí el árbol de calidad y los escenarios principales. -->

## 11. Riesgos y deuda técnica

<!-- Hallazgos del análisis: dependencias obsoletas/vulnerables, código muerto, acoplamientos peligrosos,
     ausencia de tests en zonas críticas, secretos en código, TODOs/FIXMEs significativos del propio código.
     Esta sección es de las más valiosas del levantamiento: sé concreto (evidencia + impacto). -->

## 12. Glosario

<!-- Términos de dominio encontrados en el código (entidades, estados, jerga) con su significado deducido. -->
