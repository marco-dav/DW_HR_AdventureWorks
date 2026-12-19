# Data Warehouse de RRHH sobre AdventureWorks

Data mart de Recursos Humanos construido de punta a punta: modelado dimensional (Kimball), base de datos del DW, ETL con SSIS y una arquitectura pensada para crecer a un data warehouse empresarial mediante **dimensiones conformes**.

Proyecto de portafolio que simula el trabajo en una empresa que recién inicia su capa analítica: primero el data mart de RRHH y, después, nuevos marts que reutilizan las dimensiones compartidas.

---

## Resumen

| | |
|---|---|
| **Origen** | AdventureWorks (OLTP de Microsoft), esquemas `HumanResources` y `Person` |
| **Destino** | Base de datos `DW_AdventureWorks` en SQL Server |
| **Modelo** | Esquema en estrella, con dimensiones compartidas (`Common`) y un esquema por data mart (`HR`) |
| **ETL** | SQL Server Integration Services (SSIS), dos proyectos: `ETL_Common` y `ETL_HR` |
| **Cargas** | Mixtas: dimensiones con inserción/actualización, compensación incremental y headcount con recarga completa |
| **Evolución** | Arquitectura preparada para incorporar nuevos data marts; el cubo SSAS Tabular y los informes de Power BI ya están incluidos |

## Preguntas de negocio que responde el modelo

- ¿Cuántos empleados tenía la empresa al cierre de cada mes, por departamento y por turno?
- ¿Cuál es la antigüedad promedio de la plantilla y cómo evoluciona?
- ¿Cuántas contrataciones hubo por año, trimestre o mes?
- ¿Cómo evolucionó la tarifa de cada empleado y cuánto subió en cada cambio (variación porcentual)?
- ¿Cómo se distribuye el personal por ciudad, estado y país?

## Arquitectura

```mermaid
flowchart LR
    A[("AdventureWorks<br/>OLTP")] --> B["ETL_Common<br/>SSIS"]
    B --> C[("Esquema Common<br/>DimDate, DimGeography")]
    A --> D["ETL_HR<br/>SSIS"]
    C --> D
    D --> E[("Esquema HR<br/>dimensiones y hechos")]
    E -.-> F["Cubo SSAS Tabular<br/>"]
    F -.-> G["Power BI<br/>"]
```

**Una sola base de datos, un esquema por área.** Las dimensiones que usarán varios data marts viven en `Common` y cada mart tiene su propio esquema. Así un segundo mart (por ejemplo, Ventas) reutiliza `DimDate` y `DimGeography` sin copiarlas.

| Esquema | Contenido |
|---|---|
| `Common` | `DimDate`, `DimGeography` (dimensiones conformes) |
| `HR` | `DimEmployee`, `DimDepartment`, `DimShift`, `FactHeadcountMonthly`, `FactCompensation` |

## Modelo dimensional

```mermaid
erDiagram
    DimDate ||--o{ FactHeadcountMonthly : "DateKey"
    DimDate ||--o{ FactCompensation : "DateKey"
    DimDate ||--o{ DimEmployee : "HireDateKey"
    DimGeography ||--o{ DimEmployee : "GeographyKey"
    DimEmployee ||--o{ FactHeadcountMonthly : "EmployeeKey"
    DimEmployee ||--o{ FactCompensation : "EmployeeKey"
    DimDepartment ||--o{ FactHeadcountMonthly : "DepartmentKey"
    DimShift ||--o{ FactHeadcountMonthly : "ShiftKey"

    DimDate {
        int DateKey PK
        date FullDateAlternateKey UK
    }
    DimGeography {
        int GeographyKey PK
        nvarchar City
        nvarchar StateProvinceCode
        nvarchar CountryRegionCode
    }
    DimEmployee {
        int EmployeeKey PK
        int BusinessEntityID UK
        nvarchar FullName
        nvarchar JobTitle
        int HireDateKey FK
        int GeographyKey FK
    }
    DimDepartment {
        int DepartmentKey PK
        smallint DepartmentID UK
        nvarchar DepartmentName
    }
    DimShift {
        int ShiftKey PK
        tinyint ShiftID UK
        nvarchar ShiftName
    }
    FactHeadcountMonthly {
        int DateKey PK, FK
        int EmployeeKey PK, FK
        int DepartmentKey FK
        int ShiftKey FK
        tinyint Headcount
        int TenureMonths
    }
    FactCompensation {
        int DateKey PK, FK
        int EmployeeKey PK, FK
        tinyint PayFrequency
        decimal Rate
        decimal PreviousRate
        decimal ChangePct
    }
```

### Dimensiones

| Dimensión | Esquema | Grano (una fila por...) | Llave de negocio | Origen |
|---|---|---|---|---|
| `DimDate` | `Common` | día, de 2005-01-01 a 2014-12-31 | `FullDateAlternateKey` | Generada por script |
| `DimGeography` | `Common` | ciudad + estado + país | ciudad + código de estado + código de país | `Person.Address`, `StateProvince`, `CountryRegion` |
| `DimEmployee` | `HR` | empleado | `BusinessEntityID` | `HumanResources.Employee`, `Person.Person` y la dirección |
| `DimDepartment` | `HR` | departamento | `DepartmentID` | `HumanResources.Department` |
| `DimShift` | `HR` | turno | `ShiftID` | `HumanResources.Shift` |

### Tablas de hechos

| Tabla de hechos | Tipo | Grano (una fila por...) | Llave primaria | Medidas |
|---|---|---|---|---|
| `FactHeadcountMonthly` | Snapshot periódico | empleado al cierre de cada mes | (`DateKey`, `EmployeeKey`) | `Headcount`, `TenureMonths` |
| `FactCompensation` | Transaccional | empleado y cambio de tarifa | (`DateKey`, `EmployeeKey`) | `Rate`, `PreviousRate`, `ChangePct` |

> `Headcount` es una medida **semiaditiva**: se suma entre empleados, pero entre meses se toma el último cierre o el promedio, nunca la suma.

El mapeo completo de origen a destino (campo, tabla, tipo y transformación) está en [`Mapeo_DM_RRHH.xlsx`](Mapeo_DM_RRHH.xlsx).

## Decisiones de diseño

- **Llaves sustitutas.** `DimDate` usa `DateKey` con formato `yyyymmdd`; las demás dimensiones usan una llave entera `IDENTITY` y conservan la llave del sistema origen como llave de negocio única (`UNIQUE`).
- **Filas "Unknown".** El paquete `ETL_Common` inserta la fila `-1` en `DimDate` y `DimGeography`. Las dimensiones `HR` no tienen filas Unknown implementadas.
- **Dimensiones conformes.** `DimDate` y `DimGeography` están en un esquema compartido para reutilizarlas en futuros data marts.
- **Dimensión de fecha con varios roles.** `DimDate` se usa como fecha del hecho y como fecha de contratación en `DimEmployee` (`HireDateKey`).
- **Estrella, no copo de nieve.** La ubicación del empleado se resuelve con una llave hacia `DimGeography`, y en la capa semántica se expone aplanada.
- **Historial tipo 1.** Los cambios en un empleado sobrescriben el valor anterior. El tipo 2 (historial de versiones) queda como mejora futura.
- **Datos sensibles fuera del DW.** No se carga `NationalIDNumber`, porque el análisis no lo necesita.
- **Sin rama de eliminación.** Los flujos de dimensiones no eliminan filas; la fila Unknown de `Common` tampoco existe en el origen.
- **Nombres y convenciones.** PascalCase (`DimEmployee`, `FactHeadcountMonthly`), llaves terminadas en `Key`, restricciones con prefijo `PK_`, `FK_` y `UQ_`.

## ETL

Dos proyectos SSIS en soluciones de Visual Studio separadas, uno por área:

| Proyecto | Carga | Patrón |
|---|---|---|
| `ETL_Common` | `DimDate`, `DimGeography` | `DimDate` generada con un CTE recursivo; `DimGeography` con un Lookup que inserta solo las filas nuevas |
| `ETL_HR` | `DimShift`, `DimDepartment`, `DimEmployee` | Dos orígenes (OLTP y DW), Merge Join (full outer), Conditional Split con salidas de nuevos y actualizados |
| `ETL_HR` | `FactCompensation` | Incremental de solo inserción: Lookup de `EmployeeKey` y Lookup contra la propia tabla de hechos para descartar lo ya cargado |
| `ETL_HR` | `FactHeadcountMonthly` | Recarga completa: el paquete ejecuta `TRUNCATE TABLE` y vuelve a cargar todos los meses |

**Orden de ejecución**

1. `ETL_Common`: filas Unknown, `DimDate`, `DimGeography`.
2. `ETL_HR`, dimensiones (en un contenedor de secuencias): `DimShift`, `DimDepartment`, `DimEmployee`.
3. `ETL_HR`, hechos: `FactCompensation` y `FactHeadcountMonthly`.

**Técnicas destacadas**

- Consultas T-SQL con CTE recursivos (generación del calendario y de los cierres de mes).
- Función de ventana `LAG` para calcular la tarifa anterior y la variación porcentual por empleado.
- Edad calculada de forma exacta, sin funciones auxiliares en la base de origen.
- Cargas repetibles: compensación descarta registros ya cargados; `FactHeadcountMonthly` se trunca y reconstruye en cada ejecución.
- Resolución de llaves sustitutas con transformaciones Lookup. Las dimensiones `HR` no tienen una fila Unknown implementada para resolver claves faltantes.

## Calidad de datos y validaciones

Las cantidades dependen de la base AdventureWorks utilizada y del resultado de ejecutar los paquetes; no se fijan aquí como valores verificados. Después de la carga, usa estas consultas de control:

```sql
-- No debe devolver filas: un empleado por mes como máximo
SELECT DateKey, EmployeeKey, COUNT(*) AS Filas
FROM HR.FactHeadcountMonthly
GROUP BY DateKey, EmployeeKey
HAVING COUNT(*) > 1;

-- Debe coincidir con el total de empleados del origen (290)
SELECT SUM(Headcount) AS Empleados
FROM HR.FactHeadcountMonthly
WHERE DateKey = 20141231;

-- Reconciliación de compensación contra el origen
SELECT COUNT(*) FROM AdventureWorks.HumanResources.EmployeePayHistory;
SELECT COUNT(*) FROM HR.FactCompensation;
```

## Limitaciones conocidas del origen

AdventureWorks es una base de ejemplo, y eso condiciona el análisis. Estas limitaciones están documentadas a propósito:

- **No hay fecha de salida de los empleados.** No se puede calcular rotación real, y el headcount solo crece con el tiempo.
- **El cargo actual no tiene historial.** `HumanResources.Employee` guarda solo el valor vigente, por lo que el tipo 2 solo se puede demostrar simulando cambios en el origen.
- **Las horas de vacaciones son valores actuales**, no históricos.
- **Pocos traslados entre departamentos**: la mayoría de los empleados tiene un único registro en `EmployeeDepartmentHistory`.
- **La edad se calcula en la fecha de carga** y no se incluye en la detección de cambios, para que no marque a todos los empleados como modificados cada año.

## Cómo reproducirlo

**Requisitos**

- SQL Server 2025 y SQL Server Management Studio (los proyectos SSIS tienen como destino `SQLServer2025`).
- Base de datos de ejemplo AdventureWorks restaurada. El repositorio incluye [`AdventureWorks2025.bak`](../DATABASES/OLTP/Backup/AdventureWorks2025.bak); también se puede usar la [descarga oficial](https://learn.microsoft.com/sql/samples/adventureworks-install-configure).
- Visual Studio con la extensión *SQL Server Integration Services Projects*.
- *Microsoft OLE DB Driver for SQL Server* (`MSOLEDBSQL`), utilizado por los paquetes SSIS.
- Una instancia de SSAS Tabular para publicar y procesar el modelo.

**Pasos**

1. Restaura AdventureWorks desde el backup incluido o desde la fuente oficial. Asegúrate de que el nombre de la base coincida con el configurado en los paquetes.
2. Ejecuta [`Create_DW.sql`](../SQL/Create_DW.sql) para crear la base del DW, los esquemas y las tablas. Antes, ajusta las rutas absolutas de los archivos MDF/LDF a una ubicación accesible para el servicio de SQL Server. [`Query_Dimensiones.sql`](../SQL/Query_Dimensiones.sql) contiene consultas de extracción de referencia; no es un script de instalación.
3. Abre por separado [`ETL_Common.slnx`](../DW_AdventureWorks/ETL_Common/ETL_Common.slnx) y [`ETL_HR.slnx`](../DW_AdventureWorks/ETL_HR/ETL_HR.slnx) en Visual Studio. Ajusta las conexiones (en los paquetes actuales aparece el servidor `MARCO`) y ejecuta primero `ETL_Common`, después `ETL_HR`.
4. Para el modelo semántico, abre [`Cubo_HR.slnx`](../DW_AdventureWorks/Cubo_HR/Cubo_HR.slnx), configura la instancia de SSAS Tabular y publica/procesa el modelo.
5. Ejecuta las consultas de control de la sección anterior.

## Estructura del repositorio

```
.
├── DATABASES/               Backup OLTP y archivos de datos/log del DW
├── docs/                    Mapeo en Excel y README.md
├── SQL/                     DDL del DW y consultas de extracción
├── DW_AdventureWorks/
│   ├── ETL_Common/          Solución y paquete SSIS de dimensiones compartidas
│   ├── ETL_HR/              Solución y paquete SSIS del data mart de RRHH
│   └── Cubo_HR/             Solución y modelo SSAS Tabular
└── PowerBI/                 Informe .pbix, plantilla .pbit y PDF ejecutivo
```

## Estado del proyecto

- [x] Modelado dimensional del data mart de RRHH
- [x] Base de datos `DW_AdventureWorks` con esquemas `Common` y `HR`
- [x] ETL de dimensiones compartidas
- [x] ETL de dimensiones y tablas de hechos de RRHH (headcount con recarga completa)
- [x] Cubo SSAS Tabular con medidas DAX y jerarquías
- [x] Dashboards en Power BI

## Habilidades demostradas

Modelado dimensional (Kimball) · T-SQL avanzado (CTE recursivos, funciones de ventana) · SQL Server · SSIS · Diseño de ETL incremental · Dimensiones conformes · Calidad y documentación de datos

## Autor

**Marco Arteaga**, ingeniero de software.

- Portafolio: [marco-arteaga.vercel.app](https://marco-arteaga.vercel.app/)
- LinkedIn: [www.linkedin.com/in/marco-dev](https://www.linkedin.com/in/marco-dev-816180328/)
