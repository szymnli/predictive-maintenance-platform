FROM jenkins/jenkins:2.580.3-lts-jdk21

USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends python3-venv \
    && rm -rf /var/lib/apt/lists/*

# Ansible runs the deployments. This package includes the community.docker collection.
RUN python3 -m venv /opt/ansible \
    && /opt/ansible/bin/pip install --no-cache-dir ansible==15.1.0
ENV PATH="/opt/ansible/bin:${PATH}"
USER jenkins

COPY jenkins/plugins.txt /usr/share/jenkins/ref/plugins.txt
RUN jenkins-plugin-cli --plugin-file /usr/share/jenkins/ref/plugins.txt

# The whole configuration comes from this file, so nobody clicks through the setup
COPY jenkins/jenkins.yaml /usr/share/jenkins/jenkins.yaml
ENV CASC_JENKINS_CONFIG=/usr/share/jenkins/jenkins.yaml
ENV JAVA_OPTS="-Djenkins.install.runSetupWizard=false"
