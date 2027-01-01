pipeline {
    agent { label 'python312' }

    options { disableConcurrentBuilds() }
    parameters {
        booleanParam(name: 'DEPLOY_LAB', defaultValue: false, description: 'Deploy locally on the Docker agent')
    }
    stages {
        stage('Check Environment') {
            steps {
                sh '/bin/python3.12 --version'
            }
        }

        stage('Install Dependencies') {
            steps {
                sh '''
                    /bin/python3.12 -m venv .venv
                    .venv/bin/python -m pip install -r fastapi-requirements.txt
                '''
            }
        }

        stage('Run Tests') {
            steps {
                sh '''
                    .venv/bin/python -m unittest -v test_issue_api
                '''
            }
        }
        stage('Deploy and verify lab API') {
            when { expression { params.DEPLOY_LAB } }
            steps {
                sh '''
                    docker compose -p fastapi-issue-lab -f ops/compose.yaml up -d --build --wait --wait-timeout 90
                    .venv/bin/python -c "import json,urllib.request as u; assert json.load(u.urlopen('http://127.0.0.1:18080/',timeout=5))['status']=='ok'"
                '''
            }
        }
    }

    post {
        success {
            echo 'FastAPI CI pipeline passed!'
        }
        failure {
            echo 'Pipeline failed. Check the console output.'
        }
    }
}
