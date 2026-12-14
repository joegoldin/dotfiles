# How hosts share settings

A [host](../modules/hosts/) selects features rather than copying another machine’s configuration. A [user](../modules/users/) can select features too. Each feature is a [Den](https://github.com/denful/den) aspect: the same feature can supply system settings and Home Manager settings without forcing every machine to use it.

`import-tree` loads module files automatically. A path prefixed with `_` holds a helper that another module imports explicitly. That is why Ghostty’s [module](../modules/home/ghostty/default.nix) and [settings](../modules/home/ghostty/_settings.nix) sit together but play different roles.
