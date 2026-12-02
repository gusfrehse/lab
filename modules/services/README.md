# Service modules

This directory contains application-service modules. `nginx.nix` is the web
server and reverse-proxy entry point, including the `coxadoi.do` static site and
the `showletra.coxadoi.do` proxy. `showletra.nix` runs the Showletra API and web
frontend as systemd services from a git checkout.

When adding a service, create a module here and add it to `modules/server.nix`.
The VM imports the same profile as the physical host so the two stay comparable
for testing. Keep secrets out of the Nix store and Git.
