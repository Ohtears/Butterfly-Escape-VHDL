# VHDL Project Guidelines

## Entity Naming
- ✅ **File:** `ball_physics.vhd` → **Entity:** `ball_physics`
- ✅ **File:** `ball_physics_tb.vhd` → **Entity:** `ball_physics_tb`

## Package Files
- ✅ End with `_pkg.vhd` → compiled first automatically

## Testbench Files
- ✅ End with `_tb.vhd` → automatically discovered for testing

## File Organization
- ✅ RTL files: anywhere under `rtl/`
- ✅ Testbenches: under `tb/unit/`, `tb/integration/`
