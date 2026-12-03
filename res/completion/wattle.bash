# Bash completion for wattle
# Install: source this file, or place it in /etc/bash_completion.d/wattle
# or ~/.local/share/bash-completion/completions/wattle

_wattle() {
    local cur prev words cword
    _init_completion || return

    local root_flags="-c --color -C --no-color -p --prefix -v --version -h --help"
    local run_flags="-e --eval -l --lib -i --img -r --repl -s --stdin -d --debug -q --quiet"
    local check_flags="-e --lint-error -w --lint-warn -b --bail -h --help"
    local test_flags="-e --lint-error -w --lint-warn -b --bail --seed -f --file -F --no-file -t --test -T --no-test -h --help"
    local levels="none relaxed normal strict all"

    # The subcommand is the first word after the root options. A word that
    # names no subcommand is the start of an implicit run.
    local i=1 sub="" sub_at=0
    while [[ $i -lt $cword ]]; do
        case "${words[i]}" in
            -p|--prefix) ((i += 2)) ;;
            -h|--help|-v|--version|--prefix=*) ((i++)) ;;
            *) break ;;
        esac
    done
    if [[ $i -lt $cword ]]; then
        case "${words[i]}" in
            a|apps) sub=apps; sub_at=$i ;;
            b|build) sub=build; sub_at=$i ;;
            c|check) sub=check; sub_at=$i ;;
            d|deps) sub=deps; sub_at=$i ;;
            h|help) sub=help; sub_at=$i ;;
            r|run) sub=run; sub_at=$i ;;
            s|serve) sub=serve; sub_at=$i ;;
            t|test) sub=test; sub_at=$i ;;
            *) sub="run"; sub_at=$((i - 1)) ;;
        esac
    fi

    case "$prev" in
        -p|--prefix)
            _filedir -d
            return
            ;;
        -e|--eval)
            if [[ "$sub" == check || "$sub" == test ]]; then
                COMPREPLY=($(compgen -W "$levels" -- "$cur"))
            fi
            return
            ;;
        -w|--lint-warn|--lint-error)
            COMPREPLY=($(compgen -W "$levels" -- "$cur"))
            return
            ;;
        -l|--lib)
            _filedir wattle
            return
            ;;
    esac

    case "$sub" in
        "")
            if [[ "$cur" == -* ]]; then
                COMPREPLY=($(compgen -W "$root_flags $run_flags" -- "$cur"))
            else
                COMPREPLY=($(compgen -W "apps build check deps help run serve test" -- "$cur"))
                _filedir wattle
            fi
            ;;
        build)
            if [[ $((cword - sub_at)) -eq 1 ]]; then
                COMPREPLY=($(compgen -W "exe img lib web" -- "$cur"))
            elif [[ "${words[sub_at + 1]}" == img ]]; then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=($(compgen -W "-l --lib -h --help" -- "$cur"))
                else
                    _filedir wattle
                fi
            else
                case "$prev" in
                    -r|--release) COMPREPLY=($(compgen -W "safe fast small" -- "$cur")) ;;
                    -t|--target) ;;
                    *)
                        if [[ "$cur" == -* && "${words[sub_at + 1]}" == web ]]; then
                            COMPREPLY=($(compgen -W "-r --release -h --help" -- "$cur"))
                        elif [[ "$cur" == -* && "${words[sub_at + 1]}" == exe ]]; then
                            COMPREPLY=($(compgen -W "-r --release -t --target -S --no-strip --no-static -h --help" -- "$cur"))
                        elif [[ "$cur" == -* ]]; then
                            COMPREPLY=($(compgen -W "-r --release -t --target -h --help" -- "$cur"))
                        fi
                        ;;
                esac
            fi
            ;;
        check)
            if [[ "$cur" == -* ]]; then
                COMPREPLY=($(compgen -W "$check_flags" -- "$cur"))
            else
                _filedir wattle
            fi
            ;;
        apps)
            if [[ $((cword - sub_at)) -eq 1 ]]; then
                COMPREPLY=($(compgen -W "install upgrade remove list" -- "$cur"))
            else
                case "${words[sub_at + 1]}" in
                    install) _filedir -d ;;
                    upgrade|remove)
                        COMPREPLY=($(compgen -W "$("${words[0]}" apps list 2>/dev/null)" -- "$cur"))
                        ;;
                esac
            fi
            ;;
        deps)
            if [[ $((cword - sub_at)) -eq 1 ]]; then
                COMPREPLY=($(compgen -W "vendor" -- "$cur"))
            fi
            ;;
        run)
            # Once the script is given, every word after it is its argument.
            local j script=""
            for ((j = sub_at + 1; j < cword; j++)); do
                case "${words[j]}" in
                    -e|--eval|-l|--lib) ((j++)) ;;
                    -*) ;;
                    *) script="${words[j]}"; break ;;
                esac
            done
            if [[ -n "$script" ]]; then
                _filedir
            elif [[ "$cur" == -* ]]; then
                COMPREPLY=($(compgen -W "$run_flags -h --help" -- "$cur"))
            else
                _filedir wattle
            fi
            ;;
        serve)
            if [[ "$cur" == -* ]]; then
                COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
            fi
            ;;
        test)
            if [[ "$cur" == -* ]]; then
                COMPREPLY=($(compgen -W "$test_flags" -- "$cur"))
            fi
            ;;
        help)
            case "$((cword - sub_at)):${words[sub_at + 1]}" in
                1:*) COMPREPLY=($(compgen -W "apps build check deps run serve test" -- "$cur")) ;;
                2:b|2:build) COMPREPLY=($(compgen -W "exe img lib web" -- "$cur")) ;;
                2:a|2:apps) COMPREPLY=($(compgen -W "install upgrade remove list" -- "$cur")) ;;
                2:d|2:deps) COMPREPLY=($(compgen -W "vendor" -- "$cur")) ;;
            esac
            ;;
    esac
}

complete -F _wattle wattle
