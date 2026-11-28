Dropped, not submitted: waitUntilExit blocks the gpbs launcher until the daemon exits, since upstream gpbs --daemon does not fork (the installed build shows a launcher lingering with --daemon child).
