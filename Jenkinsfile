// Sweet Scoop CI/CD pipeline — ENSF final project
//
// Jenkins credentials this file expects (Manage Jenkins -> Credentials):
//   dockerhub-credentials  Username with password  (Docker Hub username + access token)
//   aws-credentials        Secret file             (AWS credentials file; for Learner Lab
//                                                    paste the "AWS CLI" block from AWS Details)

pipeline {
    //run on any available Jenkins executor (the Jenkins EC2 itself).
    agent any

    // Stage 1: tells Jenkins to start a build when GitHub sends a push webhook.
    triggers { githubPush() }

    options {
        timestamps() // Include timestamps in the build logs for easier debugging.
        disableConcurrentBuilds() // Prevent multiple builds from running simultaneously.
        timeout(time: 45, unit: 'MINUTES') // Fail the build if it takes longer than 45 minutes.
    }

    environment { // Environment variables for the build.
        DOCKERHUB_USER = 'mudafa' // Docker Hub username.
        IMAGE_TAG      = "${env.BUILD_NUMBER}" // Build number.
        COMPOSE_PROJECT_NAME = 'sweetscoop-ci' // Compose project name.
        STATE_DIR      = '/var/lib/jenkins/sweet-scoop'   // Terraform state + SSH key live here.
        ANSIBLE_HOST_KEY_CHECKING = 'False' // Disable host key checking.
        // Do NOT set DOCKER_DEFAULT_PLATFORM globally — Selenium on Apple Silicon needs arm64
        //  (if we do put it, it applies to all Docker commands in the build).
        // amd64 is only forced in stage 2 via `docker build --platform linux/amd64`.
    }

    stages {
        stage('1. Checkout (GitHub webhook on main)') {
            steps {
                checkout scm //Clones the repo from the source control management (SCM) system.
                sh 'echo "Triggered by commit:" && git log -1 --pretty="%h %an: %s"'
                // Prints the last commit in the repository.
            }
        }

        stage('2. Build') { // Builds the Docker images for the backend and frontend.
            steps {
                // Build linux/amd64 explicitly (compose --platform is unsupported on this Jenkins Docker)
                sh '''
                    # Builds the backend image for the amd64 platform.
                    docker build --platform linux/amd64 \
                      -t "$DOCKERHUB_USER/sweet-scoop-backend:$IMAGE_TAG" ./backend
                    # Builds the frontend image for the amd64 platform.
                    docker build --platform linux/amd64 \
                      -t "$DOCKERHUB_USER/sweet-scoop-frontend:$IMAGE_TAG" ./sweet-scoop-app
                    docker images | grep sweet-scoop
                '''
                //Jenkins runs on an Apple Silicon (arm64) Mac
                //Without the flag the images would be arm64 only,
                //and the x86 t3.micro would fail to run them...
            }
        }

        stage('3. Automated Tests (Selenium)') {
            steps {
                // --no-build: reuse the amd64 images from stage 2 (don't rebuild as arm64)
                sh 'DOCKERHUB_USER=$DOCKERHUB_USER IMAGE_TAG=$IMAGE_TAG APP_PORT=8081 docker compose up -d --no-build backend frontend'
                //Runs the backend and frontend containers in detached mode.
                //--no-build: reuse the amd64 images from stage 2 (don't rebuild as arm64)
                //Runs the tests in the test container.
                sh 'DOCKERHUB_USER=$DOCKERHUB_USER IMAGE_TAG=$IMAGE_TAG docker compose --profile test run --rm tests'
                //Runs the tests in the test container.
            }
            post {
                always { sh 'docker compose --profile test down --remove-orphans || true' }
                //Always: bring down the test containers, whether the build succeeds or fails.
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
                //withCredentials: use the AWS credentials file.
                    dir('terraform') { //Change to the terraform directory.
                        sh '''
                            # Create the state directory if it doesn't exist.
                            mkdir -p "$STATE_DIR"
                            # Initialize the Terraform configuration.
                            terraform init -input=false -reconfigure \
                              -backend-config="path=$STATE_DIR/terraform.tfstate"
                            # Apply the Terraform configuration.
                            # -replace: recreate EC2 if a prior run left it unreachable (SSH timeout)
                            # -var key_path: set the key path.
                            terraform apply -auto-approve -input=false \
                              -replace=aws_instance.app \
                              -var="key_path=$STATE_DIR/deploy-key.pem"
                            # Get the public IP of the server.
                            terraform output -raw public_ip > ../server_ip.txt
                            # Print the server IP.
                            echo "Server IP: $(cat ../server_ip.txt)"
                        '''
                    }
                }
            }
        }

        stage('6. Server Configuration (Ansible)') {
            steps {
                sh '''
                    # Get the server IP.
                    IP=$(cat server_ip.txt)
                    # Create the inventory file with the server IP and the state directory.
                    # -n: non-interactive sudo (fail fast if password would be required)
                    printf "[app]\\n%s ansible_user=ubuntu ansible_ssh_private_key_file=%s/deploy-key.pem ansible_become_flags=-n ansible_python_interpreter=/usr/bin/python3\\n" \
                      "$IP" "$STATE_DIR" > ansible/inventory.ini
                    # Print the inventory file.
                    cat ansible/inventory.ini
                    # Run the setup-server.yml playbook.
                    ansible-playbook -i ansible/inventory.ini ansible/setup-server.yml
                '''
            }
        }

        stage('7. Container Execution') {
            steps {
                sh '''
                    # Run the deploy-container.yml playbook.
                    # -e: set the Docker Hub user and image tag.
                    ansible-playbook -i ansible/inventory.ini ansible/deploy-container.yml \
                      -e dockerhub_user=$DOCKERHUB_USER -e image_tag=$IMAGE_TAG
                    # Get the server IP.
                    IP=$(cat server_ip.txt)
                    # Check if the API is reachable.
                    curl -sf "http://$IP/api/" && echo
                '''
            }
        }

        stage('8. Container Orchestration (Kubernetes)') {
            steps {
                sh '''
                    # Runs deploy-k8s.yml,
                    # then curls the Kubernetes NodePort on 30080 and
                    # prints the first 200 chars of the flavors JSON as proof.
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
