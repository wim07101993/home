# Tofu

Each directory in `environments` is one environment, with its own root and its own state. Run `tofu` there. The
services themselves are building blocks in `modules`.

| Environment                 | Servers                                        | What                                                                       |
|-----------------------------|------------------------------------------------|----------------------------------------------------------------------------|
| `environments/production`   | `bumba.tf`, `mindy.tf`, `plop.tf`, `samson.tf` | everything in daily use, on `*.wvl.app`                                    |
| `environments/test-nextgen` | plop, all files                                | Zitadel nextgen with test copies of some apps, on `*.nextgen.test.wvl.app` |

`modules/services` holds one module per service, `modules/zitadel` production's Zitadel, `modules/hetzner` the Hetzner
network and Storage Box.
