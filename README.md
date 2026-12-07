# git ai-commit

Staged değişiklikleri **kendi Mac'inde çalışan** bir modele (Ollama) okutup ekibin
Conventional Commits formatında commit mesajı yazar. Kod dışarı çıkmaz.

## Kurulum (macOS)

```sh
git clone <bu-repo> && cd <bu-repo>
sh install.sh
```

Script şunları yapar:
1. Ollama yoksa Homebrew ile kurar ve servisi başlatır
2. Mac'in RAM'ine göre modeli seçer, onay alıp indirir

   | RAM      | Model             | İndirme |
   |----------|-------------------|---------|
   | 32 GB+   | `qwen3.6:35b-a3b` | ~24 GB  |
   | 24 GB    | `gemma4:26b`      | ~18 GB  |
   | 16 GB    | `gemma4:12b`      | ~8 GB   |
3. `git ai-commit` komutunu `~/.local/bin` (ya da varsa `~/bin`) altına koyar, PATH'e ekler

Modeli kendin seçmek için: `AI_COMMIT_MODEL=gemma4:12b sh install.sh`

## Kullanım

```sh
git add .
git ai-commit          # üret → [y] commit  [e] düzenle  [r] yeniden  [t] düşünerek  [h] ipucu
git ai-commit -c       # panoya kopyala (IntelliJ commit penceresine yapıştır)
git ai-commit -n       # sadece göster
git ai-commit --hint "401 dönen token yenileme bug'ı"
git ai-commit --models # kurulu modeller / seçilen model
```

Mesaj `scripts/check-commit-msg.sh` kurallarına göre doğrulanır; uymazsa model düzeltir.

## Güncelleme

`git pull && sh install.sh` (model kuruluysa tekrar indirmez).

## Kaldırma

```sh
sh uninstall.sh          # komutu, PATH satırını ve ayarları siler; model ve Ollama için sorar
sh uninstall.sh --keep   # model ve Ollama'ya dokunmaz
sh uninstall.sh --all    # sormadan her şeyi siler (modeller ve Ollama dahil)
```

`.zshrc` değiştirilmeden önce `~/.zshrc.bak-ai-commit` olarak yedeklenir.

## Sorunlar

- **"Ollama'ya ulaşılamadı"** → Ollama.app'i aç ya da `brew services start ollama`
- **`git: 'ai-commit' is not a git command`** → yeni terminal aç ya da `source ~/.zshrc`
- **Çok yavaş** → daha küçük model: `git config --global ai-commit.model gemma4:12b`
