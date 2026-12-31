# syntax=docker/dockerfile:1

ARG VERSION
FROM ubuntu:${VERSION}
ARG TARGETARCH
ARG VERSION

LABEL org.opencontainers.image.version="${VERSION}"

ENV DEBIAN_FRONTEND=noninteractive

# Build-time only: retry transient download failures.
ARG CURL_RETRY="--retry 5 --retry-delay 2 --retry-all-errors"

RUN apt-get update --error-on=any \
    && apt-get install -y --no-install-recommends \
        lsb-release \
    && rm -rf /var/lib/apt/lists/*

# vital packages
RUN apt-get update --error-on=any \
    && \
    apt-get install -y --no-install-recommends \
        ca-certificates \
        bzip2 \
        curl \
        g++ \
        gcc \
        make \
        jq \
        tar \
        unzip \
        wget \
    && rm -rf /var/lib/apt/lists/*

# common packages
RUN apt-get update --error-on=any \
    && \
    apt-get install -y --no-install-recommends \
        autoconf \
        automake \
        dbus \
        dnsutils \
        dpkg \
        dpkg-dev \
        fakeroot \
        fonts-noto-color-emoji \
        gnupg2 \
        iproute2 \
        iputils-ping \
        libyaml-dev \
        libtool \
        libssl-dev \
        libsqlite3-dev \
        locales \
        mercurial \
        openssh-client \
        7zip-rar \
        pkg-config \
        python-is-python3 \
        rpm \
        texinfo \
        tk \
        tree \
        tzdata \
        upx \
        xvfb \
        xz-utils \
        zsync \
    && rm -rf /var/lib/apt/lists/*

# cmd packages
RUN apt-get update --error-on=any \
    && \
    apt-get install -y --no-install-recommends \
        acl \
        aria2 \
        binutils \
        bison \
        brotli \
        coreutils \
        file \
        findutils \
        flex \
        ftp \
        git \
        haveged \
        just \
        libnss3-tools \
        lz4 \
        m4 \
        mediainfo \
        net-tools \
        netcat-openbsd \
        7zip \
        parallel \
        patchelf \
        pigz \
        pollinate \
        ripgrep \
        rsync \
        shellcheck \
        sphinxsearch \
        sqlite3 \
        ssh \
        sshpass \
        sudo \
        swig \
        telnet \
        time \
        zip \
    && rm -rf /var/lib/apt/lists/*

# Repository signing keys are fetched with ADD, not inside RUN: ADD checks the
# remote content on every build, so a cached layer cannot keep a replaced key.

# docker
ADD --chmod=644 https://download.docker.com/linux/ubuntu/gpg /etc/apt/keyrings/docker.asc

RUN set -eux; \
    codename="$(lsb_release -cs)"; \
    echo "deb [arch=${TARGETARCH} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu ${codename} stable" > /etc/apt/sources.list.d/docker.list; \
    apt-get update --error-on=any; \
    apt-get install -y --no-install-recommends \
        docker-ce \
        docker-ce-cli; \
    rm -rf /var/lib/apt/lists/*; \
    mkdir -pv /usr/libexec/docker/cli-plugins; \
    cd /tmp; \
    buildx_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/docker/buildx/releases/latest)"; \
    buildx_tag="${buildx_url##*/}"; \
    buildx="buildx-${buildx_tag}.linux-${TARGETARCH}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/docker/buildx/releases/download/${buildx_tag}/${buildx}"; \
    curl -fsSL ${CURL_RETRY} -o buildx-checksums.txt "https://github.com/docker/buildx/releases/download/${buildx_tag}/checksums.txt"; \
    grep -E " [*]?${buildx}\$" buildx-checksums.txt > buildx.sha256; \
    sha256sum -c buildx.sha256; \
    install -m 755 "${buildx}" /usr/libexec/docker/cli-plugins/docker-buildx; \
    case "${TARGETARCH}" in \
        amd64) compose_arch=x86_64 ;; \
        arm64) compose_arch=aarch64 ;; \
        *) echo "Unsupported architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    compose="docker-compose-linux-${compose_arch}"; \
    compose_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/docker/compose/releases/latest)"; \
    compose_tag="${compose_url##*/}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/docker/compose/releases/download/${compose_tag}/${compose}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/docker/compose/releases/download/${compose_tag}/${compose}.sha256"; \
    sha256sum -c "${compose}.sha256"; \
    install -m 755 "${compose}" /usr/libexec/docker/cli-plugins/docker-compose; \
    rm -f "${buildx}" buildx-checksums.txt buildx.sha256 "${compose}" "${compose}.sha256"

# python and pipx setup
ENV PIPX_BIN_DIR=/opt/pipx_bin
ENV PIPX_HOME=/opt/pipx
ENV PATH="${PIPX_BIN_DIR}:${PATH}"

RUN apt-get update --error-on=any \
    && \
    apt-get install -y --no-install-recommends \
        python3-dev \
        python3-pip \
        python3-venv \
    && rm -rf /var/lib/apt/lists/* \
    && echo '[global]' > /etc/pip.conf \
    && echo 'break-system-packages = true' >> /etc/pip.conf \
    && python3 -m pip install --ignore-installed pipx \
    && python3 -m pipx ensurepath

# rust setup
ENV RUSTUP_HOME=/usr/share/rust/.rustup
ENV CARGO_HOME=/usr/share/rust/.cargo
ENV PATH="$CARGO_HOME/bin:$PATH"

RUN curl -fsSL ${CURL_RETRY} https://sh.rustup.rs -o /tmp/rustup-init.sh \
    && sh /tmp/rustup-init.sh -y --default-toolchain=stable --profile=minimal \
    && rm /tmp/rustup-init.sh \
    && . $CARGO_HOME/env \
    && rustup component add rustfmt clippy \
    && rm -rf ${CARGO_HOME}/registry/* \
    && chmod -R 777 "$(dirname "${RUSTUP_HOME}")"

# sccache (upstream prebuilt binary, enabled explicitly by CI jobs)
# renovate: datasource=github-releases depName=mozilla/sccache versioning=semver extractVersion=^v(?<version>.*)$
ARG SCCACHE_VERSION=0.19.0
RUN set -eux; \
    case "${TARGETARCH}" in \
        amd64) sccache_arch=x86_64 ;; \
        arm64) sccache_arch=aarch64 ;; \
        *) echo "Unsupported sccache architecture: ${TARGETARCH}" >&2; exit 1 ;; \
    esac; \
    archive="sccache-v${SCCACHE_VERSION}-${sccache_arch}-unknown-linux-musl.tar.gz"; \
    url="https://github.com/mozilla/sccache/releases/download/v${SCCACHE_VERSION}/${archive}"; \
    curl -fsSL ${CURL_RETRY} "${url}" -o "/tmp/${archive}"; \
    checksum="$(curl -fsSL ${CURL_RETRY} "${url}.sha256")"; \
    printf '%s\n' "${checksum}" | grep -Eq '^[0-9a-fA-F]{64}$'; \
    printf '%s  %s\n' "${checksum}" "/tmp/${archive}" | sha256sum -c -; \
    tar -xzf "/tmp/${archive}" -C /usr/local/bin --strip-components=1 --wildcards '*/sccache'; \
    chmod +x /usr/local/bin/sccache; \
    sccache --version | grep -Fx "sccache ${SCCACHE_VERSION}"; \
    rm -f "/tmp/${archive}"

# nodejs setup
# renovate: datasource=github-releases depName=tj/n
ARG N_VERSION=v12.0.0
RUN curl -fsSL ${CURL_RETRY} "https://raw.githubusercontent.com/tj/n/${N_VERSION}/bin/n" -o /tmp/n \
    && bash /tmp/n lts \
    && npm install -g \
        bun \
        grunt \
        gulp \
        lerna \
        n \
        newman \
        parcel \
        pnpm \
        typescript \
        vercel \
        webpack \
        webpack-cli \
        yarn \
    && ln -s /usr/local/bin/vercel /usr/local/bin/now \
    && chmod -R 777 /usr/local/lib/node_modules \
    && chmod -R 777 /usr/local/bin \
    && rm -rf /tmp/n

# go setup
RUN apt-get update --error-on=any \
    && apt-get install -y --no-install-recommends golang-go \
    && rm -rf /var/lib/apt/lists/*

# clang setup
RUN apt-get update --error-on=any \
    && \
    apt-get install -y --no-install-recommends \
        clang \
        clang-format \
        lld \
        lldb \
    && rm -rf /var/lib/apt/lists/*

# k8s tools setup
# Kubernetes publishes one apt repository (and signing key) per minor version.
# renovate: datasource=github-releases depName=kubernetes/kubernetes versioning=loose extractVersion=^(?<version>v\d+\.\d+)\.\d+$
ARG KUBERNETES_VERSION=v1.37
ADD --chmod=644 https://pkgs.k8s.io/core:/stable:/${KUBERNETES_VERSION}/deb/Release.key /etc/apt/keyrings/kubernetes-apt-keyring.asc

RUN set -eux; \
    cd /tmp; \
    echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.asc arch=${TARGETARCH}] https://pkgs.k8s.io/core:/stable:/${KUBERNETES_VERSION}/deb/ /" > /etc/apt/sources.list.d/kubernetes.list; \
    apt-get update --error-on=any; \
    apt-get install -y kubectl; \
    rm -rf /var/lib/apt/lists/*; \
    kind="kind-linux-${TARGETARCH}"; \
    kind_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/kubernetes-sigs/kind/releases/latest)"; \
    kind_tag="${kind_url##*/}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/kubernetes-sigs/kind/releases/download/${kind_tag}/${kind}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/kubernetes-sigs/kind/releases/download/${kind_tag}/${kind}.sha256sum"; \
    sha256sum -c "${kind}.sha256sum"; \
    install -m 755 "${kind}" /usr/local/bin/kind; \
    helm_version="$(curl -fsSL ${CURL_RETRY} https://get.helm.sh/helm3-latest-version)"; \
    helm="helm-${helm_version}-linux-${TARGETARCH}.tar.gz"; \
    curl -fsSL ${CURL_RETRY} -O "https://get.helm.sh/${helm}"; \
    curl -fsSL ${CURL_RETRY} -O "https://get.helm.sh/${helm}.sha256sum"; \
    sha256sum -c "${helm}.sha256sum"; \
    tar -xzf "${helm}" -C /usr/local/bin --strip-components=1 "linux-${TARGETARCH}/helm"; \
    minikube="minikube-linux-${TARGETARCH}"; \
    minikube_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/kubernetes/minikube/releases/latest)"; \
    minikube_tag="${minikube_url##*/}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/kubernetes/minikube/releases/download/${minikube_tag}/${minikube}"; \
    minikube_sha="$(curl -fsSL ${CURL_RETRY} "https://github.com/kubernetes/minikube/releases/download/${minikube_tag}/${minikube}.sha256")"; \
    echo "${minikube_sha}  ${minikube}" > minikube.sha256; \
    sha256sum -c minikube.sha256; \
    install -m 755 "${minikube}" /usr/local/bin/minikube; \
    kustomize_release=https://github.com/kubernetes-sigs/kustomize/releases/download/kustomize/v5.8.2; \
    kustomize="kustomize_v5.8.2_linux_${TARGETARCH}.tar.gz"; \
    curl -fsSL ${CURL_RETRY} -O "${kustomize_release}/${kustomize}"; \
    curl -fsSL ${CURL_RETRY} -o kustomize-checksums.txt "${kustomize_release}/checksums.txt"; \
    grep -E " [*]?${kustomize}\$" kustomize-checksums.txt > kustomize.sha256; \
    sha256sum -c kustomize.sha256; \
    tar -xzf "${kustomize}" -C /usr/local/bin kustomize; \
    rm -f "${kind}" "${kind}.sha256sum" "${helm}" "${helm}.sha256sum" "${minikube}" minikube.sha256 \
        "${kustomize}" kustomize-checksums.txt kustomize.sha256

# postgres setup
ADD --chmod=644 https://www.postgresql.org/media/keys/ACCC4CF8.asc /etc/apt/keyrings/postgresql.asc

RUN set -eux; \
    codename="$(lsb_release -cs)"; \
    echo "deb [signed-by=/etc/apt/keyrings/postgresql.asc] https://apt.postgresql.org/pub/repos/apt/ ${codename}-pgdg main" > /etc/apt/sources.list.d/pgdg.list; \
    apt-get update --error-on=any; \
    apt-get install -y postgresql-16 libpq-dev; \
    rm -rf /var/lib/apt/lists/*

# redis setup
ADD --chmod=644 https://packages.redis.io/keys/deb /etc/apt/keyrings/redis.asc

RUN set -eux; \
    codename="$(lsb_release -cs)"; \
    echo "deb [signed-by=/etc/apt/keyrings/redis.asc] https://packages.redis.io/deb ${codename} main" > /etc/apt/sources.list.d/redis.list; \
    apt-get update --error-on=any; \
    apt-get install -y redis-server; \
    rm -rf /var/lib/apt/lists/*

# yq setup
# The checksums file lists several hash types per asset, so look for the SHA-256
# of the download on the line of that asset.
RUN set -eux; \
    cd /tmp; \
    yq="yq_linux_${TARGETARCH}"; \
    yq_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/mikefarah/yq/releases/latest)"; \
    yq_tag="${yq_url##*/}"; \
    curl -fsSL ${CURL_RETRY} -O "https://github.com/mikefarah/yq/releases/download/${yq_tag}/${yq}"; \
    curl -fsSL ${CURL_RETRY} -o yq-checksums "https://github.com/mikefarah/yq/releases/download/${yq_tag}/checksums"; \
    yq_sum="$(sha256sum "${yq}")"; \
    grep -E "^${yq} " yq-checksums > yq-checksums.asset; \
    grep -qwF "${yq_sum%% *}" yq-checksums.asset; \
    install -m 755 "${yq}" /usr/local/bin/yq; \
    rm -f "${yq}" yq-checksums yq-checksums.asset

# zstd setup
RUN apt-get update --error-on=any \
    && apt-get install -y --no-install-recommends liblz4-dev \
    && rm -rf /var/lib/apt/lists/* \
    && set -eux; \
    release_url="$(curl -fsSLI ${CURL_RETRY} -o /dev/null -w '%{url_effective}' https://github.com/facebook/zstd/releases/latest)"; \
    release_tag="${release_url##*/}"; \
    release_name="zstd-${release_tag#v}"; \
    download_url="https://github.com/facebook/zstd/releases/download/${release_tag}/${release_name}.tar.gz"; \
    archive="/tmp/${release_name}.tar.gz"; \
    checksum_url="${download_url}.sha256"; \
    curl -fsSL ${CURL_RETRY} -o "${archive}" "${download_url}"; \
    curl -fsSL ${CURL_RETRY} -o "/tmp/${release_name}.tar.gz.sha256" "${checksum_url}"; \
    expected=$(grep -Eo '^[a-f0-9]{64}' "/tmp/${release_name}.tar.gz.sha256" | head -n1); \
    if [ -z "$expected" ]; then echo "zstd checksum not found" >&2; exit 1; fi; \
    echo "${expected}  ${archive}" > /tmp/checksum.txt; \
    sha256sum -c /tmp/checksum.txt; \
    tar xzf "${archive}" -C /tmp; \
    make -C "/tmp/${release_name}/contrib/pzstd" -j"$(nproc)" all; \
    make -C "/tmp/${release_name}" -j"$(nproc)" zstd-release; \
    cp "/tmp/${release_name}/programs/zstd" /usr/local/bin/; \
    cp "/tmp/${release_name}/programs/zstdless" /usr/local/bin/; \
    cp "/tmp/${release_name}/programs/zstdgrep" /usr/local/bin/; \
    cp "/tmp/${release_name}/contrib/pzstd/pzstd" /usr/local/bin/; \
    chmod +x /usr/local/bin/zstd* /usr/local/bin/pzstd || true; \
    ln -sf /usr/local/bin/zstd /usr/local/bin/zstdcat; \
    ln -sf /usr/local/bin/zstd /usr/local/bin/zstdmt; \
    ln -sf /usr/local/bin/zstd /usr/local/bin/unzstd; \
    rm -rf "/tmp/${release_name}" "${archive}" /tmp/${release_name}.tar.gz.sha256 /tmp/checksum.txt

# generate tool manifest
COPY ./generate-manifest.sh /tmp/
RUN chmod +x /tmp/generate-manifest.sh \
    && /tmp/generate-manifest.sh > /opt/ci-runner-manifest.json \
    && rm /tmp/generate-manifest.sh