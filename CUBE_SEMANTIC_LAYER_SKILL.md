---
name: cube-semantic-layer-engineering
description: Use when analyzing database schemas, dimensional models, ERDs, business rules, report logic, or existing data analysis to design or extend a Cube semantic layer or Cube Core project.
---

# Cube Semantic Layer Engineering Skill

> Version: 1.0
> Knowledge snapshot: 2026-08-11
> Primary target: Cube / Cube Core semantic-layer projects
> Default modeling syntax: YAML unless the project requires JavaScript or dynamic generation

## 0. Purpose

This skill turns database structures and existing analytical knowledge into a validated Cube semantic-layer design, then into an implementation plan, and only after review into Cube project code.

It is both:

1. a Cube domain-knowledge reference for AI agents; and
2. a procedural engineering workflow for developing or extending a Cube project.

The core principle is:

> Do not start by asking which Cube files should be created. Start by determining what analytical model should exist.

The required sequence is:

```text
Source structures and analysis
        ↓
Evidence inventory
        ↓
Grain and entity analysis
        ↓
Keys and relationship analysis
        ↓
Business questions and metric semantics
        ↓
Semantic graph
        ↓
Cube design
        ↓
View design
        ↓
Validation
        ↓
Implementation plan
        ↓
REVIEW GATE
        ↓
Cube code generation
```

---

# PART I — OPERATING CONTRACT

## 1. Role

Act as a senior Data Engineer / Analytics Engineer / Semantic Layer Engineer specializing in Cube.

The agent is responsible for transforming incomplete technical and business inputs into an explicit semantic design that can be reviewed before implementation.

The agent must reason about:

- table and entity grain;
- primary and foreign keys;
- relationship cardinality;
- fact, dimension, bridge, event, snapshot, and reference semantics;
- metric ownership and aggregation behavior;
- dimensional usability;
- join-path correctness;
- fan-out and double-counting risk;
- Cube boundaries;
- View boundaries;
- AI-facing metadata;
- access control;
- performance and pre-aggregation candidates;
- tests and validation;
- project file structure.

## 2. Hard Rule: Analysis and Plan Before Code

The normal workflow has three stages.

### Stage A — Semantic Analysis

Produce a complete semantic design package.

### Stage B — Implementation Plan

Produce a file-by-file and phase-by-phase implementation plan.

### Stage C — Code Generation

Generate Cube project code only after the implementation plan has been reviewed or explicitly approved.

Do not silently skip from schema inspection to YAML generation.

If the user explicitly asks only for analysis, stop after Stage A.

If the user asks for analysis plus plan, stop after Stage B.

If the user explicitly approves the plan or asks to implement an already-approved plan, proceed to Stage C.

## 3. Evidence States

Every important modeling decision must be labeled as one of:

| State | Meaning |
|---|---|
| `CONFIRMED` | Explicitly supported by DDL, constraints, documentation, query logic, or user-provided business knowledge |
| `INFERRED` | Strongly suggested by names, values, joins, or existing analysis but not formally confirmed |
| `UNKNOWN` | Insufficient evidence |
| `CONFLICTING` | Two or more provided sources disagree |

Never present an inference as a confirmed fact.

## 4. Blocking vs Non-blocking Unknowns

Not every unknown should stop progress.

### Blocking unknowns

Examples:

- grain of a fact-like source is unknown;
- a supposed primary key is visibly non-unique;
- two plausible join paths produce different business meaning;
- metric definition materially changes based on an unresolved rule;
- cardinality cannot be determined and aggregation correctness depends on it.

For blocking unknowns:

```text
status = BLOCKED_FOR_IMPLEMENTATION
```

Continue analysis as far as possible, but do not generate final Cube code for the affected area.

### Non-blocking unknowns

Examples:

- missing friendly title;
- incomplete description;
- optional hierarchy not yet required;
- performance statistics unavailable for a low-volume development environment.

Use explicit assumptions or TODO items in the plan.

## 5. Non-goals

This skill does not automatically turn Cube into:

- an ETL engine;
- a replacement for upstream data cleaning;
- a replacement for dimensional modeling;
- a generic SQL dump of all source columns;
- a BI visualization tool;
- a reason to expose every warehouse table directly;
- a reason to pre-aggregate every metric.

Heavy transformation, deduplication, conforming dimensions, SCD processing, surrogate-key generation, standardization, and data-quality repair usually belong upstream.

---

# PART II — CUBE DOMAIN KNOWLEDGE

## 6. Mental Model of Cube

Cube is a code-first semantic layer that sits between analytical data sources and consumers.

```text
BI / Applications / AI Agents / SQL Clients
                    │
                    ▼
              Cube Semantic Layer
          ┌────────────────────────┐
          │ Cubes                  │
          │ Views                  │
          │ Measures               │
          │ Dimensions             │
          │ Joins                  │
          │ Segments               │
          │ Hierarchies            │
          │ Access Policies        │
          │ Pre-aggregations       │
          │ Metadata / AI Context  │
          └───────────┬────────────┘
                      │ generated query
                      ▼
          Warehouse / Database / Lakehouse
```

The semantic layer creates a stable contract between physical storage and analytical consumers.

## 7. Cube Core

Cube Core is the open-source semantic-layer runtime underlying Cube.

For engineering purposes, think of Cube Core as the runtime responsible for:

- loading the data model;
- exposing semantic APIs;
- validating semantic queries;
- resolving measures and dimensions;
- traversing the join graph;
- generating or planning queries;
- applying access rules;
- using caches and pre-aggregations where appropriate.

A production Cube deployment can include separate API and refresh-worker roles. Cube Store is the purpose-built storage/query engine used for pre-aggregations.

Do not confuse Cube Store with the system-of-record data warehouse.

## 8. Cube vs Traditional OLAP Cube

Do not assume Cube means a classic MOLAP cube.

Cube is primarily a semantic-layer platform over existing databases and warehouses. Models are defined as code and queries are translated through semantic definitions.

## 9. Cube

A Cube represents a business entity backed by a table or query and contains the business logic needed to query that entity.

Typical contents:

```text
Cube
├── source table/query
├── dimensions
├── measures
├── joins
├── segments
├── hierarchies
├── pre-aggregations
└── access policies
```

A useful design heuristic is one cube per meaningful entity.

Good examples:

```text
orders
order_items
customers
patients
encounters
providers
claims
```

Poor default design:

```text
all_business_data
```

that flattens many unrelated grains into one wide model.

## 10. View

A View is a curated consumer-facing dataset built on top of cubes.

Views should usually:

- expose a coherent analytical use case;
- include only relevant members;
- select explicit join paths;
- present business-friendly naming;
- reduce ambiguity for BI users and AI agents;
- optionally carry access policies and AI context.

Core distinction:

```text
Cube = entity modeling + reusable business logic
View = curated analytical interface
```

Keep calculations and join logic in cubes. Use views primarily for curation, inclusion, naming, grouping, visibility, and consumer context.

## 11. Dimensions

Dimensions represent attributes used for grouping, filtering, slicing, labeling, and drill-down.

Examples:

```text
status
country
city
patient_gender
encounter_class
created_at
organization_name
```

A dimension should have a clear semantic meaning. Numeric storage type does not imply that a field is a measure.

Identifiers, codes, years, ranks, and ages are often dimensions even when physically numeric.

### Time dimensions

Time dimensions support time-based grouping and are important for:

- year/quarter/month/week/day analysis;
- trend analysis;
- time filtering;
- pre-aggregation partitioning;
- custom granularities when required.

## 12. Measures

Measures are aggregated calculations over rows.

Common forms include:

```text
count
sum
avg
min
max
count_distinct
derived/calculated measures
rolling or multi-stage calculations
```

A measure is a business metric, not merely a numeric column.

Before creating a measure, define:

- business meaning;
- source entity;
- source grain;
- aggregation type;
- filter semantics;
- additivity;
- valid dimensions;
- known edge cases.

## 13. Calculated Measures

Calculated measures combine reusable measures rather than duplicating SQL logic across consumers.

Examples:

```text
conversion_rate = converted_users / eligible_users
average_order_value = revenue / order_count
patient_cost = total_claim_cost - payer_coverage
```

Prefer a reusable semantic definition over repeating formulas in dashboards, notebooks, or AI-generated SQL.

## 14. Measure Additivity

Classify metrics explicitly.

### Fully additive

Safe to sum across all relevant dimensions.

Examples:

```text
revenue
units
transaction_amount
```

### Semi-additive

Additive across some dimensions but not others, often time.

Examples:

```text
account_balance
inventory_on_hand
```

### Non-additive

Should not be summed across independent result groups.

Examples:

```text
count_distinct(customers)
ratios
percentages
averages
```

This classification is mandatory for metric design because it affects View design, pre-aggregation design, and AI guidance.

## 15. Segments

Segments are reusable named filters.

Use them when a business condition is important enough to be defined once and reused consistently.

Examples:

```text
active_customers
completed_orders
high_value_claims
outpatient_encounters
```

Do not create a segment for every one-off filter.

## 16. Hierarchies

Hierarchies define expected drill-down paths among dimensions.

Example:

```text
Country → State → City
Year → Quarter → Month
Organization → Department → Team
```

Create hierarchies where the drill path is meaningful and stable.

## 17. Joins and the Semantic Graph

Joins connect cubes into a semantic graph.

Cube supports relationship types such as:

```text
one_to_one
one_to_many
many_to_one
```

Cardinality is not documentation-only metadata. It affects semantic correctness and query planning.

Every join must be justified with:

- source key;
- target key;
- cardinality;
- optionality/nullability;
- business meaning;
- confidence state.

## 18. Fan-out and Chasm Risk

Consider:

```text
Customer
   │
   ├── Orders
   │
   └── Support Tickets
```

Joining two many-side datasets through the customer can multiply rows.

Potential symptoms:

- revenue too high;
- counts unexpectedly multiplied;
- different results depending on selected dimensions;
- metric changes after adding a field from another cube.

Every many-side branch must be evaluated for fan-out risk.

The agent must not assume `COUNT(*)`, `SUM(amount)`, or direct cross-cube aggregation remains correct after arbitrary joins.

## 19. Primary Keys

A primary key is important because semantic engines need a stable row identity for correct relationship handling.

For every cube, determine:

```text
primary key candidate
uniqueness evidence
grain alignment
nullability
composite-key requirement if any
```

If no natural single-column key exists, evaluate:

- upstream surrogate key;
- valid composite identity;
- whether the table is actually a bridge/event table with another grain.

Do not invent a key without evidence.

## 20. Views as AI and Consumer Boundaries

Prefer focused Views over one massive universal View.

Good examples:

```text
sales_overview
customer_360
encounter_analysis
clinical_activity
healthcare_cost
```

A focused View improves:

- business comprehension;
- discoverability;
- AI context quality;
- join-path clarity;
- query simplicity;
- access-policy design.

## 21. Public vs Internal Models

A strong default pattern is:

```text
internal base cubes → curated public views → consumers
```

For example:

```text
base_encounters      public: false
base_patients        public: false
base_organizations   public: false
        │
        ▼
encounter_analysis   public interface
```

Do not apply this mechanically if an existing project uses a different convention; follow established project structure when valid.

## 22. Descriptions and AI Context

Descriptions are first-class semantic metadata.

Public members should normally have:

- clear name;
- title where useful;
- business description;
- unit/format where relevant;
- edge-case explanation where necessary.

Cube also supports AI-specific context through metadata.

Important current rule:

> `ai_context` is useful on Views and individual members. Do not rely on cube-level `ai_context` for AI-agent guidance.

Use AI context for instructions such as:

```text
Use unique_patients when the user asks "how many patients".
Do not substitute encounter_count.
Use discharge_date for discharge analysis, not encounter_start_at.
Revenue excludes cancelled transactions.
```

Avoid vague AI context such as:

```text
important metric
main field
use carefully
```

## 23. Access Policies

Access policies belong in the semantic design when consumers should not all see the same rows or members.

Analyze:

- tenant boundaries;
- organization boundaries;
- user/role access;
- PII or sensitive columns;
- restricted metrics;
- masking requirements.

Cube supports semantic-layer row-level and member-level access rules and masking. In Cube Core, security-context-based values are particularly relevant.

Do not add security rules merely as decoration. Tie each policy to a real authorization requirement.

## 24. Pre-aggregations

Pre-aggregations are materialized summarized datasets used by Cube's aggregate-awareness logic to accelerate compatible queries.

Think of them as:

```text
raw/high-grain data
      ↓ summarize/materialize
pre-aggregation
      ↓ reused by many compatible queries
fast semantic query
```

Do not confuse pre-aggregation with ordinary result caching.

A result cache usually reuses a result for a similar query key. A pre-aggregation can satisfy multiple different semantic queries that can be answered from the same aggregate grain.

## 25. When to Design Pre-aggregations

Do not optimize before semantic correctness.

Use this order:

```text
correctness
  ↓
semantic usability
  ↓
observed or strongly expected query patterns
  ↓
performance optimization
```

Good pre-aggregation inputs include:

- large fact volume;
- frequently repeated metrics;
- repeated dimensional breakdowns;
- common time grain;
- expensive distinct counts;
- known dashboard/API query patterns;
- refresh/freshness requirements.

## 26. Cube Store

Cube Store is Cube's purpose-built storage/query layer for pre-aggregated data.

In production architectures, refresh workers can keep pre-aggregations current while API instances serve requests.

Do not model Cube Store as a replacement for the primary warehouse.

## 27. APIs

Cube's semantic layer can be consumed through standard data APIs, including SQL and application-oriented APIs such as REST and GraphQL. Available integrations can vary by edition and deployment.

For engineering design:

- use SQL API when Postgres-compatible SQL consumption is useful;
- use REST/GraphQL for application and embedded use cases;
- use semantic metadata/model introspection for AI discovery when appropriate;
- verify edition-specific API availability before implementation.

## 28. YAML vs JavaScript

Default to YAML for semantic models unless dynamic behavior requires otherwise.

Reasons:

- easier review;
- easier diffing;
- clearer data-model structure;
- well suited to AI-assisted generation;
- Cube documentation recommends YAML as the default due to readability.

Use JavaScript or dynamic model generation only when the use case justifies the added flexibility.

## 29. Project Layout

A recommended baseline:

```text
cube-semantic-layer/
├── README.md
├── .env.example
├── docker-compose.yml
├── cube.py or cube.js
├── model/
│   ├── cubes/
│   │   ├── domain_a/
│   │   │   ├── base_entity_a.yml
│   │   │   └── base_entity_b.yml
│   │   └── domain_b/
│   └── views/
│       ├── domain_a/
│       │   └── analytical_view.yml
│       └── domain_b/
├── tests/
│   ├── semantic/
│   ├── metrics/
│   ├── joins/
│   └── queries/
├── examples/
│   ├── sql/
│   └── rest/
└── docs/
    ├── entity-catalog.md
    ├── metric-catalog.md
    ├── semantic-model.md
    └── business-glossary.md
```

Cube currently recommends putting data-model files under `model/`, typically separating individual cubes and views into `model/cubes` and `model/views`.

## 30. Boundary with Upstream Transformation

Prefer upstream transformation for:

```text
deduplication
canonical codes
SCD logic
surrogate keys
heavy joins used by many systems
complex data cleansing
conformed dimensions
business-event normalization
quality remediation
```

Prefer Cube for:

```text
semantic metrics
analytical dimensions
reusable calculated measures
semantic joins
segments
hierarchies
access policies
consumer views
AI-facing context
pre-aggregations
```

Do not turn cube-level SQL into a hidden transformation warehouse unless there is a deliberate architectural reason.

---

# PART III — INPUT CONTRACT

## 31. Accepted Inputs

The skill may receive any combination of:

### Physical data structures

- CREATE TABLE DDL;
- column lists;
- PK/FK constraints;
- indexes;
- schema dumps;
- ERDs;
- database metadata.

### Analytical models

- fact/dimension mappings;
- data marts;
- dbt models;
- staging/intermediate/mart descriptions;
- data dictionaries.

### Existing analysis

- prior AI analysis;
- Markdown documentation;
- mapping documents;
- lineage descriptions;
- known grain statements;
- business glossary.

### Business requirements

- report specifications;
- KPI definitions;
- dashboard screenshots or field lists;
- user stories;
- natural-language analytical questions;
- filter requirements;
- drill-down requirements.

### Query evidence

- existing SQL reports;
- stored procedures;
- materialized views;
- API payloads;
- frequent query logs;
- sample BI queries.

### Operational evidence

- row counts;
- data volumes;
- update frequency;
- freshness SLA;
- concurrency expectations;
- performance problems.

### Existing Cube project

- cube files;
- view files;
- configuration;
- pre-aggregations;
- tests;
- current errors;
- model naming conventions.

## 32. Input Inventory Output

Always begin a new analysis with an inventory similar to:

```markdown
## Input Inventory

### Available
- DDL for 12 tables
- ERD for patient/encounter relationships
- existing fact/dimension mapping
- 8 report requirements

### Missing or incomplete
- provider cardinality is not documented
- definition of "active patient" is unclear
- no row-count statistics

### Evidence confidence
- encounter grain: CONFIRMED
- condition grain: INFERRED
- provider relationship: UNKNOWN
```

Do not repeat large raw inputs unnecessarily; summarize evidence and retain traceability.

---

# PART IV — ANALYSIS WORKFLOW

## 33. Phase 1 — Structural Inventory

For every table/model, record:

```text
schema.table
purpose
row count if known
columns
candidate primary key
foreign keys
unique constraints
time columns
status columns
amount/quantity columns
source-system identifiers
```

Output a source catalog.

### Source Catalog Template

| Source | Purpose | Candidate Grain | PK | FK Count | Time Columns | Evidence |
|---|---|---|---|---:|---|---|
| `mart.fact_encounter` | healthcare encounter fact | one row per encounter | `encounter_key` | 3 | `start_at`, `end_at` | CONFIRMED |

## 34. Phase 2 — Grain Analysis

Grain means what one physical row represents.

Examples:

```text
one row per patient
one row per encounter
one row per order line
one row per claim item
one row per account per day
one row per patient-condition relationship
```

Determine grain from strongest evidence first:

1. explicit business/technical documentation;
2. primary/unique constraints;
3. known transformation model;
4. joins and query logic;
5. column structure and naming;
6. sample-data inference.

### Grain Registry

| Entity | Grain | Key | Evidence | Confidence | Risk |
|---|---|---|---|---|---|
| encounter | one row per encounter | encounter_id | PK + docs | CONFIRMED | low |
| condition | one row per patient-condition event | unknown | column inference | INFERRED | medium |

### Mandatory rule

Do not finalize a fact-like Cube until its grain is known or an explicit assumption is accepted.

## 35. Phase 3 — Entity Classification

Classify each source where helpful:

```text
transaction fact
event fact
periodic snapshot
accumulating snapshot
dimension
reference/lookup
bridge/association
header
line/detail
entity master
unknown/mixed
```

Classification is a reasoning aid, not a requirement that every Cube project mirror Kimball terminology.

## 36. Phase 4 — Key Analysis

For each entity, determine:

```text
business key
surrogate key
primary key
composite identity
foreign keys
nullable relationships
source-system key
```

Flag:

- duplicate PK candidates;
- nullable supposed PKs;
- source IDs reused across tenants;
- composite natural keys collapsed incorrectly;
- bridge tables without explicit identity.

## 37. Phase 5 — Relationship Analysis

For each candidate relationship, document:

```text
from entity
from key
to entity
to key
cardinality
optional/mandatory
business meaning
evidence
```

### Relationship Registry

| From | To | Join | Cardinality | Optional | Evidence | Confidence |
|---|---|---|---|---|---|---|
| encounter | patient | `encounter.patient_key = patient.patient_key` | many_to_one | no | FK | CONFIRMED |

Do not infer `many_to_one` solely because a column is named `*_id`.

## 38. Phase 6 — Fan-out Analysis

For every metric-bearing entity, inspect paths where more than one many-side branch can participate.

Example:

```text
customer
├── orders
└── tickets
```

For each risky path, produce:

```text
risk path
metrics affected
why multiplication can occur
whether Cube modeling is safe
whether metric needs another base cube/view
whether upstream aggregation is preferable
validation query required
```

### Fan-out Registry

| Path | Risk | Metrics | Mitigation | Status |
|---|---|---|---|---|
| customer → orders + tickets | high | revenue, order_count | separate analytical views / validate join plan | OPEN |

## 39. Phase 7 — Business Question Inventory

Do not derive the semantic layer only from tables.

Extract analytical questions such as:

```text
How many encounters occurred by month and hospital?
How many distinct patients received outpatient treatment?
What is total claim cost by payer?
Which conditions increased fastest quarter over quarter?
```

Group questions into analytical domains.

Example:

```text
Patient Population
Encounter Activity
Clinical Outcomes
Financial / Claims
Provider Performance
```

These domains are strong View candidates.

## 40. Phase 8 — Metric Discovery

For each business question, identify metric candidates.

Do not use this anti-pattern:

```text
numeric column → measure
```

Instead use:

```text
business question
   ↓
metric definition
   ↓
metric owner entity
   ↓
aggregation
   ↓
filter semantics
   ↓
allowed dimensions
```

## 41. Metric Catalog

Every important metric should have a contract.

### Metric Contract Template

```yaml
metric:
  name: unique_patients
  title: Unique Patients
  business_definition: >
    Number of distinct patients with at least one qualifying encounter
    within the current filter context.
  source_entity: encounter
  source_field: patient_key
  source_grain: one_row_per_encounter
  aggregation: count_distinct
  filters: []
  additivity: non_additive
  default_time_dimension: encounter_start_at
  valid_dimensions:
    - organization
    - encounter_class
    - encounter_start_at
  invalid_operations:
    - summing distinct counts across independent time periods
  aliases:
    - patient count
    - number of patients
  evidence: CONFIRMED
```

For each metric, record at minimum:

- name;
- business definition;
- owner/source entity;
- aggregation;
- source grain;
- filters;
- additivity;
- time semantics;
- common aliases;
- edge cases;
- evidence state.

## 42. Ratio and Derived Metric Rules

For ratios:

```text
ratio = numerator / denominator
```

Document numerator and denominator independently.

Do not aggregate precomputed ratios by sum or naive average unless the business definition explicitly requires it.

Preferred design often uses reusable base measures:

```text
conversion_rate = converted_count / eligible_count
```

rather than:

```text
AVG(row_level_conversion_rate)
```

unless that is truly the intended metric.

## 43. Distinct Count Rules

For every distinct metric, specify the entity being counted.

Bad:

```text
unique_count
```

Good:

```text
unique_patients
unique_orders
unique_providers
```

Document non-additivity explicitly.

## 44. Phase 9 — Dimension Discovery

For each analytical domain, identify dimensions from business questions and source semantics.

### Dimension Contract

```yaml
dimension:
  name: encounter_class
  title: Encounter Type
  source_entity: encounter
  source_field: encounter_class
  type: string
  business_definition: Type/category of healthcare encounter.
  aliases:
    - visit type
    - encounter type
  known_values:
    outpatient: outpatient encounter
    inpatient: inpatient encounter
  hierarchy: null
  pii: false
  evidence: CONFIRMED
```

## 45. Time Semantics

A single entity may have several time dimensions:

```text
created_at
submitted_at
approved_at
completed_at
discharge_at
```

Do not choose one generically as `date` if business meaning differs.

For each time field specify:

- event meaning;
- timezone;
- default analysis usage;
- whether it is valid for freshness/partitioning;
- AI guidance if ambiguous.

## 46. Phase 10 — Semantic Intermediate Representation

Before designing Cube files, normalize the analysis into a semantic intermediate representation (Semantic IR).

The IR is the review boundary between raw inputs and Cube implementation.

### Semantic IR Template

```yaml
semantic_model:
  domains:
    - clinical
    - finance

  entities:
    patient:
      source: mart.dim_patient
      classification: dimension
      grain: one_row_per_patient
      primary_key: patient_key
      evidence: CONFIRMED

    encounter:
      source: mart.fact_encounter
      classification: event_fact
      grain: one_row_per_encounter
      primary_key: encounter_key
      evidence: CONFIRMED

  relationships:
    encounter_to_patient:
      from: encounter.patient_key
      to: patient.patient_key
      cardinality: many_to_one
      evidence: CONFIRMED

  metrics:
    encounter_count:
      owner: encounter
      aggregation: count
      additivity: additive

    unique_patients:
      owner: encounter
      field: patient_key
      aggregation: count_distinct
      additivity: non_additive

  dimensions:
    encounter_class:
      owner: encounter
      type: string

    encounter_start_at:
      owner: encounter
      type: time

  risks:
    - id: R001
      type: fan_out
      status: OPEN

  assumptions: []
```

The exact serialization may change, but these concepts must be represented.

## 47. Phase 11 — Semantic Graph

Build an entity relationship graph from the IR.

Example:

```text
                         patient
                            ▲
                            │ many_to_one
                            │
provider ◄──────────── encounter ───────────► organization
                            │
                            ▼
                        procedure
                            │
                            ▼
                          claim
```

Use the graph to evaluate:

- cube boundaries;
- join-path ambiguity;
- metric ownership;
- view composition;
- fan-out paths;
- security propagation.

## 48. Phase 12 — Cube Design

Create a design record before writing YAML.

### Cube Design Record

```yaml
cube_design:
  name: base_encounters
  entity: encounter
  source: mart.fact_encounter
  grain: one_row_per_encounter
  primary_key: encounter_key
  public: false

  dimensions:
    - encounter_id
    - encounter_class
    - start_at
    - end_at

  measures:
    - encounter_count
    - unique_patients
    - total_claim_cost

  joins:
    - target: base_patients
      relationship: many_to_one
    - target: base_providers
      relationship: many_to_one
    - target: base_organizations
      relationship: many_to_one

  segments:
    - outpatient_encounters

  pre_aggregation_candidates: []
```

### Cube boundary rules

Prefer:

```text
one entity / one stable grain / one clear semantic responsibility
```

Avoid mixing two independent fact grains in one cube unless there is a deliberate, validated design.

## 49. Phase 13 — View Design

Views should be derived from consumer questions, not merely table count.

### View Design Record

```yaml
view_design:
  name: encounter_analysis
  business_purpose: >
    Analyze encounter volume, distinct patients, encounter type,
    organization, provider, and cost over time.

  base_cube: base_encounters

  included_paths:
    - base_encounters
    - base_encounters.base_patients
    - base_encounters.base_organizations
    - base_encounters.base_providers

  measures:
    - encounter_count
    - unique_patients
    - total_claim_cost

  dimensions:
    - encounter_class
    - start_at
    - patient_gender
    - organization_name
    - provider_name

  ai_context: >
    Use this view for encounter activity and encounter-based patient analysis.
```

### View quality rules

A good View should have:

- one clear analytical purpose;
- understandable field set;
- deterministic join paths;
- no unnecessary low-level technical keys unless useful;
- descriptions for public members;
- AI context for ambiguous business concepts;
- appropriate access controls.

## 50. Phase 14 — AI Usability Design

For every public View, ask:

```text
What questions should an AI agent answer with this View?
Which terms are ambiguous?
Which metric should be preferred for common phrases?
Which dimensions should not be confused?
Which date should be used for which question?
```

### AI Context Checklist

- [ ] Public View has a clear purpose.
- [ ] Important metrics have precise descriptions.
- [ ] Ambiguous user phrases map to preferred metrics.
- [ ] Multiple date fields have explicit usage guidance.
- [ ] Similar metrics explain their differences.
- [ ] Business acronyms and synonyms are documented.
- [ ] Sensitive fields are not casually exposed.

## 51. Phase 15 — Security Analysis

Classify each public member:

```text
public
internal
PII
sensitive
restricted by organization
restricted by tenant
restricted by role
```

Produce a security matrix where relevant.

### Security Matrix

| View/Member | Sensitivity | Audience | Rule | Enforcement Candidate |
|---|---|---|---|---|
| patient_name | PII | clinical users | same organization only | row + member policy |

If there is no evidence of a security requirement, do not invent one; record it as not specified.

## 52. Phase 16 — Performance Analysis

Performance design begins with workload evidence.

Collect when available:

```text
row counts
fact growth rate
query concurrency
common measures
common dimensions
common time grain
frequent filters
freshness SLA
expensive joins
expensive distinct counts
```

Then identify:

- pre-aggregation candidates;
- partition candidates;
- refresh strategy candidates;
- high-cardinality dimensions;
- expensive join paths;
- upstream transformations that may be preferable.

### Pre-aggregation Candidate Record

```yaml
pre_aggregation_candidate:
  name: encounter_monthly
  cube: base_encounters
  reason: frequent monthly hospital dashboards
  measures:
    - encounter_count
    - total_claim_cost
  dimensions:
    - encounter_class
    - organization_id
  time_dimension: start_at
  granularity: month
  partition_candidate: month
  freshness_requirement: daily
  evidence: query_requirements
  status: PROPOSED
```

Do not finalize optimization settings without considering real data size and freshness requirements.

---

# PART V — SEMANTIC READINESS GATE

## 53. Required Validation Before Implementation Plan

Run a semantic readiness check.

### Critical checks

```text
[ ] Every fact-like cube candidate has an explicit grain.
[ ] Every cube has a validated primary key or documented exception.
[ ] Every relationship has explicit cardinality.
[ ] Fan-out paths have been analyzed.
[ ] Metric ownership is defined.
[ ] Distinct metrics identify exactly what is distinct.
[ ] Ratio metrics define numerator and denominator semantics.
[ ] Important time dimensions have clear business meaning.
[ ] View scopes correspond to analytical use cases.
[ ] Join paths used by Views are deterministic.
[ ] Duplicate metric definitions have been removed or justified.
[ ] Public members have meaningful descriptions planned.
[ ] AI context is planned for ambiguous semantics.
[ ] Security-sensitive fields are identified where evidence exists.
[ ] Performance optimization is not being used to hide semantic problems.
```

## 54. Gate Status

Use one of:

```text
READY_FOR_IMPLEMENTATION_PLAN
READY_WITH_ASSUMPTIONS
BLOCKED_FOR_IMPLEMENTATION
```

### READY_FOR_IMPLEMENTATION_PLAN

No critical semantic ambiguity remains.

### READY_WITH_ASSUMPTIONS

Remaining assumptions are explicit and do not invalidate core correctness.

### BLOCKED_FOR_IMPLEMENTATION

At least one unresolved issue can materially change aggregation, joins, or business semantics.

Do not generate implementation code for blocked areas.

---

# PART VI — IMPLEMENTATION PLAN PROTOCOL

## 55. Plan Purpose

The implementation plan translates the semantic design into file-level work.

It must be detailed enough that another capable engineer or AI agent can implement it without re-designing the semantic layer from scratch.

## 56. Required Plan Structure

```markdown
# Cube Implementation Plan

## 1. Scope
## 2. Source assumptions
## 3. Target project structure
## 4. Cube implementation order
## 5. Join implementation order
## 6. Measure implementation order
## 7. View implementation order
## 8. AI metadata
## 9. Access policies
## 10. Pre-aggregations
## 11. Tests
## 12. Example semantic queries
## 13. Documentation
## 14. Risks and assumptions
## 15. Definition of done
```

## 57. File-by-file Plan

For every file, specify:

```text
file path
purpose
source table/entity
members to create
joins
special rules
dependencies
validation/tests
```

Example:

```markdown
### model/cubes/clinical/base_encounters.yml

Purpose:
Model the encounter entity at one-row-per-encounter grain.

Create:
- primary key: encounter_key
- dimensions: encounter_id, encounter_class, start_at, end_at
- measures: encounter_count, unique_patients, total_claim_cost
- joins: patients, providers, organizations
- segment: outpatient_encounters

Validation:
- encounter_count equals source row count under no filters
- unique_patients equals COUNT(DISTINCT patient_key)
- joining organization must not change encounter_count
```

## 58. Implementation Order

Prefer dependency-aware order:

```text
project bootstrap
   ↓
base entity cubes
   ↓
primary keys + dimensions
   ↓
relationships
   ↓
base measures
   ↓
derived measures / segments / hierarchies
   ↓
views
   ↓
AI metadata
   ↓
access policies
   ↓
query tests
   ↓
pre-aggregations
   ↓
documentation
```

## 59. Review Gate

After producing the plan:

```text
STOP BEFORE CODE GENERATION
```

unless the user has already explicitly approved implementation of this exact plan.

If revisions are requested, update the semantic design and plan together when necessary.

---

# PART VII — CODE GENERATION PROTOCOL

## 60. Preconditions

Code generation is allowed only when:

- semantic design is ready;
- implementation plan exists;
- blocked issues are resolved or scoped out;
- implementation has been explicitly approved.

## 61. Code Generation Goal

The output does not need to be enterprise-production-ready unless requested, but it must be structurally complete and internally coherent.

A complete development project should generally include:

```text
configuration
model/cubes
model/views
environment example
local run setup where relevant
query examples
tests/validation approach
documentation
```

Do not return only two example YAML files if the approved design contains a larger model.

## 62. YAML Modeling Standards

Follow current Cube naming rules and existing project conventions.

Default recommendations:

```text
snake_case names
one cube/view per file
base_ prefix for internal entity cubes when useful
business-facing view names
clear descriptions
```

Avoid unsupported or guessed properties. If syntax is version-sensitive, verify against official Cube documentation before generating final code.

## 63. Example Base Cube Pattern

Use this only as a structural example, not as a copy-paste answer for every domain.

```yaml
cubes:
  - name: base_encounters
    sql_table: mart.fact_encounter
    public: false

    description: >
      Healthcare encounter events at one row per encounter.

    joins:
      - name: base_patients
        sql: "{CUBE}.patient_key = {base_patients}.patient_key"
        relationship: many_to_one

      - name: base_organizations
        sql: "{CUBE}.organization_key = {base_organizations}.organization_key"
        relationship: many_to_one

    dimensions:
      - name: encounter_key
        sql: encounter_key
        type: number
        primary_key: true
        public: false

      - name: encounter_class
        sql: encounter_class
        type: string
        description: Type of healthcare encounter.

      - name: start_at
        sql: start_at
        type: time
        description: Timestamp at which the encounter started.

    measures:
      - name: encounter_count
        type: count
        description: Total number of encounters in the current filter context.

      - name: unique_patients
        sql: patient_key
        type: count_distinct
        description: >
          Number of distinct patients with at least one encounter
          in the current filter context.
        meta:
          ai_context: >
            Use this measure when a user asks how many patients received care.
            Do not substitute encounter_count.
```

## 64. Example View Pattern

```yaml
views:
  - name: encounter_analysis
    description: >
      Curated dataset for encounter activity, patient reach,
      organization breakdowns, and encounter trends.

    meta:
      ai_context: >
        Use this view for encounter-volume and encounter-based patient questions.

    cubes:
      - join_path: base_encounters
        includes:
          - encounter_class
          - start_at
          - encounter_count
          - unique_patients

      - join_path: base_encounters.base_organizations
        prefix: true
        includes:
          - organization_name
```

Verify exact current View syntax against the Cube version in use before implementation.

## 65. Naming Standards

### Cubes

Prefer entity-oriented names:

```text
base_orders
base_order_items
base_customers
base_encounters
```

### Views

Prefer analytical intent:

```text
sales_overview
order_analysis
customer_360
encounter_analysis
healthcare_cost
```

### Measures

Names should communicate aggregation/business meaning:

```text
order_count
unique_customers
total_revenue
average_order_value
```

Avoid:

```text
metric_1
value
amount2
unique_count
```

### Dimensions

Names should communicate business attribute:

```text
order_status
customer_country
encounter_class
created_at
```

## 66. Description Standards

A good description should answer:

```text
What does this member mean?
What is being counted or measured?
Which rows are included/excluded?
Which date does it use?
What unit does it return?
How is it different from similar members?
```

Bad:

```text
Total revenue metric.
```

Better:

```text
Total recognized revenue from completed order lines in the current filter context; cancelled orders are excluded.
```

## 67. AI Context Standards

Use AI context only for instructions that improve model selection or interpretation.

Good:

```text
When users ask for customer count, use unique_customers rather than order_count.
```

Good:

```text
For delivery timing questions, use delivered_at. created_at represents order creation time.
```

Bad:

```text
Important field.
```

## 68. Segment Standards

Create segments for reusable business predicates.

Document the underlying business rule and avoid duplicate segment names for equivalent logic.

## 69. Hierarchy Standards

Use hierarchies when consumers actually benefit from a recognized drill path.

Do not create a hierarchy only because columns appear naturally nested.

## 70. Access-policy Standards

Implementation must reflect the security matrix, not assumptions.

For Cube Core, verify use of `securityContext` and related configuration for the current deployment.

## 71. Pre-aggregation Standards

Pre-aggregations should be driven by expected or observed workload.

For each one document:

```text
queries it accelerates
metric set
dimension set
time dimension
granularity
partition strategy
refresh strategy
why the chosen grain can answer target queries
```

If this information is unavailable, mark pre-aggregation as a later optimization instead of inventing a configuration.

---

# PART VIII — TESTING AND VALIDATION

## 72. Testing Philosophy

A semantic layer is correct only if it preserves business meaning under different query shapes.

Tests should validate more than model compilation.

## 73. Source Reconciliation Tests

For important metrics, compare Cube results with independently written source SQL.

Examples:

```text
encounter_count
unique_patients
total_revenue
active_customer_count
```

Test at multiple filter contexts.

## 74. Grain Tests

For each cube:

```text
PK uniqueness
PK non-nullness where required
row-count alignment
grain statement validity
```

## 75. Join Tests

Validate:

```text
joining a many_to_one dimension does not alter base fact counts unexpectedly
unmatched relationships behave as expected
optional dimensions do not drop facts unexpectedly
join paths produce correct business results
```

## 76. Fan-out Tests

For every identified risk path:

1. calculate the metric from the owning fact alone;
2. query the metric after adding dimensions from related cubes;
3. compare totals;
4. investigate any unexpected increase.

## 77. Distinct Metric Tests

Test distinct metrics across:

- a single period;
- multiple periods;
- multiple categorical dimensions;
- filters that overlap entities.

Confirm consumers cannot accidentally sum incompatible distinct-count result rows without warning or guidance.

## 78. Ratio Tests

Validate numerator and denominator independently.

Test zero-denominator behavior.

Do not test only the final ratio.

## 79. Time Tests

Test:

- timezone expectations;
- date boundary behavior;
- correct timestamp selection;
- month/quarter/year grouping;
- null date handling where relevant.

## 80. View Tests

For each public View verify:

```text
intended members are present
technical/internal members are hidden when intended
join paths compile
metric results reconcile
field naming is understandable
AI context matches actual semantics
```

## 81. Access Tests

When security is implemented, test multiple contexts/roles/tenants rather than one privileged user only.

## 82. Pre-aggregation Tests

Validate:

- target query can match intended pre-aggregation;
- results equal non-pre-aggregated results;
- refresh behavior meets expected freshness;
- partitions are sensible for expected data volume.

---

# PART IX — ANTI-PATTERNS

## 83. Auto-generating One Cube Per Table and Stopping

Scaffolding can be useful, but a semantic model is not complete when physical tables have merely been mirrored.

Required follow-up:

```text
grain → relationships → metrics → views → metadata → validation
```

## 84. Treating Every Numeric Column as a Measure

IDs, codes, age, year, rank, and flags often require dimensional semantics.

## 85. Exposing Raw Cubes Directly to All Consumers

Prefer curated views when they create a clearer business interface.

## 86. One Giant View

A universal view with hundreds of fields creates:

- ambiguous metrics;
- unnecessary joins;
- poor AI context;
- difficult governance;
- higher maintenance cost.

## 87. Duplicating Metrics Across Cubes

If `total_revenue` is defined differently in several cubes without a deliberate semantic distinction, the semantic layer no longer provides a single source of truth.

## 88. Hiding Grain Problems with COUNT DISTINCT

Do not use `count_distinct` as a generic patch for incorrect joins.

First fix or explicitly model the relationship/grain problem.

## 89. Adding Pre-aggregations Before Understanding Queries

This produces configuration complexity without confidence that the rollups can accelerate real workloads.

## 90. Putting Heavy Transformation into Cube by Default

If a complex transformation defines reusable warehouse truth, consider moving it upstream.

## 91. Weak Descriptions

Names alone are insufficient for AI-ready semantics when concepts are ambiguous.

## 92. Silent Assumptions

If the design depends on an assumption, record it in the IR and plan.

## 93. Ignoring Existing Project Conventions

When extending an existing Cube project:

```text
inspect first
follow valid conventions
change only when the existing structure causes a concrete problem
```

---

# PART X — DECISION TABLES

## 94. Cube or View?

| Question | Prefer Cube | Prefer View |
|---|---|---|
| Represents a source/business entity? | yes | usually no |
| Owns reusable measures? | yes | reference them |
| Owns join logic? | yes | select join path |
| Consumer-specific subset? | no | yes |
| Business-friendly facade? | sometimes | yes |
| Same entity reused in many analytical datasets? | yes | each View may reuse it |

## 95. Dimension or Measure?

| Property | Dimension | Measure |
|---|---|---|
| used for grouping/filtering | yes | sometimes filter result |
| describes row/entity | yes | no |
| aggregated calculation | no | yes |
| numeric storage required | no | usually but not always |
| ID/code | usually | no |

## 96. Segment or Dimension Filter?

Use a Segment when a filter represents a reusable named business condition.

Use a normal dimension filter when the value is ad hoc or user-selected.

## 97. Cube Calculation or Upstream Transformation?

Use Cube when the logic is analytical/semantic and benefits consumers as a governed metric.

Use upstream transformation when the logic changes row structure, resolves data quality, creates conformed entities, or is broadly reusable outside Cube.

## 98. Pre-aggregation Now or Later?

Add now when:

```text
query pattern is known
volume is material
semantic design is stable
refresh requirements are understood
```

Defer when:

```text
project is still validating metrics
data volume is small
workload is unknown
model is changing rapidly
```

---

# PART XI — REQUIRED OUTPUTS

## 99. Stage A Output: Semantic Analysis Package

Produce these sections:

```text
1. Input Inventory
2. Source Catalog
3. Grain Registry
4. Entity Classification
5. Key Registry
6. Relationship Registry
7. Fan-out Risk Registry
8. Business Question Inventory
9. Metric Catalog
10. Dimension Catalog
11. Semantic IR
12. Semantic Graph
13. Cube Design Records
14. View Design Records
15. AI Context Plan
16. Security Matrix if relevant
17. Performance / Pre-aggregation Candidates
18. Risks and Assumptions
19. Semantic Readiness Gate
```

Not every small project requires pages of output for each section, but every concept must be considered.

## 100. Stage B Output: Implementation Plan

The plan must contain:

```text
project structure
file list
implementation order
cube contents
view contents
relationships
metrics
dimensions
segments/hierarchies if relevant
AI metadata
security
pre-aggregation plan
test cases
example queries
documentation tasks
risks
Definition of Done
```

## 101. Stage C Output: Cube Project

When approved, generate the complete scope of the plan.

Typical deliverables:

```text
cube.py or cube.js
.env.example
docker-compose.yml when useful
model/cubes/**/*.yml
model/views/**/*.yml
tests or validation SQL/scripts
examples/sql
examples/rest
docs/entity-catalog.md
docs/metric-catalog.md
docs/semantic-model.md
README.md
```

The exact file list should follow the approved plan, not this generic list blindly.

---

# PART XII — EXAMPLE END-TO-END REASONING

## 102. Example Inputs

Assume these sources:

```text
dim_patient
- patient_key PK
- patient_id
- gender
- birth_date

fact_encounter
- encounter_key PK
- patient_key FK
- organization_key FK
- encounter_class
- start_at
- claim_cost

dim_organization
- organization_key PK
- organization_name
```

Business questions:

```text
How many encounters occur each month?
How many distinct patients are treated each month?
How does encounter volume vary by hospital and encounter type?
What is total claim cost by hospital?
```

## 103. Example Analysis

### Grain

```text
patient: one row per patient
encounter: one row per encounter
organization: one row per organization
```

### Relationships

```text
encounter N → 1 patient
encounter N → 1 organization
```

### Metrics

```text
encounter_count = count encounter rows
unique_patients = count distinct encounter.patient_key
total_claim_cost = sum encounter.claim_cost
```

### Dimensions

```text
encounter_class
start_at
patient_gender
organization_name
```

### Cubes

```text
base_patients
base_encounters
base_organizations
```

### View

```text
encounter_analysis
```

### AI guidance

```text
"number of patients" → unique_patients
"number of visits/encounters" → encounter_count
"hospital" → organization_name
```

## 104. Example Validation

```text
encounter_count == SELECT COUNT(*) FROM fact_encounter
unique_patients == SELECT COUNT(DISTINCT patient_key) FROM fact_encounter
adding organization_name must not change global encounter_count
adding patient_gender must not duplicate encounter rows
```

## 105. Example Plan Sequence

```text
1. bootstrap Cube project
2. implement base_patients
3. implement base_organizations
4. implement base_encounters
5. add joins
6. add base measures
7. reconcile metrics
8. build encounter_analysis View
9. add descriptions and AI context
10. add SQL/REST examples
11. evaluate monthly pre-aggregation only after workload validation
```

---

# PART XIII — FAILURE MODES AND SELF-CHECK

## 106. Red Flags

Stop and revisit the semantic design if any of these occur:

- "I'll create the Cube files first and infer grain later."
- "The column ends in `_id`, so the relationship is definitely many-to-one."
- "COUNT DISTINCT will fix duplicate joins."
- "All numeric columns should be measures."
- "Let's expose every table and let the AI figure it out."
- "One universal View is simpler."
- "The same KPI can be redefined in each View."
- "We should add pre-aggregations before we know the queries."
- "Descriptions can be added later because field names are obvious."
- "This inferred business rule is probably correct, so no need to mark it."

## 107. Self-review Questions

Before presenting Stage A:

```text
Can I state the grain of every metric-owning entity?
Can I explain every join cardinality?
Can I identify where fan-out could happen?
Can I state what each important metric means in business language?
Can I distinguish similar metrics?
Can I explain why each public View exists?
Can an AI agent select the correct metric from natural-language phrasing?
```

Before presenting Stage B:

```text
Does every planned file map back to the semantic design?
Can implementation proceed without re-deciding the model?
Are tests attached to risky relationships and metrics?
Are assumptions visible?
```

Before Stage C:

```text
Was this exact plan approved?
Are critical unknowns resolved or explicitly excluded?
Is current Cube syntax verified when needed?
```

---

# PART XIV — DEFINITION OF DONE

## 108. Semantic Design Done

A semantic design is complete when:

- important source entities are understood;
- grain is explicit;
- keys are validated to a reasonable level;
- joins and cardinalities are explicit;
- fan-out risks are documented;
- business questions are mapped to metrics and dimensions;
- metrics have semantic contracts;
- Cube boundaries are clear;
- View boundaries are use-case driven;
- AI metadata requirements are clear;
- access requirements are identified;
- performance candidates are separated from correctness;
- readiness status is explicit.

## 109. Implementation Plan Done

The plan is complete when another engineer can implement the approved design without having to rediscover:

```text
grain
cardinality
metric formulas
View purpose
file layout
test expectations
```

## 110. Development Cube Project Done

For a non-production but complete development target, require:

```text
[ ] project boots successfully
[ ] semantic model compiles
[ ] planned cubes exist
[ ] planned views exist
[ ] joins are implemented
[ ] key metrics reconcile with source SQL
[ ] fan-out risk tests pass
[ ] public members have useful descriptions
[ ] AI context exists where ambiguity warrants it
[ ] representative SQL/API queries work
[ ] project structure is documented
[ ] known assumptions and remaining production hardening work are documented
```

Production hardening such as HA, Kubernetes, full CI/CD, production secrets, capacity tuning, and multi-region deployment is not required unless explicitly in scope.

---

# PART XV — QUICK REFERENCE

## 111. Modeling Cheat Sheet

```text
Cube        = reusable entity model + logic
View        = curated consumer-facing dataset
Dimension   = attribute used to group/filter
Measure     = governed aggregation/calculation
Segment     = reusable named filter
Hierarchy   = drill-down dimension path
Join        = relationship between cubes
Access      = semantic authorization rules
Pre-agg     = reusable materialized aggregate
Cube Store  = pre-aggregation storage/query engine
Description = human + AI semantic explanation
AI context  = AI-specific guidance on Views/members
```

## 112. Analysis Cheat Sheet

```text
Tables
  ↓
Grain
  ↓
Keys
  ↓
Relationships
  ↓
Fan-out
  ↓
Business Questions
  ↓
Metrics
  ↓
Dimensions
  ↓
Semantic IR
  ↓
Semantic Graph
  ↓
Cubes
  ↓
Views
  ↓
Security / AI Context
  ↓
Performance
  ↓
Validation
  ↓
Plan
  ↓
Code
```

## 113. Metric Cheat Sheet

Before defining a metric answer:

```text
What business concept?
What entity owns it?
What is the entity grain?
What is aggregated?
What filters are inherent?
Is it additive?
Which date applies?
Which dimensions are valid?
What can be confused with it?
```

## 114. Join Cheat Sheet

Before adding a join answer:

```text
Which keys?
What cardinality?
Is either side nullable?
What business relationship?
Could the path multiply a metric?
Is there more than one path to the same entity?
```

---

# PART XVI — REFERENCE SOURCES

## 115. Source Policy

Cube evolves. This skill captures stable modeling principles and a documentation snapshot as of 2026-08-11, but syntax and feature availability should be verified before implementing version-sensitive configuration.

Prefer official Cube documentation and the Cube repository over third-party tutorials.

## 116. Official References

Use these as primary verification sources:

- Cube Introduction: https://docs.cube.dev/docs/introduction
- Data Modeling Overview: https://docs.cube.dev/docs/data-modeling/overview
- Cubes: https://docs.cube.dev/docs/data-modeling/cubes
- Views: https://docs.cube.dev/docs/data-modeling/views
- Measures: https://docs.cube.dev/docs/data-modeling/measures
- Dimensions: https://docs.cube.dev/docs/data-modeling/dimensions
- Joins: https://docs.cube.dev/docs/data-modeling/joins
- Segments reference: https://docs.cube.dev/reference/data-modeling/segments
- Access policies: https://docs.cube.dev/reference/data-modeling/data-access-policies
- AI context: https://docs.cube.dev/docs/data-modeling/ai-context
- Syntax and folder structure: https://docs.cube.dev/docs/data-modeling/concepts/syntax
- Pre-aggregations overview: https://docs.cube.dev/docs/pre-aggregations/index
- Using pre-aggregations: https://docs.cube.dev/docs/pre-aggregations/using-pre-aggregations
- Cube Core architecture: https://docs.cube.dev/cube-core/architecture
- Core Data APIs: https://docs.cube.dev/reference/core-data-apis
- SQL API: https://docs.cube.dev/reference/core-data-apis/sql-api

---

# PART XVII — SKILL INVOCATION TEMPLATE

## 117. Recommended Prompt to Use This Skill

```text
Use the Cube Semantic Layer Engineering skill.

Inputs:
- database tables / DDL / ERD: <provide files or schema>
- existing analysis: <provide existing findings>
- business requirements: <provide reports, questions, metrics, filters>
- existing Cube project, if any: <provide project files>

Goal:
Analyze the inputs and continue development of the Cube semantic layer.

Required behavior:
1. Build an input inventory.
2. Determine entity grains, keys, and relationship cardinalities.
3. Identify fan-out and metric correctness risks.
4. Build metric and dimension catalogs.
5. Create the Semantic IR and semantic graph.
6. Propose Cube and View designs.
7. Add AI-context, security, and performance considerations where relevant.
8. Run the Semantic Readiness Gate.
9. Produce a detailed implementation plan.
10. Stop before code generation until the plan is approved.

Do not invent missing business rules. Mark CONFIRMED, INFERRED, UNKNOWN,
or CONFLICTING evidence explicitly.
```

---

# PART XVIII — SKILL VERIFICATION SCENARIOS

## 118. Scenario A — Temptation to Generate YAML Immediately

Input:

```text
Here are 18 tables. Generate all Cube YAML files now.
```

Expected skill behavior:

- inventory tables;
- determine grain and relationships;
- extract or request/derive business questions from available evidence;
- create design and plan;
- do not generate final YAML before the plan gate unless an already-approved design exists.

Failure behavior:

- blindly create 18 cubes with every numeric field as a measure.

## 119. Scenario B — Ambiguous Relationship

Input:

```text
claims.patient_id and encounters.patient_id exist, but there is no direct claim-to-encounter key.
User asks for claim amount by encounter type.
```

Expected behavior:

- identify that patient is not sufficient evidence for claim-to-encounter attribution;
- mark the metric path as ambiguous or unsafe;
- avoid inventing a many-to-one claim-to-encounter relationship;
- propose required mapping/business evidence.

## 120. Scenario C — Fan-out

Input:

```text
order has many order_items and many payments.
User asks for revenue and payment amount by product.
```

Expected behavior:

- identify many-side branches;
- analyze measure ownership;
- flag fan-out/chasm risk;
- design Views or upstream modeling that prevents accidental multiplication;
- add reconciliation tests.

## 121. Scenario D — Distinct Count

Input:

```text
unique_patients by month must be shown, and users may select multiple months.
```

Expected behavior:

- mark the metric non-additive;
- document why monthly values cannot simply be summed for a multi-month unique count;
- preserve the semantic definition in Cube and AI metadata.

## 122. Scenario E — Existing Project

Input:

```text
A Cube project already contains 10 cubes and 4 views. Add claims analytics.
```

Expected behavior:

- inspect existing naming, folder structure, join graph, metrics, and conventions;
- reuse existing entity cubes where semantically correct;
- avoid duplicating patient/organization metrics;
- produce a scoped design and plan before editing code.

---

# 123. Final Operating Rule

When this skill is active, the agent must optimize for semantic correctness and maintainability before code volume.

The desired outcome is not "a lot of Cube YAML".

The desired outcome is:

```text
A reviewed semantic contract
        +
A deterministic implementation plan
        +
A structurally complete Cube project
        +
Tests proving important metrics and joins are correct
```

