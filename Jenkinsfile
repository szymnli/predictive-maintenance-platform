// Deploys one image, built earlier by GitHub Actions, to dev, stage and prod.
// The image is never rebuilt here: prod gets exactly what was tested on stage.

def deploy(String target, String ip) {
    withCredentials([
        sshUserPrivateKey(credentialsId: 'vm-ssh-key', keyFileVariable: 'SSH_KEY'),
        file(credentialsId: 'ansible-vault-password', variable: 'ANSIBLE_VAULT_PASSWORD_FILE')
    ]) {
        withEnv(["TARGET=${target}", "PDM_${target.toUpperCase()}_IP=${ip}"]) {
            dir('ansible') {
                sh '''
                    ansible-playbook playbook.yml deploy.yml \
                        --private-key "$SSH_KEY" \
                        -e "target=$TARGET" -e "image_tag=$IMAGE_TAG"
                '''
            }
        }
    }
}

pipeline {
    agent any

    options {
        disableConcurrentBuilds()
        timestamps()
        timeout(time: 2, unit: 'HOURS')
    }

    parameters {
        string(name: 'IMAGE_TAG', defaultValue: '', description: 'Full commit hash of the image to deploy')
        string(name: 'DEV_IP', defaultValue: '', description: 'Public IP of the dev VM')
        string(name: 'STAGE_IP', defaultValue: '', description: 'Public IP of the stage VM')
        string(name: 'PROD_IP', defaultValue: '', description: 'Public IP of the prod VM')
    }

    environment {
        // The VMs are created again for every session, so their host keys are new each time
        ANSIBLE_SSH_COMMON_ARGS = "-o StrictHostKeyChecking=accept-new -o UserKnownHostsFile=${WORKSPACE_TMP}/known_hosts"
    }

    stages {
        stage('Check parameters') {
            steps {
                script {
                    if (!(params.IMAGE_TAG ==~ /[0-9a-f]{40}/)) {
                        error('IMAGE_TAG must be a full commit hash')
                    }
                    ['DEV_IP', 'STAGE_IP', 'PROD_IP'].each { name ->
                        if (!(params[name] ==~ /\d{1,3}(\.\d{1,3}){3}/)) {
                            error("${name} must be an IPv4 address")
                        }
                    }
                }
                // Configuration and image must come from the same commit
                sh 'git checkout --detach "$IMAGE_TAG"'
                sh 'mkdir -p "$WORKSPACE_TMP" && rm -f "$WORKSPACE_TMP/known_hosts"'
            }
        }

        stage('Dev') {
            steps {
                deploy('dev', params.DEV_IP)
            }
        }

        stage('Stage') {
            steps {
                deploy('stage', params.STAGE_IP)
            }
        }

        stage('Approval') {
            steps {
                input message: "Deploy ${params.IMAGE_TAG} to prod?", ok: 'Deploy to prod'
            }
        }

        stage('Prod') {
            steps {
                deploy('prod', params.PROD_IP)
            }
        }
    }
}
