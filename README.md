# 🦋 Butterfly Escape – VHDL FPGA Game

[![VHDL](https://img.shields.io/badge/Language-VHDL-blue.svg)](https://en.wikipedia.org/wiki/VHDL)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-FPGA-orange.svg)](https://en.wikipedia.org/wiki/Field-programmable_gate_array)

The game is inspired by the original Butterfly-Escape game and it is implemented by VHDL and deployed on FPGA hardware with VGA output.2

---

## 📸 Initialization

<p align="center">
  <img src="Imgs&Vids/board_init.jpg" width="600">
  <br>
  <b>Figure 1:</b> Initial seven-segment and board state at system startup
</p>

---

## 👨‍💻 Contributors

| Name                  |
| --------------------- |
| **Ashkan Marali**     |
| **Alireza Sobhdoost** |

---

## 📖 Overview

**Butterfly Escape** is a real-time hardware game where the player shoots colored balls into a moving chain. Matching three or more balls eliminates them and increases the score.

The entire system is designed in **pure VHDL**, including:

- VGA controller  
- Game logic  
- Memory controller  
- User input handling  
- Seven-segment display  

---

## ⭐ Features

- 🎮 Real-time gameplay on FPGA
- 🖥️ VGA output (640×480 @60Hz)
- 🔢 Hardware seven-segment score display
- ⚙️ Modular FSM-based design
- 💥 Special balls and chain reactions
- 🎯 5-button control system
- 📊 Score & timer system

---

## 🎥 Gameplay Demonstration

### Shooting and Impact

<p align="center">
  <img src="Imgs&Vids/display_before_shoot.jpg" width="280">
  <img src="Imgs&Vids/display_after_shoot.jpg" width="280">
  <br>
  <b>Figure 2:</b> Shooting sequence of red balls
</p>

<p align="center">
  <img src="Imgs&Vids/display_after_special_impact.jpg" width="280">
  <br>
  <b>Figure 3:</b> Shooting sequence of a special ball impact
</p>

### Gameplay Animations (GIFs)

#### Shooting
<p align="center">
  <img src="Imgs&Vids/shooting.gif" width="400">
  <br>
  <b>Figure 4:</b> Ball shooting mechanism
</p>

#### Spawning
<p align="center">
  <img src="Imgs&Vids/spawning.gif" width="400">
  <br>
  <b>Figure 5:</b> Continuous ball spawning
</p>

#### Explosion
<p align="center">
  <img src="Imgs&Vids/exploding.gif" width="400">
  <br>
  <b>Figure 6:</b> Ball elimination effect
</p>

#### Random Movement
<p align="center">
  <img src="Imgs&Vids/random_move.gif" width="400">
  <br>
  <b>Figure 7:</b> Random chain movement
</p>

#### Special Ball Impact
<p align="center">
  <img src="Imgs&Vids/special_ball_impact.gif" width="400">
  <br>
  <b>Figure 8:</b> Special ball behavior
</p>

---

## 🏗️ System Architecture

<p align="center">
  <img src="Imgs&Vids/states_game.jpeg" width="700">
  <br>
  <b>Figure 9:</b> Main game state machine
</p>

The system is based on multiple interconnected FSMs:

- Game controller
- Ball manager
- Shooting controller
- Memory handler
- VGA renderer

---

## 📊 Internal State Machines

### Ball & Shooting States

<p align="center">
  <img src="Imgs&Vids/states_ball.jpeg" width="300">
  <img src="Imgs&Vids/states_shooting_balls.jpeg" width="300">
  <img src="Imgs&Vids/states_write_ball.jpeg" width="300">
</p>

<p align="center">
  <b>Figure 10:</b> Ball handling and shooting FSMs
</p>

### User & Memory States

<p align="center">
  <img src="Imgs&Vids/states_user.jpeg" width="350">
  <img src="Imgs&Vids/states_memory.jpeg" width="350">
</p>

<p align="center">
  <b>Figure 11:</b> User input and memory management FSMs
</p>

---

## 🕹️ Game States on VGA Monitor

<p align="center">
  <img src="Imgs&Vids/display_init.jpg" width="250">
  <img src="Imgs&Vids/display_win.jpg" width="250">
  <img src="Imgs&Vids/display_lose.jpg" width="250">
</p>

<p align="center">
  <b>Figure 12:</b> INIT, WIN, and LOSS screens
</p>

---

## 🔢 Seven-Segment Display

### Initial State

<p align="center">
  <img src="Imgs&Vids/board_init.jpg" width="300">
  <br>
  <b>Figure 13:</b> Initial 7-segment display
</p>

### Score & Timer

<p align="center">
  <img src="Imgs&Vids/board_score.jpg" width="280">
  <img src="Imgs&Vids/board_score_after_spc1.jpg" width="280">
</p>

<p align="center">
  <b>Figure 14:</b> Score update after special impact
</p>

### Win & Lose

<p align="center">
  <img src="Imgs&Vids/board_win.jpg" width="250">
  <img src="Imgs&Vids/board_lose.jpg" width="250">
</p>

<p align="center">
  <b>Figure 15:</b> Final game states on seven-segment display
</p>

---

## 🎲 Random & Normal Board Generation

<p align="center">
  <img src="Imgs&Vids/display_random.jpg" width="300">
  <img src="Imgs&Vids/display_normal_spwan.jpg" width="300">
</p>

<p align="center">
  <b>Figure 16:</b> Random and normal spawning boards (you can choose the type of generated board bu a switch on fpga)
</p>

---

## 🎮 Controls

| Button | Function     |
| ------ | ------------ |
| BTN1   | Rotate Right |
| BTN4   | Rotate Left  |
| BTN2   | Shoot        |
| BTN3   | Start        |
| RSTN   | Reset        |

---

## 🧪 Build & Simulation

### Requirements

- GHDL
- GTKWave
- Quartus Prime
- GNU Make

### Commands

```bash
make compile <entity's name>
make compile-tb <test-bench's entity name>
make simu <test-bench's entity name>
make wave <test-bench's entity name>
````
as an example
```bash
make compile board_pkg,game_types_pkg,lfsr_pkg,graphics_pkg,led_manager,seven_seg_driver,button_ctrl,game_fsm,memory,lfsr_generator,board_gen,ball_shift_fsm,ball_shooting,vga_controller,projectile_renderer,projectile_fsm,collision_detector,vga_display,global_timer,board_to_ram,butterfly_escape
```
```bash
make compile-tb lfsr_tb
make simu lfsr_tb
```

---

## 📁 Project Structure

```
Butterfly-Escape-VHDL/
│
├── rtl/          # Main VHDL sources
├── tb/           # Testbenches
├── docs/         # Documentation
├── Imgs&Vids/    # Images and GIFs
├── synthesis/    # FPGA synthesis
├── sim/          # Simulation outputs
```

---

## 💾 Memory Architecture

* 32-bit encoded ball data
* Parallel VGA and logic access
* Buffered write system

---

## 🖥️ VGA Caching Technique

To prevent visual artifacts:

* Writes occur during blanking intervals
* Display reads are isolated
* Double-buffering logic is applied
* Synchronization with VGA clock

### Benefits

✔️ No flicker
✔️ Smooth animation
✔️ Stable rendering
✔️ Efficient memory usage

---

## ⚙️ Technical Specifications

| Parameter         | Value                       |
| ----------------- | --------------------------- |
| System Clock      | 50 MHz                      |
| VGA Resolution    | 640×480                     |
| FPGA Resource Use | ~8k LUTs                    |
| FPGA Board        | Cyclone V FPGA 5CEBA4F23C7N |
| Color Depth       | 12-bit                      |
| Projectile Speed  | 8 px/frame                  |
| Timer Tick        | 1 s                         |

---

## 📜 License

This project is developed for educational purposes under the MIT [LICENSE](LICENSE.md) .

---

## 🙏 Acknowledgments

* Guilan University – Computer Engineering
* Course: Computer Aided Digital Systems by Dr. Aminian
* Tools: Quartus, GHDL, GTKWave
* Platform: Cyclone V FPGA

---

<p align="center">
  <i>Designed and implemented with passion for digital systems</i>
</p>
