# Jenkins → Cursor Automation webhook demo

Minimal Node app + Declarative Jenkins pipeline that shows how an enterprise can trigger **Cursor Cloud Agents** from Jenkins via a **Cursor Automation webhook**:

**CI failure → Jenkins POSTs out → Cursor Cloud Agent investigates → opens a fix PR on GitHub.**

This is a live field-demo scaffold (Gainsight-style). Prefer running the code over theory. See [`DEMO.md`](DEMO.md) for the 90-second talk track.

## Architecture (correct mental model)

```
Jenkins  --HTTPS POST-->  Cursor Automation webhook (api2.cursor.sh)
                                |
                                v
                     Cursor Cloud Agent (sandbox)
                                |
                                v
                     GitHub PR on this repo
```

| Do | Don't |
|----|--------|
| Jenkins **POSTs out** to the Automation webhook with `Authorization: Bearer <API_KEY>` | Assume Cursor polls or "listens on" your Jenkins URL |
| Run the agent in **Cursor's cloud** against a GitHub-connected repo | Install `cursor` CLI / agents on Jenkins executors for this demo |
| Use a **single-repo** Automation (required for code changes / PRs) | Use "no repository" if you want a fix PR |
| Store webhook URL + API key in **Jenkins credentials** | Hardcode secrets in the Jenkinsfile |

Docs: [Cursor Automations](https://cursor.com/docs/cloud-agent/automations) (webhook triggers require **saving** the automation first so Cursor generates the webhook URL + API key).

## Prerequisites

- Node.js 18+
- GitHub repo with the Cursor **GitHub App** installed (team / enterprise pilot access)
- Jenkins with HTTPS **egress** to Cursor's automation endpoint (typically `api2.cursor.sh`)
- Cursor team that can create Automations at [cursor.com/automations](https://cursor.com/automations)

## Local happy path

```bash
npm install
npm test
```

Expected: Vitest passes (`add(2, 2) === 4`).

## Local / demo fail path

1. In [`test/math.test.js`](test/math.test.js), change the expected value from `4` to `5`.
2. Run `npm test` — it should fail.
3. Either:
   - Push and let Jenkins run (failure path POSTs the webhook), or
   - Run [`scripts/simulate-jenkins-failure.sh`](scripts/simulate-jenkins-failure.sh) when Jenkins isn't available in the meeting.
4. After the demo, revert the assertion to `4`.

## Cursor Automation setup (human steps before the live demo)

Do this once at [cursor.com/automations](https://cursor.com/automations) (or via the Agents Window / `/automate`):

1. **Create Automation** → trigger = **Webhook**.
2. **Repository** = this GitHub repo (**single repository**, not "no repository"). Confirm the GitHub App can access the pilot repo.
3. Enable the **Open pull request** tool (enabled by default for repo-backed automations).
4. Paste the prompt below into the automation instructions.
5. **Save** the automation. Cursor generates the **webhook URL** and **API key** only after save.
6. Copy URL + API key into Jenkins credentials (IDs below).
7. Note: if you later promote the Automation to **Team Owned**, **regenerate** the webhook API key ([docs](https://cursor.com/docs/cloud-agent/automations)).

### Ready-to-paste automation prompt

```text
You are triggered by a Jenkins CI failure webhook.

1. Read the webhook JSON payload carefully (source, job, build, buildUrl, gitUrl, branch, commit, failedStage, consoleExcerpt).
2. Check out the failing commit/branch from the payload (prefer `commit`, then `branch`).
3. Reproduce and diagnose using consoleExcerpt plus the local test suite (`npm test`).
4. If this is a clear application/test bug, apply the minimal root-cause fix only — no drive-by refactors.
5. Open a pull request whose summary links the Jenkins job/build URL (`buildUrl`) and briefly explains the failure and fix.
6. If the failure looks like infrastructure, flaky CI, missing secrets, or otherwise not a code bug, do nothing and do not open a PR. State that conclusion in the run summary.
```

## Jenkins credentials

Create two **Secret text** credentials in Jenkins (Manage Jenkins → Credentials):

| Credentials ID | Maps to env var | Value |
|----------------|-----------------|--------|
| `cursor-automation-webhook-url` | `CURSOR_AUTOMATION_WEBHOOK_URL` | Webhook URL from the saved Automation (often `https://api2.cursor.sh/automations/webhook/...`) |
| `cursor-automation-api-key` | `CURSOR_AUTOMATION_API_KEY` | Automation webhook API key (send as `Authorization: Bearer …`) |

The [`Jenkinsfile`](Jenkinsfile) binds these with `withCredentials` and only calls the webhook in `post { failure { ... } }`. Success skips the webhook.

### Pipeline stages

1. **Checkout**
2. **Install** (`npm ci` / `npm install`)
3. **Test** (`npm test`, tees to `test-output.log`; failure fails the build)
4. **On failure only:** POST JSON to the Automation webhook with Bearer auth (console excerpt ≈ last 40 lines)

Equivalent alternative: Jenkins **HTTP Request** plugin with the same URL, Bearer header, and JSON body. This demo uses `curl` so you don't need that plugin.

## Simulate without Jenkins

```bash
export CURSOR_AUTOMATION_WEBHOOK_URL='https://api2.cursor.sh/automations/webhook/...'
export CURSOR_AUTOMATION_API_KEY='crsr_...'
./scripts/simulate-jenkins-failure.sh
```

## Optional: local Jenkins LTS

Keep this light — only if you need a local controller in the room:

1. Run Jenkins LTS (Docker or native) with a Node.js tool available on the agent.
2. Create a Pipeline job pointing at this repo's `Jenkinsfile`.
3. Add the two credentials above.
4. Ensure the controller/agent can reach `api2.cursor.sh` over HTTPS.

Example Docker one-liner (adjust volumes/plugins as needed):

```bash
docker run --name jenkins-cursor-demo -p 8080:8080 -p 50000:50000 jenkins/jenkins:lts
```

Install Pipeline + Git plugins; Node can be provided via NodeJS plugin or a container agent image that includes Node 18+.

## Optional alternative: Cloud Agents API

Primary demo path is the **Automations webhook** above.

Programmatic alternative (not wired in this Jenkinsfile): `POST https://api.cursor.com/v1/agents` with a user/service API key — see [Cloud Agents API](https://cursor.com/docs/cloud-agent/api/endpoints). Use that when you want direct agent create/run control instead of a saved Automation.

## What this demo does not claim

- Cursor does **not** install into the Jenkins controller.
- Cursor does **not** scrape the Jenkins UI.
- Cloud Agents are **not** the same as running the Cursor IDE agent on a Jenkins executor.
