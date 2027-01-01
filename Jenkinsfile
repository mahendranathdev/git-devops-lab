pipeline {
    agent any

    stages {
        stage('Check Environment') {
            steps {
                sh 'python3 --version'
            }
        }

        stage('Install Dependencies') {
            steps {
                sh '''
                    python3 -m venv .venv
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
