// Sweet Scoop CI/CD pipeline — ENSF final project
//
// Jenkins credentials this file expects (Manage Jenkins -> Credentials):
//   dockerhub-credentials  Username with password  (Docker Hub username + access token)
//   aws-credentials        Secret file             (AWS credentials file; for Learner Lab
//                                                    paste the "AWS CLI" block from AWS Details)

pipeline {
    agent any

    // Stage 1: run when GitHub sends a push webhook
    triggers { githubPush() }

    options {
        timestamps()
        disableConcurrentBuilds()
        timeout(time: 45, unit: 'MINUTES')
    }

    environment {
        DOCKERHUB_USER = 'mudafa'
        IMAGE_TAG      = "${env.BUILD_NUMBER}"
        COMPOSE_PROJECT_NAME = 'sweetscoop-ci'
        STATE_DIR      = '/var/lib/jenkins/sweet-scoop'   // Terraform state + SSH key live here
        ANSIBLE_HOST_KEY_CHECKING = 'False'
        // Do NOT set DOCKER_DEFAULT_PLATFORM globally — Selenium on Apple Silicon needs arm64.
        // amd64 is only forced in stage 2 via `docker build --platform linux/amd64`.
    }

    stages {
        stage('1. Checkout (GitHub webhook on main)') {
            steps {
                checkout scm
                sh 'echo "Triggered by commit:" && git log -1 --pretty="%h %an: %s"'
            }
        }

        stage('2. Build') {
            steps {
                // Build linux/amd64 explicitly (compose --platform is unsupported on this Jenkins Docker)
                sh '''
                    docker build --platform linux/amd64 \
                      -t "$DOCKERHUB_USER/sweet-scoop-backend:$IMAGE_TAG" ./backend
                    docker build --platform linux/amd64 \
                      -t "$DOCKERHUB_USER/sweet-scoop-frontend:$IMAGE_TAG" ./sweet-scoop-app
                    docker images | grep sweet-scoop
                '''
            }
        }

        stage('3. Automated Tests (Selenium)') {
            steps {
                // --no-build: reuse the amd64 images from stage 2 (don't rebuild as arm64)
                sh 'DOCKERHUB_USER=$DOCKERHUB_USER IMAGE_TAG=$IMAGE_TAG APP_PORT=8081 docker compose up -d --no-build backend frontend'
                sh 'DOCKERHUB_USER=$DOCKERHUB_USER IMAGE_TAG=$IMAGE_TAG docker compose --profile test run --rm tests'
            }
            post {
                always { sh 'docker compose --profile test down --remove-orphans || true' }
            }
        }

        stage('4. Docker Image Build & Push') {
            steps {
                withCredentials([usernamePassword(credentialsId: 'dockerhub-credentials',
                                                  usernameVariable: 'DH_USER',
                                                  passwordVariable: 'DH_TOKEN')]) {
                    sh '''
                        echo "$DH_TOKEN" | docker login -u "$DH_USER" --password-stdin
                        for svc in backend frontend; do
                          img="$DOCKERHUB_USER/sweet-scoop-$svc"
                          docker push "$img:$IMAGE_TAG"
                          docker tag  "$img:$IMAGE_TAG" "$img:latest"
                          docker push "$img:latest"
                        done
                        docker logout
                    '''
                }
            }
        }

        stage('5. Server Deployment (Terraform)') {
            steps {
                withCredentials([file(credentialsId: 'aws-credentials', variable: 'AWS_SHARED_CREDENTIALS_FILE')]) {
                    dir('terraform') {
                        sh '''
                            mkdir -p "$STATE_DIR"
                            terraform init -input=false -reconfigure \
                              -backend-config="path=$STATE_DIR/terraform.tfstate"
                            # -replace: recreate EC2 if a prior run left it unreachable (SSH timeout)
                            terraform apply -auto-approve -input=false \
                              -replace=aws_instance.app \
                              -var="key_path=$STATE_DIR/deploy-key.pem"
                            terraform output -raw public_ip > ../server_ip.txt
                            echo "Server IP: $(cat ../server_ip.txt)"
                        '''
                    }
                }
            }
        }

        stage('6. Server Configuration (Ansible)') {
            steps {
                sh '''
                    IP=$(cat server_ip.txt)
                    # -n: non-interactive sudo (fail fast if password would be required)
                    printf "[app]\\n%s ansible_user=ubuntu ansible_ssh_private_key_file=%s/deploy-key.pem ansible_become_flags=-n ansible_python_interpreter=/usr/bin/python3\\n" \
                      "$IP" "$STATE_DIR" > ansible/inventory.ini
                    cat ansible/inventory.ini
                    ansible-playbook -i ansible/inventory.ini ansible/setup-server.yml
                '''
            }
        }

        stage('7. Container Execution') {
            steps {
                sh '''
                    ansible-playbook -i ansible/inventory.ini ansible/deploy-container.yml \
                      -e dockerhub_user=$DOCKERHUB_USER -e image_tag=$IMAGE_TAG
                    IP=$(cat server_ip.txt)
                    curl -sf "http://$IP/api/" && echo
                '''
            }
        }

        stage('8. Container Orchestration (Kubernetes)') {
            steps {
                sh '''
                    ansible-playbook -i ansible/inventory.ini ansible/deploy-k8s.yml \
                      -e dockerhub_user=$DOCKERHUB_USER -e image_tag=$IMAGE_TAG
                    IP=$(cat server_ip.txt)
                    curl -sf "http://$IP:30080/api/flavors" | head -c 200 && echo
                '''
            }
        }
    }

    post {
        success {
            sh '''
                IP=$(cat server_ip.txt 2>/dev/null || echo unknown)
                echo "Docker container:  http://$IP"
                echo "Kubernetes (k3s):  http://$IP:30080"
            '''
        }
    }
}
