---
paths:
  - ".github/cross/**"
  - ".github/workflows/mac_cross.yml"
---

# The macOS build on Linux

`mac_cross.yml` builds and signs the macOS app on `ubuntu-24.04-arm`. Only the icons need a macOS machine, and `mac_icons.sh` runs there when they change. An x64 machine takes several times as long.

- `apple.py` downloads the SDK from Apple in every run. Never put it, or Apple's runtime libraries, into a cache or an artifact: the repository is public.
- Apple removes old SDKs from its catalog. When the download fails, pin a newer one in `apple.py`.
- Clang comes from swift.org and stays on the major version of the Clang in Xcode. Its own LLD refuses to link for macOS, so LLD comes from LLVM.
- With `--icf=safe_thunks` the app ends right after it starts. `--icf=safe` together with `-dead_strip` works. Start the app on macOS after any change to the linker options, because a wrong one still links and passes the signature check.
- `rcodesign` signs nested programs again when it signs the app. The widget helper's identifier, entitlements and flags therefore belong in the one call in `finish.sh`, each with the helper's path before the value.
- `libraries.sh` cuts the macOS libraries down from 8 GB to under 1 GB. When the build reads something new from them, add its folder there.
- In a part, `ci_parts.py` drops the libraries and programs that CMake lets every object wait for. Otherwise each machine compiles all shared libraries again.
- Running all jobs of a finished run again starts without its compiler cache, because GitHub hides the artifacts of the earlier attempt.
