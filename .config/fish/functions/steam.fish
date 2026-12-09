function steam --wraps=steam --description 'Launch Steam while filtering repetitive CloudRedirect unload log spam'
    SRT_LOG_TERMINAL=/dev/stderr command steam $argv 2>&1 | grep --line-buffered -vE '^\[[0-9:]+\]\[INFO\] \[(CloudStorage|ManifestStore|TokenStore)\]'
    return $pipestatus[1]
end
