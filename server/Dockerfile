
# ======================
# 1. otherjre Step:
# |> install clojure,
# |> remove default openjdk dependencies,
# |> install a custom jre (corretto),
# |> invoke jlink on corretto and strip debug symbols
# |> no need: install maven
# |> no need: build the clojure project against/linking-to a custom JRE
# ======================
FROM alpine:3.24 AS otherjre

COPY ./scripts/cljsheet-options.sh /app/scripts/cljsheet-options.sh
WORKDIR /app

# Default to UTF-8 file.encoding
ENV LANG='en_US.UTF-8' LANGUAGE='en_US:en' LC_ALL='en_US.UTF-8'
ENV CLOJURE_VERSION=1.12.2.1565

# ============
# versions
#ARG version=8.382.05.1
#ARG version=22.0.0.37.1; builds, no maven
# works with maven
ARG CORRETTO_VERSION=21.0.6.7.1

# ============
# slim build with jlink to keep jre size at a minimum
RUN <<EOF

if ! (MODE="containerfile-containerfile-install-deps" . "/app/scripts/gojek.sh"); then
    printf "\n|> [ERROR]: could not execute the [containerfile-containerfile-install-deps] function from the [gojek.sh] shellscript. Exiting now...\n\n"
    return 1
fi
printf "\n|> [PASS]: successfully run [containerfile-containerfile-install-deps] from [/app/scripts/gojek.sh]. Proceeding..."

EOF

ENV LANG C.UTF-8
ENV JAVA_HOME=/usr/lib/jvm/default-jvm
ENV PATH=$PATH:/usr/lib/jvm/default-jvm/bin

# ======================
# 2. Builder Step:
# build the clojure project using a custom JRE
# ======================
FROM alpine:3.22 AS builder

# The global pack.toml file goes to:
ENV PACK_USER_DIR="$XDG_CONFIG_HOME/pack/pack.toml"

# The built compiler as well as installed libraries and applications go to:
ENV PACK_STATE_DIR="$XDG_STATE_HOME/pack/"

# Cached .ipkg files and git repositories go to:
ENV PACK_CACHE_DIR="$XDG_CACHE_HOME/pack/"

RUN <<EOF

if ! (MODE="containerfile-install-clojure" . "/app/scripts/gojek.sh"); then
    printf "\n|> [ERROR]: could not execute the [containerfile-install-clojure] function from the [gojek.sh] shellscript. Exiting now...\n\n"
    return 1
fi
printf "\n|> [PASS]: successfully run [containerfile-install-clojure] from [/app/scripts/gojek.sh]. Proceeding..."

if ! (ls -allhtr "/containerfile-install-clojure-pkg.tar.gz"); then
    echo "|> containerfile-install-clojure NOT FOUND. EXITING..."
    return 1
fi
echo "|> FOUND THE SO TARBALL \O/ ...[PASSED]"

echo && echo
EOF

# run tests
WORKDIR /app
COPY . .
COPY --from=otherjre /usr/lib/jvm/java-21-amazon-corretto  /usr/lib/jvm/
RUN ln -sfn /usr/lib/jvm/java-21-amazon-corretto /usr/lib/jvm/default-jvm
RUN ls -allhtr
RUN <<EOF

if ! (MODE="containerfile-clojure-tests" . "/app/scripts/gojek.sh"); then
    echo "|> [ERROR]: could not execute the [containerfile-clojure-tests] function from the [gojek.sh] shellscript. Exiting now...\n\n"
    return 1
fi
printf "\n|> [PASS]: successfully run [containerfile-clojure-tests] from [/app/scripts/gojek.sh]. Proceeding..."

EOF

# ======================
# 3. Relay Step: provide artifacts
# ======================
FROM alpine:3.24 as relay

WORKDIR /tests

COPY --from=builder /app/test_result_*_.txt .

# set command to be executed when the container starts
ENTRYPOINT ["/bin/sh", "-c"]

# set argument to be fed to the entrypoint
#CMD ["apk upgrade && apk update && apk add dune ocaml musl-dev"]
CMD ["cat /tests/test_result_*_.txt"]

