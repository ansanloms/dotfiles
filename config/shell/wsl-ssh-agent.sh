# wsl-env.sh の is-wsl を使うので、wsl-env.sh より後に source する。

# WSL では Windows 側の ssh-agent.exe を使う。
# @see https://github.com/mame/wsl2-ssh-agent
if is-wsl && type wsl2-ssh-agent > /dev/null 2>&1; then
  eval "$(wsl2-ssh-agent)"
fi
