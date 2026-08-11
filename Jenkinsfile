pipeline {
  agent any

  options {
    timestamps()
  }

  // Homebrew Node/npm (and python3) are often missing from launchd Jenkins PATH.
  environment {
    PATH = "/opt/homebrew/bin:/usr/local/bin:${env.PATH}"
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Install') {
      steps {
        sh 'npm ci || npm install'
      }
    }

    stage('Test') {
      steps {
        // Capture output for the Cursor Automation webhook payload.
        // Pipeline fails when tests fail (set -o pipefail).
        sh '''
          set -euo pipefail
          npm test 2>&1 | tee test-output.log
        '''
      }
    }
  }

  post {
    success {
      echo 'Tests passed — skipping Cursor Automation webhook.'
    }
    failure {
      echo 'Tests failed — notifying Cursor Automation webhook.'
      script {
        withCredentials([
          string(credentialsId: 'cursor-automation-webhook-url', variable: 'CURSOR_AUTOMATION_WEBHOOK_URL'),
          string(credentialsId: 'cursor-automation-api-key', variable: 'CURSOR_AUTOMATION_API_KEY')
        ]) {
          sh '''
            set -euo pipefail

            EXCERPT=""
            if [ -f test-output.log ]; then
              EXCERPT="$(tail -n 40 test-output.log | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))')"
            else
              EXCERPT='"(no test-output.log captured)"'
            fi

            # Build JSON without embedding secrets in the file.
            # EXCERPT is already a JSON string literal from python json.dumps.
            cat > cursor-webhook-payload.json <<EOF
{
  "source": "jenkins",
  "job": "${JOB_NAME}",
  "build": "${BUILD_NUMBER}",
  "buildUrl": "${BUILD_URL}",
  "gitUrl": "${GIT_URL:-}",
  "branch": "${GIT_BRANCH:-}",
  "commit": "${GIT_COMMIT:-}",
  "result": "FAILURE",
  "failedStage": "Test",
  "consoleExcerpt": ${EXCERPT}
}
EOF

            HTTP_CODE="$(curl -sS -o cursor-webhook-response.txt -w '%{http_code}' \
              -X POST "${CURSOR_AUTOMATION_WEBHOOK_URL}" \
              -H "Authorization: Bearer ${CURSOR_AUTOMATION_API_KEY}" \
              -H "Content-Type: application/json" \
              --data @cursor-webhook-payload.json)"

            echo "Cursor Automation webhook HTTP status: ${HTTP_CODE}"
            cat cursor-webhook-response.txt || true
            echo

            case "${HTTP_CODE}" in
              2*) echo "Webhook accepted." ;;
              *)
                echo "Webhook call failed with HTTP ${HTTP_CODE}"
                exit 1
                ;;
            esac
          '''
        }
      }
    }
    always {
      archiveArtifacts artifacts: 'test-output.log,cursor-webhook-payload.json,cursor-webhook-response.txt',
                       allowEmptyArchive: true,
                       fingerprint: false
    }
  }
}
