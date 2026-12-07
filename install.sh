#!/bin/sh
# git ai-commit kurulum script'i (macOS, Apple Silicon / Intel)
#
# İki şekilde çalışır:
#   1) Repo klonlandıysa:          sh install.sh
#   2) Tek komutla (repo URL'i):   curl -fsSL <RAW_URL>/install.sh | sh
#
# Ayarlanabilir:
#   AI_COMMIT_MODEL=gemma4:12b sh install.sh   # modeli kendin seç
#   SKIP_MODEL=1 sh install.sh                 # model indirme adımını atla
set -e

# Tek komutla kurulumda git-ai-commit buradan indirilir. Kendi reponuza göre değiştirin.
BASE_URL="${AI_COMMIT_BASE_URL:-https://gitlab.example.com/team/dev-tools/-/raw/main/git-ai-commit}"

BIN_DIR="$HOME/.local/bin"
[ -d "$HOME/bin" ] && BIN_DIR="$HOME/bin"
OLLAMA_URL="http://localhost:11434"

say()  { printf '\033[1;34m▸\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m✔\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!\033[0m %s\n' "$*"; }
fail() { printf '\033[1;31m✖\033[0m %s\n' "$*" >&2; exit 1; }
ask()  { # curl | sh ile çalışırken stdin script'in kendisidir, cevabı terminalden oku
  printf '%s ' "$1"
  { read -r REPLY < /dev/tty; } 2>/dev/null || REPLY=""
}

# --- 1. Ön koşullar -----------------------------------------------------------
command -v git >/dev/null || fail "git yok. Kur:  xcode-select --install"
command -v python3 >/dev/null || fail "python3 yok. Kur:  xcode-select --install"
command -v curl >/dev/null || fail "curl yok."

# --- 2. Ollama ----------------------------------------------------------------
if ! command -v ollama >/dev/null 2>&1; then
  if command -v brew >/dev/null 2>&1; then
    say "Ollama kuruluyor (Homebrew)…"
    brew install ollama
  else
    fail "Ollama yok ve Homebrew da yok. https://ollama.com/download adresinden Ollama'yı kurup bu script'i tekrar çalıştır."
  fi
fi
ok "Ollama: $(ollama --version 2>/dev/null | tail -1)"

if ! curl -fs "$OLLAMA_URL/api/tags" >/dev/null 2>&1; then
  say "Ollama servisi başlatılıyor…"
  if [ -d "/Applications/Ollama.app" ]; then
    open -a Ollama
  elif command -v brew >/dev/null 2>&1 && brew list ollama >/dev/null 2>&1; then
    brew services start ollama >/dev/null
  else
    nohup ollama serve >/dev/null 2>&1 &
  fi
  i=0
  until curl -fs "$OLLAMA_URL/api/tags" >/dev/null 2>&1; do
    i=$((i + 1)); [ "$i" -gt 30 ] && fail "Ollama servisi başlamadı. Ollama.app'i elle açıp tekrar dene."
    sleep 1
  done
fi
ok "Ollama servisi çalışıyor"

# --- 3. Model -----------------------------------------------------------------
RAM_GB=$(( $(sysctl -n hw.memsize 2>/dev/null || echo 17179869184) / 1073741824 ))
if [ -n "$AI_COMMIT_MODEL" ]; then
  MODEL="$AI_COMMIT_MODEL"
elif [ "$RAM_GB" -ge 32 ]; then MODEL="qwen3.6:35b-a3b"; SIZE="~24 GB"
elif [ "$RAM_GB" -ge 24 ]; then MODEL="gemma4:26b";      SIZE="~18 GB"
elif [ "$RAM_GB" -ge 16 ]; then MODEL="gemma4:12b";      SIZE="~8 GB"
else                            MODEL="qwen3.5:4b";      SIZE="~3 GB"
fi

if [ -z "$SKIP_MODEL" ]; then
  if ollama list 2>/dev/null | awk 'NR>1 {print $1}' | grep -qx "$MODEL"; then
    ok "Model zaten kurulu: $MODEL"
  else
    say "Bu Mac'te ${RAM_GB} GB RAM var → önerilen model: $MODEL ${SIZE:+($SIZE indirilecek)}"
    ask "İndirilsin mi? [E/h]"
    case "$REPLY" in
      [hHnN]*) warn "Model indirilmedi. Sonra:  ollama pull $MODEL" ;;
      *) ollama pull "$MODEL" ;;
    esac
  fi
  git config --global ai-commit.model "$MODEL"
fi

# --- 4. git-ai-commit komutu ----------------------------------------------------
mkdir -p "$BIN_DIR"
SCRIPT_DIR=""
case "$0" in */*) SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd) ;; esac
if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/git-ai-commit" ]; then
  cp "$SCRIPT_DIR/git-ai-commit" "$BIN_DIR/git-ai-commit"
elif [ -f "./git-ai-commit" ]; then
  cp "./git-ai-commit" "$BIN_DIR/git-ai-commit"
else
  say "git-ai-commit indiriliyor…"
  curl -fsSL "$BASE_URL" -o "$BIN_DIR/git-ai-commit" \
    || fail "İndirilemedi: $BASE_URL  (AI_COMMIT_BASE_URL ile doğru adresi ver)"
fi
chmod +x "$BIN_DIR/git-ai-commit"
xattr -d com.apple.quarantine "$BIN_DIR/git-ai-commit" 2>/dev/null || true
ok "Kuruldu: $BIN_DIR/git-ai-commit"

# --- 5. PATH ------------------------------------------------------------------
case ":$PATH:" in
  *":$BIN_DIR:"*) ;;
  *)
    RC="$HOME/.zshrc"; [ "${SHELL##*/}" = "bash" ] && RC="$HOME/.bash_profile"
    if ! grep -qs "$BIN_DIR" "$RC"; then
      printf '\n# git ai-commit\nexport PATH="%s:$PATH"\n' "$BIN_DIR" >> "$RC"
      ok "PATH'e eklendi ($RC)"
    fi
    NEED_RELOAD=1
    ;;
esac

echo
ok "Hazır! Kullanım:"
echo "    git add ."
echo "    git ai-commit"
[ -n "$NEED_RELOAD" ] && warn "Önce yeni bir terminal aç (ya da: source ~/.zshrc)"
exit 0
