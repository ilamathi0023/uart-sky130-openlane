# UART RTL-to-GDSII on SkyWater 130nm (OpenLane 2)

Complete RTL-to-GDSII implementation of a UART transmitter/receiver (8N1) using the open-source OpenLane 2 flow and the SkyWater Sky130 PDK. The project covers functional verification, the full physical design flow, and two experiments: a clock-period sweep to find maximum frequency, and a utilization sweep to study area trade-offs.

## Highlights

- **Max frequency: 125 MHz** (8 ns clock) with positive setup and hold slack in all corners
- **Timing fails at 7 ns and 6 ns**, which sets the design's limit between 125 and 143 MHz
- **Die area reduced ~45%** (16,617 to 9,194 um^2) by raising core utilization from 30% to 60%, with timing still met
- **0 DRC, 0 LVS, 0 antenna violations** on the signed-off runs (see notes)

## Tools

| Stage | Tool |
|---|---|
| RTL simulation | Icarus Verilog, GTKWave |
| Synthesis | Yosys |
| Floorplan, placement, CTS, routing | OpenROAD |
| Static timing analysis | OpenSTA |
| DRC / LVS | Magic, Netgen |
| Layout viewing | KLayout |
| Flow manager | OpenLane 2.3.x (Docker) |
| PDK | SkyWater Sky130 (sky130A) |

## Design

`src/uart.v` contains three modules:

- `uart_tx`: transmitter FSM (idle, start, 8 data bits LSB first, stop)
- `uart_rx`: receiver with a 2-flop input synchronizer, mid-bit sampling, and stop-bit check
- `uart_top`: wrapper that instantiates both

Default parameter `CLKS_PER_BIT = 434` gives 115200 baud at a 50 MHz clock.

## Functional Verification

`src/tb_uart.v` is a self-checking loopback testbench (TX connected to RX). It sends `A5, 3C, 00, FF, 55`, compares each received byte, and prints PASS/FAIL. All tests pass.

```bash
iverilog -o sim.out src/uart.v src/tb_uart.v
vvp sim.out
gtkwave uart.vcd
```

![Waveform](images/Waveform1.png)
![Waveform detail](images/Waveform2.png)

## Physical Design Flow

Run with OpenLane 2 in Docker:

```bash
openlane --dockerized config.json
```

Base `config.json`:

```json
{
  "DESIGN_NAME": "uart_top",
  "VERILOG_FILES": "dir::src/uart.v",
  "CLOCK_PORT": "clk",
  "CLOCK_PERIOD": 20,
  "FP_CORE_UTIL": 40,
  "PL_TARGET_DENSITY_PCT": 50
}
```

The Classic flow runs 78 stages: synthesis, floorplan, power grid, placement, CTS, global and detailed routing, parasitic extraction, multi-corner STA, DRC, LVS, and antenna checks.

### Final layout

![Full layout](images/Full_layout.png)
![Layout zoomed](images/Layout_Zoomed.png)

## Experiment 1: Clock Period Sweep

Utilization 40%, density 50%.

| Clock period | Frequency | Worst setup slack | Worst hold slack | Power (est.) | Instances | Timing met |
|---|---|---|---|---|---|---|
| 20 ns | 50 MHz | +12.54 ns | +0.111 ns | 0.40 mW | 518 | Yes |
| 10 ns | 100 MHz | +2.52 ns | +0.110 ns | 0.79 mW | 520 | Yes |
| 8 ns | 125 MHz | +0.39 ns | +0.107 ns | 1.05 mW | 516 | Yes |
| 7 ns | 143 MHz | -0.14 ns | +0.108 ns | 1.22 mW | n/a | No |
| 6 ns | 167 MHz | -0.27 ns | +0.108 ns | 1.40 mW | 510 | No |

**Findings**

- Maximum frequency with timing met in all corners is **125 MHz**.
- At 7 ns and 6 ns, setup violations appear in the slow corner (`ss_100C_1v60`), and max slew violations also appear at 7 ns.
- Estimated power grows with frequency (0.40 mW to 1.40 mW), as expected from dynamic power scaling.
- Hold slack is almost unchanged across runs because hold depends on the clock-to-data race, not on the period.

## Experiment 2: Utilization Sweep

Clock period 10 ns. Placement density set to utilization + 10%.

| Core utilization | Die area | Instances | Setup slack | Hold slack | Power (est.) |
|---|---|---|---|---|---|
| 30% | 16,617 um^2 | 560 | +2.54 ns | +0.108 ns | 0.78 mW |
| 40% | 12,951 um^2 | 520 | +2.52 ns | +0.110 ns | 0.79 mW |
| 50% | 10,712 um^2 | 494 | +2.21 ns | +0.113 ns | 0.75 mW |
| 60% | 9,194 um^2 | 483 | +2.61 ns | +0.111 ns | 0.79 mW |

**Findings**

- Going from 30% to 60% utilization cut die area by about **45%** with no loss of timing closure.
- Setup slack varied only between +2.2 and +2.6 ns, which is run-to-run placement variation, not a trend.
- Instance count falls with a smaller die because fewer tap and filler cells are needed.
- This design is small and has little routing pressure, so it tolerates 60% easily. Larger or more connected designs would likely show congestion earlier.

## Signoff Results

DRC, LVS, and antenna checks were confirmed at **0 violations** on the 20 ns, 10 ns, and 8 ns clock runs and the 30%, 40%, 50%, and 60% utilization runs. Timing-failed runs (7 ns, 6 ns) are not claimed as clean.

## Lessons Learned

- Python 3.14 has no prebuilt wheels for OpenLane's `klayout` and `libparse` dependencies. Creating the virtual environment with Python 3.12 via `uv` fixed it.
- A positive slack in the typical corner is not enough: failures showed up first in the slow, hot, low-voltage corner (`ss_100C_1v60`), so all corners must be checked.
- Fixing utilization changes die size, not timing, for a design this small. Frequency and utilization are mostly independent knobs here.
- Power numbers use default switching-activity assumptions, so they are estimates for comparing runs, not absolute values.

## Reproduce

```bash
# Environment (WSL Ubuntu + Docker)
sudo service docker start
uv venv --python 3.12 ~/openlane-env
source ~/openlane-env/bin/activate
uv pip install openlane

# Simulate
iverilog -o sim.out src/uart.v src/tb_uart.v && vvp sim.out

# Run the flow
openlane --dockerized config.json
```

## Repository Structure

```
.
├── src/
│   ├── uart.v          # synthesizable RTL
│   └── tb_uart.v       # self-checking testbench
├── config.json         # base OpenLane config (20 ns)
├── config_p*.json      # clock-period sweep configs
├── config_u*.json      # utilization sweep configs
├── images/             # waveform and layout screenshots
└── README.md
```
