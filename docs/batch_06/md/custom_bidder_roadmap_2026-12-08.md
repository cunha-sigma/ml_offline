# Custom Bidder Roadmap & Delivery Milestones (client-authored, 2026-12-08)

> Anonymized conversion of `../Custom Bidder Roadmap and Delivery
> Milestones [20261208].pdf` (client original, kept verbatim). Client
> contact names redacted; "the ad server" = the ad-server vendor.
> Formatting artifacts from the export (stray `####`, run-in `##`
> headings, typos like "Dso") kept where meaning is unaffected.

**Last Updated: 2026-12-08**

*NB: This document is meant as a planning and staging doc to be iterated
upon additional discussion. Dates and timelines reflect the client's
target sequencing but should be adjusted based on realistic
deliverability. Detailed deliverables, exit criteria, and ownership are
proposed but should be aligned on between teams.*

## 1. High Level Goal and Prioritization

In H1 2027, we aim to release a fully production-capable custom bidder,
enabling more intelligent bidding and pacing, targeting a framework
where Final Bid = pacing λ × Expected Value, where Expected Value =
Max CPA × P(Action).

1. Generate bids based on expected value models for objectives like Page View and Purchase
2. Adjust bids based on discount pacing.
3. Maintain bid processing/bid response, ML, and pacing logic as independent services

To direct development towards, we aim to:

1. **Prioritize infrastructure development and data readiness** first, especially given latency constraints needed for successful bid response and potential data complexity of model-building and discount pacing.
2. **Implement basic discount pacing to drive price improvement**, testing initially on lines that do not require expected value models (i.e., "Awareness/Impression" objective lines).
3. Build initial launch model for higher-likelihood action of **Page Views / Site Traffic** to understand model accuracy and cold-start, especially given latency constraint of our bid responses. T**he development should be foundational to launching models to support additional objectives.**
4. Expand models to **support additional objectives**, starting with the lower-likelihood objective of **Pixel Purchase** and eventually App Promotion objectives (**App Installs/Purchase**).

Once we have confidence in the bidder's ability to pace and estimate
value for goals of Page Views and Purchases, we will pursue support for
additional objectives (such as App Promotion), creative selection, and
more robust testing frameworks.

## 2. Roadmap and feature-level milestones

Timeline (from the original's Gantt chart):

| Track | Dec '26 | Jan '27 | Feb '27 | Mar '27 | Apr '27 | May–Jun '27 |
|---|---|---|---|---|---|---|
| Bidder service | Benchmarking & data readiness | Simple bidder E2E testing | Integrated testing & validation | Integrated testing & validation | **GA target** | |
| Pacing service | | | Internal lines / basic pacing | Advertiser pilot support | **GA target** | |
| Page View objective | | | Internal model testing | Advertiser pilots | **GA target** | |
| Purchase objective | | | | Initial testing / readiness review | Pilot testing / **GA if ready** | |
| Autobid / Lowest Cost bidding strategy | | | | | | Testing & GA target |
| App Install objective | | | | | | App Install testing & readiness review |

### December 2026 | Benchmarking and foundational alignment

**Goal:** Complete initial benchmarking, cross-team access approvals, the initial data model and understanding of data flow between the client and Sigma.

- **Benchmarking.** Establish baseline throughput, latency, and error rates for candidate infrastructure. Confirm representative ad-server test traffic and the measurement boundary for the initial <10 ms real-time service target. (✅ Sigma benchmark completed and distributed in meeting on 12/2)
- **Access and ownership.** Approve and validate Sigma access to code, environments, data and collaboration tools; identify client, parent-company, ad-server and Sigma owners for each dependency. (⚠️ in progress)
- **Data model and interfaces.** Formalize `bidding_strategy`, `optimization_goal`, `max_bid`, model selection, line/creative identifiers, and ML/pacing input-output contracts. (✅ the client contact provided on 12/8)
- **Data flow.** Provide POC for mapping auction, bid, impression and attributed-conversion data through training, feature/model serving and spend feedback. Document join keys, attribution windows, data update cadence, and handoff ownership. (✅ the client contact provided on 12/8)

**Milestone / exit criteria:**

- Shared initial bidder benchmark results (✅ provided on 12/8)
- Required access for Jira/Slack/Atlassian (⚠️ in progress but likely on-track)
- Initial data model/data-flow POC shared between teams (✅ provided on 12/8)

### January 2027 | Initial bidder infrastructure testing

**Goal:** Test simple bidding without requiring ML models or the client's discount pacing.

- **Integration.** Parse the ad server's protobuf requests, evaluate eligible candidates and return valid deterministic Max CPM bids or no-bids. Validate response units, incomplete requests, and timeout behavior.
- **Deployment and controls.** Establish repeatable deployment, health checks, essential logs/alerts, and rollback. Agree which ad-server budget and pacing controls remain active during testing.
- **Validation.** Run end-to-end, load/latency and failure-path tests; assess throughput, latency percentiles, errors, and response rates against jointly agreed criteria.

**Milestone / exit criteria:**

- Test reliable request-to-response path under representative load, with infrastructure approved for February's limited testing of a basic Page View models and pacing.

### February 2027 | Page View models and basic pacing on test lines

**Goal:** Test Page View prediction and basic discount pacing on internal lines before advertiser exposure.

- **Basic discount pacing.** Maintain line-level λ using an initial even-spend curve and actual-versus-expected spend. Agree initial λ, update cadence, bounds, stale data handling and treatment of budgets, dayparting, and account time zones.
- **Ad-server interaction.** Test the proposed hybrid pacing approach: the client's discount pacing with the ad server's probabilistic pacing retained as a delivery control.
- **Internal validation.** Test ML and pacing separately and together, with agreed budget limits, baseline comparisons, and rollback triggers. Verify that logs can reconstruct the prediction, value, λ, and final bid used.

**Milestone / exit criteria:**

- Basic pacing test results on test lines demonstrating price improvement, with critical reliability and potential data-quality and spend-control issues resolved before advertiser testing.
- Page View model testing demonstrates improvement in advertiser value, with critical reliability and latency issues resolved.

### March 2027 | Pixel Purchase model testing

**Goal:** Test both Page View and Purchase models with selected advertisers by March 31.

- **ML integration.** Implement initial Page View inference, goal-to-model selection, and expected-value calculation. Validate feature availability, calibration, and inference latency; define behavior for sparse-signal advertisers and unavailable predictions.
- **Pilot readiness.** Select test advertisers with suitable measurement and conversion data. Agree on goals, attribution windows, budgets, baseline/control design, and success thresholds before launch.
- **Evaluation.** Review outcome cost/rate, budget delivery, calibration, latency/errors, and data completeness. Start pilots early enough for the agreed attribution windows to mature; document gaps and corrective work.

**Milestone / exit criteria:**

- Page View model tested with pilot advertisers by March 31 and results documented.
- Results and open issues documented for the GA decision.
- Readiness for expansion to additional objectives, particularly Purchases reviewed.

### April 2027 | Purchase objective testing and General Availability

**Goal:** Launch Page View and Purchase bidding at the beginning of Q2, subject to release readiness.

- **Goal coverage.** Integrate Purchase inference and validate goal-specific calibration. Run limited advertiser tests for both Page View and Purchase with pacing enabled.
- **Release readiness.** Complete scale/reliability testing, monitoring and alerts, model/pacing fallback validation, runbooks, support ownership, rollback, and required advertiser configuration/reporting.
- **Go / no-go.** The client and Sigma review pilot evidence, remaining risks, and supported goals/strategies. Expand to full advertiser set when ready.

**Milestone / exit criteria:**

- Production sign-off and controlled GA rollout.
- If either model or a critical dependency is not ready, explicitly decide between phased scope and a revised date.

### May–June 2027 | "Lowest cost" bidding strategy and App Install objective

**Goal:** Launch lowest cost Bidding Strategy (for which the client's bidder sets max bid to achieve budget in full)

- **Auto-Bid readiness/safety:** Test enablement of "Lowest cost" bidding strategy, where advertisers only specify objective and optimization goal, and max bid is set by the client to drive lowest cost while still fully achieving budget.
- **App goal coverage:** Test enablement of App Install objective, by integrating App Install inference and validating goal-specific calibration. Run limited advertiser tests for both Page View and Purchase with pacing enabled.
- **Go / no-go.** The client and Sigma review pilot evidence for lowest cost bidding, remaining risks, and supported goals/strategies. Expand to full advertiser set when ready.

**Milestone / exit criteria:**

- Production sign-off on GA rollout of bidding strategies
- Production sign-off on model readiness for App Install.

## 3. Key dependencies, blockers, and risks

These are dependencies and risks to track, not confirmed active
blockers; named owners and due dates remain to be agreed.

| Dependency / risk | Timing impact and proposed response |
|---|---|
| Ad-server requirements and integration | Confirm protobuf/response requirements, deployment/network alignment, traffic scale, pacing behavior, and test availability in December. Delays may move January integration tests; replay/load testing can continue but cannot replace live integration validation. |
| Access and data readiness | Missing access, fields, join keys or timely spend data can block ML/pacing. Validate sample data and end-to-end access in December; give each gap an owner and unblock date. |
| ML complexity and conversion volume | Expected value formulation cost may exceed the latency budget; sparse conversions may delay calibration, especially for Pixel Purchase models. We may need to benchmark simpler/precomputed approaches and define per-goal data/readiness criteria before pilots. |
| Pacing feedback and delivery controls | Impression delays and stale spend/inclusion signals may impair pacing. The pacing background flags 30-45-minute lag in the ad server's inclusion-rate data; confirm current freshness and safe fallback behavior before February tests. |
| Evaluation and launch readiness | Late pilots or immature attribution windows can compress the GA review. We need to establish training and evaluation windows for testing, launch gates and support ownership early; escalate any risk to March completion or early-Q2 GA. |

## 4. Open decisions and questions

- **Testing framework:** For MVP, should we invest in a more robust testing and traffic randomization framework for measuring model improvement and calibration? **The client + Sigma: decide testing prioritization before Jan 1.**
- **Model complexity and calibration.** What is the minimum required goal conversion volume for training, calibration, and evaluation? How do we support new/low-signal advertisers?
- **Bidder health dashboard.** Should we scope a Grafana or another dedicated dashboard, or use existing tools? Essential health metrics/alerts remain in scope regardless of the tool. **The client + Sigma: decide tooling and maintenance requirements in early Q1.**
- **Databricks access:** Will Sigma be able to utilize Databricks through the client? Dso [sic] we need a replacement or a temporary stopgap? **The client + Sigma: decide approach before Jan 1.**
