#!/usr/bin/env python3
import re
from PIL import Image
import numpy as np


def parse_vga_file(filename):
    """Parse the VGA output file"""
    frames = {}

    with open(filename, "r") as f:
        for line in f:
            match = re.search(
                r"Frame (\d+) Line (\d+) Pixel (\d+): R=(\d+) G=(\d+) B=(\d+)", line
            )
            if match:
                frame_num = int(match.group(1))
                line_num = int(match.group(2))
                pixel_num = int(match.group(3))
                r = int(match.group(4)) * 17
                g = int(match.group(5)) * 17
                b = int(match.group(6)) * 17

                line_num = min(line_num, 479)
                pixel_num = min(pixel_num, 639)

                if frame_num not in frames:
                    frames[frame_num] = np.zeros((480, 640, 3), dtype=np.uint8)

                frames[frame_num][line_num, pixel_num] = [r, g, b]

    return frames


def fill_missing_pixels(img_array):
    """Fill missing pixels using nearest neighbor"""
    height, width = img_array.shape[:2]

    # Process each row
    for y in range(height):
        last_color = None

        # Forward pass: fill gaps with last known color
        for x in range(width):
            if np.any(img_array[y, x] > 0):  # Has color
                last_color = img_array[y, x].copy()
            elif last_color is not None:  # Fill gap
                img_array[y, x] = last_color

        # Backward pass: fill any remaining gaps at start of line
        last_color = None
        for x in range(width - 1, -1, -1):
            if np.any(img_array[y, x] > 0):
                last_color = img_array[y, x].copy()
            elif last_color is not None:
                img_array[y, x] = last_color

    return img_array


def main():
    print("Parsing VGA output file...")
    try:
        frames = parse_vga_file("vga_output.txt")
    except FileNotFoundError:
        print("ERROR: vga_output.txt not found!")
        return

    if not frames:
        print("ERROR: No frame data found!")
        return

    print(f"Found {len(frames)} frames")

    for frame_num in sorted(frames.keys()):
        img_array = frames[frame_num]

        # Count sampled pixels
        sampled = np.count_nonzero(np.any(img_array > 0, axis=2))
        print(f"Frame {frame_num}: {sampled} sampled pixels")

        # Fill missing pixels
        img_array = fill_missing_pixels(img_array)

        # Save
        img = Image.fromarray(img_array, "RGB")
        filename = f"frame_{frame_num}.png"
        img.save(filename)
        print(f"  Saved {filename} (640x480)")

        # Debug: Check if right half has data
        right_half_pixels = np.count_nonzero(np.any(img_array[:, 320:] > 0, axis=2))
        left_half_pixels = np.count_nonzero(np.any(img_array[:, :320] > 0, axis=2))
        print(
            f"  Left half: {left_half_pixels} pixels, Right half: {right_half_pixels} pixels"
        )

    print("\nDone!")


if __name__ == "__main__":
    main()
