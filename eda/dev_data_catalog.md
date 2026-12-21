# Catalog — `ua_shared_development` (stage 0: how the data is stored)

Dev data is generated (the client mocks stream traffic on dev line items), so **values, volumes and rates are not meaningful** — this file records structure: tables, grains, keys, partitioning, timing, quirks. Last updated 2026-12-17.

Source: Glue Data Catalog, account 762489043495. All tables are **resource links** to the client's catalog (account `014498645097`, database `ua-data-jobs-dev-reporting`); data lives in `s3://ua-data-jobs-dev-data-pipeline/` (no direct S3 access — read through Athena). Athena workgroup: `sigma-bidder-development-wg` (engine v3, results → `s3://sigma-bidder-development-athena-results-762489043495/results/`, **no per-query scan cutoff**).

## Summary

- **Impressions: `win_logs`** (one row per won impression, 284 cols, hourly batch ~1–2 h after the bid). Partitions are **arrival hour**, not bid time → a bid-day query reads partitions *d* and *d+1*.
- **Labels: `gold_kochava_*` (web) and `gold_app_events_*` (app)**, one table per window (7/14/30 days, measured from the impression), one row per conversion.
- **Join:** label `impression_id` = `<auction_id>.<account_id>.<campaign_id>.<line_item_id>` of the win log. Works 100% in dev.
- **Goals:** `page_view` and `purchase` exist as `event_name` on web; app has `purchase` but no page view.
- **Labels change after load** (Iceberg deletes/updates) → pin a snapshot for training; a label is mature only N days after the bid + pipeline delay.
- **Not used:** `silver_win_logs_stream` (narrow daily copy of `win_logs`), `win_logs_stream` (the mocked dev stream). Not needed: auction/bid logs (impression is the grain).
- **Client UUIDs:** the upstream-DSP ↔ client-ID mapping lives in the delivery-control Postgres (`sigma-delivery` RDS in our account) — not in Glue, not explored yet.

## Tables

| Table | Format, partitions | Role | One row = |
|---|---|---|---|
| `win_logs` | Parquet; `yyyy/mm/dd/hh` = arrival hour | **Impressions — the training source.** Full upstream-DSP win log: auction, bid/clearing price, supply, device, geo, content, video events, consent. Integer DSP IDs (map to client UUIDs via the delivery-control DB) | won impression (`auction_id` unique except a handful; (`auction_id`, `line_item_id`, `creative_id`) unique) |
| `silver_win_logs_stream` | Iceberg; bid day (`bid_time_utc_day`) | Narrow (52 cols) daily rebuild of `win_logs` (`record_source = recon`) + a few streamed rows (`stream`). Not used — see "Win-log sources" | won impression |
| `win_logs_stream` | Parquet; `yyyy/mm/dd/hh` | **The mocked dev stream** the dev labels are generated from (40 cols, 162 k rows, stops 2026-12-03). Each impression ≈ twice (at-least-once). Dev only | duplicated impression |
| `gold_kochava_{7,14,30}_day_attribution` | Iceberg | **Labels — web conversions** (web-attribution provider, pixel). Fields: `event_name`, `event_timestamp_utc`, `bid_time_utc`, `impression_id`, `ad_id`, `adaccount_id`, `enhanced_pixel_id`, `url`, `order_id`, `price`. No `status`/`updated_at` | attributed conversion (`conversion_id` unique, never null) |
| `gold_app_events_{7,14,30}_day_attribution` | Iceberg | **Labels — app conversions** (MMP; batch-01 called them `mobile_app_event_*`). Adds `app_tracker_id`, `device_id`, `attribution_method`, `resolution_method`, `revenue`, `status`, `created_at`/`updated_at` | attributed conversion |
| `bronze_mobile_app_events` | `year/month/day/hour` | Raw MMP postbacks before attribution (attributed and organic); raw `event_name` + normalized `ua_event_name` | received postback, **not deduplicated** (~12% repeated `request_id`) |

Not in the share: raw web conversions (`silver_kochava_events`; promised on the 2026-12-08 call); auction/bid logs (not needed). A dev impression can have several conversions (app: 8,662 conversions on 5,027 impressions).

## Label ↔ impression join

- **Key:** label `impression_id` = `<win_logs.auction_id>.<account_id>.<campaign_id>.<line_item_id>`. Win logs have no `impression_id`; `request_id` has the same shape as `auction_id`.
- **Dev check (2026-12-15):** against `win_logs_stream` — the table the dev labels are generated from — **100%** of label impressions match on `auction_id` and line item (web 4,222/4,222, app 5,027/5,027). Against `win_logs`, labels whose line items serve there match 100% with identical `bid_time_utc` (2,940/2,940, bid days 11-25→11-30); the rest belong to mocked line items that never reach `win_logs` (hence the 71–82% match rate seen on 12-14).
- **Bid-time windowing:** labels carry `bid_time_utc`, so the production join can read only the matching `win_logs` partitions (*d*, *d+1*).
- **Production check:** match rate against `win_logs` (expect ~100%; a gap = label loss).

## Labels change after load

- Iceberg `$files` row counts exceed live `count(*)` (web 7d: 9,450 vs 5,877; app: 8,669 vs 8,662) → rows are **deleted/rewritten in place**. A web 14d conversion missing from 30d on 12-14 was gone on 12-15.
- `status` (app only): always `ok` in dev; 4,512 of 8,662 rows have `updated_at > created_at`. Client question: what changes a conversion, which other `status` values exist.
- Consequences: pin an Iceberg snapshot per training set; label maturity = window + pipeline delay + a margin for late changes (`03_labels.md`).

## Attribution windows (7 / 14 / 30 days)

- Separate Iceberg tables per window, same schema per source, built independently (not views). A window is measured from the impression.
- **Dev (2026-12-15):** no conversion occurs after its window closes; 7d ⊆ 14d ⊆ 30d holds for web. The 30d table has 41 conversions the 14d table lacks although they occur within 7 days of the bid — one load (2026-07-30) for the first test days (07-02, 07-06); likely an early pipeline artifact. App: the three windows are identical.
- **Production check:** strict nesting, nothing outside its window, whether a conversion can move to another impression across windows.

## Win-log sources: `win_logs` vs `silver_win_logs_stream` (2026-12-15, ≈ 3.2 GB scanned)

| | `win_logs` | `silver_win_logs_stream` |
|---|---|---|
| What it is | Upstream-DSP batch win log, all fields | **Narrow daily copy of `win_logs`** (+ a few streamed rows) |
| Columns | 284 | 52 — 34 shared; lacks device make/model/OS, browser, carrier, content (genre/title/series/rating/language), site/domain/page URL, placement, bid price/floor, segments, viewability, clicks, consent/privacy |
| Adds | — | household IDs, `ipv4_address`, `created_at`/`updated_at`, `media_spend`/`vendor_fee_spend`, `record_source`, `win_price_*` |
| Latency after bid | receipt (`rx_timestamp_utc`) p50 2.4 min / p99 67 min; lands in partition hour p50 54 min / p99 2 h → **hourly batch, ~1–2 h** | `created_at` p50 18.6 h / p99 30 h → **daily rebuild**; on 12-13 all rows `recon` |
| Coverage | every day 2026-06-24 → today | gaps: Sep 11 days, Oct ≈ empty; test rows dated Jan–Apr 2026 and Feb 2027 |
| Partitioning | arrival hour → bid day *d* spans partitions *d* and *d+1* (11-25 partition: 23.1 M bid-day-25 + 2.9 M bid-day-24 rows) | bid day |
| Values on shared columns | — | bid day 12-13: all 8,331,443 silver rows in `win_logs`; bid time, cost, region, device type, user, app bundle identical; **`app_id` differs on ~99%** (different identifier, unknown) |

**Decision (ours):** train from **`win_logs`**; build our own bid-day-partitioned table from it (`cleaned.impressions`, `02_datasets.md`). Silver is not needed except possibly for household IDs.

## Event names → Page View / Purchase (2026-12-15)

- **Web:** `page_view`, `content_view`, `add_to_cart`, `product_view`, `purchase`, `sign_up`, `lead`. `price` filled only on some `purchase` rows.
- **App:** 26 events incl. `install`, `purchase`, `deposit`, `subscribe`, `content_view`, `product_view`; **no `page_view`**. `revenue` filled on `purchase`, `deposit`, partly `subscribe`/`checkout_start`.
- **Normalization:** in `bronze_mobile_app_events`, raw `event_name` → `ua_event_name` is mostly identity, with some remaps (e.g. `tutorial_complete` → `app_open`). Which one the gold tables carry: not checked.
- **No goal per line item yet** (`optimization_goal` doesn't exist) → a label means "this impression led to event X", for every line item.

## Size (2026-12-14, file metadata)

Compressed Parquet bytes = the most a full-column scan can bill. Athena: $5/TB scanned (us-east-1 list price), 10 MB minimum per query. Iceberg row counts are from `$files` and include deleted rows.

| Table | Files | Rows | Size | Full `SELECT *` ≈ | Time span |
|---|---|---|---|---|---|
| `win_logs` | 4,082 | 2.29 B | 630 GB (≈ 3.6 GB/day) | **$3.15** | 2026-06-24 → today, every day |
| `silver_win_logs_stream` | 495 | 1.25 B | 138 GB (≈ 2.8 GB/day) | $0.69 | bid days 2026-06-29 → 2026-12-14 with gaps, plus test rows (Jan–Apr 2026, Feb 2027) |
| `win_logs_stream` | 105 | 162 k | 6.5 MB | min | 2026-06-29 → 2026-12-03 (45 days) |
| `bronze_mobile_app_events` | 43 | 4,384 | 1.3 MB | min | 2026-08-14 → 2026-12-02 (11 days) |
| `gold_kochava_{7,14,30}_day_attribution` | 59 / 62 / 77 | live 5,877 / 5,878 / 5,919 | ≤ 1.4 MB | min | bids 2026-07-02 → 12-02, ~25 days with labels |
| `gold_app_events_{7,14,30}_day_attribution` | 17 each | live 8,662 each | 0.6 MB | min | bids 2026-07-02 → 12-02 |

Measured with: Iceberg → `"<t>$files"` / `"<t>$partitions"`; Hive Parquet → `count(*)` and `"$file_size"` grouped by `"$path"` (footers only, 0 bytes scanned).

## Schemas

### `bronze_mobile_app_events`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `request_id` | `string` |
| `received_at` | `timestamp` |
| `mmp_source` | `string` |
| `source_mmp_raw` | `string` |
| `validation_status` | `string` |
| `event_name` | `string` |
| `ua_event_name` | `string` |
| `event_type` | `string` |
| `event_timestamp` | `timestamp` |
| `event_metadata` | `string` |
| `revenue` | `double` |
| `currency` | `string` |
| `impression_id` | `string` |
| `campaign_name` | `string` |
| `campaign_id` | `string` |
| `adset_name` | `string` |
| `adset_id` | `string` |
| `ad_name` | `string` |
| `ad_id` | `string` |
| `is_attributed` | `boolean` |
| `is_organic` | `boolean` |
| `is_reattributed` | `boolean` |
| `is_assist` | `boolean` |
| `device_idfa` | `string` |
| `device_idfv` | `string` |
| `device_gaid` | `string` |
| `device_android_id` | `string` |
| `device_oaid` | `string` |
| `device_ip_address` | `string` |
| `device_user_agent` | `string` |
| `device_os` | `string` |
| `device_type` | `string` |
| `app_id` | `string` |
| `geo_country` | `string` |
| `geo_region` | `string` |
| `geo_postal_code` | `string` |
| `geo_dma_code` | `string` |
| `att_status` | `string` |
| `limit_ad_tracking` | `boolean` |
| `raw_payload` | `string` |
| `dedupe_hash` | `string` |
| `year` | `string` |
| `month` | `string` |
| `day` | `string` |
| `hour` | `string` |

</details>

### `gold_app_events_fourteen_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `event_timestamp_utc` | `timestamp` |
| `app_tracker_id` | `string` |
| `ad_id` | `string` |
| `app_id` | `string` |
| `device_id` | `string` |
| `device_platform` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `ip_address` | `string` |
| `bid_hour_utc` | `timestamp` |
| `bid_time_utc` | `timestamp` |
| `revenue` | `double` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `id` | `string` |
| `created_at` | `timestamp` |
| `updated_at` | `timestamp` |
| `status` | `string` |
| `created_by` | `string` |
| `updated_by` | `string` |
| `resolution_method` | `string` |
| `attribution_method` | `string` |
| `conversion_hhid` | `string` |
| `dedupe_identity` | `string` |
| `dedupe_tracker_id` | `string` |

</details>

### `gold_app_events_seven_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `event_timestamp_utc` | `timestamp` |
| `app_tracker_id` | `string` |
| `ad_id` | `string` |
| `app_id` | `string` |
| `device_id` | `string` |
| `device_platform` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `ip_address` | `string` |
| `bid_hour_utc` | `timestamp` |
| `bid_time_utc` | `timestamp` |
| `revenue` | `double` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `id` | `string` |
| `created_at` | `timestamp` |
| `updated_at` | `timestamp` |
| `status` | `string` |
| `created_by` | `string` |
| `updated_by` | `string` |
| `resolution_method` | `string` |
| `attribution_method` | `string` |
| `conversion_hhid` | `string` |
| `dedupe_identity` | `string` |
| `dedupe_tracker_id` | `string` |

</details>

### `gold_app_events_thirty_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `event_timestamp_utc` | `timestamp` |
| `app_tracker_id` | `string` |
| `ad_id` | `string` |
| `app_id` | `string` |
| `device_id` | `string` |
| `device_platform` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `ip_address` | `string` |
| `bid_hour_utc` | `timestamp` |
| `bid_time_utc` | `timestamp` |
| `revenue` | `double` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `id` | `string` |
| `created_at` | `timestamp` |
| `updated_at` | `timestamp` |
| `status` | `string` |
| `created_by` | `string` |
| `updated_by` | `string` |
| `resolution_method` | `string` |
| `attribution_method` | `string` |
| `conversion_hhid` | `string` |
| `dedupe_identity` | `string` |
| `dedupe_tracker_id` | `string` |

</details>

### `gold_kochava_fourteen_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `enhanced_pixel_id` | `string` |
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `ad_id` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `user_id` | `string` |
| `event_timestamp` | `timestamp` |
| `bid_hour` | `timestamp` |
| `price` | `double` |
| `event_timestamp_utc` | `timestamp` |
| `bid_hour_utc` | `timestamp` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `order_id` | `string` |
| `ga_client_id` | `string` |
| `bid_time_utc` | `timestamp` |
| `referral_from` | `string` |
| `url` | `string` |
| `ga_session_id` | `string` |
| `dedupe_identity` | `string` |

</details>

### `gold_kochava_seven_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `enhanced_pixel_id` | `string` |
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `ad_id` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `user_id` | `string` |
| `event_timestamp` | `timestamp` |
| `bid_hour` | `timestamp` |
| `price` | `double` |
| `event_timestamp_utc` | `timestamp` |
| `bid_hour_utc` | `timestamp` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `order_id` | `string` |
| `ga_client_id` | `string` |
| `bid_time_utc` | `timestamp` |
| `referral_from` | `string` |
| `url` | `string` |
| `ga_session_id` | `string` |
| `dedupe_identity` | `string` |

</details>

### `gold_kochava_thirty_day_attribution`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `enhanced_pixel_id` | `string` |
| `adaccount_id` | `string` |
| `event_name` | `string` |
| `ad_id` | `string` |
| `conversion_id` | `string` |
| `impression_id` | `string` |
| `user_id` | `string` |
| `event_timestamp` | `timestamp` |
| `bid_hour` | `timestamp` |
| `price` | `double` |
| `event_timestamp_utc` | `timestamp` |
| `bid_hour_utc` | `timestamp` |
| `hhid` | `string` |
| `ingested_at` | `timestamp` |
| `load_id` | `string` |
| `order_id` | `string` |
| `ga_client_id` | `string` |
| `bid_time_utc` | `timestamp` |
| `referral_from` | `string` |
| `url` | `string` |
| `ga_session_id` | `string` |
| `dedupe_identity` | `string` |

</details>

### `silver_win_logs_stream`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `bid_hour` | `timestamp` |
| `bid_time` | `timestamp` |
| `win_cost_micros_usd` | `bigint` |
| `video_completes` | `int` |
| `video_plays` | `int` |
| `creative_id` | `int` |
| `advertiser_id` | `bigint` |
| `campaign_id` | `int` |
| `line_item_id` | `int` |
| `auction_adgroup_id` | `string` |
| `impression_ip_address` | `string` |
| `platform_device_type` | `string` |
| `geo_metro` | `string` |
| `geo_region` | `string` |
| `geo_zip` | `string` |
| `created_at` | `timestamp` |
| `updated_at` | `timestamp` |
| `auction_id` | `string` |
| `bid_time_utc` | `timestamp` |
| `bid_hour_utc` | `timestamp` |
| `video_q1s` | `int` |
| `video_q2s` | `int` |
| `video_q3s` | `int` |
| `cpcv` | `double` |
| `line_item_alt_id` | `string` |
| `creative_alt_id` | `string` |
| `user_id` | `string` |
| `freewheel_household_id` | `string` |
| `ipv4_address` | `string` |
| `ipv6_address` | `string` |
| `household_reach_id` | `string` |
| `bw_genre_key` | `string` |
| `yyyy` | `string` |
| `mm` | `string` |
| `dd` | `string` |
| `hh` | `string` |
| `win_price_micros` | `bigint` |
| `win_price_rate` | `double` |
| `country_code` | `string` |
| `record_source` | `string` |
| `app_id` | `string` |
| `app_name` | `string` |
| `app_bundle` | `string` |
| `publisher_name` | `string` |
| `publisher_id` | `string` |
| `deal_id` | `string` |
| `experiement_id_type` | `string` |
| `experiment_user_index` | `int` |
| `media_spend` | `double` |
| `vendor_fee_spend` | `double` |
| `rx_time_utc` | `timestamp` |
| `rx_time_et` | `timestamp` |

</details>

### `win_logs`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `account_id` | `int` |
| `ad_position` | `string` |
| `app_bundle` | `string` |
| `app_id` | `string` |
| `app_name` | `string` |
| `auction_adgroup_id` | `string` |
| `auction_id` | `string` |
| `beeswax_fee_rate_micros` | `bigint` |
| `bid_hour` | `timestamp` |
| `bid_price_micros_usd` | `bigint` |
| `bid_reduction_rate_micros` | `bigint` |
| `bid_time` | `timestamp` |
| `buzz_key` | `string` |
| `campaign_id` | `int` |
| `campaign_revenue_amount_micros` | `bigint` |
| `campaign_revenue_type` | `string` |
| `category` | `string` |
| `clearing_price_micros_usd` | `bigint` |
| `clicks` | `smallint` |
| `content_coppa_flag` | `int` |
| `content_language` | `string` |
| `content_rating` | `string` |
| `conversions` | `int` |
| `conversion_order` | `double` |
| `conversion_value` | `double` |
| `create_time` | `timestamp` |
| `creative_id` | `int` |
| `customer_id` | `int` |
| `deal_id` | `string` |
| `domain` | `string` |
| `environment_type` | `string` |
| `exchange_discrepancy_rate_micros` | `bigint` |
| `geo_city` | `string` |
| `geo_country` | `string` |
| `geo_metro` | `string` |
| `geo_region` | `string` |
| `geo_zip` | `string` |
| `has_frequency_cap` | `smallint` |
| `inventory_interstitial` | `int` |
| `inventory_source` | `string` |
| `inventory_source_relationship` | `string` |
| `ip_address` | `string` |
| `ip_range` | `string` |
| `line_item_id` | `int` |
| `line_item_revenue_amount_micros` | `bigint` |
| `line_item_revenue_type` | `string` |
| `placement` | `string` |
| `platform_bandwidth` | `string` |
| `platform_browser` | `string` |
| `platform_browser_version` | `string` |
| `platform_carrier` | `string` |
| `platform_device_didmd5` | `string` |
| `platform_device_didsha1` | `string` |
| `platform_device_dpidmd5` | `string` |
| `platform_device_dpidsha1` | `string` |
| `platform_device_idfa` | `string` |
| `platform_device_ifa` | `string` |
| `platform_device_make` | `string` |
| `platform_device_model` | `string` |
| `platform_device_screen_size` | `string` |
| `platform_device_type` | `string` |
| `platform_js` | `int` |
| `platform_os` | `string` |
| `platform_os_version` | `string` |
| `pre_reduction_bid_price_micros_usd` | `bigint` |
| `revenue_amount_micros` | `bigint` |
| `segment_id` | `string` |
| `segment_user_id` | `smallint` |
| `site_id` | `string` |
| `site_name` | `string` |
| `time_of_week` | `int` |
| `user_id` | `string` |
| `video_boxing_allowed` | `smallint` |
| `video_companion_required` | `int` |
| `video_completes` | `smallint` |
| `video_midpoints` | `smallint` |
| `video_playback_method` | `string` |
| `video_player_size` | `string` |
| `video_plays` | `smallint` |
| `video_q1s` | `smallint` |
| `video_q3s` | `smallint` |
| `video_skips` | `smallint` |
| `video_start_delay` | `smallint` |
| `win_cost_micros_usd` | `bigint` |
| `advertiser_id` | `bigint` |
| `vendor_fee_micros_usd` | `bigint` |
| `test` | `string` |
| `placement_type` | `string` |
| `geo_lat` | `string` |
| `geo_lon` | `string` |
| `total_cpm_vendor_fee_amount_micros` | `bigint` |
| `total_percent_vendor_fee_amount_micros` | `bigint` |
| `bid_time_epoch_in_usecs` | `bigint` |
| `model_id` | `string` |
| `model_params` | `string` |
| `data_center` | `string` |
| `billing_version` | `string` |
| `in_view` | `smallint` |
| `is_measurable` | `smallint` |
| `in_view_time_millis` | `bigint` |
| `bidding_strategy_id` | `string` |
| `bidding_strategy_params` | `string` |
| `exchange_predicted_view_rate` | `double` |
| `rx_timestamp` | `timestamp` |
| `battrs` | `string` |
| `exchange_auction_id` | `string` |
| `rewarded` | `smallint` |
| `currency_rate` | `double` |
| `currency_code` | `string` |
| `clearing_price_micros` | `bigint` |
| `win_cost_micros` | `bigint` |
| `bid_price_micros` | `bigint` |
| `vendor_fee_micros` | `bigint` |
| `viewability_vendor_name` | `string` |
| `conversion_update_time` | `timestamp` |
| `companion_clicks` | `smallint` |
| `companion_views` | `smallint` |
| `banner_width` | `int` |
| `banner_height` | `int` |
| `bid_floor_micros` | `bigint` |
| `bid_floor_currency` | `string` |
| `display_manager` | `string` |
| `display_manager_ver` | `string` |
| `exchange_device_make` | `string` |
| `exchange_device_model` | `string` |
| `line_item_alt_id` | `string` |
| `page_url` | `string` |
| `auction_type` | `int` |
| `publisher_id` | `string` |
| `ads_txt` | `string` |
| `bid_modifier_id` | `bigint` |
| `bid_modifier_multipliers_product` | `double` |
| `matched_user_groups` | `string` |
| `ipv6_address` | `string` |
| `flight_id` | `int` |
| `user_id_hashed` | `string` |
| `ip_address_hashed` | `string` |
| `ipv6_address_hashed` | `string` |
| `is_gdpr` | `smallint` |
| `gdpr_consent_string` | `string` |
| `targeted_segments` | `string` |
| `clicks_ip_address` | `string` |
| `request_id` | `string` |
| `person_linked_ids` | `string` |
| `household_linked_ids` | `string` |
| `video_protocols` | `string` |
| `clicks_user_id` | `string` |
| `clicks_user_id_hashed` | `string` |
| `user_time_of_week` | `int` |
| `bot_clicks` | `smallint` |
| `bid_time_utc` | `timestamp` |
| `rx_timestamp_utc` | `timestamp` |
| `test_group_id` | `int` |
| `experiment_user_index` | `int` |
| `test_plan_id` | `int` |
| `inventory_source_user_id` | `string` |
| `mccmnc` | `string` |
| `us_privacy` | `string` |
| `geo_type` | `string` |
| `video_placement` | `string` |
| `publisher_name` | `string` |
| `freq_cap_id_type` | `string` |
| `campaign_alt_id` | `string` |
| `exchange_imp_id` | `string` |
| `ua` | `string` |
| `seller_id` | `string` |
| `deal_bid_floors` | `string` |
| `site_referrer` | `string` |
| `bid_shade` | `string` |
| `bid_shade_reduction_micros` | `bigint` |
| `video_mutes` | `smallint` |
| `video_unmutes` | `smallint` |
| `video_pauses` | `smallint` |
| `video_resumes` | `smallint` |
| `video_fullscreens` | `smallint` |
| `video_closes` | `smallint` |
| `impression_ip_address` | `string` |
| `video_api` | `string` |
| `bid_shading_fee_type` | `string` |
| `bid_shading_fee_micros_usd` | `bigint` |
| `bid_shading_fee_micros` | `bigint` |
| `require_native_video` | `smallint` |
| `is_gdpr_consented` | `smallint` |
| `targeted_lat_long_lists` | `string` |
| `qag_media_rating` | `string` |
| `media_spend_micros` | `bigint` |
| `media_spend_micros_usd` | `bigint` |
| `guaranteed` | `smallint` |
| `creative_alt_id` | `string` |
| `creative_name` | `string` |
| `lat_long_list_item_ids` | `string` |
| `lat_long_list_item_names` | `string` |
| `click_rx_timestamp_utc` | `timestamp` |
| `bcat` | `string` |
| `platform_device_hwv` | `string` |
| `platform_device_language` | `string` |
| `platform_device_w` | `int` |
| `platform_device_h` | `int` |
| `platform_device_ppi` | `int` |
| `platform_device_pxratio` | `double` |
| `invalid_impression` | `smallint` |
| `is_invalid_measurable` | `smallint` |
| `invalid_automated_browser` | `smallint` |
| `invalid_incongruous_browser` | `smallint` |
| `invalid_data_center_traffic` | `smallint` |
| `invalid_impression_vendor_name` | `string` |
| `experiment_id_type` | `string` |
| `deal_auction_type` | `string` |
| `account_level_revenue_share_fee_type` | `string` |
| `account_level_revenue_share_percent_micros` | `double` |
| `account_level_revenue_share_micros_usd` | `double` |
| `account_level_revenue_share_micros` | `double` |
| `tmax` | `int` |
| `video_skippable` | `smallint` |
| `is_skadnetwork` | `smallint` |
| `dnt` | `int` |
| `lmt` | `smallint` |
| `banner_format` | `string` |
| `content_id` | `string` |
| `content_episode` | `string` |
| `content_title` | `string` |
| `content_series` | `string` |
| `content_season` | `string` |
| `content_genre` | `string` |
| `content_contentrating` | `string` |
| `content_keywords` | `string` |
| `content_livestream` | `int` |
| `content_len` | `int` |
| `content_network_id` | `string` |
| `content_network_name` | `string` |
| `content_network_domain` | `string` |
| `content_channel_id` | `string` |
| `content_channel_name` | `string` |
| `content_channel_domain` | `string` |
| `content_cat` | `string` |
| `ip_conversions` | `int` |
| `ip_conversion_order` | `double` |
| `ip_conversion_value` | `double` |
| `master_revenue_share_percent_micros` | `double` |
| `master_revenue_share_micros_usd` | `double` |
| `master_revenue_share_micros` | `double` |
| `total_vendor_fees_micros_usd` | `double` |
| `total_vendor_fees_micros` | `double` |
| `delivery_modifier_id` | `bigint` |
| `delivery_model_id` | `string` |
| `bid_model_id` | `string` |
| `bid_model_params` | `string` |
| `bid_agent_id` | `string` |
| `bid_agent_params` | `string` |
| `topics_id` | `string` |
| `topics_taxonomy_version` | `string` |
| `audio_plays` | `int` |
| `audio_q1s` | `int` |
| `audio_midpoints` | `int` |
| `audio_q3s` | `int` |
| `audio_completes` | `int` |
| `audio_skips` | `int` |
| `bw_content_genre` | `string` |
| `audio_startdelay` | `int` |
| `audio_minbitrate` | `int` |
| `audio_maxbitrate` | `int` |
| `audio_feed` | `string` |
| `audio_companion_required` | `int` |
| `bidreq_universal_ids` | `string` |
| `video_plcmt` | `string` |
| `app_ads_txt` | `string` |
| `schain_complete` | `int` |
| `schain_version` | `string` |
| `schain_node_asi` | `string` |
| `schain_node_sid` | `string` |
| `schain_node_rid` | `string` |
| `schain_node_name` | `string` |
| `schain_node_domain` | `string` |
| `schain_node_hp` | `string` |
| `schain_node_internal_sid` | `string` |
| `sellers_json_seller_name` | `string` |
| `sellers_json_seller_status` | `string` |
| `sellers_json_seller_type` | `string` |
| `sellers_json_mapped_name` | `string` |
| `audio_delivery` | `string` |
| `bw_audio_content_genre` | `string` |
| `geo_congressional_district` | `string` |
| `geo_state_senate_district` | `string` |
| `geo_state_house_district` | `string` |
| `yyyy` | `string` |
| `mm` | `string` |
| `dd` | `string` |
| `hh` | `string` |

</details>

### `win_logs_stream`


<details><summary>columns</summary>

| Column | Type |
|---|---|
| `bid_time_utc` | `bigint` |
| `win_cost_micros_usd` | `bigint` |
| `creative_id` | `string` |
| `advertiser_id` | `string` |
| `campaign_id` | `string` |
| `line_item_id` | `string` |
| `impression_ip_address` | `string` |
| `platform_device_type` | `string` |
| `geo_metro` | `string` |
| `geo_region` | `string` |
| `geo_zip` | `string` |
| `video_completes` | `bigint` |
| `video_plays` | `bigint` |
| `auction_adgroup_id` | `string` |
| `stream_timestamp` | `timestamp` |
| `stream_time` | `string` |
| `bid_time` | `timestamp` |
| `bid_hour` | `timestamp` |
| `auction_id` | `string` |
| `video_q1s` | `bigint` |
| `video_q2s` | `bigint` |
| `video_q3s` | `bigint` |
| `bid_hour_utc` | `timestamp` |
| `user_id` | `string` |
| `freewheel_household_id` | `string` |
| `ipv4_address` | `string` |
| `ipv6_address` | `string` |
| `bw_content_genre` | `string` |
| `win_price_micros` | `bigint` |
| `win_price_rate` | `double` |
| `country_code` | `string` |
| `app_id` | `string` |
| `app_name` | `string` |
| `app_bundle` | `string` |
| `publisher_name` | `string` |
| `publisher_id` | `string` |
| `deal_id` | `string` |
| `experiement_id_type` | `string` |
| `experiment_user_index` | `int` |
| `rx_timestamp_usecs` | `bigint` |
| `yyyy` | `string` |
| `mm` | `string` |
| `dd` | `string` |
| `hh` | `string` |

</details>


## Columns and features (discussion, 2026-12-17 — nothing decided)

The 14-day web attribution table and `win_logs` together cover labels and candidate features, but most `win_logs` columns are not usable as features: they are filled in after the impression (`conversions*`/`ip_conversion*` — the DSP's own attribution, a possible cross-check for the labels — `clicks*`, video/audio progress, `in_view*`, `invalid_*`, which serve as filters instead), known only after the auction (`clearing_price*`, `win_cost*`, spend, fees), outputs of the current bidding policy (`bid_price*`, `bid_shade*`, `bid_model_*`, `bidding_strategy_*`), raw user/device/IP identifiers (privacy, cardinality), or lineage. Candidates are fields the bidder sees in the request (inventory/context, auction, device, geo, time of week, privacy flags, floor price, exchange view prediction), with two caveats: the agent's request schema must be mapped against `win_logs` to avoid train/serve skew, and timestamps should be read from the `_utc` columns only. Each web conversion is credited to a single impression (unique `conversion_id`, `dedupe_identity`), possibly at household level (`hhid`), and privacy flags limit attribution, so the observed label is partly an artifact of measurability. The team prefers not to feed IDs whose vocabulary keeps changing (advertiser, publisher, line item, domain, …) as raw features, since that would force frequent retrains. Such entities would enter as aggregates / hot features keyed by them (rates with counts or smoothing, backoff to coarser keys, defaults for cold start, maturity margin and point-in-time joins against leakage), bounded by the Redis keyspace budget. Which columns are stable enough to use raw and which become aggregate keys is left for after the production EDA, which should measure per candidate key its cardinality, churn (traffic on keys unseen in the last N days) and volume curve. Still unchecked: whether web `adaccount_id`/`ad_id` match `win_logs` `*_alt_id` (a join without Postgres) and the offset of the non-UTC timestamps.
