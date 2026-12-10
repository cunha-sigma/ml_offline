**Contents**

[<u>1 Introduction</u>](#h_1)

[<u>2 Test items and scope</u>](#test-items-and-scope)

[<u>3 Test approach</u>](#h_3)

[<u>4 Responsibilities</u>](#h_4)

[<u>5 Test environment: goal and requirements</u>](#h_5)

[<u>6 Testing in the delivery process</u>](#h_6)

[<u>7 Pass/fail, suspension and resumption criteria</u>](#h_7)

[<u>8 Dependencies, risks and contingencies</u>](#h_8)

[<u>9 Test deliverables</u>](#h_9)

[<u>10 Test scenarios</u>](#test-scenarios)

> [<u>10.1 Offline publication</u>](#offline-publication)
>
> [<u>10.2 Serving consumer contracts</u>](#serving-consumer-contracts)
>
> [<u>10.3 End-to-end flows</u>](#end-to-end-flows)
>
> [<u>10.4 Performance</u>](#performance)

[<u>Appendix A. Development checklist</u>](#appendix-a.-development-checklist)

# 1. Introduction

## 1.1 References

|  |  |  |
|----|----|----|
|  | **Document** | **Link** |
| 1 | ML platform design docs | <https://github.com/cunha-sigma/ml_offline/tree/main/design_docs> |
| 2 | Testing Strategy | [Testing strategy.docx](https://sigmaukr-my.sharepoint.com/:w:/g/personal/olha_paramonova_sigma_software/cQphgOG9qGUFTr3m7f-Frh6QEgUD9F6S713RBHOClqiOH_46Uw) |

# 

## 1.2 Purpose

This test plan defines the scope, responsibilities, test approach, environment, delivery gates and scenarios for the ML platform and its integration with the Bidder and Pacer. The Testing strategy defines the common tooling and automation architecture. Coverage is based on the design documents listed below. Scenarios that depend on unapproved contracts remain planned but cannot become blocking gates until those contracts are agreed.

## 1.3 Terms

|  |  |
|----|----|
| Slot | One model's place in serving: its registered model, rollout configuration and hot-feature prefix. A per-run QA slot exists only for one test run. |
| Revision | The monotonic number of a slot's rollout configuration. Serving reacts only to a higher revision. |
| Marker IDs | Identifier values unique to one test run, used to find the run's rows in shared tables and keys. |
| Golden requests | Approved bid requests with known inputs, used with the oracle to compute expected bids. |
| Oracle | ONNX Runtime for Node.js scoring the artifact under test, independently of the Bidder. |
| Pinned contract | An approved, versioned contract (schema, format or behavior) the tests assert against. |
| Offline platform services | MWAA, Databricks, Unity Catalog, the MLflow registry and the two deployment jobs. |
| Serving stack | The Bidder with ml_serving and ONNX Runtime, its artifact and configuration store, Valkey, the pacing store and the Pacer. |

# 2. Test items and scope

## 2.1 Test items

The offline ML platform consists of a DAG repository and a versioned Python workload package. MWAA submits pipeline stages to Databricks using a pinned workload version. The pipelines process curated data, publish labels and features in Unity Catalog, train and register models, and publish hot features to Redis. The deployment jobs publish model artifacts and rollout configurations. The Bidder consumes these outputs through ml_serving and ONNX Runtime, and uses the pacing multiplier supplied by the Pacer.

### **2.2 In scope**

QA testing covers the externally observable behavior of the ML Platform and its integration with upstream and downstream systems.

The following areas are within the QA scope:

- Integration between upstream data providers and the ML Platform.

- Compatibility of ML artifacts produced by the ML Platform with their serving consumers.

- Propagation of published hot-feature values to the bidding system.

- Integration between the bidding system and the ML Platform through decision-log ingestion.

- End-to-end business flows involving the ML Platform, Bidder and Pacer.

- Performance and stability of the integrated bidding system under representative load.

### **2.3 Out of scope**

The following areas are outside the QA scope of this test plan:

- Internal ML Platform functionality, including data transformations, feature calculations, model training, calibration and evaluation.

- Model quality assessment, deployment and rollout functionality, including model switching, promotion and rollback.

- A/B testing, shadow execution and rollout using real traffic in the canary environment.

- Internal Bidder and Pacer functionality, including pricing and pacing algorithms.

- Curated dataset provenance and upstream data delivery validation.

- Performance testing of individual components in isolation.

These areas are covered by the respective Development teams. The exclusion of internal component functionality does not exclude the corresponding components from system-level integration, end-to-end or performance testing.

## 2.4 Features to be tested

| **Contract** | **Producer → consumer** | **Scenarios** |
|----|----|----|
| Curated delivery | Client delivery → cleaned ETL | [<u>1.1</u>](#sc_1_1), [<u>1.2a</u>](#sc_1_2a), [<u>1.2b</u>](#sc_1_2b), [<u>1.2d</u>](#sc_1_2d) |
| Cleaned tables | Cleaned ETL → label build, materialization, hot-feature job | [<u>1.2c</u>](#sc_1_2c), [<u>1.3a</u>](#sc_1_3a), [<u>1.4a</u>](#sc_1_4a), [<u>1.5a</u>](#sc_1_5a), [<u>1.7</u>](#sc_1_7) |
| Labels and feature tables | Label build, materialization → training-set build | [<u>1.13b</u>](#sc_1_13b), [<u>3.1</u>](#sc_3_1) |
| Hot-feature keys | Hot-feature job → ml_serving mirror | [<u>1.5a</u>](#sc_1_5a), [<u>1.13a</u>](#sc_1_13a), [<u>2.2a</u>](#sc_2_2a), [<u>2.2b</u>](#sc_2_2b), [<u>2.4c</u>](#sc_2_4c), [<u>2.4d</u>](#sc_2_4d), [<u>3.4</u>](#sc_3_4) |
| Model artifact (model.onnx, manifest.json) | Training, deploy-register → ml_serving | [<u>1.8b</u>](#sc_1_8b), [<u>2.1</u>](#sc_2_1), [<u>2.3b</u>](#sc_2_3b), [<u>2.5a</u>](#sc_2_5a), [<u>3.1</u>](#sc_3_1) |
| Rollout configuration | deploy-register, deploy-readout → ml_serving | [<u>1.9a</u>](#sc_1_9a), [<u>1.9b</u>](#sc_1_9b), [<u>2.3a</u>](#sc_2_3a), [<u>2.3b</u>](#sc_2_3b), [<u>2.4b</u>](#sc_2_4b), [<u>2.5a</u>](#sc_2_5a), [<u>2.5b</u>](#sc_2_5b), [<u>2.7a</u>](#sc_2_7a), [<u>2.7b</u>](#sc_2_7b), [<u>3.2a</u>](#sc_3_2a), [<u>3.2b</u>](#sc_3_2b), [<u>3.2c</u>](#sc_3_2c), [<u>3.2d</u>](#sc_3_2d), [<u>3.3</u>](#sc_3_3) |
| Decision records | ml_serving → decision ingest, readout tables | [<u>1.10</u>](#sc_1_10), [<u>3.5</u>](#sc_3_5) |

# 3. Test approach

## 3.1 Test levels

The testing approach combines Development and QA testing at several levels. Each level has a distinct verification objective, ensuring that QA complements Development coverage rather than duplicates it.

| **Test level** | **Description** | **Owner** |
|----|----|----|
| Unit testing | Verifies individual functions and modules in isolation, including data transformations, calculations, configuration validation and error handling. | Development |
| Component testing | Verifies the functionality of an individual component against its specification without requiring the complete integrated system. | Development |
| Workload integration testing | Verifies that ML workloads execute correctly within Databricks and interact with their required data stores, registries and other dependencies. | ML Development |
| DAG integration testing | Verifies workflow orchestration, including job submission, execution order, parameter passing, dependency management and failure handling between MWAA and Databricks. | ML Development |
| Integration testing | Verifies interoperability between independently developed system components, including the compatibility of exchanged data, published artifacts and external interfaces. | QA |
| End-to-end testing | Verifies complete business flows across the integrated system, from the initial input to the externally observable business outcome. | QA |

## 3.2 Performance testing

Performance testing is conducted at the end-to-end level to evaluate throughput, latency, scalability, stability and recovery behavior. The system under test includes the Bidder, ML serving, Pacer and their required dependencies. Telemetry from each participating component must be available to support performance analysis and bottleneck identification. Isolated component performance testing remains the responsibility of the respective Development teams.

## 3.3 Canary testing

ML Development performs A/B testing, shadow execution and model rollout using real traffic after all required Development and QA quality gates have passed. QA functional and performance tests are not executed in the canary environment.

## 3.4 Test design principles and test data

QA scenarios verify externally observable system behavior and interactions between components. The test implementation must not reproduce internal component algorithms or duplicate functionality already sufficiently verified by Development. Detailed Development coverage is defined in Appendix A, while QA scenarios are described in Section 10.

Tests verify externally observable results against approved, versioned contracts in @tests/core, synthetic fixtures, golden data, shared golden key-rendering cases and Delta table versions where applicable. For fixed model artifacts, approved golden probabilities and bid values are the preferred expected results. Independent ONNX Runtime scoring is used selectively for newly generated artifacts or cases without predefined golden outputs. The test framework does not reproduce feature calculations or the production pricing implementation.

Each test uses its own data, marker IDs and mutable state. Shared setup procedures are reused, and tests clean up only the state they own. Scenarios that require the offline platform services use the @managed tag.

# 4. Roles and responsibilities

| **Role** | **Responsibilities** |
|----|----|
| Development teams | Maintain the agreed interface contracts and automated checks for their components. Resolve defects identified during testing. |
| QA | Maintain the QA automation and test fixtures, define smoke and regression coverage, analyze results and report defects and quality risks. |
| Platform / DevOps | Provide and maintain test infrastructure, service identities, access, CI runners and report storage. |
| Solution Architect | Approve the test environment architecture and cross-system contracts and resolve architectural dependencies affecting testability. |

# 5. Test environment

## 5.1 Proposed approach

The preferred approach is to provision an isolated containerized environment for each automated integration and end-to-end test run and remove it after execution. This approach provides reproducible test conditions, prevents interference between concurrent runs and enables parallel execution. All required components and infrastructure dependencies must be accessible from the test containers.

The feasibility of this approach has not yet been confirmed. While the serving components can be deployed in containers, some managed infrastructure services used by the offline ML Platform may not have suitable containerized alternatives. The MWAA local runner reproduces Airflow rather than the complete managed service, and reproducing Databricks Jobs API, Unity Catalog and managed Model Registry behavior may require actual cloud services.

## 5.2 Environment options

Depending on the identified technical limitations, the following environment options should be considered.

| Option | Description | Advantages | Limitations |
|----|----|----|----|
| Fully containerized environment | All required components and infrastructure dependencies are provisioned in containers for each run. | Provides test isolation, reproducibility and parallel execution. | Suitable substitutes may not exist for some managed services or may not reproduce their behavior. |
| Hybrid isolated environment | Application components run in containers and access actual managed services using isolated resources allocated per run. | Preserves test isolation while allowing verification against actual managed services. | Requires resource provisioning, access management and cleanup. Managed-service quotas may restrict parallel execution. |
| Dedicated standalone test environment | A persistent environment is provisioned specifically for automated testing. | Provides access to actual infrastructure and avoids interference from Development activities. | Requires candidate deployment and data isolation mechanisms. Concurrent runs may interfere with one another. |
| Shared development environment | Tests run against the existing development environment. | Minimizes additional infrastructure requirements. | Shared deployments, scheduled jobs and mutable state make reliable execution and failure investigation more difficult. |

If sufficient isolation cannot be achieved, automated integration and end-to-end testing may be subject to the following limitations:

- Pre-merge verification may not be possible if only merged versions can be deployed.

- Parallel execution may be restricted or unavailable.

- Concurrent activities may lead to false-positive and false-negative test results.

- Failures may be difficult to reproduce and attribute to specific changes.

- Defects may be detected later in delivery, increasing feedback time.

The final environment architecture has not yet been agreed upon. Development, Platform/DevOps and the Solution Architect must assess the feasibility of the available options. The outcome will determine whether the target delivery process in Section 6 can be implemented.

## 5.3 Performance test environment

End-to-end performance testing requires a dedicated standalone environment that represents the expected runtime configuration and capacity of the bidding system. The environment must include the Bidder, ML serving, Pacer and their required infrastructure dependencies. Telemetry from each participating component must be available to support performance analysis and bottleneck identification.

## 5.4 Canary environment

The canary environment processes real traffic and is used by ML Development for A/B testing, shadow execution and rollout. No QA functional or performance tests are executed in this environment.

# 6. Testing in the delivery process

The target delivery process introduces two functional quality gates followed by performance verification and canary testing. Its implementation depends on the environment architecture described in Section 5.

| Stage / trigger | Versions under test | Test scope |
|----|----|----|
| Development checks – PR / commit | Candidate component version | Unit and applicable component tests. |
| QA smoke – PR / commit | Candidate version of changed component; master versions of other required components. | Selected integration tests and critical end-to-end scenarios. |
| QA regression – merge to master | Master versions of all participating components. | Integration and end-to-end scenarios not included in smoke. |
| Performance – successful regression and release preparation | Release candidate versions. | End-to-end performance testing. |
| Canary – release readiness confirmed | Approved release candidate versions. | A/B testing, shadow execution and rollout by ML Development using real traffic. |

The QA pipelines provision the test environment, deploy the intended versions, verify service readiness, run the selected tests and retain reports before cleanup. Executed versions must be recorded, and test selection must be consistent locally and in CI.

**Quality gate 1**: PR validation. Changes can be merged to master only after the required Development checks and QA smoke tests have passed.

**Quality gate 2**: Regression validation. All required regression tests must pass before proceeding to performance verification.

Release readiness: Deployment to canary is permitted only after all required Development checks, both functional quality gates and performance verification have passed.

Changes to the manifest, schemas or feature mapping trigger compatibility verification with an artifact built from the changed workload (T11). Until the environment architecture and required contracts are agreed, affected tests may operate in reporting mode. Reporting-only or blocked required checks do not satisfy the proposed blocking quality gates.

# 7. Pass/fail, suspension and resumption criteria

|  |  |
|----|----|
| Pass | Every expected result holds, every DAG and Databricks run the scenario starts succeeds and executed the version under test ([<u>T1</u>](#t_1)), and every wait ends within its pinned bound ([<u>T8</u>](#t_8)). |
| Fail | An expected result does not hold, a started run fails, or a wait exceeds its bound. |
| Broken setup | A setup step fails. Reported separately; it gives no verdict on the scenario. |
| Suspension | A required service or endpoint is not ready, isolation cannot be guaranteed, or a pinned contract changed without the test being updated. |
| Resumption | The readiness check passes and isolation is restored; the scenario restarts from its own setup. |
| Performance | Results are compared with approved end-to-end objectives. The ad server's 10 ms end-to-end timeout and the ML lane's ~3 ms p99 budget for the ML step become criteria once their measurement boundaries are approved. A run with saturated load generators is invalid. |

# 8. Dependencies, risks and contingencies

## 8.1 Testability requirements

| **ID** | **Requirement** | **Needed capability** |
|----|----|----|
| <span id="t_1" class="anchor"></span>T1 | Executed versions | Each run identifies the wheel, DAG commit, bundle, Bidder image, ml_serving version and artifact that actually ran. |
| <span id="t_2" class="anchor"></span>T2 | Fixtures | Approved curated fixtures, golden outputs and key-rendering cases; a QA model with a pinned feature set and a training fixture that produces a registered version under a QA evaluation configuration. |
| <span id="t_3" class="anchor"></span>T3 | Isolation | Per-run isolation of data, slots and keyspaces, including a fresh QA slot per run where a scenario needs a slot's first version; a slot is a pipeline folder in the DAG repository, so this needs provisioning support. |
| <span id="t_4" class="anchor"></span>T4 | Workflow control | Triggering the backfill DAG, DAG runs, the training DAG with its run mode, and the deploy-readout abort run, and reading their state. |
| <span id="t_5" class="anchor"></span>T5 | Read access | Unity Catalog tables, registry and MLflow metadata, artifacts and configurations, Redis keys, decision records. |
| <span id="t_6" class="anchor"></span>T6 | Serving under test | An ML-enabled Bidder image configurable to the test's stores, with controlled pacing state, a readable decision-log sink, the shadow-sessions option and fault-injection control, launchable per QA slot. |
| <span id="t_7" class="anchor"></span>T7 | Observable consumption | Decision records (version, arm, revision), the library's model-loaded and reload-error telemetry, and an agreed signal for the consumed pacing revision. |
| <span id="t_8" class="anchor"></span>T8 | Time | Fixture timestamps relative to the run; no TTL, interval or freshness budget asserted beyond the pinned contracts. |
| <span id="t_9" class="anchor"></span>T9 | Cleanup | Only test-owned mutable state is cleaned; registered versions, artifacts and per-run slots follow a retention policy. |
| <span id="t_10" class="anchor"></span>T10 | Pinned contracts | Curated, cleaned, label, feature-table, data-quality, decisions-table and guardrail-input contracts; hot-feature expiry policy; run-state semantics for rejected deliveries; manifest, rollout-configuration and decision-record contracts and the landing zone; serving behavior for invalid revisions and unavailable dependencies; Bidder startup and slot launch; pricing contract with units and rounding; pacing and Pacer input contracts; oracle tolerance. |
| <span id="t_11" class="anchor"></span>T11 | Compatibility | A producer change to the manifest, schemas or feature mapping triggers the serving scenarios with an artifact built from that candidate. |

## 8.2 Risks

| **Risk** | **Effect** | **Mitigation** |
|----|----|----|
| Environment option not decided ([<u>5.4 Options</u>](#h_5_4)) | [<u>10.1 Offline publication</u>](#offline-publication) and [<u>10.3 End-to-end flows</u>](#end-to-end-flows) cannot run | Architect and ML Platform team choose an option; the serving scenarios ([<u>10.2 Serving consumer contracts</u>](#serving-consumer-contracts)) start meanwhile |
| Shared state between runs | False failures | Per-run isolation, own dates and marker IDs, serialized writers; reporting mode until isolation is reliable |
| Contracts not pinned yet ([<u>T10</u>](#t_10)) | Assertions cannot block a release | Reporting mode until the owner approves the contract |
| Long rollout flows: [<u>3.2a</u>](#sc_3_2a)–[<u>3.3</u>](#sc_3_3) train twice; [<u>3.2d</u>](#sc_3_2d) spans the label window plus margin | Slow feedback, high cost | QA rollout policy with short bake times; [<u>3.2d</u>](#sc_3_2d) on its own schedule |
| Decision-log sink not decided | Decision-record observations in [<u>1.10</u>](#sc_1_10), [<u>10.2 Serving consumer contracts</u>](#serving-consumer-contracts) and [<u>10.3 End-to-end flows</u>](#end-to-end-flows) cannot run | A readable sink in the containerized environment; sink decision by the serving lane |
| No pacing design document and no consumed-revision signal | [<u>3.7a</u>](#sc_3_7a) and [<u>3.7b</u>](#sc_3_7b) cannot confirm what the Bidder consumed | Agree the pacing contract and signal with the Pacing and Bidder lanes ([<u>T7</u>](#t_7), [<u>T10</u>](#t_10)) |
| Per-run slot provisioning and slot launch not defined | [<u>1.9a</u>](#sc_1_9a), [<u>1.9b</u>](#sc_1_9b) and [<u>10.3 End-to-end flows</u>](#end-to-end-flows) cannot run | Provisioning support from Platform and the Bidder lane ([<u>T3</u>](#t_3), [<u>T6</u>](#t_6)) |

# 9. Test deliverables

The deliverables are the automated functional and performance tests, approved contracts in @tests/core, fixtures and golden data, and execution reports containing run IDs, component versions, comparisons and logs. Performance runs also produce k6 reports. QA coverage is identified by scenario IDs. The Development checklist records separate Development responsibilities.

# 10. Test scenarios

## 10.1 Offline publication

Depends on the offline platform services ([<u>5 Test environment</u>](#h_5)). Each scenario checks that an offline stage publishes its output in contract for the next stage; the computation behind the output is verified by Development. "Deliver" means writing approved fixtures with marker IDs, on dates owned by the test, to the test-owned delivery location the raw tables read. "Backfill (w)" means a run of the backfill DAG with workloads w and range = the fixture dates.

| **Shared setup** | **Steps** |
|----|----|
| **SL — first version of a per-run slot** | Confirm the fresh QA slot has no registered model and no rollout configuration. Deliver the QA training fixture (dates inside the training lookback, older than the label window plus margin) and current events for the slot's hot features. Backfill (cleaned ETL, labels, materialization); trigger a hot-feature DAG run so the slot's keys are live. Trigger the slot's training DAG with run mode = full train and wait for the deploy-register run of the registered version v1. |
| **SV2 — second version** | Deliver an updated training fixture for new dates; backfill (cleaned ETL, labels, materialization); trigger the training DAG with run mode = full train and wait for the deploy-register run of the registered version v2. |

<table style="width:98%;">
<colgroup>
<col style="width: 5%" />
<col style="width: 15%" />
<col style="width: 43%" />
<col style="width: 15%" />
<col style="width: 19%" />
</colgroup>
<thead>
<tr>
<th><strong>ID</strong></th>
<th><strong>Scenario</strong></th>
<th><strong>Steps and expected results</strong></th>
<th><strong>Components</strong></th>
<th><strong>Required automation dependencies</strong></th>
</tr>
</thead>
<tbody>
<tr>
<td><span id="sc_1_1" class="anchor"></span><strong>1.1</strong></td>
<td><p><strong>Curated input is published to cleaned tables</strong></p>
<p><em>Main functional checks covered by <a href="#d_01"><u>D-01</u></a>, <a href="#d_16a"><u>D-16a</u></a>, <a href="#d_21a"><u>D-21a</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver the fixture for one dataset.</p></li>
<li><p>Backfill (cleaned ETL).</p></li>
<li><p>Query cleaned.&lt;dataset&gt; and derived.data_quality for the fixture dates; compare the table version before the write with the version it created.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every fixture date has a partition holding its fixture rows, with matching counts.</p></li>
<li><p>The write rewrote only the fixture dates' partitions.</p></li>
<li><p>The table matches the pinned cleaned contract: _client_id / _dsp_id / _raw_id triplets, no bare ID columns, event-date partitions, a stated unit on every cost and spend column.</p></li>
<li><p>The run's inbound schema conformance row records no mismatch.</p></li>
</ul></td>
<td>Delivery location → raw table → backfill DAG → cleaned ETL → cleaned.&lt;dataset&gt;, derived.data_quality</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_2a" class="anchor"></span><strong>1.2a</strong></td>
<td><p><strong>A malformed redelivery is rejected and the earlier load stays</strong></p>
<p><em>Main functional checks covered by <a href="#d_01"><u>D-01</u></a>, <a href="#d_16a"><u>D-16a</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: deliver a valid partition for date A (v1 markers); backfill (cleaned ETL).</p></li>
<li><p>Deliver a partition for A that breaks the pinned curated schema, with new markers; backfill (cleaned ETL).</p></li>
<li><p>Query cleaned.&lt;dataset&gt; and derived.data_quality for A.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>A holds exactly its v1 rows.</p></li>
<li><p>The run's conformance row for A records a mismatch.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL → cleaned.&lt;dataset&gt;, derived.data_quality</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>–<a href="#t_4"><u>T4</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_2b" class="anchor"></span><strong>1.2b</strong></td>
<td><p><strong>A malformed partition does not block valid partitions in the same delivery</strong></p>
<p><em>Main functional checks covered by <a href="#d_01"><u>D-01</u></a>, <a href="#d_16a"><u>D-16a</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver date A breaking the pinned curated schema and the adjacent date B valid.</p></li>
<li><p>Backfill (cleaned ETL) for A–B.</p></li>
<li><p>Query cleaned.&lt;dataset&gt; and derived.data_quality for A and B.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>B holds its fixture rows; A has no partition.</p></li>
<li><p>A's conformance row records a mismatch; B's records none.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL → cleaned.&lt;dataset&gt;, derived.data_quality</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>–<a href="#t_4"><u>T4</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_2c" class="anchor"></span><strong>1.2c</strong></td>
<td><p><strong>Rejected rows do not reach labels or feature tables</strong></p>
<p><em>Main functional checks covered by <a href="#d_03"><u>D-03</u></a>, <a href="#d_04"><u>D-04</u></a>, <a href="#d_16b"><u>D-16b</u></a>, <a href="#d_16c"><u>D-16c</u></a>, <a href="#d_21e"><u>D-21e</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: deliver a valid partition for A (v1 markers) and backfill (cleaned ETL); deliver a malformed partition for A with new markers and backfill (cleaned ETL); confirm the mismatch is recorded.</p></li>
<li><p>Backfill (labels, materialization) for A.</p></li>
<li><p>Query derived.labels and the QA model's feature tables for A.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Label and feature rows for A carry only the v1 markers.</p></li>
</ul></td>
<td>Backfill DAG → label build, materialization → derived.labels, derived.feature_&lt;qa_model&gt;_*</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>–<a href="#t_4"><u>T4</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_2d" class="anchor"></span><strong>1.2d</strong></td>
<td><p><strong>A valid redelivery replaces a rejected one</strong></p>
<p><em>Main functional checks covered by <a href="#d_16a"><u>D-16a</u></a>–c, <a href="#d_21e"><u>D-21e</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: deliver a malformed partition for A and backfill (cleaned ETL); confirm the mismatch is recorded.</p></li>
<li><p>Deliver a valid partition for A with new markers; backfill (cleaned ETL, labels, materialization) for A.</p></li>
<li><p>Query cleaned, data-quality, label and feature tables for A.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>A holds the replacement rows, and the run's conformance row records no mismatch.</p></li>
<li><p>Label and feature rows for A carry the replacement markers.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL, label build, materialization → cleaned, label and feature tables</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>–<a href="#t_4"><u>T4</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_3a" class="anchor"></span><strong>1.3a</strong></td>
<td><p><strong>Labels are published for delivered impressions</strong></p>
<p><em>Main functional checks covered by <a href="#d_03"><u>D-03</u></a>, <a href="#d_16b"><u>D-16b</u></a>, <a href="#d_21b"><u>D-21b</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver impression and attribution fixtures (marker impressions).</p></li>
<li><p>Backfill (cleaned ETL, labels).</p></li>
<li><p>Read the list of label configurations the labels workload builds; query derived.labels for the marker impressions.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Each marker impression has exactly one row per label configuration.</p></li>
<li><p>The rows sit in impression-date partitions and match the pinned label contract: label, first-conversion timestamp, conversion count and value, maturity status, label-configuration ID.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL, label build → derived.labels</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_4a" class="anchor"></span><strong>1.4a</strong></td>
<td><p><strong>Feature tables are published for the training workflow</strong></p>
<p><em>Main functional checks covered by <a href="#d_04"><u>D-04</u></a>, <a href="#d_16c"><u>D-16c</u></a>, <a href="#d_21c"><u>D-21c</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver fixtures for the QA model's feature inputs, with markers on every join key.</p></li>
<li><p>Backfill (cleaned ETL, materialization).</p></li>
<li><p>Read the QA model's feature set (grains, features, definition versions); query its feature tables for the marker keys.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Each grain has its derived.feature_&lt;qa_model&gt;_* table with rows for the marker keys in the fixture dates' bucket-date partitions.</p></li>
<li><p>Each table matches the pinned feature-table contract: grain keys plus bucket, one column per feature, bucket length equal to the window stepping.</p></li>
<li><p>Every value carries the definition version the model configuration names.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL, materialization → derived.feature_&lt;qa_model&gt;_*</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_4"><u>T4</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_5a" class="anchor"></span><strong>1.5a</strong></td>
<td><p><strong>Hot features are published under the serving contract</strong></p>
<p><em>Main functional checks covered by <a href="#d_05"><u>D-05</u></a>, <a href="#d_16d"><u>D-16d</u></a>, <a href="#d_21g"><u>D-21g</u></a>, <a href="#d_25"><u>D-25</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver current events for the QA model's hot-feature inputs inside their trailing windows, with marker join-key values including large and small numeric magnitudes; backfill (cleaned ETL).</p></li>
<li><p>Trigger a hot-feature DAG run.</p></li>
<li><p>Render the expected keys from the key templates with the golden key-rendering cases; scan the QA prefix and read values and TTLs.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The keys under the QA prefix are exactly the expected keys, with numeric values in fixed-point form.</p></li>
<li><p>Every value parses as a 64-bit float.</p></li>
<li><p>Every key has a TTL within the pinned expiry policy.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL → hot-feature DAG → hot-feature job → Redis (QA prefix)</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / ioredis / golden key-rendering cases / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_10"><u>T10</u></a>; namespace includes the Redis keyspace</p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_7" class="anchor"></span><strong>1.7</strong></td>
<td><p><strong>A corrected upstream attribution is reprocessed into labels</strong></p>
<p><em>Main functional checks covered by <a href="#d_03"><u>D-03</u></a>, <a href="#d_16b"><u>D-16b</u></a>, <a href="#d_21e"><u>D-21e</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: deliver impression and attribution fixtures for final dates A, B, C (older than the longest window plus margin; each conversion on its impression's date); backfill (cleaned ETL, labels); note the derived.labels version.</p></li>
<li><p>Redeliver B's attribution with one conversion withdrawn and one new conversion for a marker impression that had none.</p></li>
<li><p>Backfill (cleaned ETL, labels) for B; query cleaned.attribution_labels for B and derived.labels for A–C.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>B's attribution partition holds exactly the corrected conversions.</p></li>
<li><p>The withdrawn conversion's impression has label 0; the other has label 1, count 1 and that conversion's timestamp.</p></li>
<li><p>A's and C's label rows equal those at the noted version.</p></li>
</ul></td>
<td>Delivery location → backfill DAG → cleaned ETL, label build → cleaned.attribution_labels, derived.labels</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_4"><u>T4</u></a></p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_8b" class="anchor"></span><strong>1.8b</strong></td>
<td><p><strong>A registered version's artifact is published to the artifact store</strong></p>
<p><em>Main functional checks covered by <a href="#d_08"><u>D-08</u></a>, <a href="#d_09"><u>D-09</u></a>, <a href="#d_17a"><u>D-17a</u></a>, <a href="#d_18b"><u>D-18b</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: deliver the QA training fixture; backfill (cleaned ETL, labels, materialization).</p></li>
<li><p>Trigger the QA model's training DAG with run mode = full train; note the MLflow run and the registered version.</p></li>
<li><p>Wait for the deploy-register run of that version; list &lt;qa_model&gt;/v&lt;version&gt;/ in the artifact store and compare digests with the run's MLflow artifacts.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The registration starts deploy-register without manual action.</p></li>
<li><p>The folder holds exactly manifest.json and the ONNX file it names; each digest equals the training run's artifact.</p></li>
<li><p>The manifest matches the pinned manifest schema and names the QA model, the version and the training run.</p></li>
</ul></td>
<td>Training DAG → training stages → MLflow, registry → deploy-register → artifact store</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / ajv / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services · PR: workload (training, bundle), DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_9a" class="anchor"></span><strong>1.9a</strong></td>
<td><p><strong>The first version of a slot produces a consumable rollout configuration</strong></p>
<p><em>Main functional checks covered by <a href="#d_10"><u>D-10</u></a>, <a href="#d_11"><u>D-11</u></a>, <a href="#d_18b"><u>D-18b</u></a></em></p></td>
<td><ol type="1">
<li><p>Run <a href="#su_SL"><u>SL</u></a>.</p></li>
<li><p>Read the slot's rollout configuration and its object versions; compute the digests of the champion's folder.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The first registration starts deploy-register without manual action, and the run succeeds.</p></li>
<li><p>The configuration matches the pinned rollout-configuration contract and exists as exactly one object version.</p></li>
<li><p>Revision 1 names v1 as champion, with no challenger, no queued entry and the audit fields set.</p></li>
<li><p>The champion's URI and checksums match the published v1 objects.</p></li>
</ul></td>
<td>Training DAG → registry (first registration) → deploy-register → artifact store, rollout configuration</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / ioredis / ajv / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a>; a fresh slot per run</p>
<p>Offline platform services · PR: workload (training, bundle), DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_9b" class="anchor"></span><strong>1.9b</strong></td>
<td><p><strong>A subsequent version enters a free slot as challenger</strong></p>
<p><em>Main functional checks covered by <a href="#d_10"><u>D-10</u></a>, <a href="#d_11"><u>D-11</u></a>, <a href="#d_18b"><u>D-18b</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: run <a href="#su_SL"><u>SL</u></a>; confirm revision 1 holds only v1 as champion.</p></li>
<li><p>Run <a href="#su_SV2"><u>SV2</u></a>.</p></li>
<li><p>Read the configuration's object version that follows revision 1, the challenger folder's digests and the registry aliases.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The revision is higher than 1 and the champion is unchanged.</p></li>
<li><p>v2 is the challenger in the fleet-load state, with URI and checksums matching the published v2 objects, and there is no queued entry.</p></li>
<li><p>The registry's challenger alias names v2.</p></li>
</ul></td>
<td>Training DAG → registry → deploy-register → rollout configuration, challenger alias</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / ioredis / ajv / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a>; a fresh slot per run</p>
<p>Offline platform services · PR: workload (training, bundle), DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_10" class="anchor"></span><strong>1.10</strong></td>
<td><p><strong>Decision records from the serving library are ingested</strong></p>
<p><em>Main functional checks covered by <a href="#d_13"><u>D-13</u></a>, <a href="#d_16e"><u>D-16e</u></a>, <a href="#d_21h"><u>D-21h</u></a>, <a href="#d_26"><u>D-26</u></a></em></p></td>
<td><ol type="1">
<li><p>Build records from committed samples of the ml_serving logger's output: QA model name, marker request and candidate IDs, this test's scored-at dates; include a served/shadow pair, two configuration revisions and one record delivered twice.</p></li>
<li><p>Write them to the decision-log landing zone in the format of the pinned decision-log contract.</p></li>
<li><p>Wait for the next scheduled decision-ingest run; query decisions.scored_candidates for the marker request IDs.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Each record appears exactly once; the record delivered twice yields one row.</p></li>
<li><p>Both rows of the served/shadow pair are present with their own arm and version; the shadow row's routing fields are empty.</p></li>
<li><p>Every row matches the pinned decisions-table contract, holds its record's values and sits in its scored-at date's partition.</p></li>
</ul></td>
<td>Logger-format records → decision-log landing zone → decision-ingest DAG → decisions.scored_candidates</td>
<td><p>client for the pinned decision-log sink / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>, <a href="#t_2"><u>T2</u></a>, <a href="#t_4"><u>T4</u></a>, <a href="#t_5"><u>T5</u></a>, <a href="#t_10"><u>T10</u></a>, <a href="#t_11"><u>T11</u></a></p>
<p>Offline platform services · PR: workload, DAG, ml_serving (decision record); nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_13a" class="anchor"></span><strong>1.13a</strong></td>
<td><p><strong>Hot-feature values equal the materialized values for the same events</strong></p>
<p><em>Main functional checks covered by <a href="#d_04"><u>D-04</u></a>, <a href="#d_05"><u>D-05</u></a>, <a href="#d_16c"><u>D-16c</u></a>, <a href="#d_16d"><u>D-16d</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver current events for the QA model's hot-feature inputs; each marker key's events lie inside one current bucket and inside the features' windows.</p></li>
<li><p>Backfill (cleaned ETL, materialization); trigger a hot-feature DAG run; confirm from the run's start and end times that the events lay inside each window.</p></li>
<li><p>Query the covering bucket for the marker keys and read the corresponding Redis keys.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>For every hot feature and marker key, the Redis value equals the key's value in the covering bucket.</p></li>
</ul></td>
<td>Cleaned ETL → materialization → feature tables; hot-feature job → Redis</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / ioredis / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_8"><u>T8</u></a>; namespace includes the Redis keyspace</p>
<p>Offline platform services · PR: workload, DAG; nightly</p></td>
</tr>
<tr>
<td><span id="sc_1_13b" class="anchor"></span><strong>1.13b</strong></td>
<td><p><strong>Training uses the manifest's default for an entity without history</strong></p>
<p><em>Main functional checks covered by <a href="#d_04"><u>D-04</u></a>, <a href="#d_06"><u>D-06</u></a>, <a href="#d_08"><u>D-08</u></a>, <a href="#d_17a"><u>D-17a</u></a></em></p></td>
<td><ol type="1">
<li><p>Deliver the QA training fixture, in which marker entity E has positively labelled impressions and no hot-feature input events; backfill (cleaned ETL, labels, materialization).</p></li>
<li><p>Trigger the QA model's training DAG with run mode = full train.</p></li>
<li><p>Read the run's manifest.json hot-feature defaults and E's rows in the run's training.&lt;qa_model&gt; partition.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The snapshot holds E's rows.</p></li>
<li><p>In each of them, every hot feature holds the default the run's manifest declares.</p></li>
</ul></td>
<td>Backfill DAG → training DAG → training-set build, export → training.&lt;qa_model&gt;, manifest.json</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_5"><u>T5</u></a>, <a href="#t_9"><u>T9</u></a></p>
<p>Offline platform services · PR: workload (features, training, export), DAG; nightly</p></td>
</tr>
</tbody>
</table>

## 10.2 Serving consumer contracts

Depends on the serving stack only and runs in an isolated containerized environment per run. Rollout configurations written by these tests live only in the test-owned containerized store; real slots are written only by the deployment jobs. Tests that change the same slot's configuration or impair a shared dependency run one after another. Golden requests carry the QA slot's goal, marker line items and join-key values, Max CPA as the pinned pricing contract defines, and every request- and candidate-sourced input of the manifest.

| **Shared setup** | **Steps** |
|----|----|
| **SA — serving with version A** | Store the pinned artifact pair of A in the containerized store; write the next revision n naming A as champion with the checksums of the stored bytes; write values for every declared hot feature for the marker join keys; publish a known λ for the marker line items; send warm-up requests until decision records show revision n and version A. |
| **SAB — serving with A and B** | [<u>SA</u>](#su_SA), with B's artifact pair also stored; the oracle confirms that A and B give different bids for every golden candidate. |
| **Oracle** | P_ref(X) = ONNX Runtime on X's ONNX file, with one input per input-schema field taken from the golden request and the written hot-feature values. The oracle bid is λ × Max CPA × P_ref(X) under the pinned pricing contract. |

<table style="width:98%;">
<colgroup>
<col style="width: 5%" />
<col style="width: 15%" />
<col style="width: 43%" />
<col style="width: 15%" />
<col style="width: 19%" />
</colgroup>
<thead>
<tr>
<th><strong>ID</strong></th>
<th><strong>Scenario</strong></th>
<th><strong>Steps and expected results</strong></th>
<th><strong>Components</strong></th>
<th><strong>Required automation dependencies</strong></th>
</tr>
</thead>
<tbody>
<tr>
<td><span id="sc_2_1" class="anchor"></span><strong>2.1</strong></td>
<td><p><strong>The Bidder prices performance candidates with a pipeline-exported model</strong></p>
<p><em>Main functional checks covered by <a href="#d_08"><u>D-08</u></a>, <a href="#d_22"><u>D-22</u></a>, <a href="#d_27"><u>D-27</u></a>, <a href="#d_28"><u>D-28</u></a>, <a href="#d_29"><u>D-29</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a>.</p></li>
<li><p>Send the golden requests; read their decision records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for A.</p></li>
<li><p>Every candidate has one decision record naming the QA model, A, arm champion and revision n, with a probability equal to P_ref(A) within the pinned oracle tolerance.</p></li>
<li><p>Each record's model inputs hold the golden value of every request- and candidate-sourced input.</p></li>
</ul></td>
<td>Artifact, configuration, hot features, λ → ml_serving and ONNX Runtime in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink / ajv</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>, <a href="#t_2"><u>T2</u></a>, <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_10"><u>T10</u></a>, <a href="#t_11"><u>T11</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving, workload (export); nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_2a" class="anchor"></span><strong>2.2a</strong></td>
<td><p><strong>A hot feature without a key is scored at its manifest default</strong></p>
<p><em>Main functional checks covered by <a href="#d_25"><u>D-25</u></a>, <a href="#d_26"><u>D-26</u></a>, <a href="#d_27"><u>D-27</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> without hot-feature values; confirm that no key exists for the marker join keys.</p></li>
<li><p>Send the golden requests; read their decision records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for A with every hot input at its manifest default.</p></li>
<li><p>Every record lists every declared hot feature among its defaulted fields.</p></li>
</ul></td>
<td>Manifest defaults, empty keyspace → feature mirror and ONNX Runtime in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>, <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving, workload (features); nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_2b" class="anchor"></span><strong>2.2b</strong></td>
<td><p><strong>A changed hot-feature value reaches inference within a mirror interval</strong></p>
<p><em>Main functional checks covered by <a href="#d_05"><u>D-05</u></a>, <a href="#d_25"><u>D-25</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> with value set V1; confirm the bids equal the oracle bids with V1.</p></li>
<li><p>Overwrite the marker keys with V2, whose oracle bids differ from V1 for every candidate.</p></li>
<li><p>Send the golden requests repeatedly, bounded by one mirror interval.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Within the bound, every bid equals the oracle bid with V2.</p></li>
</ul></td>
<td>Hot-feature keys → whole-keyspace mirror → ONNX Runtime in the Bidder → bid</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store</p>
<p>Requires: <a href="#t_2"><u>T2</u></a>, <a href="#t_6"><u>T6</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_3a" class="anchor"></span><strong>2.3a</strong></td>
<td><p><strong>A malformed revision is rejected and the last valid revision keeps serving</strong></p>
<p><em>Main functional checks covered by <a href="#d_11"><u>D-11</u></a>, <a href="#d_23"><u>D-23</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a>; read the library's reload-error counter.</p></li>
<li><p>Write revision n+1 naming B that violates the pinned rollout-configuration schema.</p></li>
<li><p>Wait until the counter increases; send the golden requests; read their decision records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The reload-error counter increased.</p></li>
<li><p>Every bid equals the oracle bid for A, and every record names A and revision n.</p></li>
</ul></td>
<td>Configuration revision → config reload in the Bidder → bid, telemetry, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink / @playwright/test APIRequestContext (Bidder telemetry)</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving, workload (configuration schema); nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_3b" class="anchor"></span><strong>2.3b</strong></td>
<td><p><strong>A revision whose checksums do not match is rejected and the loaded version keeps serving</strong></p>
<p><em>Main functional checks covered by <a href="#d_11"><u>D-11</u></a>, <a href="#d_22"><u>D-22</u></a>, <a href="#d_23"><u>D-23</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a>; read the reload-error counter.</p></li>
<li><p>Write revision n+1 naming B with checksums that do not match B's stored bytes, otherwise valid.</p></li>
<li><p>Wait until the counter increases; send the golden requests; read their decision records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The reload-error counter increased.</p></li>
<li><p>Every bid equals the oracle bid for A, and every record names A.</p></li>
</ul></td>
<td>Configuration revision, artifact bytes → checksum verification in the Bidder → bid, telemetry, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink / @playwright/test APIRequestContext (Bidder telemetry)</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving, workload (export); nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_4b" class="anchor"></span><strong>2.4b</strong></td>
<td><p><strong>The last valid revision keeps serving while the configuration store is unreachable</strong></p>
<p><em>Main functional checks covered by <a href="#d_23"><u>D-23</u></a>, <a href="#d_28"><u>D-28</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a>.</p></li>
<li><p>Cut the Bidder's connection to the store with the fault control; wait longer than the configuration-poll interval.</p></li>
<li><p>Send the golden requests; read their decision records; restore the connection.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for A, and every record names A and revision n.</p></li>
</ul></td>
<td>Store outage → configuration source in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / fault-injection control / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_4c" class="anchor"></span><strong>2.4c</strong></td>
<td><p><strong>Bids during a hot-feature store outage follow the pinned failure behavior</strong></p>
<p><em>Main functional checks covered by <a href="#d_25"><u>D-25</u></a>, <a href="#d_28"><u>D-28</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> with value set V1.</p></li>
<li><p>Cut the Bidder's connection to the hot-feature store; wait longer than one mirror interval.</p></li>
<li><p>Send the golden requests; read their decision records; restore the connection.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The responses, the bids and the records' defaulted fields match the pinned hot-feature-store failure behavior, with bids equal to the oracle bids for the inputs that behavior prescribes.</p></li>
</ul></td>
<td>Hot-feature store outage → feature mirror in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / fault-injection control / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_4d" class="anchor"></span><strong>2.4d</strong></td>
<td><p><strong>Hot-feature values written during an outage reach inference after recovery</strong></p>
<p><em>Main functional checks covered by <a href="#d_25"><u>D-25</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> with value set V1.</p></li>
<li><p>Cut the Bidder's connection to the hot-feature store; overwrite the marker keys with V2; restore the connection.</p></li>
<li><p>Send the golden requests repeatedly, bounded by one mirror interval after the restore.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Within the bound, every bid equals the oracle bid with V2.</p></li>
<li><p>The last round's records list no declared hot feature as defaulted.</p></li>
</ul></td>
<td>Hot-feature store recovery → whole-keyspace mirror → ONNX Runtime in the Bidder → bid</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / fault-injection control / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_5a" class="anchor"></span><strong>2.5a</strong></td>
<td><p><strong>A revision with a new champion switches the served model</strong></p>
<p><em>Main functional checks covered by <a href="#d_22"><u>D-22</u></a>, <a href="#d_23"><u>D-23</u></a>, <a href="#d_28"><u>D-28</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a>.</p></li>
<li><p>Write revision n+1 naming B as champion.</p></li>
<li><p>Once decision records show n+1, send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for B.</p></li>
<li><p>Every record names B, arm champion and revision n+1.</p></li>
</ul></td>
<td>Configuration revision → hot swap in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving, workload (export); nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_5b" class="anchor"></span><strong>2.5b</strong></td>
<td><p><strong>A rollback revision restores the previous version</strong></p>
<p><em>Main functional checks covered by <a href="#d_12"><u>D-12</u></a>, <a href="#d_23"><u>D-23</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a>; write revision n+1 naming B as champion and wait until records show it.</p></li>
<li><p>Write revision n+2 naming A as champion with A's original URI and checksums.</p></li>
<li><p>Once records show n+2, send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for A.</p></li>
<li><p>Every record names A, arm champion and revision n+2.</p></li>
</ul></td>
<td>Rollback revision → reload of A's immutable artifact in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_7a" class="anchor"></span><strong>2.7a</strong></td>
<td><p><strong>A canary revision routes live bids between champion and challenger</strong></p>
<p><em>Main functional checks covered by <a href="#d_24"><u>D-24</u></a>, <a href="#d_26"><u>D-26</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a>.</p></li>
<li><p>Write revision n+1 with A as champion and B as challenger in the canary state, with a canary share and a request-level split key.</p></li>
<li><p>Once records show n+1, send the golden requests N times with distinct split-key values, N sized so that both arms are expected; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Each bid equals the oracle bid of the version its record names: A for champion, B for challenger.</p></li>
<li><p>Both arms occur, and all candidates of one request carry the same arm.</p></li>
</ul></td>
<td>Canary revision → challenger routing in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_2_7b" class="anchor"></span><strong>2.7b</strong></td>
<td><p><strong>A shadow revision scores the challenger without changing bids</strong></p>
<p><em>Main functional checks covered by <a href="#d_24"><u>D-24</u></a>, <a href="#d_26"><u>D-26</u></a>, <a href="#d_28"><u>D-28</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SAB"><u>SAB</u></a> on a Bidder started with the shadow-sessions option.</p></li>
<li><p>Write revision n+1 with B as challenger in the shadow state with a sample_rate.</p></li>
<li><p>Once records show n+1, send the golden requests, their number sized from sample_rate; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid for A, and every served record names A and arm champion.</p></li>
<li><p>Shadow records exist; each names B and arm shadow, has empty routing fields and a probability equal to P_ref(B) within the pinned oracle tolerance.</p></li>
</ul></td>
<td>Shadow revision → shadow sessions in the Bidder → bid, decision records</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store / client for the pinned decision-log sink</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder, ml_serving; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_7a" class="anchor"></span><strong>3.7a</strong></td>
<td><p><strong>A consumed λ update changes bids with the model unchanged</strong></p>
<p><em>Main functional checks covered by <a href="#d_29"><u>D-29</u></a>, <a href="#d_30"><u>D-30</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> with λ0 published as pacing revision R0; wait until the Bidder reports R0 as consumed.</p></li>
<li><p>Publish revision R1, which changes λ for a subset of the marker line items.</p></li>
<li><p>Once the Bidder reports R1 as consumed, send golden requests on both subsets.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Bids on the updated line items equal the oracle bids with λ1; bids on the unchanged line items equal the oracle bids with λ0.</p></li>
</ul></td>
<td>λ revision → pacing receiver and ml_serving in the Bidder → bid</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store</p>
<p>Requires: <a href="#t_6"><u>T6</u></a>, <a href="#t_7"><u>T7</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack · PR: Bidder (pricing, pacing receiver), ml_serving; nightly</p></td>
</tr>
</tbody>
</table>

## 10.3 End-to-end flows

Depends on the offline platform services and the serving stack, with an ML-enabled Bidder that can be launched per QA slot; [<u>3.5</u>](#sc_3_5) and [<u>3.7b</u>](#sc_3_7b) note their own dependencies. Each flow uses a fresh per-run QA slot with a QA rollout policy whose bake times fit the test. The [<u>SL</u>](#su_SL) and [<u>SV2</u>](#su_SV2) setups are defined in [<u>10.1 Offline publication</u>](#offline-publication) and the oracle in §10.2.

| **Shared setup** | **Steps** |
|----|----|
| **LB — launch** | Launch the slot on the Bidder (with the shadow-sessions option where noted); wait for readiness and one mirror interval. |
| **CAN — challenger in canary** | [<u>SL</u>](#su_SL), [<u>LB</u>](#su_LB) with shadow sessions, [<u>SV2</u>](#su_SV2); send golden requests with distinct routing-unit values through the fleet-load and shadow bake times until scheduled deploy-readout passes put v2 in canary (revision R4). |

<table style="width:98%;">
<colgroup>
<col style="width: 5%" />
<col style="width: 15%" />
<col style="width: 43%" />
<col style="width: 15%" />
<col style="width: 19%" />
</colgroup>
<thead>
<tr>
<th><strong>ID</strong></th>
<th><strong>Scenario</strong></th>
<th><strong>Steps and expected results</strong></th>
<th><strong>Components</strong></th>
<th><strong>Required automation dependencies</strong></th>
</tr>
</thead>
<tbody>
<tr>
<td><span id="sc_3_1" class="anchor"></span><strong>3.1</strong></td>
<td><p><strong>Upstream data reaches serving through a new model</strong></p>
<p><em>Main functional checks covered by <a href="#d_16a"><u>D-16a</u></a>–d, <a href="#d_17a"><u>D-17a</u></a>, <a href="#d_18b"><u>D-18b</u></a>, <a href="#d_21d"><u>D-21d</u></a>, <a href="#d_28"><u>D-28</u></a></em></p></td>
<td><ol type="1">
<li><p>Run <a href="#su_SL"><u>SL</u></a> and <a href="#su_LB"><u>LB</u></a>.</p></li>
<li><p>Compute the oracle bids from the artifact the configuration names, the golden inputs and λ.</p></li>
<li><p>Send the golden requests; read their decision records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every record names the slot, v1, arm champion and revision 1.</p></li>
<li><p>Every bid equals its oracle bid.</p></li>
</ul></td>
<td>Delivery → offline pipelines → training → registry → deploy-register → Bidder → bid, decision records</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_2a" class="anchor"></span><strong>3.2a</strong></td>
<td><p><strong>A new version is loaded by the serving fleet as challenger</strong></p>
<p><em>Main functional checks covered by <a href="#d_10"><u>D-10</u></a>, <a href="#d_18b"><u>D-18b</u></a>, <a href="#d_24"><u>D-24</u></a>, <a href="#d_26"><u>D-26</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: <a href="#su_SL"><u>SL</u></a> and <a href="#su_LB"><u>LB</u></a>; confirm records show v1 as champion at revision 1.</p></li>
<li><p>Run <a href="#su_SV2"><u>SV2</u></a>; note revision R2; confirm the oracle bids of v1 and v2 differ.</p></li>
<li><p>After one configuration-poll interval, read the model-loaded counter per pod and version; send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The model-loaded counter reports v2 on every pod that reports v1.</p></li>
<li><p>Every record carries R2 and names v1 as champion; no challenger or shadow rows exist.</p></li>
<li><p>Every bid equals the oracle bid for v1.</p></li>
</ul></td>
<td>deploy-register → configuration → Bidder fleet → model-loaded counter, bid, decision records</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow; Bidder telemetry)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_2b" class="anchor"></span><strong>3.2b</strong></td>
<td><p><strong>A fleet-loaded challenger advances to shadow on the fleet's load telemetry</strong></p>
<p><em>Main functional checks covered by <a href="#d_12"><u>D-12</u></a>, <a href="#d_18c"><u>D-18c</u></a>, <a href="#d_24"><u>D-24</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: <a href="#su_SL"><u>SL</u></a>, <a href="#su_LB"><u>LB</u></a> with shadow sessions, <a href="#su_SV2"><u>SV2</u></a>.</p></li>
<li><p>Wait until the model-loaded counter shows v2 on every pod, then for the first scheduled deploy-readout pass one fleet-load bake time later; read revision R3 and the sample_rate.</p></li>
<li><p>After one poll interval, send the golden requests, their number sized from sample_rate; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>R3 is higher than R2, with v2 as challenger in shadow and v1 as champion.</p></li>
<li><p>Served records carry R3 and name v1 as champion; v2 shadow records exist with probabilities equal to P_ref(v2) within the pinned oracle tolerance.</p></li>
<li><p>Every bid equals the oracle bid for v1.</p></li>
</ul></td>
<td>Fleet telemetry → deploy-readout → configuration → shadow scoring in the Bidder → decision records</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow; Bidder telemetry)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_2c" class="anchor"></span><strong>3.2c</strong></td>
<td><p><strong>A shadow challenger advances to canary on its own shadow readout</strong></p>
<p><em>Main functional checks covered by <a href="#d_12"><u>D-12</u></a>, <a href="#d_13"><u>D-13</u></a>, <a href="#d_18c"><u>D-18c</u></a>, <a href="#d_24"><u>D-24</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: <a href="#su_SL"><u>SL</u></a>, <a href="#su_LB"><u>LB</u></a> with shadow sessions, <a href="#su_SV2"><u>SV2</u></a>; wait until deploy-readout puts v2 in shadow (R3).</p></li>
<li><p>Send the golden requests at a steady rate with distinct routing-unit values for the shadow bake time; wait until derived.readout_&lt;slot&gt; holds rows for both arms.</p></li>
<li><p>Wait for the next deploy-readout pass after the bake time (R4); after one poll interval, send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>R4 is higher than R3, with v2 as challenger in canary at the policy's first ramp step.</p></li>
<li><p>Records carry R4, and both arms occur.</p></li>
<li><p>Every bid equals the oracle bid of the version its record names.</p></li>
</ul></td>
<td>Shadow records → decision ingest → readout table → deploy-readout → canary routing in the Bidder</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_2d" class="anchor"></span><strong>3.2d</strong></td>
<td><p><strong>A canary challenger is promoted after gate 2 and serves as champion</strong></p>
<p><em>Main functional checks covered by <a href="#d_12"><u>D-12</u></a>, <a href="#d_13"><u>D-13</u></a>, <a href="#d_18c"><u>D-18c</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_CAN"><u>CAN</u></a>.</p></li>
<li><p>Send the golden requests for the canary bake time; deliver impression and attribution fixtures for a subset of those decisions, as the pinned guardrail-input contract defines.</p></li>
<li><p>After the label window plus margin, backfill (cleaned ETL, labels, readout-table build) for the traffic dates; set the approved_promote tag on v2.</p></li>
<li><p>Wait for deploy-readout passes until v2 is champion (R_final); after one poll interval, send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The configuration at R_final names v2 as champion, with no challenger.</p></li>
<li><p>Every record carries R_final and names v2 as champion.</p></li>
<li><p>Every bid equals the oracle bid for v2.</p></li>
</ul></td>
<td>Canary traffic, outcome fixtures → labels, readout table → deploy-readout, approval tag → configuration → Bidder</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / @databricks/sql / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · own long-running schedule; spans the label window plus margin</p></td>
</tr>
<tr>
<td><span id="sc_3_3" class="anchor"></span><strong>3.3</strong></td>
<td><p><strong>An abort reaches serving</strong></p>
<p><em>Main functional checks covered by <a href="#d_12"><u>D-12</u></a>, <a href="#d_18d"><u>D-18d</u></a>, <a href="#d_23"><u>D-23</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_CAN"><u>CAN</u></a>; confirm challenger records for v2 at R4.</p></li>
<li><p>Start a deploy-readout run through the Jobs API with the slot and v2 as parameters.</p></li>
<li><p>Read revision R5; after one poll interval, send the golden requests; read their records.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The run succeeds and R5 is higher than R4.</p></li>
<li><p>Every record carries R5 and names v1 as champion; no challenger or shadow rows exist.</p></li>
<li><p>Every bid equals the oracle bid for v1.</p></li>
</ul></td>
<td>Jobs API → deploy-readout (abort path) → configuration → Bidder → bid, decision records</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / BidderRequest client / onnxruntime-node / client for the pinned decision-log sink / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_9"><u>T9</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_4" class="anchor"></span><strong>3.4</strong></td>
<td><p><strong>Upstream changes propagate to served hot-feature values</strong></p>
<p><em>Main functional checks covered by <a href="#d_16d"><u>D-16d</u></a>, <a href="#d_21g"><u>D-21g</u></a>, <a href="#d_25"><u>D-25</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup: <a href="#su_SL"><u>SL</u></a> with hot-feature events that give the golden values V1, and <a href="#su_LB"><u>LB</u></a>; confirm the bids equal the oracle bids with V1.</p></li>
<li><p>Redeliver the current hot-feature input partition with events that give V2; backfill (cleaned ETL).</p></li>
<li><p>Wait for the next scheduled hot-feature run and one mirror interval; send the golden requests.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>Every bid equals the oracle bid with V2.</p></li>
</ul></td>
<td>Delivery → cleaned ETL → hot-feature job → Redis → feature mirror → Bidder → bid</td>
<td><p>@aws-sdk/client-s3 / @aws-sdk/client-mwaa / BidderRequest client / onnxruntime-node / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>–<a href="#t_6"><u>T6</u></a>, <a href="#t_8"><u>T8</u></a>, <a href="#t_9"><u>T9</u></a></p>
<p>Offline platform services and serving stack · PR: workload, DAG, ml_serving, Bidder; nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_5" class="anchor"></span><strong>3.5</strong></td>
<td><p><strong>Serving decisions return to the ML readout</strong></p>
<p><em>Main functional checks covered by <a href="#d_13"><u>D-13</u></a>, <a href="#d_16e"><u>D-16e</u></a>, <a href="#d_21h"><u>D-21h</u></a>, <a href="#d_26"><u>D-26</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> on a containerized Bidder whose decision logger writes to the decision-log landing zone, with a marker revision R.</p></li>
<li><p>Send golden requests with marker request IDs; wait until the landing zone holds their records.</p></li>
<li><p>Wait for the next scheduled decision-ingest run; query decisions.scored_candidates and derived.readout_&lt;qa_model&gt;.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>There is exactly one row per golden candidate, carrying the IDs the pinned decision-log contract maps from the request, and naming the QA model, A, arm champion and R.</p></li>
<li><p>The readout table holds rows for A and arm champion with R as the revision sub-key.</p></li>
</ul></td>
<td>Containerized Bidder → decision-log landing zone → decision-ingest DAG → decisions and readout tables</td>
<td><p>BidderRequest client / @aws-sdk/client-s3 / client for the pinned decision-log sink / @aws-sdk/client-mwaa / @databricks/sql / @playwright/test APIRequestContext (Databricks Jobs, registry, MLflow)</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>, <a href="#t_4"><u>T4</u></a>–<a href="#t_7"><u>T7</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack and offline platform services · PR: ml_serving (decision record), workload (ingest); nightly</p></td>
</tr>
<tr>
<td><span id="sc_3_7b" class="anchor"></span><strong>3.7b</strong></td>
<td><p><strong>Bids compose the λ committed by the real Pacer with the model probability</strong></p>
<p><em>Main functional checks covered by <a href="#d_30"><u>D-30</u></a></em></p></td>
<td><ol type="1">
<li><p>Setup <a href="#su_SA"><u>SA</u></a> in the containerized environment with the real Pacer image.</p></li>
<li><p>Give the Pacer controlled inputs for the marker line items, as the pinned pacing input contract defines; wait for its committed revision R and read each λ_R.</p></li>
<li><p>Once the Bidder reports R as consumed, send the golden requests; read the consumed revision before and after them.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The consumed pacing revision is R before and after the requests.</p></li>
<li><p>Every bid equals the oracle bid with λ_R.</p></li>
</ul></td>
<td>Real Pacer → pacing store → pacing receiver and ml_serving in the Bidder → bid</td>
<td><p>BidderRequest client / onnxruntime-node / @aws-sdk/client-s3 / ioredis / client for the pinned pacing store</p>
<p>Requires: <a href="#t_1"><u>T1</u></a>, <a href="#t_6"><u>T6</u></a>–<a href="#t_8"><u>T8</u></a>, <a href="#t_10"><u>T10</u></a></p>
<p>Serving stack with the real Pacer · PR: Pacer, Bidder (pacing receiver); nightly</p></td>
</tr>
</tbody>
</table>

## 10.4 Performance

Runs in the performance environment ([<u>5.3 Performance environment</u>](#performance-testing)) with a pinned version set. Every run starts with a readiness check and the smoke profile, and records its versions, topology, keyspace and dataset scale, target and achieved rates and the number of load generators. The run report holds, per measured window, the achieved rate, request count, latency percentiles up to p99.99, errors, dropped iterations, late and no-bid responses, and variability across runs.

<table style="width:98%;">
<colgroup>
<col style="width: 5%" />
<col style="width: 15%" />
<col style="width: 43%" />
<col style="width: 15%" />
<col style="width: 19%" />
</colgroup>
<thead>
<tr>
<th><strong>ID</strong></th>
<th><strong>Scenario</strong></th>
<th><strong>Steps and expected results</strong></th>
<th><strong>Components</strong></th>
<th><strong>Required automation dependencies</strong></th>
</tr>
</thead>
<tbody>
<tr>
<td><strong>P-1</strong></td>
<td><strong>Throughput and latency at the target load</strong></td>
<td><ol type="1">
<li><p>Run the baseline profile, then the load profile at the approved target rate.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The results meet the approved end-to-end objectives for the load profile.</p></li>
</ul></td>
<td>k6 → Bidder with ML serving, Pacer, Redis/Valkey</td>
<td><p>k6 profiles / datasets</p>
<p>Performance environment · on demand</p></td>
</tr>
<tr>
<td><strong>P-2</strong></td>
<td><strong>Stability over a long run</strong></td>
<td><ol type="1">
<li><p>Run the soak profile while hot-feature refreshes and pacing updates continue on their normal schedules.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The results meet the approved objectives in the first, middle and last measured windows.</p></li>
</ul></td>
<td>k6 → Bidder with ML serving, Pacer, Redis/Valkey</td>
<td><p>k6 profiles / datasets</p>
<p>Performance environment · on demand</p></td>
</tr>
<tr>
<td><strong>P-3</strong></td>
<td><strong>Behavior at increasing data and feature scale</strong></td>
<td><ol type="1">
<li><p>Run the load profile at each approved keyspace and dataset scale level, with the traffic profile unchanged.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The results meet the approved objectives at every approved scale level.</p></li>
</ul></td>
<td>k6 → Bidder with ML serving, Pacer, Redis/Valkey</td>
<td><p>k6 profiles / scaled datasets</p>
<p>Performance environment · on demand</p></td>
</tr>
<tr>
<td><strong>P-4</strong></td>
<td><strong>Behavior above the target load</strong></td>
<td><ol type="1">
<li><p>Run the stress profile, with distributed k6 workers when one generator cannot sustain the rate; confirm from the generators' metrics that they were not saturated.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The highest stress step that meets the approved objectives is reported.</p></li>
</ul></td>
<td>Distributed k6 → Bidder with ML serving, Pacer, Redis/Valkey</td>
<td><p>k6 profiles / k6 Operator</p>
<p>Performance environment · on demand</p></td>
</tr>
<tr>
<td><strong>P-5</strong></td>
<td><strong>Sudden traffic spike and recovery</strong></td>
<td><ol type="1">
<li><p>Run the spike profile.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The recovery window meets the approved objectives.</p></li>
</ul></td>
<td>k6 → Bidder with ML serving, Pacer, Redis/Valkey</td>
<td><p>k6 profiles</p>
<p>Performance environment · on demand</p></td>
</tr>
<tr>
<td><strong>P-6</strong></td>
<td><strong>Degraded dependency and recovery</strong></td>
<td><ol type="1">
<li><p>Run the degraded profile, applying the approved impairment of one dependency in its degraded window and removing it for the recovery window.</p></li>
</ol>
<p><strong>Expected results</strong></p>
<ul>
<li><p>The degraded window shows the behavior the pinned serving contract defines for that dependency.</p></li>
<li><p>The recovery window meets the approved objectives.</p></li>
</ul></td>
<td>k6 → Bidder with ML serving, Pacer, Redis/Valkey; fault control</td>
<td><p>k6 profiles / fault-injection control</p>
<p>Performance environment · on demand</p></td>
</tr>
</tbody>
</table>

# Appendix A. Development checklist

Implemented by the responsible Development lanes, not repeated by QA. A check is covered when its owner can point to the automated test and its execution in the stated stage.

| **ID** | **Area** | **Owner · level** | **Covers** | **Stage** |
|----|----|----|----|----|
| <span id="d_01" class="anchor"></span>D-01 | Cleaned ETL rules | ML lane (offline) or DE lane · unit, component | Typing, deduplication, identity triplets, unit normalization, the schema-conformance rule, idempotent overwrite | PR: workload |
| D-02 | Privacy treatment | ML lane (offline) · unit | Drop and hash lists, cross-dataset hash identity, consent fields, rejection of undeclared sensitive fields in training | PR: workload |
| <span id="d_03" class="anchor"></span>D-03 | Label build | ML lane (offline) · unit, component | Join and scoping, binary label and metadata, UTC, maturity boundary, orphan and null-ad_id metrics, rewrite horizon | PR: workload |
| <span id="d_04" class="anchor"></span>D-04 | Features and materialization | ML lane (offline) · unit, component | Golden vectors, bucket length, point-in-time join, definition version, bucket recomputation, inline fallback, join-key ID space, defaults | PR: workload |
| <span id="d_05" class="anchor"></span>D-05 | Hot features and key rendering | ML lane (offline) · unit | Trailing-window values, fixed-point key rendering (golden cases shared with [<u>D-25</u>](#d_25)), prefix, float64, TTL, full overwrite | PR: workload |
| <span id="d_06" class="anchor"></span>D-06 | Training-set build | ML lane (offline) · unit, component | Maturity filter, temporal split, downsampling and keep fraction, holdout isolation, immutable snapshot, no undeclared sensitive column | PR: workload |
| D-07 | Fit, calibration, evaluation gate | ML lane (offline) · unit, component | Base-rate correction, calibrator choice, shrinkage, metrics on corrected output, gate failure, run modes, ranking invariance | PR: workload |
| <span id="d_08" class="anchor"></span>D-08 | Export, manifest, parity, latency | ML lane (offline) · unit, component | In-graph pipeline, one input per raw field, generated manifest against the pinned schema, 1e-4 parity gate, latency gate | PR: workload |
| <span id="d_09" class="anchor"></span>D-09 | Registration and lineage | ML lane (offline) · component | Resolved configuration and policy registered, MLflow records, run ID = snapshot partition, deploy-register link, recovery | PR: workload |
| <span id="d_10" class="anchor"></span>D-10 | deploy-register logic | ML lane (offline) · unit, component | Export first and skipped on retry, entry per slot state (new, free, busy), entry write skipped on retry | PR: workload |
| <span id="d_11" class="anchor"></span>D-11 | Rollout-configuration writes | ML lane (offline) · unit, component | Schema, artifact and checksum validation, live hot-key check, monotonic revision with conditional writes, audit fields, sample_rate | PR: workload |
| <span id="d_12" class="anchor"></span>D-12 | deploy-readout state machine | ML lane (offline) · unit, component | One transition per pass through all stages, hold and escalation, abort from every state, queue, trailing confirmation, evidence modes, A/B | PR: workload |
| <span id="d_13" class="anchor"></span>D-13 | Decision ingest and readout | ML lane (offline) · unit, component | Typing, deduplication keeping served/shadow pairs, partitioning, malformed rows, readout aggregates, label join, arm shares, defaulted rates | PR: workload |
| D-14 | Monitoring and data quality | ML lane (offline) · unit, component | Metrics, breach mapping to retraining or alert, every data-quality check recorded and evaluated, guardrail aborts outside monitoring | PR: workload |
| D-15 | Schemas and environment checks | ML lane (offline), Platform · unit | Configuration schemas, light import, separation of dev and prod, no secrets | PR: workload; PR: DAG |
| <span id="d_16a" class="anchor"></span>D-16a | Cleaned ETL on Databricks | ML lane (offline) · workload integration | Golden cleaned partitions, privacy with the environment salt, consent fields, unloaded non-conforming partition with its record | Post-merge: Databricks |
| <span id="d_16b" class="anchor"></span>D-16b | Label build on Databricks | ML lane (offline) · workload integration | Golden labels including a positive label for a null-ad_id conversion, maturity, metrics, late-conversion rewrites | Post-merge: Databricks |
| <span id="d_16c" class="anchor"></span>D-16c | Materialization on Databricks | ML lane (offline) · workload integration | Golden feature tables with definition versions, recomputation after a rewrite | Post-merge: Databricks |
| <span id="d_16d" class="anchor"></span>D-16d | Hot features to Redis | ML lane (offline) · workload integration | Golden keys and values with TTL, full overwrite on rerun, a keyspace-health record matching the written keys | Post-merge: Databricks |
| <span id="d_16e" class="anchor"></span>D-16e | Decision ingest on Databricks | ML lane (offline) · workload integration | Typed, deduplicated rows from landing-zone fixtures; readout golden including the shadow arm and revision sub-key | Post-merge: Databricks |
| D-16f | Monitoring on Databricks | ML lane (offline) · workload integration | Golden model_metrics and data_quality rows and the verdict | Post-merge: Databricks |
| <span id="d_17a" class="anchor"></span>D-17a | Training success path | ML lane (offline) · workload integration | Snapshot, MLflow artifacts and reports, gates, registration with configuration, lineage, no undeclared sensitive column | Post-merge: Databricks |
| D-17b | Evaluation failure | ML lane (offline) · workload integration | Unmet thresholds end the evaluation stage as a gate failure | Post-merge: Databricks |
| D-18a | Bundle deployment | ML lane (offline), Platform · integration | Both jobs, the schedule, max_concurrent_runs 1, the wheel version, identities | Post-merge: Databricks |
| <span id="d_18b" class="anchor"></span>D-18b | deploy-register integration | ML lane (offline) · integration | Registration triggers the job; export with checksums; entry per slot state; refusal without live hot keys | Post-merge: Databricks |
| <span id="d_18c" class="anchor"></span>D-18c | deploy-readout integration | ML lane (offline) · integration | Seeded evidence drives exactly the expected transition: shadow with sample_rate, approval hold and advance, queue, promotion | Post-merge: Databricks |
| <span id="d_18d" class="anchor"></span>D-18d | Abort trigger | ML lane (offline) · integration | A Jobs API abort writes the rollback revision; a firing guardrail alert starts it | Post-merge: Databricks |
| D-19 | DAG validation | ML lane (offline) · unit | Imports, configurations against the pinned wheel's schemas, schedules, task graphs, dependencies, environment parameters | PR: DAG |
| D-20 | Submission | ML lane (offline) · unit, component | Rendered run specifications, run modes, API errors mapped to task states with idempotent retries | PR: DAG |
| <span id="d_21a" class="anchor"></span>D-21a | Cleaned ETL DAG | ML lane (offline) · DAG integration | Sensor, pinned version, a failure stops downstream work | Post-merge: MWAA |
| <span id="d_21b" class="anchor"></span>D-21b | Labels DAG | ML lane (offline) · DAG integration | Starts after its inputs exist, submits the range, propagates failure | Post-merge: MWAA |
| <span id="d_21c" class="anchor"></span>D-21c | Materialization DAG | ML lane (offline) · DAG integration | One run per model with the pinned version, each model's own tables, per-model failure semantics | Post-merge: MWAA |
| <span id="d_21d" class="anchor"></span>D-21d | Training DAG | ML lane (offline) · DAG integration | Stage order, run modes, trigger parameters, a failed evaluation stops export and registration | Post-merge: MWAA |
| <span id="d_21e" class="anchor"></span>D-21e | Backfill DAG | ML lane (offline) · DAG integration | Dependency order, range only, identical content on rerun, completion after a mid-chain failure | Post-merge: MWAA |
| D-21f | Monitoring-triggered retraining | ML lane (offline) · DAG integration | A breach triggers the mapped run mode; no breach, no trigger | Post-merge: MWAA |
| <span id="d_21g" class="anchor"></span>D-21g | Hot-feature DAG | ML lane (offline) · DAG integration | One run per model at its cadence, keys under its own prefix, priority alert on failure | Post-merge: MWAA |
| <span id="d_21h" class="anchor"></span>D-21h | Decision-ingest DAG | ML lane (offline) · DAG integration | Ingest before readout build, touched dates only, no build after a failed ingest | Post-merge: MWAA |
| D-21i | Monitoring DAG | ML lane (offline) · DAG integration | Starts after its inputs, per-model workload and feed checks, one row set per model and date | Post-merge: MWAA |
| <span id="d_22" class="anchor"></span>D-22 | Artifact loading | ML lane (serving library) · unit, component | S3 and file loading, input mapping, checksum verification, loaded version kept on failure | PR: ml_serving |
| <span id="d_23" class="anchor"></span>D-23 | Configuration source and revisions | ML lane (serving library) · unit, component | Polling, hot swap on a higher revision, last valid configuration kept on a malformed configuration or unreachable source, champion required | PR: ml_serving |
| <span id="d_24" class="anchor"></span>D-24 | Routing, shadow, fallback | ML lane (serving library) · unit, component | Arm assignment, canary and A/B ratios, champion fallback, stage modes, shadow sampling that never changes the probability | PR: ml_serving |
| <span id="d_25" class="anchor"></span>D-25 | Mirror and defaults | ML lane (serving library) · unit, component | Whole-keyspace mirror, key rendering against the shared golden cases, manifest defaults, defaulted fields, Redis outage behavior | PR: ml_serving |
| <span id="d_26" class="anchor"></span>D-26 | Decision records and telemetry | ML lane (serving library) · unit, component | One record per candidate and arm with every pinned field, empty shadow routing fields, asynchronous logger, labelled metrics | PR: ml_serving |
| <span id="d_27" class="anchor"></span>D-27 | Prediction adapter | Bidder lane · unit | Inputs per the manifest schema, goal routing, batching, validation, error mapping, cancellation | PR: Bidder, Pacer |
| <span id="d_28" class="anchor"></span>D-28 | Real-ML integration in containers | Bidder lane · integration | Round trip, hot swap, S3 configuration source, decision logger, telemetry, shadow option, routing unit, startup cases | PR: Bidder, Pacer |
| <span id="d_29" class="anchor"></span>D-29 | Pricing and encoding | Bidder lane · unit | λ × Max CPA × P, the pinned pricing contract per strategy with units and rounding, no partial bids after errors | PR: Bidder, Pacer |
| <span id="d_30" class="anchor"></span>D-30 | Pacing publication and receiver | Pacing, Bidder lanes · unit, integration | λ revisions published and applied per the pinned pacing contract | PR: Bidder, Pacer |
| D-31 | Curated-dataset delivery checks | DE lane · integration | Delivered datasets match the pinned curated data contract | DE lane CI |
