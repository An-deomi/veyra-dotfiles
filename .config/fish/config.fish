# PATH setup (deduplicated once here; no need to re-source cachyos-config.fish)
fish_add_path "$HOME/.local/bin" "$HOME/.cargo/bin" "$HOME/.spicetify"

# Format man pages with bat when installed
if type -q bat
    set -gx MANROFFOPT "-c"
    set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
end

if status is-interactive
    # Run fastfetch as greeting
    function fish_greeting
        if type -q fastfetch
            fastfetch
        end
    end

    # Use pyroclear when available
    function clear
        if type -q pyroclear
            pyroclear $argv
        else
            command clear $argv
        end
    end

    # Bang-bang (!! and !$) history helpers
    function __history_previous_command
        switch (commandline -t)
            case "!"
                commandline -t $history[1]
                commandline -f repaint
            case "*"
                commandline -i !
        end
    end

    function __history_previous_command_arguments
        switch (commandline -t)
            case "!"
                commandline -t ""
                commandline -f history-token-search-backward
            case "*"
                commandline -i '$'
        end
    end

    if test "$fish_key_bindings" = fish_vi_key_bindings
        bind -Minsert ! __history_previous_command
        bind -Minsert '$' __history_previous_command_arguments
    else
        bind ! __history_previous_command
        bind '$' __history_previous_command_arguments
    end

    function history
        builtin history --show-time='%F %T ' $argv
    end

    function backup --argument filename
        cp $filename $filename.bak
    end

    function copy
        if test (count $argv) -eq 2; and test -d "$argv[1]"
            set -l from (string trim -r -c / -- "$argv[1]")
            command cp -r -- "$from" "$argv[2]"
        else
            command cp $argv
        end
    end

    # Listing & navigation aliases (use eza when installed)
    if type -q eza
        alias ls='eza -al --color=always --group-directories-first --icons=always'
        alias la='eza -a --color=always --group-directories-first --icons=always'
        alias ll='eza -l --color=always --group-directories-first --icons=always'
        alias lt='eza -aT --color=always --group-directories-first --icons=always'
        alias l.="eza -a | grep -e '^\.'"
    end
    alias ..='cd ..'
    alias ...='cd ../..'
    alias ....='cd ../../..'
    alias .....='cd ../../../..'
    alias ......='cd ../../../../..'

    # Common utilities
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
    alias tarnow='tar -acf '
    alias untar='tar -zxvf '
    alias wget='wget -c '
    alias psmem='ps auxf | sort -nr -k 4'
    alias psmem10='ps auxf | sort -nr -k 4 | head -10'
    alias fixpacman='sudo rm /var/lib/pacman/db.lck'
    if type -q cachyos-rate-mirrors
        alias update='sudo cachyos-rate-mirrors && sudo pacman -Syu'
        alias mirror='sudo cachyos-rate-mirrors'
    else if type -q pacman
        alias update='sudo pacman -Syu'
    end
    if type -q pacman
        function cleanup --description 'Remove orphaned pacman packages'
            set -l orphans (pacman -Qtdq)
            if test (count $orphans) -gt 0
                sudo pacman -Rns $orphans
            else
                echo "No orphaned packages to remove."
            end
        end
    end
    alias jctl='journalctl -p 3 -xb'
    if type -q expac
        alias big="expac -H M '%m\t%n' | sort -h | nl"
        alias rip="expac --timefmt='%Y-%m-%d %T' '%l\t%n %v' | sort | tail -200 | nl"
    end

    # Cache shell init scripts in ~/.cache/fish to avoid spawning binaries on every start
    set -l fish_cache_dir "$HOME/.cache/fish"

    if type -q starship
        set -l starship_bin (command -s starship)
        set -l starship_cache "$fish_cache_dir/starship-init.fish"
        if test ! -f "$starship_cache"; or test "$starship_bin" -nt "$starship_cache"
            mkdir -p "$fish_cache_dir"
            starship init fish --print-full-init >"$starship_cache"
        end
        source "$starship_cache"
    end

    if type -q zoxide
        set -l zoxide_bin (command -s zoxide)
        set -l zoxide_cache "$fish_cache_dir/zoxide-init.fish"
        if test ! -f "$zoxide_cache"; or test "$zoxide_bin" -nt "$zoxide_cache"
            mkdir -p "$fish_cache_dir"
            zoxide init fish >"$zoxide_cache"
        end
        source "$zoxide_cache"
    end
end
