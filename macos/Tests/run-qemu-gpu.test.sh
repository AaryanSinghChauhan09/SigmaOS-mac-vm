#!/bin/bash
#
# Contract test for run-qemu-gpu.sh: a fake app bundle with shimmed QEMU,
# helper and zstd, driven mostly through the dry-run path. Checks the UEFI
# boot, the host-settings credential, the integration package offer, storage
# layout, resets, disposable VMs, input validation and the progress lines the
# app reads. Runs no VM.

set -euo pipefail
# An unexpected failure (such as a launch whose error output is captured)
# would otherwise end the test without a word.
trap 'printf "run-qemu-gpu.test: unexpected failure at line %s\n" "$LINENO" >&2' ERR

test_dir=$(cd "$(dirname "$0")" && pwd -P)
macos_dir=$(cd "$test_dir/.." && pwd -P)

fail() {
  printf 'run-qemu-gpu.test: %s\n' "$*" >&2
  exit 1
}

assert_contains() {
  [[ $1 == *"$2"* ]] || fail "expected output to contain [$2], got [$1]"
}

assert_not_contains() {
  [[ $1 != *"$2"* ]] || fail "expected output not to contain [$2]"
}

test_root=$(mktemp -d '/private/tmp/sigmaos-qemu-test.XXXXXX')
stale_runs=()
trap '/bin/rm -rf "$test_root" ${stale_runs[@]+"${stale_runs[@]}"}' EXIT HUP INT TERM

app="$test_root/Try SigmaOS.app"
resources="$app/Contents/Resources"
shims="$test_root/bin"
mkdir -p "$app/Contents/MacOS" "$resources/guest" "$resources/guest-packages" "$resources/firmware" \
  "$resources/runtime/bin" "$resources/scripts" "$shims"
cp "$macos_dir/run-qemu-gpu.sh" "$macos_dir/qemu-port-forwarding.sh" "$macos_dir/qemu-networking.sh" \
  "$macos_dir/network-identity.py" "$resources/scripts/"
chmod 755 "$resources/scripts/run-qemu-gpu.sh"

cat >"$app/Contents/MacOS/sigmaos-vm-helper" <<'SH'
#!/bin/bash
case $1 in
  --host-keyboard-geometry) echo "${FAKE_KEYBOARD-jis}" ;;
  --host-caps-lock-input) printf '%s\n' "${FAKE_CAPS_LOCK_INPUT-}" ;;
  --host-display-cutouts) printf '%s\n' "${FAKE_DISPLAY_CUTOUTS-3024x1964:64,2048x1330:44}" ;;
  --host-display-layout) printf '%s\n' "${FAKE_DISPLAY_LAYOUT-Virtual-1:0x0}" ;;
  --host-display-panel) printf '%s\n' "${FAKE_DISPLAY_PANEL-Virtual-1}" ;;
  --host-display-pixels) printf '%s\n' "${FAKE_DISPLAY_PIXELS-3024x1964}" ;;
  --host-timezone) echo America/Sao_Paulo ;;
  --sparsify) exit 0 ;;
  *) exit 1 ;;
esac
SH
# The fake QEMU carries the project's patch markers, answers -device help and
# records every other invocation. It never starts: a real launch fails with
# "QEMU exited before it was ready" after the storage work is done.
write_qemu() { # extra-markers...
  cat >"$resources/runtime/bin/Try SigmaOS" <<SH
#!/bin/bash
# TrySigmaOS.icns SIGMAOS_SDL_AUDIO_CONTROL_DIRECTORY guest_owner_uid $*
if [[ "\$*" == "-device help" ]]; then
  for device in hda-micro intel-hda virtconsole virtserialport virtio-balloon-pci virtio-9p-pci \\
    virtio-blk-pci virtio-gpu-gl-pci virtio-keyboard-pci virtio-net-pci virtio-rng-pci \\
    virtio-serial-pci virtio-tablet-pci virtio-pinch-pci qemu-xhci usb-kbd usb-host; do
    printf 'name "%s", bus PCI\n' "\$device"
  done
  exit 0
fi
# The nested-virtualization probe fails, as on M1/M2 Macs.
[[ "\$*" == *"-qmp stdio"* ]] && exit 1
printf '%s\n' "\$*" "TRYSIGMAOS_DISPLAY_LAYOUT=\${TRYSIGMAOS_DISPLAY_LAYOUT-unset}" >>"$test_root/qemu-invocations"
printf '%s -> %s\n' "\$0" "\$(readlink "\$0")" >>"$test_root/qemu-executables"
info="\$(dirname "\$0")/../Info.plist"
if [[ -f \$info ]]; then
  for key in CFBundleExecutable CFBundleName CFBundleDisplayName CFBundlePackageType; do
    printf '%s=%s\n' "\$key" "\$(/usr/bin/plutil -extract "\$key" raw -o - "\$info")" >>"$test_root/qemu-executables"
  done
fi
exit 1
SH
  chmod 755 "$resources/runtime/bin/Try SigmaOS"
}
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'
# The fake factory is stored uncompressed; "decompressing" copies it.
cat >"$resources/runtime/bin/zstd" <<'SH'
#!/bin/bash
while (($#)); do
  case $1 in
    -o) out=$2; shift 2 ;;
    -*) shift ;;
    *) in=$1; shift ;;
  esac
done
if [[ -n ${FAKE_ZSTD_FAIL:-} ]]; then
  printf 'partial' >"$out"
  exit 1
fi
if [[ -n ${FAKE_ZSTD_HALFWAY:-} ]]; then
  head -c $(($(stat -f %z "$in") / 2)) "$in" >"$out"
  sleep 1
fi
cp "$in" "$out"
SH
printf '#!/bin/sh\nexit 0\n' >"$shims/codesign"
# The launcher sizes the VM from the host. Report a 10-core, 16 GiB Mac, so
# the result does not depend on the machine running the test (GitHub's
# Apple Silicon runners have three CPUs, below the guest's minimum of four).
cat >"$shims/sysctl" <<'SH'
#!/bin/bash
case $* in
  "-n hw.logicalcpu") echo 10 ;;
  "-n hw.memsize") echo 17179869184 ;;
  *) exec /usr/sbin/sysctl "$@" ;;
esac
SH
chmod 755 "$app/Contents/MacOS/sigmaos-vm-helper" "$resources/runtime/bin/zstd" "$shims/codesign" "$shims/sysctl"

dd if=/dev/zero of="$resources/guest/sigmaos-aarch64-edge.img.zst" bs=1048576 count=4 2>/dev/null
sha=$(shasum -a 256 "$resources/guest/sigmaos-aarch64-edge.img.zst" | cut -d' ' -f1)
cat >"$resources/guest/factory.json" <<JSON
{"format":1,"kind":"upstream-shell-factory","boot":"uefi-limine",
 "disk":{"path":"sigmaos-aarch64-edge.img","bytes":4194304,"sha256":"$sha"},
 "compressed":{"path":"sigmaos-aarch64-edge.img.zst","sha256":"$sha"}}
JSON
printf 'firmware' >"$resources/firmware/edk2-aarch64-code.fd"
printf 'package' >"$resources/guest-packages/try-sigmaos-0.2.0-1-aarch64.pkg.tar.zst"

state="$test_root/state"
launch_env=()
launch() { # args...
  env PATH="$shims:$PATH" SIGMAOS_QEMU_GPU_STATE_ROOT="$state" SIGMAOS_QEMU_GPU_DRY_RUN=1 \
    SIGMAOS_QEMU_GPU_CPUS=4 SIGMAOS_QEMU_GPU_MEMORY_MIB=2048 ${launch_env[@]+"${launch_env[@]}"} \
    "$resources/scripts/run-qemu-gpu.sh" "$@" 2>&1 | LC_ALL=C sed 's/\\//g'
  return "${PIPESTATUS[0]}"
}
qemu_ran() {
  [[ -s $test_root/qemu-invocations ]]
}

# Inspect-only reports the factory identity and size for build-app.sh.
record=$(env SIGMAOS_QEMU_GPU_INSPECT_ONLY=1 "$resources/scripts/run-qemu-gpu.sh")
[[ $record == "$sha"$'\t'4194304 ]] || fail "unexpected inspect record: $record"

# --- a first persistent launch creates the VM from the factory -----------------
launch_env=(SIGMAOS_QEMU_GPU_PORT_FORWARDS=tcp:2222:22 SIGMAOS_QEMU_GPU_LOCALE=ja_JP.UTF-8 SIGMAOS_QEMU_GPU_DISK_GIB=1)
output=$(launch)
assert_contains "$output" "[qemu-gpu] Launch phase: checking"
assert_contains "$output" "[qemu-gpu] Launch phase: verifying"
assert_contains "$output" "[qemu-gpu] Launch phase: preparing"
assert_contains "$output" "[qemu-gpu] Launch phase: finishing"
assert_contains "$output" "if=pflash,format=raw,readonly=on,file=$resources/firmware/edk2-aarch64-code.fd"
assert_contains "$output" "if=pflash,format=raw,file=$state/shell/efi-vars.fd"
assert_not_contains "$output" " -kernel "
assert_not_contains "$output" " -append "
host_settings='sigmaos.qemu_virgl=1 sigmaos.virgl_dual_source=1 trysigmaos.ssh_access=1 trysigmaos.keyboard=jis trysigmaos.display_cutouts=3024x1964:64,2048x1330:44 trysigmaos.locale=ja_JP.UTF-8 trysigmaos.timezone=America/Sao_Paulo'
assert_contains "$output" "host settings: $host_settings"
assert_contains "$output" "io.systemd.credential.binary:trysigmaos.host=$(printf '%s' "$host_settings" | base64 | tr -d '\n')"
package=$(printf '%s' try-sigmaos-0.2.0-1-aarch64.pkg.tar.zst | base64 | tr -d '\n')
assert_contains "$output" "io.systemd.credential.binary:trysigmaos.package=$package"
assert_contains "$output" "mount_tag=trysigmaos-packages"
assert_contains "$output" "hostfwd=tcp:127.0.0.1:2222-:22"
assert_contains "$output" "Nested virtualization is off"
assert_not_contains "$output" "virtualization=on"
assert_contains "$output" "-add-fd fd=9,set=77,opaque=sigmaos-persistent-lock"
# The app accepts only this QMP path shape (QEMUGPULauncher.qmpSocketPath).
[[ $output =~ unix:/tmp/sigmaos-qemu-gpu\.[A-Za-z0-9]{6}/qmp\.sock, ]] || fail "the QMP socket path is not one the app accepts"
for port in 'nr=0,chardev=sigmaos-hvc0' 'nr=1,chardev=sigmaos-audio-bridge,name=dev.trysigmaos.audio' \
  'nr=2,chardev=sigmaos-clipboard-bridge,name=dev.trysigmaos.clipboard' \
  'nr=3,chardev=sigmaos-authentication-bridge,name=dev.trysigmaos.authentication' \
  'nr=4,chardev=sigmaos-camera-bridge,name=dev.trysigmaos.camera' 'nr=5,chardev=sigmaos-guest-status,name=dev.trysigmaos.guest' \
  'nr=6,chardev=sigmaos-settings-bridge,name=dev.trysigmaos.settings' 'nr=7,chardev=sigmaos-battery-bridge,name=dev.trysigmaos.battery' \
  'nr=8,chardev=sigmaos-timezone-bridge,name=dev.trysigmaos.timezone' \
  'nr=9,chardev=sigmaos-display-layout,name=dev.trysigmaos.display'; do
  assert_contains "$output" "$port"
done
[[ -f $state/shell/disk.img && -f $state/shell/efi-vars.fd && -f $state/shell/vm.json && -f $state/shell-factory/$sha.img ]] ||
  fail "the persistent VM was not created"
# A dry run never grows the disk.
[[ $(stat -f %z "$state/shell/disk.img") == 4194304 ]] || fail "a dry run grew the disk"
[[ $(stat -f %z "$state/shell/efi-vars.fd") == 67108864 ]] || fail "the variable store is not 64 MiB"
[[ $(stat -f %Lp "$state/shell/disk.img") == 600 && $(stat -f %Lp "$state") == 700 ]] || fail "the VM is not private"
[[ $(<"$state/.sigmaos-qemu-storage") == sigmaos-qemu-storage-root-v1 ]] || fail "no storage-root marker"
qemu_ran && fail "a dry run started QEMU"

# Opting in probes EL2 on macOS 26 or newer and falls back when the probe fails.
cat >"$shims/sw_vers" <<'SH'
#!/bin/bash
echo 26.6.2
SH
chmod 755 "$shims/sw_vers"
launch_env=(SIGMAOS_QEMU_GPU_NESTED_VIRT=1)
output=$(launch)
assert_contains "$output" "Nested virtualization is unavailable"
assert_not_contains "$output" "virtualization=on"
rm "$shims/sw_vers"
launch_env=()

# QEMU's reboot, shutdown and monitor policy: one QMP controller, no debugger.
[[ $(grep -o -- "-action reboot=reset,shutdown=poweroff" <<<"$output" | wc -l | tr -d ' ') == 1 ]] ||
  fail "QEMU must reset on reboot and power off on shutdown"
[[ $(grep -o -- " -qmp " <<<"$output" | wc -l | tr -d ' ') == 1 ]] || fail "QEMU must expose exactly one QMP socket"
assert_contains "$output" "-monitor none"
for forbidden in -no-reboot -no-shutdown ' -gdb ' ' -s '; do
  assert_not_contains "$output" "$forbidden"
done
assert_contains "$output" "-device qemu-xhci,id=sigmaos-usb,streams=off"
assert_contains "$output" "-device usb-kbd,bus=sigmaos-usb.0,id=sigmaos-boot-keyboard"
assert_not_contains "$output" "usb-host"
# Unset keeps the app's defaults: brightness, Mission Control, Spotlight,
# Dictation, Do Not Disturb.
assert_contains "$output" "swap-opt-cmd=off,host-keys=131:144:145:160:176:177:178 "
assert_not_contains "$output" "media-keys="

# --- Caps Lock follows the Mac input source only on a non-JIS Mac with an input method --
assert_contains "$output" "Caps Lock input: caps-lock"
output=$(FAKE_KEYBOARD=ansi FAKE_CAPS_LOCK_INPUT=hangul launch)
assert_contains "$output" "Caps Lock input: hangul"
output=$(FAKE_KEYBOARD=ansi FAKE_CAPS_LOCK_INPUT=input-method launch)
assert_contains "$output" "Caps Lock input: input-method"
output=$(FAKE_CAPS_LOCK_INPUT=input-method launch)
assert_contains "$output" "Caps Lock input: caps-lock"
output=$(FAKE_KEYBOARD=iso FAKE_CAPS_LOCK_INPUT=hangul launch)
assert_contains "$output" "Caps Lock input: hangul"
output=$(FAKE_CAPS_LOCK_INPUT=hangul launch)
assert_contains "$output" "Caps Lock input: caps-lock"
output=$(FAKE_KEYBOARD=ansi FAKE_CAPS_LOCK_INPUT=other TRYSIGMAOS_CAPS_LOCK=hangul launch)
assert_contains "$output" "Caps Lock input: caps-lock"

# --- the camera housing reaches the guest only from a notched Mac --------------------
output=$(FAKE_DISPLAY_CUTOUTS= launch)
assert_contains "$output" "host settings: sigmaos.qemu_virgl=1"
assert_not_contains "$output" "trysigmaos.display_cutouts"
output=$(TRYSIGMAOS_NOTCH=0 launch)
assert_not_contains "$output" "trysigmaos.display_cutouts"
# The launcher's Camera notch setting, off.
output=$(SIGMAOS_QEMU_GPU_NOTCH=0 launch)
assert_not_contains "$output" "trysigmaos.display_cutouts"
output=$(SIGMAOS_QEMU_GPU_NOTCH=1 launch)
assert_contains "$output" "trysigmaos.display_cutouts=3024x1964:64,2048x1330:44"
output=$(SIGMAOS_QEMU_GPU_NOTCH=yes launch) && fail "an invalid notch setting launched"
assert_contains "$output" "SIGMAOS_QEMU_GPU_NOTCH must be 0 or 1"
output=$(FAKE_DISPLAY_CUTOUTS='3024x1964:64 trysigmaos.ssh_from=any' launch)
assert_contains "$output" "ignoring unexpected display cutouts"
assert_not_contains "$(grep "host settings:" <<<"$output")" "trysigmaos.display_cutouts"
assert_not_contains "$(grep "host settings:" <<<"$output")" "ssh_from"

# --- the window, the Dock and the menus follow the product -----------------------------
assert_contains "$output" " -name guest=Try SigmaOS "
assert_contains "$output" "Product icon: none"
printf 'icon' >"$resources/TrySigmaOS.icns"
printf 'icon' >"$test_root/Installer.icns"
output=$(launch)
assert_contains "$output" "Product icon: $resources/TrySigmaOS.icns"
output=$(SIGMAOS_PRODUCT_NAME='SigmaOS, Installer' SIGMAOS_PRODUCT_ICON="$test_root/Installer.icns" launch)
assert_contains "$output" "/product/SigmaOS, Installer.app/Contents/MacOS/SigmaOS, Installer -name guest=SigmaOS,, Installer "
assert_contains "$output" "Product icon: $test_root/Installer.icns"
output=$(SIGMAOS_PRODUCT_NAME='SigmaOS/Installer' launch)
assert_contains "$output" "$resources/runtime/bin/Try SigmaOS -name guest=SigmaOS/Installer "
# 64 flags are 512 bytes, over the 255-byte limit for a file name.
flags=$(printf '\xf0\x9f\x87\xa7\xf0\x9f\x87\xb7%.0s' {1..64})
output=$(SIGMAOS_PRODUCT_NAME=$flags launch)
assert_contains "$output" "$resources/runtime/bin/Try SigmaOS -name "
assert_not_contains "$output" "/product/"
# The bundle adds .app, so 252 bytes no longer fit.
long_name=$(printf 'x%.0s' {1..252})
output=$(SIGMAOS_PRODUCT_NAME=$long_name launch)
assert_contains "$output" "$resources/runtime/bin/Try SigmaOS -name guest=$long_name "
output=$(SIGMAOS_PRODUCT_NAME='SigmaOS & <Co>' launch)
assert_contains "$output" "/product/SigmaOS & <Co>.app/Contents/MacOS/SigmaOS & <Co> -name "
for icon in Installer.icns "$test_root/missing.icns" "$test_root"; do
  output=$(SIGMAOS_PRODUCT_ICON=$icon launch) && fail "the product icon $icon was accepted"
  assert_contains "$output" "SIGMAOS_PRODUCT_ICON must be the absolute path of an icon file"
done
for name in ' SigmaOS' 'SigmaOS ' $'SigmaOS\nInstaller'; do
  output=$(SIGMAOS_PRODUCT_NAME=$name launch) && fail "the product name [$name] was accepted"
  assert_contains "$output" "SIGMAOS_PRODUCT_NAME must be a single-line name"
done
rm "$resources/TrySigmaOS.icns"

# --- an app without settings leaves the settings port out ----------------------------
output=$(SIGMAOS_QEMU_GPU_BRIDGES='clipboard authentication camera battery timezone' launch)
assert_not_contains "$output" "dev.trysigmaos.settings"
assert_contains "$output" "name=dev.trysigmaos.clipboard"
output=$(SIGMAOS_QEMU_GPU_BRIDGES='clipboard network' launch) && fail "an unknown bridge launched"
assert_contains "$output" "SIGMAOS_QEMU_GPU_BRIDGES names an unknown bridge: network"

# --- a storage layout from a newer core is refused, not migrated --------------------
cp "$state/shell/vm.json" "$test_root/vm.json"
printf '{"format":2,"kind":"upstream-shell-vm"}\n' >"$state/shell/vm.json"
output=$(launch) && fail "an unknown storage layout launched"
assert_contains "$output" "this VM uses a storage layout this version does not know"
mv "$test_root/vm.json" "$state/shell/vm.json"

# --- immersive mode gets one virtio-gpu head per Mac display ------------------------
output=$(launch)
assert_contains "$output" "virtio-gpu-gl-pci,id=sigmaos-gpu,max_outputs=1,xres=3024,yres=1964,"
# A window keeps the first mode of old; a bad answer or none does too.
output=$(SIGMAOS_QEMU_GPU_IMMERSIVE=0 launch)
assert_contains "$output" "max_outputs=1,xres=1920,yres=1080,"
for pixels in '' '3024x1964;reboot' '99999x1964' '30x20'; do
  output=$(FAKE_DISPLAY_PIXELS=$pixels launch)
  assert_contains "$output" "xres=1920,yres=1080,"
done
assert_contains "$(FAKE_DISPLAY_PIXELS=99999x1964 launch)" "ignoring unexpected display size"
output=$(launch)
assert_not_contains "$output" "trysigmaos.display_layout"
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0 launch)
assert_contains "$output" "virtio-gpu-gl-pci,id=sigmaos-gpu,max_outputs=2,"
assert_contains "$output" "trysigmaos.display_layout=Virtual-1:0x458,Virtual-2:1512x0 trysigmaos.display_panel=Virtual-1"
# The panel is whichever output the helper names, as long as the layout has it.
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x0,Virtual-2:248x1440 FAKE_DISPLAY_PANEL=Virtual-2 launch)
assert_contains "$output" "trysigmaos.display_panel=Virtual-2"
for panel in Virtual-3 HDMI-A-1 'Virtual-2 trysigmaos.ssh_from=any'; do
  output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x0,Virtual-2:248x1440 FAKE_DISPLAY_PANEL=$panel launch)
  assert_contains "$output" "ignoring unexpected display panel"
  assert_not_contains "$output" "display_panel"
done
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x0,Virtual-2:248x1440 FAKE_DISPLAY_PANEL= launch)
assert_contains "$output" "trysigmaos.display_layout="
assert_not_contains "$output" "display_panel"
# A window, or the launcher's All Displays setting off or unset, keeps one head.
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0 SIGMAOS_QEMU_GPU_IMMERSIVE=0 launch)
assert_contains "$output" "max_outputs=1,"
assert_not_contains "$output" "trysigmaos.display_layout"
assert_not_contains "$output" "trysigmaos.display_panel"
output=$(FAKE_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0 SIGMAOS_QEMU_GPU_DISPLAYS=0 launch)
assert_contains "$output" "max_outputs=1,"
assert_not_contains "$output" "trysigmaos.display_layout"
assert_not_contains "$output" "trysigmaos.display_panel"
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=all launch) && fail "an invalid displays setting launched"
assert_contains "$output" "SIGMAOS_QEMU_GPU_DISPLAYS must be 0 or 1"
output=$(FAKE_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0 launch)
assert_contains "$output" "max_outputs=1,"
assert_not_contains "$output" "trysigmaos.display_layout"
# Anything but Virtual-1..4 placements, or more than four, is left out.
for layout in 'Virtual-1:0x0,HDMI-A-1:1512x0' 'Virtual-1:0x0,Virtual-2:1512x0 trysigmaos.ssh_from=any' \
  'Virtual-1:0x0,Virtual-2:1x0,Virtual-3:2x0,Virtual-4:3x0,Virtual-5:4x0'; do
  output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=$layout launch)
  assert_contains "$output" "ignoring unexpected display layout"
  assert_contains "$output" "max_outputs=1,"
  assert_not_contains "$(grep "host settings:" <<<"$output")" "display_layout"
done
output=$(SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT= launch)
assert_contains "$output" "max_outputs=1,"
assert_not_contains "$output" "ignoring unexpected display layout"

# --- the VM persists; the package offer can be turned off --------------------------
printf 'guest data' | dd of="$state/shell/disk.img" conv=notrunc 2>/dev/null
launch_env=(SIGMAOS_SHELL_INSTALL_PACKAGE=)
output=$(launch)
[[ $(head -c 10 "$state/shell/disk.img") == 'guest data' ]] || fail "the persistent disk was replaced"
assert_not_contains "$output" "trysigmaos.package"
assert_not_contains "$output" "trysigmaos.ssh_access"
assert_not_contains "$output" "Launch phase: preparing"

# --- a VM from an earlier direct-boot version is attached read-only ----------------
assert_not_contains "$output" "sigmaos-previous"
mkdir -p "$state/disks/current"
printf 'old vm' >"$state/disks/current/rootfs.ext4"
launch_env=()
output=$(launch)
assert_contains "$output" "id=sigmaos-previous,file=$state/disks/current/rootfs.ext4,format=raw,media=disk,readonly=on"
assert_contains "$output" "virtio-blk-pci,drive=sigmaos-previous,serial=sigmaos-previous"
[[ $(<"$state/disks/current/rootfs.ext4") == 'old vm' ]] || fail "the previous VM's disk changed"
assert_not_contains "$(launch --ephemeral)" "sigmaos-previous"
rm -rf "$state/disks"

# --- a real launch grows the disk, keeps the lock and cleans up --------------------
# One run directory belongs to a launcher that is gone, the other to this shell.
dead=$(mktemp -d '/private/tmp/sigmaos-qemu-gpu.XXXXXX')
alive=$(mktemp -d '/private/tmp/sigmaos-qemu-gpu.XXXXXX')
stale_runs=("$dead" "$alive")
printf 'run-qemu-gpu:v2:999999\n' >"$dead/.run-qemu-gpu.owner"
printf 'run-qemu-gpu:v2:%s\n' "$$" >"$alive/.run-qemu-gpu.owner"
launch_env=(SIGMAOS_QEMU_GPU_DRY_RUN=0 SIGMAOS_QEMU_GPU_DISK_GIB=1)
output=$(launch) && fail "the fake QEMU launch succeeded"
assert_contains "$output" "run-qemu-gpu: QEMU exited before it was ready"
[[ $(stat -f %z "$state/shell/disk.img") == 1073741824 ]] || fail "the disk was not grown to 1 GiB"
[[ ! -e $dead ]] || fail "a stale run directory was kept"
[[ -d $alive ]] || fail "a live run directory was removed"
work=$(sed -n 's/.*unix:\/tmp\/\(sigmaos-qemu-gpu\.[A-Za-z0-9]*\)\/qmp.sock.*/\1/p' "$test_root/qemu-invocations" | head -1)
[[ -n $work && ! -e /private/tmp/$work ]] || fail "the run directory was not removed"
[[ $(<"$test_root/qemu-executables") == "$resources/runtime/bin/Try SigmaOS -> " ]] ||
  fail "Try SigmaOS did not start its QEMU directly"
# A smaller size never shrinks the disk. Another product starts QEMU from an
# app bundle with its name, which the Dock shows.
: >"$test_root/qemu-executables"
launch_env=(SIGMAOS_QEMU_GPU_DRY_RUN=0 SIGMAOS_QEMU_GPU_DISK_GIB=1 SIGMAOS_PRODUCT_NAME='SigmaOS Installer')
launch >/dev/null && fail "the fake QEMU launch succeeded"
[[ $(stat -f %z "$state/shell/disk.img") == 1073741824 ]] || fail "the disk changed size"
product_start=$(head -1 "$test_root/qemu-executables")
[[ $product_start =~ ^/private/tmp/sigmaos-qemu-gpu\.[A-Za-z0-9]{6}/product/SigmaOS\ Installer\.app/Contents/MacOS/SigmaOS\ Installer\ -\>\ (.*)$ &&
  ${BASH_REMATCH[1]} == "$resources/runtime/bin/Try SigmaOS" ]] || fail "QEMU did not start under the product's name: $product_start"
[[ $(tail -n +2 "$test_root/qemu-executables") == $'CFBundleExecutable=SigmaOS Installer\nCFBundleName=SigmaOS Installer\nCFBundleDisplayName=SigmaOS Installer\nCFBundlePackageType=APPL' ]] ||
  fail "the product's app bundle does not name the product"
assert_contains "$(<"$test_root/qemu-invocations")" "-name guest=SigmaOS Installer "
# QEMU sees the layout the helper reports, never one inherited from the environment.
: >"$test_root/qemu-invocations"
launch_env=(SIGMAOS_QEMU_GPU_DRY_RUN=0 SIGMAOS_QEMU_GPU_DISK_GIB=1 TRYSIGMAOS_DISPLAY_LAYOUT=Virtual-1:0x0,Virtual-2:9x9)
SIGMAOS_QEMU_GPU_DISPLAYS=1 FAKE_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0 launch >/dev/null && fail "the fake QEMU launch succeeded"
assert_contains "$(<"$test_root/qemu-invocations")" "TRYSIGMAOS_DISPLAY_LAYOUT=Virtual-1:0x458,Virtual-2:1512x0"
: >"$test_root/qemu-invocations"
launch_env=(SIGMAOS_QEMU_GPU_DRY_RUN=0 SIGMAOS_QEMU_GPU_DISK_GIB=1 SIGMAOS_QEMU_GPU_IMMERSIVE=0 TRYSIGMAOS_DISPLAY_LAYOUT=Virtual-1:0x0,Virtual-2:9x9)
launch >/dev/null && fail "the fake QEMU launch succeeded"
assert_contains "$(<"$test_root/qemu-invocations")" "TRYSIGMAOS_DISPLAY_LAYOUT=unset"
: >"$test_root/qemu-invocations"

# The lock refuses a second launch of the same VM.
exec 8>>"$state/shell/lock"
/usr/bin/lockf -s -t 0 8 || fail "could not take the test lock"
launch_env=()
output=$(launch) && fail "a locked VM launched"
assert_contains "$output" "run-qemu-gpu: this VM is already open"
exec 8>&-

# --- disposable VMs -------------------------------------------------------------------
# A disposable VM clones the storage folder's factory and leaves the VM alone.
output=$(launch --ephemeral)
assert_not_contains "$output" "Launch phase: preparing"
assert_not_contains "$output" "-add-fd"
assert_contains "$output" "file=/private/tmp/sigmaos-qemu-gpu."
[[ $(head -c 10 "$state/shell/disk.img") == 'guest data' ]] || fail "an ephemeral launch touched the persistent disk"
# A session-only storage folder clones from SIGMAOS_QEMU_GPU_FACTORY_CACHE.
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/session" SIGMAOS_QEMU_GPU_FACTORY_CACHE="$state/shell-factory")
output=$(launch)
assert_not_contains "$output" "Launch phase: preparing"
[[ -f $test_root/session/shell/disk.img ]] || fail "the session VM was not created"

# --- resets ------------------------------------------------------------------------------
launch_env=()
output=$(launch --reset-storage-only)
assert_contains "$output" "[qemu-gpu] Reset phase: checking"
assert_contains "$output" "[qemu-gpu] Reset phase: deleting"
assert_contains "$output" "[qemu-gpu] Reset phase: finishing"
assert_contains "$output" "Reset complete"
assert_not_contains "$output" "Launch phase"
[[ ! -e $state/shell/disk.img && ! -e $state/shell/efi-vars.fd ]] || fail "reset kept the VM"
[[ -f $state/shell-factory/$sha.img ]] || fail "reset removed the factory cache"
qemu_ran && fail "a reset started QEMU"
output=$(launch --reset-storage)
[[ -f $state/shell/disk.img ]] || fail "reset-and-launch did not create a new VM"

# --- USB passthrough ------------------------------------------------------------------
# The app's exact-port form (USBPassthrough.swift).
launch_env=(SIGMAOS_QEMU_GPU_USB_HOST=vendorid=0x05ac,productid=0x12a8,hostbus=1,hostport=2.1)
output=$(launch)
assert_contains "$output" "-device qemu-xhci,id=sigmaos-usb,streams=off"
assert_contains "$output" "-device usb-host,bus=sigmaos-usb.0,id=sigmaos-usb-host,vendorid=0x05ac,productid=0x12a8,hostbus=1,hostport=2.1"
write_qemu ''
output=$(launch) && fail "a QEMU without exact USB bus matching was accepted"
assert_contains "$output" "exact USB bus matching"
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'

# --- the Mac's dedicated keys ---------------------------------------------------------
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS=144,145)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=144:145 "
# Empty sends every dedicated key to SigmaOS: no option at all, so a QEMU
# without the host-keys patch still launches.
write_qemu 'exact bus 0 matching'
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS=)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off "
assert_not_contains "$output" "host-keys="
launch_env=()
output=$(launch) && fail "a QEMU without the host-keys option was accepted"
assert_contains "$output" "cannot leave the Mac's dedicated keys with macOS"
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'
for host_keys in 256 abc 1,,2 ,144 144, 1:2 -1 1234 123+ 123+fn +ctrl 123ctrl 256+ctrl 123+ctrl+ 123+ctrl:124+ctrl; do
  launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS="$host_keys" SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/untouched")
  output=$(launch) && fail "host keys $host_keys were accepted"
  assert_contains "$output" "SIGMAOS_QEMU_GPU_HOST_KEYS must be comma-separated keycodes from 0 to 255"
  [[ ! -e $test_root/untouched ]] || fail "host keys $host_keys touched storage"
done
# Shortcuts carry their modifiers and need a QEMU that reads them; a QEMU
# without them still takes bare keycodes.
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS=160,123+ctrl,124+ctrl,18+opt+shift+cmd)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=160:123+ctrl:124+ctrl:18+opt+shift+cmd "
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off'
output=$(launch) && fail "a QEMU without host shortcuts was accepted"
assert_contains "$output" "cannot leave shortcuts with macOS"
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS=144,145)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=144:145 "
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'
host_keys=144
for _ in $(seq 64); do host_keys+=,1+ctrl; done
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS="$host_keys")
output=$(launch)
assert_contains "$output" "host-keys=144:1+ctrl:"
launch_env=(SIGMAOS_QEMU_GPU_HOST_KEYS="$host_keys,1+ctrl" SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/untouched")
output=$(launch) && fail "65 host shortcuts were accepted"
assert_contains "$output" "at most 64 shortcuts"
[[ ! -e $test_root/untouched ]] || fail "too many host shortcuts touched storage"
# Media transport keys go to SigmaOS only when enabled.
launch_env=(SIGMAOS_QEMU_GPU_MEDIA_KEYS=1)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=131:144:145:160:176:177:178,media-keys=on "
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes'
output=$(launch) && fail "a QEMU without the media-keys option was accepted"
assert_contains "$output" "cannot send the Mac's media keys to SigmaOS"
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'
launch_env=(SIGMAOS_QEMU_GPU_MEDIA_KEYS=2 SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/untouched")
output=$(launch) && fail "media keys 2 were accepted"
assert_contains "$output" "SIGMAOS_QEMU_GPU_MEDIA_KEYS must be 0 or 1"
[[ ! -e $test_root/untouched ]] || fail "invalid media keys touched storage"
# The release shortcut needs a QEMU that reads it. Unset keeps QEMU's own
# Control-Option-G.
launch_env=()
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=131:144:145:160:176:177:178 "
assert_not_contains "$output" "release-key="
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd' 'release-key must be one keycode'
launch_env=(SIGMAOS_QEMU_GPU_RELEASE_KEY=5+ctrl+opt)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,host-keys=131:144:145:160:176:177:178,release-key=5+ctrl+opt "
launch_env=(SIGMAOS_QEMU_GPU_RELEASE_KEY=48+opt+shift+cmd SIGMAOS_QEMU_GPU_HOST_KEYS=)
output=$(launch)
assert_contains "$output" "swap-opt-cmd=off,release-key=48+opt+shift+cmd "
for release_key in 5 5+ 256+ctrl 1234+ctrl 5+ctrl,6+ctrl 5+ctrl:6+ctrl +ctrl 5+fn 5ctrl abc; do
  launch_env=(SIGMAOS_QEMU_GPU_RELEASE_KEY="$release_key" SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/untouched")
  output=$(launch) && fail "release key $release_key was accepted"
  assert_contains "$output" "SIGMAOS_QEMU_GPU_RELEASE_KEY must be one keycode from 0 to 255"
  [[ ! -e $test_root/untouched ]] || fail "release key $release_key touched storage"
done
write_qemu 'exact bus 0 matching' 'host-keys must be keycodes' 'media-keys=on|off' 'optional +ctrl, +opt, +shift or +cmd'
launch_env=(SIGMAOS_QEMU_GPU_RELEASE_KEY=5+ctrl+opt)
output=$(launch) && fail "a QEMU without the release key was accepted"
assert_contains "$output" "cannot release the keyboard from a shortcut"
launch_env=(SIGMAOS_QEMU_GPU_RELEASE_KEY=)
output=$(launch)
assert_not_contains "$output" "release-key="

# --- shared folder --------------------------------------------------------------------
mkdir -p "$test_root/My Work"
launch_env=(SIGMAOS_QEMU_GPU_SHARED_FOLDER="$test_root/My Work")
output=$(launch)
assert_contains "$output" "path=$test_root/My Work,security_model=none,multidevs=remap,guest_owner_uid=1000,guest_owner_gid=1000"
assert_contains "$output" "mount_tag=mac"
assert_contains "$output" "sigmaos.shared_folder_name=TXkgV29yaw"
for refused in "$HOME" "$HOME/Library" /Applications; do
  launch_env=(SIGMAOS_QEMU_GPU_SHARED_FOLDER="$refused")
  output=$(launch) && fail "sharing $refused was accepted"
  [[ $output == *"run-qemu-gpu: refusing to share"* || $output == *"run-qemu-gpu: shared folder must be owned"* ]] ||
    fail "sharing $refused failed for another reason: $output"
done

# --- bridged networking ------------------------------------------------------------------
# A dry run never starts the network helper (this bundle has none) and the
# persistent VM gets its saved address.
launch_env=(SIGMAOS_NETWORK_MODE=bridged SIGMAOS_NETWORK_INTERFACE=en0 SIGMAOS_NETWORK_BRIDGED_SSH=1
  SIGMAOS_QEMU_GPU_PORT_FORWARDS=tcp:2222:22)
output=$(launch)
assert_contains "$output" "addr.path=/private/tmp/bridge-dry-run/network.sock"
assert_contains "$output" "trysigmaos.ssh_access=1 trysigmaos.ssh_from=any"
assert_not_contains "$output" "hostfwd="
mac=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["mac"])' "$state/network-identities/current.json")
assert_contains "$output" "mac=$mac,"
output=$(launch)
assert_contains "$output" "mac=$mac,"

# --- invalid inputs are refused before storage is touched ----------------------------------
untouched="$test_root/untouched"
for setting in SIGMAOS_QEMU_GPU_CPUS=2 SIGMAOS_QEMU_GPU_MEMORY_MIB=1024 SIGMAOS_QEMU_GPU_MEMORY_MIB=lots \
  SIGMAOS_QEMU_GPU_DISK_GIB=0 SIGMAOS_QEMU_GPU_DISK_GIB=9000 SIGMAOS_QEMU_GPU_LOCALE=xx_XX.UTF-8 \
  'SIGMAOS_QEMU_GPU_USB_HOST=vendorid=0x05ac,romfile=/etc/hosts' 'SIGMAOS_QEMU_GPU_USB_HOST=vendorid=0x05ac -s' \
  SIGMAOS_QEMU_GPU_HVF_TRACE_LOG=relative.log SIGMAOS_QEMU_GPU_IMMERSIVE=2 SIGMAOS_QEMU_GPU_DRY_RUN=2 \
  SIGMAOS_QEMU_GPU_NESTED_VIRT=yes \
  SIGMAOS_QEMU_GPU_SHARED_FOLDER=/etc,x SIGMAOS_SHELL_INSTALL_PACKAGE=/etc/hosts SIGMAOS_NETWORK_MODE=vmnet \
  SIGMAOS_QEMU_GPU_PORT_FORWARDS=tcp:22:22:22; do
  launch_env=("$setting" SIGMAOS_QEMU_GPU_STATE_ROOT="$untouched")
  output=$(launch) && fail "$setting was accepted"
  [[ $output == *run-qemu-gpu:* || $output == *'Network mode'* || $output == *forward* ]] ||
    fail "$setting failed without a launcher error: $output"
  [[ ! -e $untouched ]] || fail "$setting touched storage"
done

# --- a release app's downloaded factory ---------------------------------------------------
# A release app carries no image. An existing VM still launches; a new one
# needs the app's verified download (FactoryImageDownload.swift).
downloaded="$test_root/downloaded.img.zst"
mv "$resources/guest/sigmaos-aarch64-edge.img.zst" "$downloaded"
rm -f "$state/shell-factory/$sha.img"
launch_env=()
output=$(launch)
assert_not_contains "$output" "Launch phase: preparing"
fresh="$test_root/fresh"
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$fresh")
output=$(launch) && fail "a new VM was created without the factory image"
assert_contains "$output" "run-qemu-gpu: the SigmaOS image has not been downloaded"
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$fresh" SIGMAOS_QEMU_GPU_FACTORY_IMAGE=relative.img.zst)
output=$(launch) && fail "a relative factory image was accepted"
assert_contains "$output" "SIGMAOS_QEMU_GPU_FACTORY_IMAGE must be an absolute path"
# A failed decompression (a full disk) leaves no partial disk behind.
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$fresh" SIGMAOS_QEMU_GPU_FACTORY_IMAGE="$downloaded" FAKE_ZSTD_FAIL=1)
output=$(launch) && fail "a failed decompression was accepted"
assert_contains "$output" "run-qemu-gpu: could not decompress the factory disk"
[[ ! -e $fresh/shell-factory/$sha.img.partial && ! -e $fresh/shell/disk.img ]] ||
  fail "a failed decompression left files behind"
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$fresh" SIGMAOS_QEMU_GPU_FACTORY_IMAGE="$downloaded" FAKE_ZSTD_HALFWAY=1)
output=$(launch)
assert_contains "$output" "Launch phase: preparing"
assert_contains "$output" "[qemu-gpu] Launch progress: 50"
assert_not_contains "$output" "Launch progress: 100"
[[ -f $fresh/shell/disk.img && -f $fresh/shell-factory/$sha.img ]] || fail "the downloaded factory did not create a VM"
printf 'damaged' >"$test_root/damaged.img.zst"
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/damaged" SIGMAOS_QEMU_GPU_FACTORY_IMAGE="$test_root/damaged.img.zst")
output=$(launch) && fail "a damaged factory image was accepted"
assert_contains "$output" "run-qemu-gpu: the SigmaOS factory image is damaged"
# The bundled image wins over a download.
launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/bundled" SIGMAOS_QEMU_GPU_FACTORY_IMAGE="$test_root/damaged.img.zst")
mv "$downloaded" "$resources/guest/sigmaos-aarch64-edge.img.zst"
output=$(launch)
[[ -f $test_root/bundled/shell/disk.img ]] || fail "the bundled factory did not win over a download"

# --- storage location checks -------------------------------------------------------------
launch_env=(SIGMAOS_QEMU_GPU_TEST_FS_TYPE=exfat)
output=$(launch) && fail "a non-APFS storage folder was accepted"
assert_contains "$output" "requires an APFS volume"
for broad in /tmp /Users relative/path; do
  launch_env=(SIGMAOS_QEMU_GPU_STATE_ROOT="$broad")
  output=$(launch) && fail "storage folder $broad was accepted"
  assert_contains "$output" "run-qemu-gpu:"
done
rm -f "$state/shell-factory/$sha.img"
launch_env=(SIGMAOS_QEMU_GPU_TEST_FREE_BYTES=1024 SIGMAOS_QEMU_GPU_STATE_ROOT="$test_root/full")
output=$(launch) && fail "a launch without free space was accepted"
assert_contains "$output" "not enough free space"
[[ ! -e $test_root/full/shell/disk.img ]] || fail "a VM was created without free space"

# --- the app's error mapping and the Cocoa keyboard env -------------------------------------
grep -q '^export TRYSIGMAOS_KEYBOARD=\$keyboard$' "$resources/scripts/run-qemu-gpu.sh" ||
  fail "the Cocoa display must get the same keyboard geometry as the guest"
grep -q '^  echo "run-qemu-gpu: \$\*" >&2$' "$resources/scripts/run-qemu-gpu.sh" ||
  fail "errors must keep the run-qemu-gpu: prefix the app maps"
qemu_ran && fail "QEMU was started outside the real-launch case"

echo "run-qemu-gpu.test: ok"
