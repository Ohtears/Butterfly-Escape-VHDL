import time
import os

WIDTH = 13
HEIGHT = 7

x_center = WIDTH // 2
y_center = HEIGHT - 1

# starting position
x = x_center
y = HEIGHT - 1

# layer bounds
left = 0
right = WIDTH - 1
top = 0
bottom = HEIGHT - 1

# logical grid to track positions
logical_grid = [[0 for _ in range(WIDTH)] for _ in range(HEIGHT)]
# color grid for display
color_grid = [["." for _ in range(WIDTH)] for _ in range(HEIGHT)]
logical_grid[y][x] = 1
color_grid[y][x] = "S"

# count nodes written to
node_count = 1  # start with 1 for the initial "S"

positions = [(x, y)]


# ANSI color gradient (256 colors)
def color_code(step):
    return f"\033[38;5;{16 + step % 231}m"


COLOR_CENTER = "\033[95m"
COLOR_RESET = "\033[0m"


def print_grid():
    os.system("cls" if os.name == "nt" else "clear")
    for row in color_grid:
        print("".join(row))


step_count = 0  # used for color gradient

while True:
    # --- Move LEFT along bottom ---
    while x > left:
        if logical_grid[y][x - 1]:
            if color_grid[y][x] != f"{COLOR_CENTER}C{COLOR_RESET}":
                color_grid[y][x] = f"{COLOR_CENTER}C{COLOR_RESET}"
                node_count += 1  # count C only if it wasn't already counted
            print_grid()
            print(f"Reached center at ({x},{y})")
            print(f"Total nodes written: {node_count}")
            print("\nAll visited positions in order:")
            for pos in positions:
                print(pos)
            exit()
        x -= 1
        step_count += 1
        logical_grid[y][x] = 1
        node_count += 1
        color_grid[y][x] = f"{color_code(step_count)}*{COLOR_RESET}"
        positions.append((x, y))  # record position
        print_grid()
        time.sleep(0.01)

    # --- Move UP along left ---
    while y > top:
        if logical_grid[y - 1][x]:
            if color_grid[y][x] != f"{COLOR_CENTER}C{COLOR_RESET}":
                color_grid[y][x] = f"{COLOR_CENTER}C{COLOR_RESET}"
                node_count += 1
            print_grid()
            print(f"Reached center at ({x},{y})")
            print(f"Total nodes written: {node_count}")
            print("\nAll visited positions in order:")
            for pos in positions:
                print(pos)
            exit()
        y -= 1
        step_count += 1
        logical_grid[y][x] = 1
        node_count += 1
        color_grid[y][x] = f"{color_code(step_count)}*{COLOR_RESET}"
        positions.append((x, y))  # record position
        print_grid()
        time.sleep(0.01)

    # --- Move RIGHT along top ---
    while x < right:
        if logical_grid[y][x + 1]:
            if color_grid[y][x] != f"{COLOR_CENTER}C{COLOR_RESET}":
                color_grid[y][x] = f"{COLOR_CENTER}C{COLOR_RESET}"
                node_count += 1
            print_grid()
            print(f"Reached center at ({x},{y})")
            print(f"Total nodes written: {node_count}")
            print("\nAll visited positions in order:")
            for pos in positions:
                print(pos)
            exit()
        x += 1
        step_count += 1
        logical_grid[y][x] = 1
        node_count += 1
        color_grid[y][x] = f"{color_code(step_count)}*{COLOR_RESET}"
        positions.append((x, y))  # record position
        print_grid()
        time.sleep(0.01)

    # --- Move DOWN along right ---
    while y < bottom - 1:
        if logical_grid[y + 1][x]:
            if color_grid[y][x] != f"{COLOR_CENTER}C{COLOR_RESET}":
                color_grid[y][x] = f"{COLOR_CENTER}C{COLOR_RESET}"
                node_count += 1
            print_grid()
            print(f"Reached center at ({x},{y})")
            print(f"Total nodes written: {node_count}")
            print("\nAll visited positions in order:")
            for pos in positions:
                print(pos)
            exit()
        y += 1
        step_count += 1
        logical_grid[y][x] = 1
        node_count += 1
        color_grid[y][x] = f"{color_code(step_count)}*{COLOR_RESET}"
        positions.append((x, y))  # record position
        print_grid()
        time.sleep(0.01)

    # shrink layer
    left += 1
    right -= 1
    top += 1
    bottom -= 1
