# Gradual rollout strategy

## Evaluation contract

The authoritative evaluator produces a `FeatureDecision` containing `allowed`
and a stable reason. The client consumes only a sanitized decision; every
future callable must evaluate the private policy again.

Precedence is fixed:

1. Global kill switch.
2. Environment and current app mode.
3. Activation/expiry time window.
4. Minimum app version and supported platform.
5. Data and product prerequisites.
6. Season and league constraints.
7. Role and explicit allow-list.
8. Deterministic percentage bucket.
9. Declared stage default.

Stages are disabled, internal, admin-only, test users, private beta,
percentage rollout, public beta, enabled and deprecated.

## Rollout matrix

| Phase | Audience | Entry criteria | Evidence | Rollback |
| --- | --- | --- | --- | --- |
| 0 | Nobody | Contracts reviewed | Isolation tests green | Delete scaffold branch |
| 1 | Local developers | Emulator-only backend exists | Unit and schema tests | Kill switch |
| 2 | Internal admins | Admin role model reviewed | Audit trail and denial tests | Disable admin policy |
| 3 | Named testers | Privacy copy approved | Success/error funnels | Remove allow-list |
| 4 | One pilot league | Score provenance stable | Cost, latency, consistency | Freeze league writes |
| 5 | 5% deterministic | Crash/error budget green | Cohort comparison | Set percentage to 0 |
| 6 | 25–50% | No material abuse signal | Retention and support load | Return to last cohort |
| 7 | Public beta | Operations runbook exercised | SLO and rollback drill | Kill switch |
| 8 | Enabled | Product owner sign-off | Ongoing dashboards | Deprecation policy |

## Metrics and alarms

- Gate decision counts by feature, stage and reason.
- Join/invite success, rejection, expiration and abuse rate.
- Score projection lag and match/result mismatch count.
- Editorial publish failures, sanitation rejections and schedule delay.
- Read/write volume, index latency and cost per active league.
- Crash-free sessions and UI error rate by cohort.

Rollback is automatic when integrity mismatches occur; other thresholds require
named owner, severity and time-to-decision in the rollout runbook. Analytics
must respect consent and never expose invite codes or private membership.

## Foundation behavior

The current fake gate is intentionally not a production rollout service. Its
empty policy map denies every key with `foundation-default-deny`; tests may
construct in-memory policies only to verify precedence and determinism.

