#!/bin/sh
# git ai-commit kaldırma script'i
#
#   sh uninstall.sh          # komutu ve ayarları kaldırır; model ve Ollama için sorar
#   sh uninstall.sh --all    # sormadan her şeyi kaldırır (modeller + Ollama dahil)
#   sh uninstall.sh --keep   # sadece komutu ve ayarları kaldırır, model/Ollama'ya dokunmaz
set -e

MODE="ask"
case "$1" in --all|-a) MODE="all" ;; --keep|-k) MODE="keep" ;; esac

say()  { printf '\033[1;34m▸\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m✔\033[0m %s\n' "$*"; }
skip() { printf '\033[2m- %s\033[0m\n' "$*"; }
ask()  { # $1 soru; "evet" ise 0 döner. Varsayılan: hayır
  case "$MODE" in all) return 0 ;; keep) return 1 ;; esac
  printf '%s [e/H] ' "$1"
  { read -r REPLY < /dev/tty; } 2>/dev/null || REPLY=""
  case "$REPLY" in [eEyY]*) return 0 ;; *) return 1 ;; esac
}

# --- 1. Komut -------------------------------------------------------------------
FOUND=""
for f in "$HOME/bin/git-ai-commit" "$HOME/.local/bin/git-ai-commit"; do
  if [ -f "$f" ]; then rm -f "$f"; ok "Silindi: $f"; FOUND=1; fi
done
[ -n "$FOUND" ] || skip "git-ai-commit komutu bulunamadı"

# --- 2. install.sh'in eklediği PATH satırı ----------------------------------------
for rc in "$HOME/.zshrc" "$HOME/.bash_profile"; do
  [ -f "$rc" ] || continue
  if grep -q '^# git ai-commit$' "$rc"; then
    cp "$rc" "$rc.bak-ai-commit"
    # "# git ai-commit" satırını, hemen sonraki export satırını ve öncesindeki boş satırı sil
    awk '
      /^# git ai-commit$/ { skip=1; if (blank) blank=0; next }
      skip && /^export PATH=/ { skip=0; next }
      { skip=0
        if (blank) print ""
        if ($0 == "") { blank=1; next }
        blank=0; print }
      END { if (blank) print "" }
    ' "$rc.bak-ai-commit" > "$rc"
    ok "PATH satırı kaldırıldı: $rc  (yedek: $rc.bak-ai-commit)"
  fi
done

# --- 3. git ayarları --------------------------------------------------------------
MODEL=$(git config --global --get ai-commit.model 2>/dev/null || true)
git config --global --remove-section ai-commit 2>/dev/null && ok "git config ai-commit.* ayarları silindi" \
  || skip "git config'te ai-commit ayarı yok"

# --- 4. Model ---------------------------------------------------------------------
if command -v ollama >/dev/null 2>&1 && [ -n "$MODEL" ] \
   && ollama list 2>/dev/null | awk 'NR>1 {print $1}' | grep -qx "$MODEL"; then
  SIZE=$(ollama list 2>/dev/null | awk -v m="$MODEL" '$1==m {print $3, $4}')
  if ask "Model '$MODEL' ($SIZE) silinsin mi?"; then
    ollama rm "$MODEL" >/dev/null && ok "Model silindi: $MODEL"
  else
    skip "Model bırakıldı: $MODEL  (sonra: ollama rm $MODEL)"
  fi
fi

# --- 5. Ollama --------------------------------------------------------------------
if command -v ollama >/dev/null 2>&1; then
  REST=$(ollama list 2>/dev/null | awk 'NR>1 {print $1}' | tr '\n' ' ')
  [ -n "$REST" ] && say "Ollama'da kalan modeller: $REST"
  if ask "Ollama tamamen kaldırılsın mı? (başka araçlar da kullanıyor olabilir)"; then
    if command -v brew >/dev/null 2>&1 && brew list ollama >/dev/null 2>&1; then
      brew services stop ollama >/dev/null 2>&1 || true
      brew uninstall ollama && ok "Ollama kaldırıldı (Homebrew)"
    elif [ -d "/Applications/Ollama.app" ]; then
      osascript -e 'quit app "Ollama"' 2>/dev/null || true
      say "Ollama.app Homebrew ile kurulmamış: Uygulamalar klasöründen Çöp'e taşı."
    fi
    if [ -d "$HOME/.ollama" ] && ask "İndirilmiş tüm modeller (~/.ollama) silinsin mi?"; then
      rm -rf "$HOME/.ollama" && ok "~/.ollama silindi"
    fi
  else
    skip "Ollama bırakıldı"
  fi
fi

echo
ok "git ai-commit kaldırıldı. Yeni bir terminal açınca PATH değişikliği geçerli olur."
exit 0
