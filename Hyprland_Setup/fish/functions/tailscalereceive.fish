function tailscalereceive --description 'Move files sent to this PC over Tailscale into ~/Downloads'
    # The Tailscale menu's "tailscale file get" footer, for Plasma and any terminal.
    # rename: a file whose name is taken gets a number, instead of staying in the inbox.
    mkdir -p ~/Downloads
    tailscale file get --conflict=rename --verbose $argv ~/Downloads
end
