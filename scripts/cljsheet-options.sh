#!/usr/bin/sh


webcljs_clean() {
# clean artifacts
clj -T:build clean
}

webcljs_build_jar() {
# build a jar
clj -T:build jar
}


containerfile_install_deps() {

LANG="en_US.UTF-8"
LANGUAGE="en_US:en"
LC_ALL="en_US.UTF-8"
CLOJURE_VERSION="1.12.2.1565"
CORRETTO_VERSION="21.0.6.7.1"
#CORRETTO_VERSION="21.0.6.7.1-r0"


CORRETTO_URI="https://corretto.aws/downloads/resources/licenses/alpine/THIRD-PARTY-LICENSES-20200824.tar.gz"

set -eux

apk upgrade && apk update &&
    apk add --no-cache clojure &&
    apk add --no-cache fontconfig ttf-dejavu \
        # verify signature
        gnupg \
        # keep alpine and openjdk CA certificates in sync; not sure if still needed
        ca-certificates p11-kit-trust \
        # locales for proper character encoding and locale-specific behavior using en_US.UTF-8
        musl-locales musl-locales-lang \
        tzdata \
        # csplit is contained by the coreutils pkg, can be used to split multiple certificates
        # in one file to multiple files, while keytool only imports one at a time.
        coreutils \
        # extract CN and generate aliases for certificates
        openssl &&
    # clean old, dangling openjdk dependencies from the clojure install
    apk del openjdk21-jre openjdk21-jmods openjdk21-jdk openjdk21-jre-headless


# Fetch corretto
wget -O /THIRD-PARTY-LICENSES-20200824.tar.gz "${CORRETTO_URI}" && \
    echo "82f3e50e71b2aee21321b2b33de372feed5befad6ef2196ddec92311bc09becb  /THIRD-PARTY-LICENSES-20200824.tar.gz" | sha256sum -c - && \
    tar x -ovzf THIRD-PARTY-LICENSES-20200824.tar.gz && \
    rm -rf THIRD-PARTY-LICENSES-20200824.tar.gz && \
    wget -O /etc/apk/keys/amazoncorretto.rsa.pub https://apk.corretto.aws/amazoncorretto.rsa.pub && \
    SHA_SUM="6cfdf08be09f32ca298e2d5bd4a359ee2b275765c09b56d514624bf831eafb91" && \
    echo "${SHA_SUM}  /etc/apk/keys/amazoncorretto.rsa.pub" | sha256sum -c - && \
    echo "https://apk.corretto.aws" >> /etc/apk/repositories && \
    apk update && \
    apk add --no-cache amazon-corretto-21="${CORRETTO_VERSION}-r0" binutils && \
    /usr/lib/jvm/default-jvm/bin/jlink --add-modules "$(java --list-modules | sed -e 's/@[0-9].*$/,/' | tr -d \\n)" --no-man-pages --no-header-files --strip-debug --output /opt/corretto-slim && \
    apk del binutils amazon-corretto-21 && \
    mkdir -p /usr/lib/jvm/ && \
    mv /opt/corretto-slim /usr/lib/jvm/java-21-amazon-corretto && \
    ln -sfn /usr/lib/jvm/java-21-amazon-corretto /usr/lib/jvm/default-jvm
    # && \
    #chown 1000:1000

}

containerfile_install_clojure() {

LANG C.UTF-8
JAVA_HOME=/usr/lib/jvm/default-jvm
PATH=$PATH:/usr/lib/jvm/default-jvm/bin

# ======================
# 2. Builder Step:
# build the clojure project using a custom JRE
# ======================
alpine:3.22 AS builder

# The global pack.toml file goes to:
PACK_USER_DIR="$XDG_CONFIG_HOME/pack/pack.toml"

# The built compiler as well as installed libraries and applications go to:
PACK_STATE_DIR="$XDG_STATE_HOME/pack/"

# Cached .ipkg files and git repositories go to:
PACK_CACHE_DIR="$XDG_CACHE_HOME/pack/"


# apk upgrade && apk update && \
#     apk add git racket linux-headers \
#     llvm clang gmp-dev \
#     bash curl make

(
cat <<HMM
http://dl-cdn.alpinelinux.org/alpine/edge/main
http://dl-cdn.alpinelinux.org/alpine/edge/community
http://dl-cdn.alpinelinux.org/alpine/edge/testing
HMM
) > /etc/apk/repositories

apk upgrade && apk update && \
    apk add clojure



}

containerfile_clojure_tests() {
for dir in "$CLOJURE_PATH"/*; do
    cd "$dir" && lein test
    cd - || return
done
}

core_routine() {

if ! (CCR_MODE="checker" . ./scripts/ccr.sh &&
        docker compose \
            -f ./compose.yaml \
            --progress=plain build \
            --no-cache cljsheet
); then
echo "|> [ERROR]: could run the [core_routine] target function with docker-compose and podman (through CCR). Exiting now..."
    return 1
    fi
echo "|> [PASS]: successfully ran the [core_routine] target function with docker-compose and podman (through CCR). Proceeding..."

}

scaff() {

# Create main function if it does not exist.
if ! [ -f "./src/main.clj" ]; then
    echo "|> [Error]: could not found [./src/main.clj]. Attempting to create..."
    mkdir -p "./src/"
    touch "./src/main.clj"
fi
    echo "|> [PASS]: found a previously created [./src/main.clj] file. Proceeding..."



# Create deps.edn if it does not exist.
if ! [ -f "./deps.edn" ]; then

    echo "|> [WARNING]: ./deps.edn was not found. Attempting to create..."


    if !(

(
cat <<EOF

{;; Project paths
 :paths ["relative/path1" :path-alias]

 ;; Project dependencies
 :deps {
   ;; Maven lib
   groupId/artifactId$classifier {:mvn/version "1.2.3"
                                  :exclusions [lib1 lib2]}

   ;; Git lib
   gitlib/name {:git/url "https://example.com/repo"
                :git/tag "dev"
                :git/sha "123abcd"
                :deps/root "sub/dir"
                :deps/manifest :pom
                :exclusions [lib1 lib2]}

   ;; Local directory
   localdir/name {:local/root "path/to/dir"
                  :deps/manifest :pom
                  :exclusions [lib1 lib2]}

   ;; Local jar
   localjar/name {:local/root "path/to.jar"
                  :exclusions [lib1 lib2]}}

 ;; Aliases give a name to any set of edn data
 :aliases {
   :alias-name {
     :extra-deps {lib coord}
     :override-deps {lib coord}
     :default-deps {lib coord}
     :deps {lib coord}
     :replace-deps {lib coord}

     :extra-paths ["p1" "p2"]
     :paths ["p1" "p2"]
     :replace-paths ["p1" "p2"]
     :classpath-overrides {lib "path"}

     :ns-default namespace
     :ns-aliases {alias namespace}

     :exec-fn afn/symbol
     :exec-args {key val}

     :jvm-opts ["opt1" "opt2"]
     :main-opts ["opt1" "opt2"]}}

 ;; Procurer config
 :mvn/local-repo "path/to/local-repo"
 :mvn/repos {"repo" {:url "https://..."
                     :releases {:enabled true
                                :update :daily
                                :checksum :warn}
                     :snapshots {#_same_as_releases}}}

 ;; Tool publishing
 :tools/usage {:ns-default namespace
               :ns-aliases {alias namespace}}

 ;; Lib that requires preparation (compilation) before use
 :deps/prep-lib {:ensure "target/classes"
                 :alias :build
                 :fn compile}}

EOF
) | tee ./deps.edn

    ); then
    echo "|> [ERROR]: could not create [./deps.edn]. Exiting now..."
    return 1
    fi

    echo "|> [PASS]: successfully created [./deps.edn]. Proceeding..."

fi

}

print_usage() {
    cat <<-END >&2
USAGE: MODE="mode" . ./scripts/cljsheet-options.sh [-options]
                - tarball
                - version
                - help
eg,
MODE="mode" . ./scripts/cljsheet-options.sh -tarball # setup the full tarball for [./scripts/cljsheet-options.sh].
MODE="mode" . ./scripts/cljsheet-options.sh -help    # shows this help message
MODE="mode" . ./scripts/cljsheet-options.sh -version # shows script version

or,
MODE="tarball"  . ./MODE="mode" . ./scripts/cljsheet-options.sh.sh   # setup the full tarball for [./scripts/cljsheet-options.sh]

See the man page and example file for more info.

END

}

# Check the argument passed from the command line
if ! [ -z "${MODE}" ] &&
    [ "${MODE}" = "scaff" ] ||
    [ "${MODE}" = "testa" ]; then
    case "${MODE}" in
    "scaff") scaff ;;
    "testa") testa ;;
    "containerfile-install-deps") containerfile_install_deps ;;
    "containerfile-clojure-tests") containerfile_clojure_tests ;;
    "containerfile-install-clojure") containerfile_install_clojure ;;
    "core-routine") core_routine ;;
    *)
        echo "Invalid option. Please specify one of: tarball, builda"
        print_usage
        ;;
    esac

elif [ "${MODE}" = "help" ] || [ "${MODE}" = "-h" ] || [ "${MODE}" = "--help" ]; then
    print_usage
elif [ "${MODE}" = "version" ] || [ "${MODE}" = "-v" ] || [ "${MODE}" = "--version" ]; then
    printf "\n|> Version: [cljsheet-options] 1.0.0"
else
    echo "Invalid function name. Please specify one of the available functions:"
    print_usage
fi
