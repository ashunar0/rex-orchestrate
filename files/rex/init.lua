-- Migrated from Ghostty (~/Library/Application Support/com.mitchellh.ghostty/config)

-- Split panes
rex.bind("cmd+enter", "pane.split", { direction = "down" })
rex.bind("shift+cmd+enter", "pane.split", { direction = "right" })

-- Move focus between panes
rex.bind("cmd+left", "pane.focus", { direction = "left" })
rex.bind("cmd+right", "pane.focus", { direction = "right" })
rex.bind("cmd+up", "pane.focus", { direction = "up" })
rex.bind("cmd+down", "pane.focus", { direction = "down" })
