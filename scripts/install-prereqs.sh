#!/usr/bin/env bash
set -euo pipefail

install_macos() {
  if ! command -v brew >/dev/null 2>&1; then
    if ! command -v curl >/dev/null 2>&1; then
      echo "curl is required to install Homebrew." >&2
      exit 1
    fi
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if [[ -x /opt/homebrew/bin/brew ]]; then
      export PATH="/opt/homebrew/bin:$PATH"
    elif [[ -x /usr/local/bin/brew ]]; then
      export PATH="/usr/local/bin:$PATH"
    fi
  fi

  if ! command -v brew >/dev/null 2>&1; then
    echo "Homebrew was installed but could not be found in PATH. Open a new terminal and rerun this script." >&2
    exit 1
  fi

  brew install git kubectl kind helm terraform
  brew install --cask docker
}

install_linux() {
  if [[ ! -r /etc/os-release ]]; then
    echo "Cannot identify this Linux distribution." >&2
    exit 1
  fi

  . /etc/os-release
  if [[ "${ID:-}" != "ubuntu" && "${ID:-}" != "debian" ]]; then
    echo "Supported Linux distributions: Ubuntu and Debian. Detected: ${ID:-unknown}" >&2
    exit 1
  fi
  if [[ $EUID -eq 0 ]]; then
    echo "Run this script as your regular user with sudo access, not as root." >&2
    exit 1
  fi

  local arch k8s_minor
  arch="$(dpkg --print-architecture)"
  case "$arch" in
    amd64) arch=amd64 ;;
    arm64) arch=arm64 ;;
    *)
      echo "Unsupported CPU architecture: $arch (supported: amd64, arm64)." >&2
      exit 1
      ;;
  esac

  sudo apt-get update
  sudo apt-get install -y ca-certificates curl gnupg
  sudo install -m 0755 -d /etc/apt/keyrings

  curl -fsSL https://download.docker.com/linux/"$ID"/gpg |
    sudo gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
  sudo chmod a+r /etc/apt/keyrings/docker.gpg
  echo "deb [arch=$arch signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/$ID $VERSION_CODENAME stable" |
    sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

  k8s_minor="$(curl -fsSL https://dl.k8s.io/release/stable.txt)"
  k8s_minor="${k8s_minor%.*}"
  curl -fsSL "https://pkgs.k8s.io/core:/stable:/$k8s_minor/deb/Release.key" |
    sudo gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg
  echo "deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/$k8s_minor/deb/ /" |
    sudo tee /etc/apt/sources.list.d/kubernetes.list >/dev/null

  curl -fsSL https://packages.buildkite.com/helm-linux/helm-debian/gpgkey | gpg --dearmor |
    sudo tee /usr/share/keyrings/helm.gpg > /dev/null
  echo "deb [signed-by=/usr/share/keyrings/helm.gpg] https://packages.buildkite.com/helm-linux/helm-debian/any/ any main" |
    sudo tee /etc/apt/sources.list.d/helm-stable-debian.list

  curl -fsSL https://apt.releases.hashicorp.com/gpg |
    sudo gpg --dearmor --yes -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
  echo "deb [arch=$arch signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $VERSION_CODENAME main" |
    sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null

  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin git kubectl helm terraform
  sudo systemctl enable --now docker
  sudo usermod -aG docker "$USER"

  local kind_arch
  case "$(uname -m)" in
    x86_64) kind_arch=amd64 ;;
    aarch64|arm64) kind_arch=arm64 ;;
    *)
      echo "Unsupported CPU architecture for kind: $(uname -m)" >&2
      exit 1
      ;;
  esac
  curl -fsSL "https://kind.sigs.k8s.io/dl/latest/kind-linux-$kind_arch" -o /tmp/kind
  sudo install -m 0755 /tmp/kind /usr/local/bin/kind
  rm -f /tmp/kind
}

case "$(uname -s)" in
  Darwin) install_macos ;;
  Linux) install_linux ;;
  *)
    echo "Unsupported operating system. Use install-prereqs.ps1 on Windows." >&2
    exit 1
    ;;
esac

echo
echo "Prerequisite installation complete."
echo "Start Docker Desktop if you are on macOS. On Linux, log out and back in so docker group membership takes effect."
echo "Run ./scripts/00-prereqs-check.sh to verify the workshop tools."
