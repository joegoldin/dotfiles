# Build a host change before switching

Use this on a configured host with access to the private flake inputs. From the checkout, run `just build`. If evaluation or the build fails, leave the running generation alone and fix the reported error.

When you are ready to activate the change on this machine, run `just switch`. On NixOS, use `just boot` instead if the change should take effect on the next boot.

Do not use a `build-to-*` recipe for a dry run: those recipes switch the remote host. See the [command reference](configuration-reference.md) for update and audit behavior.
