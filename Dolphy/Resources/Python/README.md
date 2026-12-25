# Dolphy Python Runtime

Dolphy embeds CPython 3.13.18 using BeeWare Python-Apple-support `3.13-b20`.
The XCFramework is downloaded by `Scripts/prepare_python_ios.sh` during the
macOS GitHub Actions build; it is not checked into this source archive.

## Python plugins

Place `.py` files in `Documents/PythonPlugins` using the iOS Files app or an
in-app file import flow. Bundled examples live in `app/plugins`.

A plugin is regular Python source. It may define `main()` and may use the
bundled pure-Python packages listed in `PACKAGES.json`.

## Package providers

- **Dolphy Bundled Packages**: packages included in the signed app; works offline.
- **PyPI Metadata**: package metadata/discovery only. It does not install desktop
  wheels on iOS.
- **Mobile Forge iOS Wheels**: build-time provider for native extensions that
  have been compiled specifically for iOS and packaged as App Store-compliant
  frameworks. It is disabled until a verified iOS wheel is available.

Arbitrary `pip install` at runtime is intentionally not supported. iOS binary
extensions must be built for iOS and packaged as frameworks; macOS/Linux wheels
cannot be loaded by an iPhone. Network, raw sockets, subprocesses, and hardware
APIs remain subject to iOS sandbox and entitlement restrictions.
