function cbonsai --wraps=cbonsai --description 'Run cbonsai using Veyra live wallpaper accent colors'
    for arg in $argv
        if test "$arg" = "-k" -o "$arg" = "--color"; or string match -qr '^(-k|--color=)' -- "$arg"
            command cbonsai $argv
            return $status
        end
    end
    command cbonsai -k 74,244,179,7 $argv
end
