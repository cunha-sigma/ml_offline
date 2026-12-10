[Purpose and Quality Objectives [1](#purpose-and-quality-objectives)](#purpose-and-quality-objectives)

[Quality objectives [2](#quality-objectives)](#quality-objectives)

[Testing principles [2](#testing-principles)](#testing-principles)

[Testing Risks, Constraints and Dependencies [3](#testing-risks-constraints-and-dependencies)](#testing-risks-constraints-and-dependencies)

[Testing types [5](#testing-types)](#testing-types)

[Tests Execution Strategy [6](#tests-execution-strategy)](#tests-execution-strategy)

[CI execution approach [6](#ci-execution-approach)](#ci-execution-approach)

[Quality Metrics and Testing Effectiveness [8](#quality-metrics-and-testing-effectiveness)](#quality-metrics-and-testing-effectiveness)

[Testing Process and Quality Gates [9](#testing-process-and-quality-gates)](#testing-process-and-quality-gates)

[Quality gates and exit criteria [9](#quality-gates-and-exit-criteria)](#quality-gates-and-exit-criteria)

[Proposed Testing Process [10](#proposed-testing-process)](#proposed-testing-process)

[PR Validation process [11](#pr-validation-process)](#pr-validation-process)

[Test Automation Solution [13](#test-automation-solution)](#test-automation-solution)

[Technology Selection [14](#technology-selection)](#technology-selection)

[Test Automation Framework Architecture [15](#test-automation-framework-architecture)](#test-automation-framework-architecture)

[Solution Structure [16](#solution-structure)](#solution-structure)

[Functional Test Automation Framework Architecture [17](#functional-test-automation-framework-architecture)](#functional-test-automation-framework-architecture)

[Performance Test Automation Framework Architecture [17](#performance-test-automation-framework-architecture)](#performance-test-automation-framework-architecture)

[QA Capacity and Responsibilities [17](#qa-capacity-and-responsibilities)](#qa-capacity-and-responsibilities)

[Capacity Optimization Approach [18](#capacity-optimization-approach)](#capacity-optimization-approach)

[Implementation Plan [19](#implementation-plan)](#implementation-plan)

[Phase 1. Test Automation Framework Proof of Concept [19](#phase-1.-test-automation-framework-proof-of-concept)](#phase-1.-test-automation-framework-proof-of-concept)

[Phase 2. Detailed Test Planning and Coverage Definition [20](#phase-2.-detailed-test-planning-and-coverage-definition)](#phase-2.-detailed-test-planning-and-coverage-definition)

[Phase 3. CI/CD Testing Pipeline Setup [21](#phase-3.-cicd-testing-pipeline-setup)](#phase-3.-cicd-testing-pipeline-setup)

[Phase 4. Functional Test Automation Implementation [22](#phase-4.-functional-test-automation-implementation)](#phase-4.-functional-test-automation-implementation)

[Phase 5. Performance Test Automation Implementation [23](#phase-5.-performance-test-automation-implementation)](#phase-5.-performance-test-automation-implementation)

[Phase 6. Continuous Coverage Expansion and Optimization [25](#phase-6.-continuous-coverage-expansion-and-optimization)](#phase-6.-continuous-coverage-expansion-and-optimization)

[Assumptions [26](#assumptions)](#assumptions)

# 

# Purpose and Quality Objectives

The purpose of this Test Strategy is to define how the product will be validated throughout the SDLC to maintain the required level of quality and to establish quality gates that detect functional, integration, performance and reliability issues as early as possible.

The strategy defines the major quality risks, testing stages, ownership, environments, automation approach, measurable quality indicators required to provide confidence in each product increment before it progresses to the next stage.

## Quality objectives

The testing strategy aims to:

- **Provide confidence in product quality** – verify that critical functionality, integrations, data flows, performance and reliability meet the agreed expectations.

- **Detect defects as early as reasonably possible** – introduce automated validation throughout the SDLC and prevent issues from propagating to later stages.

- **Manage quality risks through focused validation** – prioritize testing effort based on business impact, technical complexity and likelihood of failure.

- **Provide objective evidence for release decisions** – use measurable test results and quality gates to determine whether a change is ready to progress.

- **Continuously improve the testing process** – use production issues, root-cause analysis, coverage and automation metrics to identify gaps and improve the strategy over time.

## Testing principles

The quality approach is based on the following principles:

- **Shift-left testing** – introduce automated coverage as early as reasonably possible. If expected behavior is already clear, tests can be prepared before implementation is complete and initially remain red.

- **Risk-based testing** – prioritize testing effort based on business impact, technical complexity, and probability of failure.

- **Test at the lowest effective level** – functionality should be covered at the lowest test level that can validate it reliably.

- **Automation-first for repeatable validation** – automate checks that need to run frequently and provide fast feedback.

- **Continuous quality validation** – quality is assessed throughout development and delivery, not only during a dedicated test phase.

- **Measurable quality gates** – progression through the SDLC should be based on agreed, observable criteria rather than subjective confidence.

- **Integration-focused validation** – treat service boundaries, data transitions, transformations, and downstream interpretation as first-class test targets.

# Testing Risks, Constraints and Dependencies

This section identifies the conditions that could limit our ability to validate the product effectively and to provide reliable evidence that the defined quality objectives have been met.

The focus on factors that may reduce the effectiveness, completeness or reliability of testing.

Identifying these risks early allows the team to address the required dependencies, define appropriate mitigations, and make any remaining limitations visible when assessing product quality and release readiness.

|  |  |  |
|:---|----|----|
| **Risk / dependency** | **Impact on quality validation** | **Required action / mitigation** |
| **Performance environment availability or representativeness does not meet testing needs** | Load and latency results may not represent production behavior, so requirements such as P99 \< 10 ms cannot be validated with sufficient confidence. | Provide an environment with production-comparable infrastructure, configuration, scaling behavior and dependencies, or explicitly document differences and their expected impact. |
| **No agreed production traffic profile** | Performance tests cannot model realistic normal, peak and spike conditions. A latency result without representative load has limited value. | Define expected RPS, peak RPS, traffic distribution, request characteristics and expected growth. |
| **Limited access to real ad-server services** | Emulator-based E2E tests can validate our behavior but cannot verify assumptions about the actual ad-server protocol, latency, errors and runtime behavior. | Provide an ad-server integration environment and define a stage for controlled validation against real ad-server services. |
| **Insufficient representative test data** | Data transitions, ML inference and traffic-shaping decisions may work on synthetic cases while failing on real traffic characteristics and edge cases. | Establish representative datasets/traffic samples and rules for safe use of production-derived data where applicable. |
| **Unclear or incomplete acceptance criteria** | Tests can verify implementation behaviour but cannot determine whether the behaviour is acceptable. | Agree measurable functional and non-functional acceptance criteria before the corresponding quality gates are introduced. |
| **Undefined performance requirements beyond the known latency target** | We may validate P99 latency but still lack criteria for throughput, error rate, scalability, degradation or recovery behaviour. | Define the remaining performance and reliability targets with Architecture/Product/SRE. |
| **Unstable or frequently changing service contracts** | Integration automation can become unreliable or constantly require rework, and incompatibilities may only be found late. | Version interfaces/protobuf contracts and introduce automated compatibility checks as early as possible. |
| **Insufficient testability/observability** | Failures may be visible only as an incorrect final response, making integration and data-transition defects difficult to diagnose and some conditions impossible to assert automatically. | Ensure that required logs, metrics, correlation IDs, model/version information and other diagnostic signals are available for testing. |
| **Unavailable or unstable shared test environments/dependencies** | Integration and E2E feedback becomes slow or unreliable and cannot serve as an effective quality gate. | Define environment ownership, availability expectations and where dependencies can be replaced with deterministic emulators/containers. |
| **Production behaviour cannot be fully reproduced before release** | Some traffic, ML and ad-server-related issues may remain undetectable in pre-production environments. | Use controlled real-traffic validation such as shadow/canary stages and define the metrics used to evaluate them. |

# Testing types

The following testing types are included in the scope of this Test Strategy and will be executed at the appropriate stages and environments:

- **Unit testing** – validates individual units of code (such as functions, methods, or classes) in isolation, verifying their correctness under different input conditions, including expected results, edge cases, and error handling. External dependencies are mocked or stubbed where necessary.

- **Component testing -** validates individual services or components in isolation, including their business logic, interfaces, error handling, and interactions with mocked or simulated dependencies.

- **Integration testing** – validates interactions between services and external dependencies, covers data exchange, protobuf contract compatibility, communication failures, and integration error handling.

- **E2E functional testing** – represents complete flow testing, including positive, negative and fallback scenarios.

- **UI testing** – Admin portal; exploratory/manual testing plus automation of critical and stable flows.

- **Performance & reliability testing** – includes latency, load, stress, spike, soak/endurance, scalability/capacity and degraded-dependency testing.

- **Real ad-server integration testing** – validation of the complete flow against real ad-server services, including protocol compatibility, error handling, timeout behavior and end-to-end latency. (Can be covered by the ad-server vendor integration-testing team)

- **Production-like / real-traffic validation** – validation of system and model behavior using real or representative traffic before full production rollout. This includes:

  - **Shadow Testing** – processes copies of real traffic through the new system or model without affecting production bidding decisions. Compares outputs and relevant technical, ML, and business indicators against current production behavior.

  - **A/B Testing** – compares alternative system or model versions using separate traffic groups to evaluate differences in technical, ML, and business KPIs.

  - **Blue/Green and Progressive Rollout Validation** – validates safe deployment and gradual traffic switching from the current to the new system or model version. Verifies readiness, service continuity, stability at increasing traffic levels, agreed quality gates, and rollback capability.

Data-quality validation, model validation, contract testing, fallback validation and resilience scenarios are treated as cross-cutting testing concerns and are covered within the applicable testing levels rather than defined as separate testing types.

Automated E2E functional testing should use a deterministic ad-server emulator for the majority of scenarios, while actual ad-server behavior is validated separately through Real ad-server Integration Testing.

# Tests Execution Strategy

Testing will be performed at several complementary levels throughout the SDLC. Each testing type addresses a different area of product risk and provides a different level of confidence.

The intention is not to repeat the same validation at every level. Tests should be implemented at the level where they provide the most effective and reliable feedback.

Automated tests should be integrated into CI/CD according to their execution time, infrastructure requirements, and dependency on deployed environments or external systems. Fast and deterministic tests should provide early feedback, while more expensive and production-representative validation should be performed at later delivery stages.

<img src="md/_media/media/image4.png" style="width:6.75in;height:2.16667in" />

## CI execution approach

CI execution should combine **fast PR-level validation**, **scheduled full regression coverage** and **dedicated performance validation**.

The **Smoke Pipeline** should run for each PR/commit and provide fast feedback using a lightweight default scope, including critical integration, E2E and UI smoke tests. The scope should be extendable through component/domain tags or equivalent selection mechanisms so that changes affecting a specific service can trigger the relevant additional tests for that component.

The **Regression Pipeline** should run nightly against the latest master build and execute the complete automated regression scope across unit, component/integration, E2E and UI tests. It should also support manual execution against a selected feature branch when broader validation is required before merge or release.

The **Performance Testing Pipeline** should run against a dedicated production-representative performance environment. On a weekly basis, the latest stable master build should be deployed to this environment and the agreed performance test suite executed.

The pipeline should also support on-demand execution for significant releases, infrastructure changes, performance-sensitive changes or investigation of suspected performance regressions.

<table style="width:98%;">
<colgroup>
<col style="width: 19%" />
<col style="width: 27%" />
<col style="width: 50%" />
</colgroup>
<thead>
<tr>
<th style="text-align: center;"><strong>Testing level / type</strong></th>
<th style="text-align: center;"><strong>Ownership</strong></th>
<th style="text-align: center;"><strong>CI execution</strong></th>
</tr>
</thead>
<tbody>
<tr>
<td style="text-align: left;">Unit testing</td>
<td style="text-align: left;">Owner: Dev Team</td>
<td style="text-align: left;">Per PR/commit – unit tests for the affected components. Nightly – full unit test suite across all components.</td>
</tr>
<tr>
<td style="text-align: left;">Component / Integration testing</td>
<td style="text-align: left;">Owner: TA Engineer<br />
Support: TA Engineer Dev Team</td>
<td style="text-align: left;">Per PR/commit – component-related tests selected based on the affected service and its integration boundaries. Nightly – full component/integration regression suite.</td>
</tr>
<tr>
<td style="text-align: left;">E2E functional testing</td>
<td style="text-align: left;">Owner: TA Engineer</td>
<td style="text-align: left;"><p>Per PR/commit – lightweight smoke/critical E2E scope, including scenarios related to the affected component where applicable.</p>
<p>Nightly – full E2E regression suite.</p></td>
</tr>
<tr>
<td style="text-align: left;">UI testing</td>
<td style="text-align: left;">Owner: TA Engineer</td>
<td style="text-align: left;"><p>Per PR/commit – UI smoke scope for relevant changes/deployments.</p>
<p>Nightly – full automated UI regression suite.</p></td>
</tr>
<tr>
<td style="text-align: left;">Performance &amp; reliability testing</td>
<td style="text-align: left;">Owner: TA Engineer Support: Dev Team, SRE</td>
<td style="text-align: left;"><p>Weekly – deploy the latest master build to a dedicated performance environment and execute the agreed performance/regression suite.</p>
<p>On demand - additional execution may be triggered before significant releases or performance-sensitive changes.</p></td>
</tr>
<tr>
<td style="text-align: left;">Real ad-server integration testing</td>
<td style="text-align: left;">Owner: the ad-server vendor integration-testing team</td>
<td style="text-align: left;">Executed as a dedicated integration stage when a build is ready for ad-server validation; frequency depends on ad-server environment availability and integration-team process.</td>
</tr>
<tr>
<td style="text-align: left;">Production-like / real-traffic validation</td>
<td style="text-align: left;">Shared between TA, Dev, SRE engineers</td>
<td style="text-align: left;">Not part of the standard PR/nightly CI cycle. Executed as part of the controlled deployment and rollout process using Shadow, A/B, Blue/Green and Progressive Rollout validation.</td>
</tr>
</tbody>
</table>

# Quality Metrics and Testing Effectiveness 

The metrics defined in this section should help identify gaps in test coverage, ineffective quality gates, excessive defect leakage, unstable automation and delays in feedback. They should also be used to continuously improve the testing approach as the product and its architecture evolve.

| **KPI** | **What to collect** | **Why** |
|:--:|----|----|
| **Production issues and root-cause statistics** | Number/severity of production defects, affected component, root cause, defect category, and the earliest test stage where the issue could reasonably have been detected | Primary measure of gaps in the testing strategy. Allows us to identify recurring weaknesses in unit, integration, E2E, performance, data, or environment coverage |
| **Unit test coverage** | Unit-test coverage per component, preferably statement/line and branch coverage where available | Provides visibility into how much implementation logic is exercised by unit tests and helps identify components with insufficient low-level coverage |
| **Critical flow / integration coverage** | Coverage of identified critical E2E flows, integrations, and important data transitions | Complements code coverage by measuring whether the important system behaviors are actually validated |
| **PR validation feedback time** | Time from triggering PR validation until actionable test results are available | Shows whether shift-left validation provides feedback quickly enough to be useful |
| **Flaky test rate** | Number/rate of non-deterministic test failures | Measures reliability of test automation; high flakiness reduces confidence in CI results |
| **Regression execution reliability** | Nightly regression completion rate and failures caused by test/environment/infrastructure issues rather than product defects | Shows whether the regression process itself is reliable enough to provide a trustworthy quality signal |

# Testing Process and Quality Gates

The testing process follows a risk-based approach integrated into the software delivery lifecycle. Testing activities begin during requirements analysis and continue through test design, preparation, execution, release validation, and production feedback.

Quality gates are established at key stages to ensure that requirements are testable, testing scope is appropriate, execution prerequisites are satisfied, and agreed quality criteria are met.

Each gate has defined exit criteria. Unmet criteria require corrective actions, reassessment, or formal risk acceptance where permitted. Quality gate decisions are supported by relevant quality metrics.

Testing activities may overlap with development and are performed iteratively. The process applies regardless of the selected test automation approach or whether AI assistance is used.

## **Quality gates and exit criteria**

During the testing process the following quality gates are going to be applied:

| **Gate** | **Purpose** | **Key exit criteria** |
|:--:|----|----|
| G1 Requirements Readiness | Ensure requirements are sufficiently clear and testable. | Acceptance criteria defined; critical ambiguities resolved; dependencies and testability needs identified. |
| G2 Test Design Approval | Verify that the planned testing adequately addresses identified risks. | Test scenarios reviewed; appropriate test levels selected; critical requirements covered; priorities agreed. |
| G3 Test Readiness | Ensure testing can be executed reliably. | Test environment available; test data prepared; required interfaces and simulators ready; test implementation reviewed. |
| G4 Test Exit Criteria | Determine whether the required quality level has been achieved. | Mandatory tests passed; critical defects resolved or explicitly accepted; performance targets met; required coverage achieved. |
| G5 Release Quality Assessment | Support an informed release decision based on test evidence. | Test summary reviewed; outstanding risks assessed; release acceptance documented by authorised stakeholders. |

## 

## Deliverables

The testing process produces the following artefacts. Each is created at a defined point, maintained by its owner and reviewed at a quality gate or on a fixed cadence.

- Test plan per functionality (scope, priorities, scenarios with expected outcomes, test-level allocation, test data and environment needs, deferred scenarios)

- Requirements-to-test traceability matrix

- Automated test suites (unit, component, integration, E2E, UI, performance) in the CI scopes

- Execution reports: PR validation, nightly regression, weekly performance (results, failures by cause, flaky list, trends)

- Performance baselines and performance test reports

- Defect reports with classification, severity and evidence

- Release test summary (executed scope, results, open defects, coverage, residual risks, recommendation)

## Proposed Testing Process

The following schema represents the whole testing process, including quality gaps.

<img src="md/_media/media/image5.png" style="width:6.78435in;height:7.1875in" />

## PR Validation process

Every new or updated non-draft Pull Request (PR) triggers automated validation before the changes can be merged into the master branch.

The validation process includes the following mandatory quality gates:

1.  **Unit Testing and Code Coverage:** Unit tests must pass, and the code must satisfy the agreed coverage threshold of 85–90%, verified automatically by the PR pipeline.

2.  **Smoke Testing:** A lightweight smoke suite runs for each PR and subsequent commit, covering critical integration, E2E, and UI scenarios. The default scope can be extended using component or domain tags (or equivalent selection mechanisms) to include additional tests relevant to the changed functionality.

3.  **Code Review:** The PR must receive the required approvals from designated reviewers.

Unit testing, smoke testing, and code review can proceed in parallel.

<img src="md/_media/media/image6.png" style="width:6.5in;height:4.72917in" />

**Merge is permitted only when all mandatory automated checks have passed and the required code review approvals are in place.** Any failed check blocks the merge until the issue is resolved and the updated PR passes validation.

These rules should be enforced through repository branch protection rules or equivalent CI/CD merge controls.

# Test Automation Solution

The Test Automation solution is designed to provide automated validation across functional, integration, E2E, UI and performance testing while keeping the framework maintainable and suitable for high-scale execution.

The solution is based on a **TypeScript-oriented technology stack** and consists of two independently executable automation frameworks (functional and performance) supported by a shared core package.

The main architectural objectives are to:

- support the required functional and performance testing scope;

- provide a common technology stack where technically appropriate;

- reuse contracts, domain models, test-data utilities and common integration logic without coupling the functional and performance frameworks;

- isolate runner-specific implementation and dependencies;

- allow functional and performance tests to be installed, built, executed and evolved independently;

- provide consistent reporting and observability across automated validation;

- support execution through the CI/CD pipelines defined in the Testing Levels and Execution Strategy section.

The selected tool stack contains:

| **Technology** | **Area** | **Purpose** |
|:--:|----|----|
| **TypeScript** | Common | Main **programming language** for the Test Automation solution. Used across shared framework components, functional automation, integration clients, test-data utilities, and performance test implementation |
| **pnpm workspace** | Common | **Monorepo and dependency-management mechanism** used to organize the Test Automation solution into independent core, functional, and performance sub-projects |
| **Playwright** | Functional testing | **Functional Test Automation framework**, used for component/integration tests, E2E functional tests, API-level validation, and Administration UI automation. |
| **Allure Report** | Functional testing | **Reporting solution** used to provide execution results, test history, failure details, steps, and attachments for Playwright-based test suites. |
| **k6** | Performance testing | **Performance and load testing tool** used to define workload scenarios, generate controlled load against supported system interfaces, collect performance metrics, and enforce automated performance thresholds. |
| **Prometheus** | Performance testing | **Metrics collection and time-series storage** used to collect performance-test, application and infrastructure metrics during performance executions. |
| **Grafana** | Performance testing | **Performance monitoring and reporting dashboard** used to correlate generated workload with E2E latency, internal component latency, throughput, error rate, application behavior, and infrastructure utilization. |

## Technology Selection

Two primary technology options were considered for the Test Automation solution:

|  | **Functional automation tool set** | **Performance testing tool set** |
|----|----|----|
| **Option 1** | TypeScript + Playwright | k6 |
| **Option 2** | Python + pytest + Playwright | Locust |

Both options are capable of covering the main functional automation needs, including API, integration, E2E and UI testing.

The main differentiating factor is the performance-testing requirement. The system is expected to support load of up to approximately **1M RDS**, therefore the ability of the performance framework to generate high throughput efficiently and in a distributed manner is a critical technology-selection criterion.

**k6** provides a better fit for this requirement due to its efficient load-generation model, native arrival-rate executors, distributed execution through k6 Operator and strong support for HTTP and gRPC workloads.

**Locust** remains a viable alternative, but its Python-based execution model may require significantly more load-generator resources to reach the required throughput. This creates a higher risk that the load-generation infrastructure itself becomes a limiting factor during high-scale performance testing.

At the same time, the TypeScript ecosystem can cover the critical functional automation requirements of the project.

Thus, **Option 1** has been chosen as a main tool stack for the TA solution. You can find the detailed k6 and Locust comparison in the table below:

| **Criterion** | **k6** | **Locust** |
|:--:|----|----|
| Test language | JS / TS | Python |
| HTTP | Excellent | Excellent |
| gRPC / protobuf | Native | Supported, but requires Python gRPC integration |
| Complex business scenarios | Excellent | Excellent |
| Open workload / fixed arrival rate | Excellent | Possible, but less natural |
| Distributed execution | k6 Operator | Locust master/workers + K8s Operator |
| Generator efficiency | High | Medium |
| 1M RPS suitability | Strong candidate | Possible, but infrastructure-heavy |
| Built-in report | Good | Good live UI/statistics |
| Detailed historical analysis | Prometheus + Grafana | OTel/custom backend/Grafana |
| CI/CD | Excellent | Excellent |
| Kubernetes | Very good | Very good |
| Framework complexity | Low–medium | Low |
| Cost | OSS / optional Cloud | OSS |

The final achievable RPS is dependent not only on the selected tool but also on scenario complexity, protocol, payload size, load-generator resources, network capacity and Kubernetes configuration. The load-generation topology therefore needs to be benchmarked before the final performance environment capacity is defined.

# Test Automation Framework Architecture

The Test Automation solution will be implemented as a **TypeScript-based mono-repo** containing shared test automation components and two independently executable automation frameworks: functional and performance.

The main architectural goals are:

- avoid duplication of contracts, test-data models and integration logic;

- keep Playwright-specific and k6-specific implementation isolated;

- allow functional and performance suites to be installed, built, and executed independently;

- support additional integrations without coupling tests directly to the underlying test runner;

- maintain clear ownership boundaries between shared test logic and runner-specific implementation.

## Solution Structure

The Test Automation solution consists of three sub-projects:

<img src="md/_media/media/image7.png" style="width:6.5in;height:3.58333in" />

*@tests/functional* and *@tests/performance* may both consume shared components from *@tests/core*, but they **must not depend on each other**.

This provides two important properties:

- common functionality can be reused without duplication;

- changes to Playwright-specific dependencies do not affect the performance framework, and changes to k6-specific dependencies do not affect the functional framework.

Each sub-project has its own package.json, while pnpm workspace manages them as one repository. Framework-specific dependencies are isolated and cannot unintentionally leak from one automation framework into another.

## Functional Test Automation Framework Architecture

The functional framework is organized into the following logical layers:

<img src="md/_media/media/image8.png" style="width:6.5in;height:1.64583in" />

## Performance Test Automation Framework Architecture

The performance testing framework has the following logical layers:

<img src="md/_media/media/image9.png" style="width:6.5in;height:1.69792in" />

This separation allows workload models, business flows and technical execution configuration to evolve independently and makes it possible to reuse the same performance flow across load, stress, spike, and other performance scenarios.

# QA Capacity and Responsibilities

Testing is planned with **1 FTE QA engineer**, responsible for:

- Component, integration, and end-to-end testing using the ad-server emulator.

- Admin portal UI automation.

- Performance testing in collaboration with Development and SRE.

- Test environment coordination, regression execution, and failure analysis.

- Development and maintenance of the test automation solution.

Unit testing remains the responsibility of the Development team. Integration testing against real ad-server services is performed by the the ad-server vendor integration-testing team.

The project includes five parallel work areas: Bidder, Pacing, ML, data pipelines, and infrastructure/operations. During periods of concurrent development, QA demand may be equivalent to supporting two workstreams simultaneously, despite having only one dedicated QA engineer.

The main capacity risk is that test planning, automation implementation, test execution, maintenance, and defect investigation compete for the same resources. When demand exceeds available capacity, this may result in delayed automation, reduced test coverage, longer feedback cycles, and late defect detection.

## Capacity Optimization Approach

To mitigate these risks, the testing approach focuses on **effective allocation of available QA capacity**, supported by risk-based prioritization, Development team involvement, deterministic automation, and regression analysis optimization.

The following practices will be applied:

| **Practice** | **Description** |
|:--:|----|
| **Risk- and issue-based prioritization** | Priorities critical functionality based on business impact, technical complexity, integration risks, and defect history. Adjust coverage priorities as new issues are identified. |
| **Development team involvement** | Delegate unit and appropriate component-level testing to Development. QA focuses on cross-component integration, E2E, UI, and performance validation. |
| **Testing efficiency optimization** | Use reusable test components, data-driven scenarios, generated clients where appropriate, and deterministic regression failure classification to reduce repetitive work. |
| **Capacity and coverage management** | Track testing workload, prioritize implementation, and explicitly document deferred coverage and associated risks. |
| **Continuous evaluation** | Monitor QA utilization, coverage gaps, defect trends, and regression investigation effort to identify persistent capacity limitations. |

These practices support a continuous process in which testing priorities are defined based on risks, adjusted using actual test results, and periodically reassessed against available capacity.

**Potential additional mitigation – AI-assisted test harness**

If monitoring demonstrates that the available QA capacity is consistently insufficient despite the optimization measures, adoption of an AI-assisted test harness may be considered.

The solution could support requirements analysis, test design, implementation, maintenance, coverage gap identification, and regression investigation.

Its introduction would be subject to a separate feasibility and cost-benefit assessment, considering expected productivity improvements, implementation and maintenance effort, licensing, and governance requirements.

An AI-assisted solution is therefore considered a **potential capacity improvement**, rather than a prerequisite for implementing the initial testing strategy.

## **Implementation Plan**

Test automation will be introduced incrementally, aligned with development progress, component readiness, and environment availability.

The implementation approach follows three principles:

- **Shift-left testing:** Start test analysis and automation design as early as practical, provided requirements and expected behavior are sufficiently defined.

- **Risk-based implementation:** Prioritize critical business flows, service boundaries, and high-risk components rather than aiming for uniform coverage.

- **Incremental delivery:** Establish a minimal working framework and extend test coverage as components and environments become available.

The following phases define the initial implementation activities, their dependencies, and completion criteria.

### **Phase 1. Test Automation Framework Proof of Concept**

**Objective:** Validate the selected technology stack and establish the technical foundation for functional and performance automation.

**Entry criteria:**

- Proposed technology stack and high-level architecture are agreed.

- Repository and development environment are available.

- ad-server emulator interface and protocol contracts are available, or a stable test stub is provided.

- Basic testability requirements and integration mechanisms are identified.

**Activities:**

- Establish the pnpm workspace structure with @tests/core, @tests/functional, and @tests/performance.

- Configure TypeScript, Playwright, and k6.

- Implement the initial shared framework components and configuration.

- Implement one simple functional test to validate interaction with the ad-server emulator.

- Implement one minimal k6 scenario to validate performance framework configuration and basic execution.

- Verify that both frameworks can be built and executed independently.

**Exit criteria:**

- All three workspace packages are configured and build successfully.

- Functional and performance frameworks can be executed independently.

- The functional test successfully communicates with the ad-server emulator and validates the expected response.

- The k6 sample scenario executes successfully against an available compatible endpoint or test stub.

- The framework PoC demonstrates that the proposed architecture and selected tools are technically feasible.

- Any identified technical limitations or unresolved dependencies are documented.

### **Phase 2. Detailed Test Planning and Coverage Definition**

**Objective:** Establish the testing scope, priorities, and coverage expectations for the available requirements.

This activity may begin in parallel with Phase 1 and continues incrementally as new functionality is specified.

**Entry criteria:**

- PRD and relevant technical design documentation are available for the functionality being analyzed.

- The main business flows and expected system behavior are described.

- Relevant component boundaries and integration dependencies are identified.

**Activities:**

- Review requirements for completeness, clarity, and testability.

- Identify critical business flows and high-risk functional areas.

- Define scenarios and allocate them to appropriate test levels.

- Identify positive, negative, fallback, and failure scenarios.

- Define required test data, environments, and testability capabilities.

- Establish traceability between requirements and test scenarios.

- Agree testing priorities and identify scenarios that may need to be deferred.

**Exit criteria:**

- Testing scope and priorities are defined for the analysed functionality.

- Test scenarios and expected outcomes are documented.

- Test-level allocation and ownership are agreed.

- Critical requirements are mapped to test scenarios.

- Blocking requirement ambiguities are resolved; non-blocking questions and assumptions are documented.

- Test data, environment dependencies, and required testability capabilities are identified.

- The test plan is reviewed and agreed with relevant stakeholders.

The plan may remain incomplete for functionality whose requirements are still evolving. Such functionality is tracked as pending rather than blocking test planning for ready components.

### **Phase 3. CI/CD Testing Pipeline Setup**

**Objective:** Establish automated test execution and quality gates before the first production implementation becomes available for regular validation.

**Entry criteria:**

- Test Automation Framework PoC is completed.

- CI/CD infrastructure and repository access are available.

- Basic functional and performance test commands are defined.

- A minimal executable test or placeholder scenario is available for pipeline validation.

**Activities:**

- Configure the PR validation pipeline, including unit-test and code-coverage checks.

- Configure the lightweight functional smoke pipeline.

- Configure the nightly regression pipeline.

- Configure the performance pipeline for subsequent use in the dedicated performance environment.

- Support test selection through component/domain tags or equivalent mechanisms.

- Configure execution results, reporting, and failure visibility.

- Establish required merge quality gates.

**Exit criteria:**

- PR validation triggers correctly for new and updated non-draft PRs.

- Unit-test and coverage checks are integrated, with the agreed coverage threshold enforced when applicable.

- The smoke pipeline executes successfully using the initial test scope.

- Nightly regression execution is configured and can be triggered.

- Performance pipeline configuration is prepared and can execute a minimal scenario in an available test environment; production-scale execution is not required at this stage.

- Pipeline failures are correctly reported and block merging where required.

- Test results and logs are accessible for investigation.

### **Phase 4. Functional Test Automation Implementation**

**Objective:** Introduce automated functional coverage incrementally as components become testable.

**Entry criteria:**

- Test scenarios and expected results are defined for the selected functionality.

- Critical requirement ambiguities are resolved.

- Required contracts and interfaces are sufficiently stable for implementation.

- A testable component or a suitable emulator/stub is available.

- Required test data and testability mechanisms are available.

- The functional automation framework and relevant CI pipelines are operational.

**Activities:**

- Implement prioritized component, integration, and E2E tests.

- Extend reusable API clients, test fixtures, and data builders where necessary.

- Cover positive, negative, fallback, and critical error-handling scenarios.

- Add critical UI automation when the Admin portal becomes available.

- Integrate tests into smoke and nightly regression scopes.

- Analyze failures and adjust coverage based on observed defects.

**Exit criteria:**

- Agreed high-priority scenarios for the implemented functionality are automated.

- Tests have been reviewed and successfully executed against the intended test environment.

- Critical scenarios are included in the appropriate CI execution scope.

- Tests produce actionable execution results and failure evidence.

- Requirements-to-test traceability is updated.

- Unimplemented or blocked scenarios are documented with their associated risks and dependencies.

**Shift-left consideration:** Test design and implementation may begin before a component is fully developed if acceptance criteria, expected results, and interface contracts are sufficiently stable.

When requirements or contracts change frequently, test implementation may be deferred until the affected interfaces stabilise to avoid excessive rework. Test analysis and preparation of reusable test data can continue in parallel.

### **Phase 5. Performance Test Automation Implementation**

**Objective:** Prepare performance scenarios and enable execution against a production-representative performance environment.

Performance test development can begin as soon as the relevant service interfaces and workload models are sufficiently defined. Full performance validation requires a functioning dedicated environment.

**Entry criteria for test development:**

- At least one relevant component or integration interface is available.

- Performance objectives and initial workload assumptions are defined.

- Required protocols, data structures, and request generation mechanisms are available.

- The k6 framework foundation is operational.

**Activities:**

- Define performance workloads and execution profiles.

- Implement prioritized performance scenarios for critical integrations and the E2E flow.

- Configure thresholds and measurement collection.

- Prepare performance execution configuration for the dedicated environment.

- Integrate Prometheus and Grafana reporting where required.

- Establish baseline, load, stress, and other planned performance scenarios.

**Additional entry criteria for full execution:**

- The dedicated performance testing environment is operational.

- Environment configuration and scaling behavior are sufficiently representative of the expected production setup.

- Required application services and dependencies are available.

- Representative synthetic test data and traffic profiles are prepared.

- Load generators, monitoring, and result collection are operational.

**Exit criteria:**

- Prioritized performance scenarios and workloads are implemented and reviewed.

- The performance pipeline successfully executes against the dedicated environment.

- Required latency, throughput, error-rate, resource-utilization, and scaling metrics are collected.

- Initial performance baselines are established.

- Agreed performance acceptance criteria are evaluated.

- Performance test results and identified bottlenecks are documented.

- Scheduled and on-demand execution capabilities are available.

Until the dedicated performance environment is ready, implementation should focus on reusable scenarios, workload definitions, and execution configuration. Full-scale test execution and environment-specific tuning should be deferred to avoid unnecessary rework.

### **Phase 6. Continuous Coverage Expansion and Optimization**

**Objective:** Maintain effective test coverage as the product evolves and continuously improve testing efficiency.

**Entry criteria:**

- Initial functional automation and CI execution are operational.

- Representative execution results are available.

- Additional functionality or integration scenarios are ready for testing.

**Activities:**

- Extend automated coverage according to risk and component readiness.

- Analyze recurring defects and escaped issues.

- Update testing priorities and coverage expectations.

- Improve regression failure classification and investigation efficiency.

- Maintain test framework components and adapt to contract changes.

- Monitor QA utilization and the deferred coverage backlog.

- Evaluate whether the existing capacity optimization measures remain sufficient.

**Exit criteria:**

This is an ongoing activity rather than a one-time implementation phase. Effectiveness is assessed periodically based on:

- Coverage of critical requirements and business flows.

- Stability and reliability of automated tests.

- Regression execution and investigation effort.

- Outstanding high-priority coverage gaps.

- QA capacity utilization and deferred testing workload.

- Identified opportunities for further optimization or additional capacity.

If persistent capacity limitations prevent the agreed testing scope from being delivered, additional QA resources or AI-assisted testing capabilities should be evaluated as potential mitigation measures.

The workflow represents a continuous risk- and issue-driven testing process designed to maximize testing effectiveness within the available QA capacity.

<img src="md/_media/media/imagea.png" style="width:6.5in;height:5.67708in" />

# Assumptions

1.  **A production-representative performance testing environment is available.** The environment is expected to represent the production-ready setup closely enough in terms of infrastructure, configuration, scaling model, and relevant dependencies to provide meaningful performance results.

2.  **Required application services and their test dependencies can be started in isolated containers.** Tests should be able to create independent instances of the required services and dependencies without relying on a shared mutable environment.

3.  **The client provides representative, sanitized test data before the relevant tests are implemented.** This includes production-like bid requests (banner, video, CTV), pacing and spend data, ML pipeline records and traffic statistics.

4.  **AI corporate subscription** **is provided by the client** to be able to implement AI harness (in case implementation is considered).

5.  All the DAG jobs can be triggered on demand to make E2E flow stable.

6.  The the ad-server vendor integration-testing team is responsible for Integration testing the client bidder with real ad-server services.
