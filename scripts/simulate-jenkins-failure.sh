#!/usr/bin/env bash
# Simulate a Jenkins CI failure webhook POST to a Cursor Automation.
# Requires CURSOR_AUTOMATION_WEBHOOK_URL and CURSOR_AUTOMATION_API_KEY.
set -euo pipefail

if [[ -z "${CURSOR_AUTOMATION_WEBHOOK_URL:-}" ]]; then
  echo "error: CURSOR_AUTOMATION_WEBHOOK_URL is required" >&2
  exit 1
fi

if [[ -z "${CURSOR_AUTOMATION_API_KEY:-}" ]]; then
  echo "error: CURSOR_AUTOMATION_API_KEY is required" >&2
  exit 1
fi

export JOB_NAME="${JOB_NAME:-jenkins-cursor-ci-demo}"
export BUILD_NUMBER="${BUILD_NUMBER:-42}"
export BUILD_URL="${BUILD_URL:-https://jenkins.example.com/job/${JOB_NAME}/${BUILD_NUMBER}/}"
export GIT_URL="${GIT_URL:-https://github.com/example/jenkins-cursor-ci-demo.git}"
export GIT_BRANCH="${GIT_BRANCH:-main}"
export GIT_COMMIT="${GIT_COMMIT:-$(git rev-parse HEAD 2>/dev/null || echo '0000000000000000000000000000000000000000')}"

export CONSOLE_EXCERPT="$(cat <<'EOF'
 FAIL  test/math.test.js > add > adds two numbers
AssertionError: expected 4 to be 5 // Object.is equality

- Expected
+ Received

- 5
+ 4

 ❯ test/math.test.js:7:24

Test Files  1 failed (1)
     Tests  1 failed (1)
EOF
)"

PAYLOAD="$(python3 - <<'PY'
import json
import os

payload = {
    "source": "jenkins",
    "job": os.environ["JOB_NAME"],
    "build": os.environ["BUILD_NUMBER"],
    "buildUrl": os.environ["BUILD_URL"],
    "gitUrl": os.environ["GIT_URL"],
    "branch": os.environ["GIT_BRANCH"],
    "commit": os.environ["GIT_COMMIT"],
    "result": "FAILURE",
    "failedStage": "Test",
    "consoleExcerpt": os.environ["CONSOLE_EXCERPT"],
}
print(json.dumps(payload, indent=2))
PY
)"

echo "POSTing sample Jenkins failure payload to Cursor Automation webhook..."
HTTP_CODE="$(curl -sS -o /tmp/cursor-webhook-response.txt -w '%{http_code}' \
  -X POST "${CURSOR_AUTOMATION_WEBHOOK_URL}" \
  -H "Authorization: Bearer ${CURSOR_AUTOMATION_API_KEY}" \
  -H "Content-Type: application/json" \
  --data-binary @- <<<"${PAYLOAD}")"

echo "HTTP status: ${HTTP_CODE}"
echo "Response body:"
cat /tmp/cursor-webhook-response.txt
echo

case "${HTTP_CODE}" in
  2*)
    echo "Webhook accepted."
    ;;
  *)
    echo "error: webhook call failed with HTTP ${HTTP_CODE}" >&2
    exit 1
    ;;
esac
