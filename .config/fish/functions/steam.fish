function steam --wraps=steam --description 'Launch Steam while filtering repetitive CloudRedirect unload log spam'
    SRT_LOG_TERMINAL=/dev/stderr command steam $argv &| command grep --line-buffered -vE '\[(CloudStorage|ManifestStore|TokenStore)\]'
    return $pipestatus[1]
end
