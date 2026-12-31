git() {
  if [[ "$1" == "wt" && "$2" == "ls" ]]; then
    local dir
    dir=$(command git worktree-select)
    [[ -n "$dir" ]] && cd "$dir"
  else
    command git "$@"
  fi
}

# aws login は fzf で profile を選んで実行する。
aws() {
  if [[ "$1" == "login" && "$2" != "help" ]]; then
    local arg
    for arg in "$@"; do
      if [[ "$arg" == "--profile" || "$arg" == --profile=* ]]; then
        command aws "$@"
        return
      fi
    done
    shift
    command aws-login-select "$@"
  else
    command aws "$@"
  fi
}
