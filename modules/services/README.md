# Service modules

This directory contains application-service modules. `nginx.nix` is the current
baseline web server and reverse-proxy entry point; no application services or
upstreams are configured yet.

When adding a service, create a module here and import it only from the hosts
that should run it. Keep secrets out of the Nix store and Git.
