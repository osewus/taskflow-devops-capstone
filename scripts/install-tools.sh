
#!/usr/bin/env bash

set -euo pipefail

source /etc/os-release

if [[ "$ID" != "ubuntu" || "$VERSION_ID" != "24.04" || "$(uname -m)" != "x86_64" ]]; then
    echo "This installer targets Ubuntu 24.04 AMD64."
    exit 1
fi

TEMP_DIR=$(mktemp -d)
trap 'rm -rf "$TEMP_DIR"' EXIT

has_command() {
    command -v "$1" >/dev/null 2>&1
}

install_packages() {
    local missing=()

    for package in "$@"; do
        if [[ "$(dpkg-query -W -f='${Status}' "$package" 2>/dev/null || true)" != "install ok installed" ]]; then
            missing+=("$package")
        fi
    done

    if (( ${#missing[@]} > 0 )); then
        sudo apt-get update
        sudo apt-get install -y "${missing[@]}"
    fi
}

echo "========== BASIC TOOLS =========="

install_packages \
    git gh curl wget unzip jq make \
    ca-certificates gnupg xz-utils \
    postgresql-client-16

echo "========== DOCKER =========="

if has_command docker; then
    echo "Docker already installed. Skipping."
else
    if [[ -n "${WSL_DISTRO_NAME:-}" ]]; then
        echo "Enable Docker Desktop WSL integration first."
        exit 1
    fi

    sudo install -m 0755 -d /etc/apt/keyrings

    sudo curl -fsSL \
        https://download.docker.com/linux/ubuntu/gpg \
        -o /etc/apt/keyrings/docker.asc

    sudo chmod a+r /etc/apt/keyrings/docker.asc

    echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu noble stable" |
        sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

    install_packages \
        docker-ce docker-ce-cli containerd.io \
        docker-buildx-plugin docker-compose-plugin

    sudo systemctl enable --now docker

    echo "Configure authorised Docker access before using the daemon as a regular user."
fi

docker compose version

echo "========== NODE.JS =========="

if has_command node && has_command npm; then
    echo "Node.js and npm already installed. Skipping."
else
    NODE_VERSION=v22.24.0
    NODE_ARCHIVE="node-${NODE_VERSION}-linux-x64.tar.xz"

    curl -fsSL \
        "https://nodejs.org/dist/${NODE_VERSION}/${NODE_ARCHIVE}" \
        -o "$TEMP_DIR/$NODE_ARCHIVE"

    curl -fsSL \
        "https://nodejs.org/dist/${NODE_VERSION}/SHASUMS256.txt" \
        -o "$TEMP_DIR/SHASUMS256.txt"

    (
        cd "$TEMP_DIR"
        grep "  ${NODE_ARCHIVE}$" SHASUMS256.txt | sha256sum --check
    )

    sudo tar -xJf "$TEMP_DIR/$NODE_ARCHIVE" \
        -C /usr/local --strip-components=1
fi

echo "========== K3D =========="

if has_command k3d; then
    echo "k3d already installed. Skipping."
else
    curl -fsSL \
        https://raw.githubusercontent.com/k3d-io/k3d/v5.9.0/install.sh \
        -o "$TEMP_DIR/install-k3d.sh"

    TAG=v5.9.0 bash "$TEMP_DIR/install-k3d.sh"
fi

echo "========== KUBECTL =========="

if has_command kubectl; then
    echo "kubectl already installed. Skipping."
else
    KUBECTL_VERSION=v1.35.5
    KUBECTL_URL="https://dl.k8s.io/release/${KUBECTL_VERSION}/bin/linux/amd64"

    curl -fsSL "$KUBECTL_URL/kubectl" \
        -o "$TEMP_DIR/kubectl"

    curl -fsSL "$KUBECTL_URL/kubectl.sha256" \
        -o "$TEMP_DIR/kubectl.sha256"

    (
        cd "$TEMP_DIR"
        echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check
    )

    sudo install -m 0755 "$TEMP_DIR/kubectl" /usr/local/bin/kubectl
fi

echo "========== HELM =========="

if has_command helm; then
    echo "Helm already installed. Skipping."
else
    HELM_VERSION=v4.3.2
    HELM_ARCHIVE="helm-${HELM_VERSION}-linux-amd64.tar.gz"

    curl -fsSL "https://get.helm.sh/$HELM_ARCHIVE" \
        -o "$TEMP_DIR/$HELM_ARCHIVE"

    curl -fsSL "https://get.helm.sh/$HELM_ARCHIVE.sha256sum" \
        -o "$TEMP_DIR/helm.sha256sum"

    (
        cd "$TEMP_DIR"
        sha256sum --check helm.sha256sum
    )

    tar -xzf "$TEMP_DIR/$HELM_ARCHIVE" -C "$TEMP_DIR"

    sudo install -m 0755 \
        "$TEMP_DIR/linux-amd64/helm" /usr/local/bin/helm
fi

echo "========== KUSTOMIZE =========="

if has_command kustomize; then
    echo "Kustomize already installed. Skipping."
else
    curl -fsSL \
        https://raw.githubusercontent.com/kubernetes-sigs/kustomize/master/hack/install_kustomize.sh \
        -o "$TEMP_DIR/install-kustomize.sh"

    bash "$TEMP_DIR/install-kustomize.sh" 5.8.3 "$TEMP_DIR"

    sudo install -m 0755 \
        "$TEMP_DIR/kustomize" /usr/local/bin/kustomize
fi

echo "========== TERRAFORM =========="

if has_command terraform; then
    echo "Terraform already installed. Skipping."
else
    sudo install -m 0755 -d /etc/apt/keyrings

    curl -fsSL https://apt.releases.hashicorp.com/gpg |
        gpg --dearmor |
        sudo tee /etc/apt/keyrings/hashicorp.gpg >/dev/null

    echo "deb [arch=amd64 signed-by=/etc/apt/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com noble main" |
        sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null

    install_packages terraform
fi

echo "========== TFLINT =========="

if has_command tflint; then
    echo "TFLint already installed. Skipping."
else
    TFLINT_VERSION=$(curl -fsSL \
        https://api.github.com/repos/terraform-linters/tflint/releases/latest |
        jq -er '.tag_name')

    TFLINT_URL="https://github.com/terraform-linters/tflint/releases/download/$TFLINT_VERSION"

    curl -fsSL "$TFLINT_URL/tflint_linux_amd64.zip" \
        -o "$TEMP_DIR/tflint_linux_amd64.zip"

    curl -fsSL "$TFLINT_URL/checksums.txt" \
        -o "$TEMP_DIR/tflint-checksums.txt"

    (
        cd "$TEMP_DIR"
        grep 'tflint_linux_amd64.zip$' tflint-checksums.txt |
            sha256sum --check
    )

    unzip -q "$TEMP_DIR/tflint_linux_amd64.zip" -d "$TEMP_DIR"

    sudo install -m 0755 "$TEMP_DIR/tflint" /usr/local/bin/tflint
fi

echo "========== TRIVY =========="

if has_command trivy; then
    echo "Trivy already installed. Skipping."
else
    curl -fsSL \
        https://aquasecurity.github.io/trivy-repo/deb/public.key |
        gpg --dearmor |
        sudo tee /usr/share/keyrings/trivy.gpg >/dev/null

    echo "deb [signed-by=/usr/share/keyrings/trivy.gpg] https://aquasecurity.github.io/trivy-repo/deb generic main" |
        sudo tee /etc/apt/sources.list.d/trivy.list >/dev/null

    install_packages trivy
fi

echo "========== FINAL VALIDATION =========="

git --version
gh --version
docker --version
docker compose version
node --version
npm --version
psql --version
k3d version
kubectl version --client
helm version --short
kustomize version
terraform version
tflint --version
trivy --version

echo "All required tools are installed."

