#!/usr/bin/env python3
"""Compile and run official riscv-tests rv64ui-p-* tests on sim_rv64ui."""

import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ISA_DIR = ROOT / "sim" / "riscv-tests" / "isa" / "rv64ui"
ENV_P = ROOT / "sim" / "riscv-tests" / "env" / "p"
MACROS = ROOT / "sim" / "riscv-tests" / "isa" / "macros" / "scalar"
LD_SCRIPT = ROOT / "scripts" / "rv64ui.ld"
OUT_DIR = ROOT / "sim" / "rv64ui"
SIM_BIN = ROOT / "sim" / "obj_rv64ui" / "sim_rv64ui"

MEM_BYTES = 131072


def get_tohost_addr(elf_path: pathlib.Path) -> str:
    res = subprocess.run(
        ["riscv64-linux-gnu-nm", str(elf_path)],
        capture_output=True,
        text=True,
        check=True,
    )
    for line in res.stdout.splitlines():
        parts = line.split()
        if len(parts) >= 3 and parts[2] == "tohost":
            return parts[0]
    raise RuntimeError(f"tohost symbol not found in {elf_path}")


def main() -> int:
    if not ISA_DIR.is_dir():
        print(f"ERROR: {ISA_DIR} not found", file=sys.stderr)
        return 1
    if not SIM_BIN.is_file():
        print(f"ERROR: {SIM_BIN} not found", file=sys.stderr)
        return 1

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tests = sorted(ISA_DIR.glob("*.S"))
    passed = []
    failed = []

    for src in tests:
        name = src.stem
        elf = OUT_DIR / f"{name}.elf"
        bin_file = OUT_DIR / f"{name}.bin"
        hex_file = OUT_DIR / f"{name}.hex"

        gcc_cmd = [
            "riscv64-linux-gnu-gcc",
            "-march=rv64i_zicsr_zifencei",
            "-mabi=lp64",
            "-static",
            "-mcmodel=medany",
            "-fvisibility=hidden",
            "-nostdlib",
            "-nostartfiles",
            "-fno-pie",
            "-no-pie",
            "-I", str(ENV_P),
            "-I", str(MACROS),
            "-T", str(LD_SCRIPT),
            str(src),
            "-o", str(elf),
        ]
        comp = subprocess.run(gcc_cmd, capture_output=True, text=True)
        if comp.returncode != 0:
            msg = comp.stderr.strip().splitlines()[-1] if comp.stderr.strip() else "gcc failed"
            print(f"FAIL  rv64ui-p-{name:<10} (compile error: {msg})")
            failed.append((name, f"compile error: {msg}"))
            continue

        tohost = get_tohost_addr(elf)
        subprocess.run(
            ["riscv64-linux-gnu-objcopy", "-O", "binary", str(elf), str(bin_file)],
            check=True,
        )
        raw = bin_file.read_bytes()
        if len(raw) > MEM_BYTES:
            print(f"FAIL  rv64ui-p-{name:<10} (binary {len(raw)} bytes > {MEM_BYTES})")
            failed.append((name, f"binary too large ({len(raw)} bytes)"))
            continue

        # Pad to 4-byte multiple if needed and emit 32-bit little-endian hex words
        if len(raw) % 4 != 0:
            raw += b"\x00" * (4 - (len(raw) % 4))
        words = [
            f"{int.from_bytes(raw[i:i+4], 'little'):08x}"
            for i in range(0, len(raw), 4)
        ]
        hex_file.write_text("\n".join(words) + "\n")

        sim = subprocess.run(
            [str(SIM_BIN), f"+HEX={hex_file}", f"+TOHOST={tohost}"],
            cwd=str(ROOT),
            capture_output=True,
            text=True,
        )
        lines = [ln.strip() for ln in sim.stdout.splitlines() if ln.strip() and not ln.strip().startswith("- ")]
        detail = next(
            (ln for ln in lines if ln.startswith(("PASS", "FAIL", "TIMEOUT"))),
            lines[-1] if lines else f"exit={sim.returncode}",
        )
        if sim.returncode == 0 and any(ln.startswith("PASS") for ln in lines):
            print(f"PASS  rv64ui-p-{name:<10} {detail}")
            passed.append(name)
        else:
            print(f"FAIL  rv64ui-p-{name:<10} {detail}")
            failed.append((name, detail))

    total = len(tests)
    print(f"\nSummary: {len(passed)} / {total} passed, {len(failed)} failed")
    if failed:
        print("Failures:")
        for name, reason in failed:
            print(f"  - rv64ui-p-{name}: {reason}")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
