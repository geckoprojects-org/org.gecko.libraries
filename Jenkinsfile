// The publishing pipeline, taken from geckoprojects-org/paho. GitHub Actions only builds.
//
//   snapshot  ${tstamp}-SNAPSHOT bundles to the DIM Nexus (dim-snapshot) and the Maven Central
//             snapshot repository
//   main      bare-version bundles to the DIM Nexus (dim-release) and, signed, into dist/bundles,
//             which is uploaded to the Sonatype Central Portal as one deployment
//
// The bnd side is in cnf/build.bnd ('Maven Central'). Needed on the Jenkins:
//   dim-nexus             credential, username/password: the DIM Nexus login
//   central-portal-token  credential, username/password: the Central Portal user token
//   GNUPG_PASSPHRASE      environment of the Jenkins, or credential 'gnupg-passphrase' (secret text)
//   GNUPGHOME             keyring with the signing key (default /var/jenkins_home/.gnupg), or
//                         credential 'gnupg-private-key' (secret file, ASCII export)
def publish(String tasks, String releaseArgs, boolean release) {
    def has = { binding ->
        try {
            withCredentials([binding]) { }
            return true
        } catch (e) {
            return false
        }
    }
    def nexus = usernamePassword(credentialsId: 'dim-nexus', usernameVariable: 'NEXUS_USER', passwordVariable: 'NEXUS_PASSWORD')
    def portal = usernamePassword(credentialsId: 'central-portal-token', usernameVariable: 'CS_USERNAME', passwordVariable: 'CS_PASSWORD')
    def passphrase = string(credentialsId: 'gnupg-passphrase', variable: 'GNUPG_PASSPHRASE')
    def key = file(credentialsId: 'gnupg-private-key', variable: 'GNUPG_KEY_FILE')
    def problems = []
    def creds = []
    if (has(nexus)) creds << nexus else problems << "credential 'dim-nexus' (username/password)"
    if (has(portal)) creds << portal else problems << "credential 'central-portal-token' (username/password)"
    if (!env.GNUPG_PASSPHRASE) {
        if (has(passphrase)) creds << passphrase else problems << "GNUPG_PASSPHRASE in the environment of node '${env.NODE_NAME}' or credential 'gnupg-passphrase' (secret text)"
    }
    def importKey = has(key)
    if (importKey) creds << key
    if (problems) {
        error("Cannot publish to the Nexus and Maven Central - missing: ${problems.join('; ')}")
    }
    def body = {
        def keys = sh(returnStdout: true, script: 'gpg --batch --list-secret-keys --with-colons 2>/dev/null | grep -c "^sec" || true').trim()
        if (keys == '0' || keys == '') {
            error("No secret key in the keyring ${env.GNUPGHOME} on node '${env.NODE_NAME}'.")
        }
        def expected = release ? (env.NEXUS_RELEASE == 'false' ? ['Dist'] : ['DIM_Release', 'Dist']) : ['DIM_Release', 'Sonatype']
        def repos = sh(returnStdout: true, script: "./gradlew -q :org.gecko.libraries.workspace.library:bndproperties ${releaseArgs} ${env.MAVEN_LOCAL} 2>/dev/null | grep '^-releaserepo:' || true").trim()
        echo "bnd ${repos}"
        if (!expected.every { repos.contains(it) }) {
            error("bnd would release to '${repos}' - expected ${expected.join(' and ')} (cnf/build.bnd).")
        }
        sh 'rm -rf dist'
        sh "./gradlew ${tasks} ${releaseArgs} --info --stacktrace ${env.MAVEN_LOCAL}"
        if (release) {
            centralUpload()
        }
    }
    withCredentials(creds) {
        if (importKey) {
            withEnv(["GNUPGHOME=${env.WORKSPACE}/.gnupg-run"]) {
                try {
                    sh 'rm -rf "$GNUPGHOME" && mkdir -p "$GNUPGHOME" && chmod 700 "$GNUPGHOME" && gpg --batch --quiet --import "$GNUPG_KEY_FILE"'
                    body()
                } finally {
                    sh 'rm -rf "$GNUPGHOME"'
                }
            }
        } else {
            body()
        }
    }
}

// Uploads dist/bundles as one deployment and follows it until the Portal has validated it.
// SONATYPE_PUBLISHING_TYPE USER_MANAGED (default) leaves it waiting for 'Publish' at
// central.sonatype.com/publishing; AUTOMATIC publishes right away.
def centralUpload() {
    def pruned = sh(returnStatus: true, script: '.github/scripts/prune-released.sh dist/bundles')
    if (pruned == 3) {
        echo 'Every version is on Maven Central already; nothing to upload.'
        return
    }
    if (pruned != 0) {
        error('Could not compare dist/bundles with Maven Central. Nothing was uploaded.')
    }
    def jars = sh(returnStdout: true, script: 'find dist/bundles -name "*.jar" | wc -l').trim()
    def signed = sh(returnStdout: true, script: 'find dist/bundles -name "*.jar.asc" | wc -l').trim()
    echo "dist/bundles: ${jars} jars, ${signed} signatures"
    if (jars == '0' || jars != signed) {
        error("dist/bundles holds ${jars} jars and ${signed} signatures. Nothing was uploaded to Maven Central.")
    }
    sh '''#!/bin/bash
        set -euo pipefail
        export SONATYPE_BEARER=$(printf '%s:%s' "$CS_USERNAME" "$CS_PASSWORD" | base64 -w0)
        .github/scripts/sonatype-upload.sh --publishing-type "${SONATYPE_PUBLISHING_TYPE:-USER_MANAGED}" \
            --name "${JOB_BASE_NAME} #${BUILD_NUMBER} $(git rev-parse --short HEAD)" dist/bundles
        # 0: validated or published, 2: still in progress, anything else: failed.
        for i in $(seq 1 90); do
            sleep 10
            rc=0
            .github/scripts/sonatype-status.sh dist/bundles || rc=$?
            [ "$rc" -eq 2 ] || exit "$rc"
            sleep 10
        done
        echo "The Portal did not finish validating within 30 minutes; see central.sonatype.com/publishing" >&2
        exit 1
    '''
}

pipeline  {
    agent any

    tools {
        jdk 'OpenJDK21'
    }
    options {
        buildDiscarder(logRotator(numToKeepStr: '5'))
        disableConcurrentBuilds()
    }
    environment {
        MAVEN_LOCAL = "-Dmaven.repo.local=${WORKSPACE}/.m2"
        GNUPGHOME = "${env.GNUPGHOME ?: '/var/jenkins_home/.gnupg'}"
    }

    stages {
        stage('Clean Workspace') {
            steps {
                // Cleanup before starting the stage
                cleanWs()
            }
        }
        stage('Checkout') {
            steps {
                // Checkout the repository
                checkout scm
            }
        }
        stage('Main branch release') {
            when {
                branch 'main'
            }
            steps {
                echo "I am building on ${env.BRANCH_NAME}"
                script { publish('clean build release', "-Drelease.dir=${env.JENKINS_HOME}/repo.gecko/release/org.gecko.libraries", true) }
            }
        }
        stage('Snapshot branch release') {
            when {
                branch 'snapshot'
            }
            steps  {
                echo "I am building on ${env.JOB_NAME}"
                script { publish('clean release', '', false) }
            }
        }
    }

}
