# DEMO talk track (~90 seconds)

Skim before the Gainsight call. Do not overclaim product surface.

## Narrative

Their Jenkins **AI factory** (Discovery → Design → **Build**) can treat **Cursor as the Build worker**:

- **Jenkins orchestrates** — checkout, test, gates, deploy.
- **Cursor Cloud Agent** does the **code change + PR** when CI fails.
- Trigger is a **Cursor Automation webhook** that Jenkins POSTs to on failure (Bearer auth). The agent runs in Cursor’s cloud sandbox against their GitHub-connected repo — not as `cursor` CLI on a Jenkins executor.

## Ask them

Is Jenkins for them the **trigger**, the **PR gate**, the **deploy**, or **all three**?

Map the answer to where Cursor plugs in (this demo = trigger on CI failure → agent opens fix PR → their Jenkins/GitHub checks re-run on that PR).

## Wedge (show this loop)

1. Deliberately break the unit test (`add(2,2)` expected `5`).
2. Jenkins Test stage fails → `post { failure }` POSTs webhook JSON (job, build URL, commit, console excerpt).
3. Cursor Automation starts a Cloud Agent → minimal fix → **opens a PR**.
4. Jenkins (or GitHub checks) re-runs on the PR.

If Jenkins isn’t in the room: `./scripts/simulate-jenkins-failure.sh` with the Automation webhook URL + API key.

## Guardrails (say out loud if needed)

- Cursor does **not** install into their Jenkins controller or scrape the Jenkins UI.
- Cursor does **not** poll their Jenkins URL — **Jenkins POSTs out** to Cursor.
- Prereqs: **Enterprise / team GitHub App** on the pilot repo + HTTPS **egress** from Jenkins to the Automation endpoint (typically `api2.cursor.sh`).
- Automation must be **saved** first (webhook URL + API key), **single-repo**, Open PR enabled. Regenerate webhook API key if promoted to Team Owned.

## Close

Offer next step: wire their real failing job’s failure path to a pilot Automation on one repo, then measure time-to-PR on flaky vs real code failures.
