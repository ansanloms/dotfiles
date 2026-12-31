[windows]
set shell := ["pwsh", "-NoLogo", "-NoProfileLoadTime", "-Command"]

# 一覧。
list:
    @just --list

# pull せずに dotfiles を適用する。引数は chezmoi apply へ渡す (例: --force で上書き確認を省く)。
[linux]
upgrade *flags:
    chezmoi apply {{ flags }}
    @# USER が未設定の環境 (Docker の既定等) では home-manager が unbound variable で落ちるので補う。
    export USER="${USER:-$(id -un)}" && home-manager switch --flake "{{ justfile_directory() }}#$USER" --impure
    just sync-skills

[linux]
sync-skills:
    agent-skills-sync
    AGENT_SKILLS_DEST="$HOME/.agents/skills" agent-skills-sync

# nix の 14 日より古い世代と、Docker の 14 日より古い未使用リソースを消す。最後に確認のうえ、未使用の Docker ボリュームを名前付きも含めて期間に関係なく消す。
[linux]
gc: && _gc-volumes
    nix-collect-garbage --delete-older-than 14d
    docker system prune -a -f --filter until=336h

[confirm('未使用の Docker ボリュームを、名前付きも含めてすべて消すか? [y/N]')]
[linux]
_gc-volumes:
    docker volume prune -a -f

# pull せずに dotfiles を適用する。引数は chezmoi apply へ渡す (例: --force で上書き確認を省く)。
[windows]
upgrade *flags:
    chezmoi apply {{ flags }}
