# Client roadmap (2026-12-08) — review notes for Matheus

Context: the client sent their own "Custom Bidder Roadmap & Delivery
Milestones" (conversion: `docs/batch_06/md/custom_bidder_roadmap_2026-12-08.md`)
plus the 12-08 meeting transcript. Rodrigo is off ~1 week; these are
the positions to hold. Their doc says it itself: dates are targets "to
be adjusted based on realistic deliverability" — it is a negotiation
opener, not a commitment.

## 1. Timeline tension — the one real fight

**They want:** internal Page View model testing **Feb '27**, advertiser
pilots **Mar '27**, GA **Apr '27**.
**We estimate:** ~17–27 engineering weeks from Dec — first live model
somewhere **Apr–Jun '27**, and EDA only became possible this week
(data access landed 12-08).
**Position:** anchor on our phases and exit proofs (deck shared with
the client on 12-08 — they have it). A Feb internal Page View model
means: EDA + data backbone + features + training in ~10 weeks, over
the holidays, on dev data. Possible only as a **rough first model on
dev-grade data** — say exactly that: we can aim for *a* scoring model
on internal lines in Feb as a smoke/integration target, but calibrated
quality and pilot-grade models follow our phase sequence. Do not let
the Feb box be read as "model done".

## 2. Databricks — their doc reopens what we treat as settled

**Their §4:** "Will Sigma be able to utilize Databricks through the
client? Do we need a replacement or a temporary stopgap? **Decide
before Jan 1.**"
**Transcript adds:** a client colleague is spearheading the access;
Rodrigo already stated the worst case on the call: without Databricks
for ~2 months we can still do EDA, workloads, even training on
provisioned compute — fine **as far as we have data**.
**Position:** the *platform decision* is made (Databricks, client-
confirmed) — don't reopen it. The Jan-1 decision is only about the
**stopgap**: if access won't land by mid-Jan, we work on raw compute
for lab work and wire Databricks when it arrives. Never accept
"replacement".

## 3. Decisions that fall inside the vacation window

| Their deadline | Decision | Our position |
|---|---|---|
| before Jan 1 | testing / traffic-randomization framework priority | loop in Olena — this is her lane (QA strategy already covers perf/E2E; traffic randomization = the A/B split design we already have in 06_validation_promotion — request-level split keys) |
| before Jan 1 | Databricks approach | see §2 — stopgap-only framing |
| early Q1 | bidder health dashboard: Grafana vs existing tools | our monitoring design assumes **Datadog** (client-standard); QA uses Grafana for perf runs only. Prefer "existing tools" (Datadog) unless the agent lane wants Grafana — ML-lane readouts live in tables + Datadog either way |

## 4. Alignments — confirm, don't fight

- **Feb "internal lines" testing** = the line-routing direction from
  the 12-07 follow-up (no sandbox → route specific lines). Good for us.
- **"Define behavior for sparse-signal advertisers and unavailable
  predictions"** (their Mar ML-integration item). Two halves, two
  owners. Sparse-signal advertisers: already designed on our side
  (advertisers as features, no per-advertiser models; per-advertiser
  calibration later). Unavailable predictions: this is the undecided
  one — what the agent does when ML cannot score (model missing,
  first load failed, timeout). Nobody owns an answer today: the
  serving lib has no fallback for it (open question in their repo)
  and the agent lane has never discussed it. The client putting it on
  a March milestone is useful leverage: it forces the agent lane to
  sit down with us and decide the behavior (e.g. no-bid vs default
  bid). Matheus: raise it with the agent lane now, pointing at the
  client's own roadmap as the deadline.
- **"Start pilots early enough for attribution windows to mature"** =
  our ADR-0004 ask. Their pilot-readiness item says windows get agreed
  before launch — push to settle the window (our 14-day static
  proposal) in that conversation.
- **"Minimum goal conversion volume for training/calibration"** (their
  §4) = exactly our EDA questions (label volumes, baseline CVRs). The
  answer comes from the EDA we're starting — say so, don't speculate.

## 5. Matheus's actual plan for the window

Sections 1–4 are **positions to hold if the client pushes** — not
work items. The work plan:

1. **Now:** gandalf — the adaptations for the QA requirements
   and its CI (design first).
2. **When the design is done:** review it with Olena.
3. **Beginning of next week:** start EDA — **stage 0 is catalog and
   map, not metrics**. Inventory what we actually have and understand
   it before calculating or plotting anything:
   - the dev Athena tables (`ua_shared_development`: app + web
     attribution at 7/14/30d, win logs) — schemas, grains, join keys,
     update cadences, which layer each table is (gold/silver/raw);
   - the raw S3 side (`ua-datasets`, per-source copy jobs) — what
     sources exist, paths, partitioning;
   - the delivery-control RDS (V1 contract, six entity tables; dev
     VPN required) — entity hierarchy, approved attributes, the
     upstream-DSP-ID vs UUID bridge.
   Access verification is part of this — the contact asked
   explicitly: "please test out reading from everything." Metrics,
   label volumes, and plots come after the map exists.

## 6. Scope note

Their roadmap covers the whole bidder (bidder service, pacing). The
ML-lane rows are: Page View / Purchase objectives, ML integration
(Mar), Autobid + App Install (May–Jun, matches our later-phase view).
Pacing-row commitments are the other lanes' to argue — don't defend or
accept them on ML's behalf.
