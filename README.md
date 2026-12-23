# OneClient-nix

Nix flake for [OneClient](https://polyfrost.org/projects/oneclient), the Minecraft launcher from Polyfrost's
[OneLauncher](https://github.com/Polyfrost/OneLauncher) monorepo. Repackages the official AppImage for x86_64-linux.

This flake is unofficial and not affiliated with Polyfrost. Report problems with the package here, not upstream.
I maintain it for my own machines. It may lag behind releases or stop being updated, and there is no support guarantee.

The packaging was written by AI.

## Usage

Run it once:

```sh
nix run github:endxrpxl/OneClient-nix
```

Install on NixOS:

In your flake inputs add:

```nix
oneclient = {
  url = "github:endxrpxl/OneClient-nix";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

And in your systemPackages:

```nix
inputs.oneclient.packages.${pkgs.stdenv.hostPlatform.system}.default
```

## What the wrapper does

- Puts JDK 25, 21, 17 and 8 from nixpkgs on `PATH`, where OneClient's Java scan finds them.
  The JDKs it would download itself do not run on NixOS, so `ONECLIENT_DISABLE_JAVA_AUTOINSTALL=1` is set.
  If you download one anyway, it needs `programs.nix-ld.enable`; the wrapper supplies the X libraries AWT loads.
- Puts the libraries Minecraft and LWJGL load (OpenAL, PulseAudio, GLFW, X11, Wayland, udev, Vulkan)
  on `LD_LIBRARY_PATH`, plus `xrandr` and `lspci` on `PATH`. This is the same set nixpkgs' prismlauncher uses.
- Sets `ONECLIENT_LAUNCHER_EXE` to the wrapper, so the `oneclient://` handler and instance shortcuts
  that OneClient writes to `~/.local/share/applications` keep this environment.
  Shortcuts point at a store path, so recreate them after an upgrade and garbage collection.
- Sets `ONECLIENT_DISABLE_AUTOUPDATE=1`. The app still shows a toast when a new release exists.
- Sets `ONECLIENT_SETTING_CRASH_REPORTING=false`, which turns off crash reporting regardless of the in-app setting.

Pick different JDKs:

```nix
inputs.oneclient.packages.${pkgs.stdenv.hostPlatform.system}.default.override { jdks = [ pkgs.jdk21 pkgs.jdk25 ]; }
```

## Updating

The `update` workflow runs nix-update weekly and opens a PR. By hand:

```sh
nix run nixpkgs#nix-update -- --flake oneclient --version-regex 'oneclient-(.*)'
```

This bumps the version and the AppImage hash in `package.nix`; nothing is compiled.
