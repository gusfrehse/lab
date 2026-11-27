# Service modules

This directory is reserved for future application-service modules (for example
a media server or password manager). No application services are installed in
the initial configuration.

When adding a service, create a module here and import it only from the hosts
that should run it. Keep secrets out of the Nix store and Git.
