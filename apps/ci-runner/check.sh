#!/bin/bash
# Runs inside the built image, for each platform, before the image is tagged.
set -euo pipefail

# Keys must not expire in fewer than this many days.
MIN_DAYS=30

check_keys() {
    local limit keyrings keyring records
    limit=$(($(date +%s) + MIN_DAYS * 86400))
    keyrings=$(
        shopt -s nullglob
        cat /dev/null /etc/apt/sources.list.d/*.list | sed -nE 's/.*signed-by=([^] ]+).*/\1/p'
        cat /dev/null /etc/apt/sources.list.d/*.sources | sed -nE 's/^Signed-By:[[:space:]]*(\/.*)$/\1/p'
    )
    [ -n "$keyrings" ]
    while read -r keyring; do
        records=$(gpg --batch --show-keys --with-colons "$keyring")
        # Every primary key has to be valid, and if a key signs with subkeys at
        # least one of them has to be valid too.
        if ! awk -F: -v limit="$limit" '
            function ok() { return $2 != "e" && $2 != "r" && ($7 == "" || $7 + 0 >= limit) }
            function close_key() { if (signing && !valid) bad = 1; signing = 0; valid = 0 }
            $1 == "pub" { close_key(); found = 1; if (!ok()) bad = 1 }
            $1 == "sub" && $12 ~ /s/ { signing = 1; if (ok()) valid = 1 }
            END { close_key(); exit (bad || !found) }
        ' <<<"$records"; then
            echo "Key in $keyring is expired or expires in less than $MIN_DAYS days:" >&2
            gpg --batch --show-keys "$keyring" >&2
            return 1
        fi
        echo "ok: $keyring"
    done < <(sort -u <<<"$keyrings")
}

check_tools() {
    local command
    local commands=(
        "git --version" "curl --version" "jq --version" "just --version" "gcc --version" "g++ --version"
        "make --version" "clang --version" "ld.lld --version" "lldb --version"
        "python3 --version" "pip3 --version" "pipx --version"
        "go version" "rustc --version" "cargo --version" "cargo clippy --version" "rustfmt --version"
        "sccache --version"
        "node --version" "npm --version" "bun --version" "pnpm --version" "yarn --version" "tsc --version"
        "docker --version" "docker buildx version" "docker compose version"
        "kubectl version --client" "helm version --short" "kind version" "minikube version"
        "kustomize version" "yq --version" "zstd --version" "pzstd --version"
        "psql --version" "/usr/lib/postgresql/16/bin/postgres --version" "redis-server --version"
    )
    for command in "${commands[@]}"; do
        echo "== $command"
        $command
    done
}

apt-get update --error-on=any
check_keys
check_tools
