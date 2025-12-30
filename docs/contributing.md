# VHDL Project Guidelines

## Entity Naming
- ✅ **File:** `ball_physics.vhd` → **Entity:** `ball_physics`
- ✅ **File:** `tb_ball_physics.vhd` → **Entity:** `tb_ball_physics`

## Package Files
- ✅ End with `_pkg.vhd` → compiled first automatically

## Testbench Files
- ✅ Start with `tb_` → automatically discovered for testing

## File Organization
- ✅ RTL files: anywhere under `rtl/`
- ✅ Testbenches: under `tb/unit/`, `tb/integration/`
