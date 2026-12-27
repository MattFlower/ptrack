# List the commands
default:
    @just --list

# Put the newest version on GitHub on the mini
deploy:
    @deploy/to-mini

# Show which version is live on the mini, and what isn't yet
status:
    @deploy/to-mini --status
