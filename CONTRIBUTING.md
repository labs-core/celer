# Contributing to `celer`

`celer` is licensed under the **GNU General Public License v3.0** ([LICENSE](LICENSE)).

All contributions to this repository require acceptance of the **Contributor License Agreement (Copyright Assignment)** in [CLA.md](CLA.md), under which all copyright and ownership of submitted contributions are assigned exclusively to **Manoel Augusto de Souza Serafim** (Core Labs).

## Pull Request Checklist

1. Confirm acceptance of [CLA.md](CLA.md) in your pull request description.
2. Include `SPDX-License-Identifier: GPL-3.0-only` and `(C) Core Labs` copyright headers on all new source files.
3. Use full, descriptive names for directories, targets, and identifiers.
4. Verify all checks pass with zero warnings before submitting:
   ```sh
   make simulation
   make software
   make documentation
   ```
